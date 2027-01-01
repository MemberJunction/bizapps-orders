-- ============================================================================
-- MemberJunction PostgreSQL Migration — V202701010930__v7.3.x__Gift_Message_And_Card_Signature.sql
-- Split-and-regenerate with INLINE NATIVE CodeGen baking: hand-written DDL transpiled
-- (AST dialect), metadata DML inline, and CodeGen objects (views/sprocs/triggers/grants)
-- baked natively from `mj codegen`. Applies standalone via `mj migrate` — no deploy codegen.
-- ============================================================================

-- None required: UUID defaults use the built-in gen_random_uuid() (PostgreSQL 13+).
CREATE SCHEMA IF NOT EXISTS __mj_BizAppsOrders;
SET search_path TO __mj_BizAppsOrders, public;
SET standard_conforming_strings = on;

ALTER TABLE __mj_BizAppsOrders."OrderHeader"
  ADD COLUMN "GiftMessage" VARCHAR(1000) NULL,
  ADD COLUMN "GiftCardSignature" VARCHAR(250) NULL
 /* ============================================================================= */ /* V202701010930 — Gift Message & Card Signature on Orders and Standing Orders */ /* ============================================================================= */ /* Adds nullable GiftMessage (NVARCHAR(1000)) and GiftCardSignature (NVARCHAR(250)) */ /* across all four order and standing-order tables to support clean default + */ /* per-line override semantics and automatic inheritance when a StandingOrder */ /* generates a follow-up OrderHeader / OrderLine: */ /*   1. OrderHeader        (order-level default) */ /*   2. OrderLine          (per-line override) */ /*   3. StandingOrder      (standing-order-level default for follow-up shipments) */ /*   4. StandingOrderLine  (per-line override for follow-up shipments) */ /* RUN CODEGEN AFTER THIS (pnpm run mj:migrate -> mj sync push -> */ /* pnpm run mj:codegen -> scripts/append-codegen.sh) so the entity fields, */ /* views, CRUD procs, and generated TypeScript subclasses include these columns. */ /* ============================================================================= */ /* ----------------------------------------------------------------------------- */ /* 1. OrderHeader: GiftMessage, GiftCardSignature */ /* ----------------------------------------------------------------------------- */;

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."GiftMessage" IS 'Optional order-level default gift message printed on the packing slip or gift card unless overridden on an individual OrderLine.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderHeader"."GiftCardSignature" IS 'Optional order-level default gift card signature (for example, sender name or team) printed on the packing slip or gift card unless overridden on an individual OrderLine.';

ALTER TABLE __mj_BizAppsOrders."OrderLine"
  ADD COLUMN "GiftMessage" VARCHAR(1000) NULL,
  ADD COLUMN "GiftCardSignature" VARCHAR(250) NULL
 /* ----------------------------------------------------------------------------- */ /* 2. OrderLine: GiftMessage, GiftCardSignature */ /* ----------------------------------------------------------------------------- */;

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLine"."GiftMessage" IS 'Optional per-line gift message override. When NULL or blank, inherits OrderHeader.GiftMessage.';

COMMENT ON COLUMN __mj_BizAppsOrders."OrderLine"."GiftCardSignature" IS 'Optional per-line gift card signature override. When NULL or blank, inherits OrderHeader.GiftCardSignature.';

ALTER TABLE __mj_BizAppsOrders."StandingOrder"
  ADD COLUMN "GiftMessage" VARCHAR(1000) NULL,
  ADD COLUMN "GiftCardSignature" VARCHAR(250) NULL
 /* ----------------------------------------------------------------------------- */ /* 3. StandingOrder: GiftMessage, GiftCardSignature */ /* ----------------------------------------------------------------------------- */;

COMMENT ON COLUMN __mj_BizAppsOrders."StandingOrder"."GiftMessage" IS 'Optional standing-order-level default gift message propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.';

COMMENT ON COLUMN __mj_BizAppsOrders."StandingOrder"."GiftCardSignature" IS 'Optional standing-order-level default gift card signature propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.';

ALTER TABLE __mj_BizAppsOrders."StandingOrderLine"
  ADD COLUMN "GiftMessage" VARCHAR(1000) NULL,
  ADD COLUMN "GiftCardSignature" VARCHAR(250) NULL
 /* ----------------------------------------------------------------------------- */ /* 4. StandingOrderLine: GiftMessage, GiftCardSignature */ /* ----------------------------------------------------------------------------- */;

COMMENT ON COLUMN __mj_BizAppsOrders."StandingOrderLine"."GiftMessage" IS 'Optional per-line gift message override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftMessage.';

COMMENT ON COLUMN __mj_BizAppsOrders."StandingOrderLine"."GiftCardSignature" IS 'Optional per-line gift card signature override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftCardSignature.';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = 'c0f0bf56-a511-4e9d-97a9-61eb14f315f7' OR ("EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "Name" = 'GiftMessage')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('c0f0bf56-a511-4e9d-97a9-61eb14f315f7', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' /* Entity: MJ_BizApps_Orders: Standing Order Lines */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'), 'GiftMessage', 'Gift Message', 'Optional per-line gift message override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftMessage.', 'nvarchar', 2000, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = 'afd35452-845e-42e8-bc5f-519fb30ab9eb' OR ("EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "Name" = 'GiftCardSignature')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('afd35452-845e-42e8-bc5f-519fb30ab9eb', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' /* Entity: MJ_BizApps_Orders: Standing Order Lines */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'), 'GiftCardSignature', 'Gift Card Signature', 'Optional per-line gift card signature override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftCardSignature.', 'nvarchar', 500, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = '5c4d0595-ed4f-4a89-b958-7cd394113ce7' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'GiftMessage')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('5c4d0595-ed4f-4a89-b958-7cd394113ce7', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' /* Entity: MJ_BizApps_Orders: Order Headers */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'), 'GiftMessage', 'Gift Message', 'Optional order-level default gift message printed on the packing slip or gift card unless overridden on an individual OrderLine.', 'nvarchar', 2000, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = 'cfd05068-768b-4cdf-b9d8-bcaabea75f49' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'GiftCardSignature')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('cfd05068-768b-4cdf-b9d8-bcaabea75f49', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' /* Entity: MJ_BizApps_Orders: Order Headers */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'), 'GiftCardSignature', 'Gift Card Signature', 'Optional order-level default gift card signature (for example, sender name or team) printed on the packing slip or gift card unless overridden on an individual OrderLine.', 'nvarchar', 500, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = '45c9a425-aa59-4cf5-9fc1-e37fd2ba30ea' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'GiftMessage')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('45c9a425-aa59-4cf5-9fc1-e37fd2ba30ea', '66D82C24-9C9F-4CD6-B019-53C20274AB00' /* Entity: MJ_BizApps_Orders: Order Lines */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'), 'GiftMessage', 'Gift Message', 'Optional per-line gift message override. When NULL or blank, inherits OrderHeader.GiftMessage.', 'nvarchar', 2000, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = '41359604-106d-4c14-af7c-466e74715bee' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'GiftCardSignature')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('41359604-106d-4c14-af7c-466e74715bee', '66D82C24-9C9F-4CD6-B019-53C20274AB00' /* Entity: MJ_BizApps_Orders: Order Lines */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'), 'GiftCardSignature', 'Gift Card Signature', 'Optional per-line gift card signature override. When NULL or blank, inherits OrderHeader.GiftCardSignature.', 'nvarchar', 500, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = '0a876ec6-ab31-4955-9222-23710dbb3833' OR ("EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "Name" = 'GiftMessage')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('0a876ec6-ab31-4955-9222-23710dbb3833', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' /* Entity: MJ_BizApps_Orders: Standing Orders */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'), 'GiftMessage', 'Gift Message', 'Optional standing-order-level default gift message propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.', 'nvarchar', 2000, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = '04abdd10-80e3-4611-9661-8f9e5903d595' OR ("EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "Name" = 'GiftCardSignature')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('04abdd10-80e3-4611-9661-8f9e5903d595', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' /* Entity: MJ_BizApps_Orders: Standing Orders */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'), 'GiftCardSignature', 'Gift Card Signature', 'Optional standing-order-level default gift card signature propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.', 'nvarchar', 500, 0, 0, TRUE, NULL, FALSE, TRUE, FALSE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

/* SQL text to sync entity unique keys (12 added, 0 updated, 0 removed) */
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '62794ce8-970b-4994-981b-bb705f68b466',
    '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB',
    'UQ_OrderShipmentLine_Shipment_Line',
    'OrderShipmentID,OrderLineID',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '59f52263-a253-49ad-82eb-aa83702bb628',
    '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
    'UQ_OrderShipment_Account_Tracking',
    'ShippingProviderAccountID,TrackingNumber',
    '([TrackingNumber] IS NOT NULL)'
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'e14c4351-742c-4caf-b3a6-7ca4e87bc58b',
    '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
    'UQ_OrderShipment_IdempotencyKey',
    'IdempotencyKey',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '1f035027-76e2-4462-a10b-74edd6f35c0d',
    '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
    'UQ_OrderShipment_Order_Package',
    'OrderHeaderID,PackageSequence',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '8f7fe527-4cd3-4c59-9519-9631786c37aa',
    '76C86153-0719-47BF-8257-5030F0A599C4',
    'UQ_ShipmentEventType_Code',
    'Code',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '945e02c0-1f89-44cf-a3c0-69a50c51964b',
    '7D063663-B23F-451F-8665-8B6C73E7DD56',
    'UQ_StandingOrderFulfillment_Line_Product',
    'StandingOrderLineID,FulfilledProductID',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '2fca78e0-c845-49b3-9c29-4c5abfcb81a1',
    'A1E3A058-B64D-416E-8C7B-8D0AAFF11658',
    'UQ_StandingOrder_Number',
    'StandingOrderNumber',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'a9f0aaa7-f742-4336-85ad-0e40b1771c68',
    'A27B912A-865A-4A94-8659-47A0A4FAC2DB',
    'UQ_ShippingProvider_Code',
    'Code',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '3fbbf603-64a6-4f46-8672-1409438d69c0',
    'A5BEE297-F932-4F69-8A03-1FFD72E57E52',
    'UQ_StandingOrderLine_Order_LineNumber',
    'StandingOrderID,LineNumber',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'c44acc67-3a8b-4d6f-a88c-4e401337b70e',
    'C77B0926-26A9-4452-8ED4-D72F96A66729',
    'UQ_SPA_Company_Default',
    'CompanyID',
    '([IsDefault]=(1))'
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'f76fe5e0-69c6-4a0e-bc89-3b4292c9730a',
    'C77B0926-26A9-4452-8ED4-D72F96A66729',
    'UQ_SPA_Company_Name',
    'CompanyID,Name',
    NULL
  );
INSERT INTO "__mj"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'e63f8408-443d-4c63-8fa2-b5d516a1074f',
    'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F',
    'UQ_OrderShipmentEvent_Dedup',
    'OrderShipmentID,CarrierEventKey',
    NULL
  );
/* SQL text to sync entity indexes (37 added, 0 updated, 0 removed) */
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '18b3ab2f-ebcd-4b04-99b9-bc8daaa60175',
  '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB',
  'IX_OrderShipmentLine_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB'
      AND "existing"."Name" = 'IX_OrderShipmentLine_OrderLineID'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '74f80f9b-de20-40d9-a08d-3d9c4cd6a71a',
  "ei"."ID",
  'C201C06A-797B-4C0B-8A12-007577934BBA',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB'
  AND "ei"."Name" = 'IX_OrderShipmentLine_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '7100f154-3c57-4f99-a52c-191022c0b050',
  '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB',
  'PK_OrderShipmentLine',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB'
      AND "existing"."Name" = 'PK_OrderShipmentLine'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '970eebfe-e95f-4e84-ac50-9b07b2e30a6f',
  "ei"."ID",
  '67C3E1FC-B8C6-48CA-8842-79CDA028E9C4',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB'
  AND "ei"."Name" = 'PK_OrderShipmentLine'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '9b4c5266-4821-493d-9a1b-967fa3f64783',
  '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB',
  'UQ_OrderShipmentLine_Shipment_Line',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB'
      AND "existing"."Name" = 'UQ_OrderShipmentLine_Shipment_Line'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '72db1c63-c459-48b8-b9c7-d20b15763d33',
  "ei"."ID",
  '39EA6487-6CEC-4054-8CEC-799106983242',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB'
  AND "ei"."Name" = 'UQ_OrderShipmentLine_Shipment_Line'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b9b608ee-d08b-42d2-ab03-d165af8fd919',
  "ei"."ID",
  'C201C06A-797B-4C0B-8A12-007577934BBA',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB'
  AND "ei"."Name" = 'UQ_OrderShipmentLine_Shipment_Line'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '0ae40d09-21c1-412a-8ffd-cb5efdd89658',
  '154DCE03-C019-43B0-B293-1E6D93E303A2',
  'IX_OutboundEvent_OrderShipmentID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  '([OrderShipmentID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
      AND "existing"."Name" = 'IX_OutboundEvent_OrderShipmentID'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd789b207-397b-4091-9a07-2639ccbce08e',
  "ei"."ID",
  '8EB64802-0045-4BF6-8C01-E5E35DB1D2B9',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
  AND "ei"."Name" = 'IX_OutboundEvent_OrderShipmentID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '1fb25b08-979c-4574-890c-f4537a6c2968',
  '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
  'IX_OrderShipment_Due',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
      AND "existing"."Name" = 'IX_OrderShipment_Due'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '69b4aa7b-ed4c-4b0e-9b20-d354b91625ca',
  "ei"."ID",
  '99D33A32-40D7-44A5-8D70-073483B0F0B2',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'IX_OrderShipment_Due'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '54229e42-1e4f-4305-be48-d6317fb9358b',
  "ei"."ID",
  '1052BBDC-DA40-44A7-8411-748CEDFCE74B',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'IX_OrderShipment_Due'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'bf967d6e-8b97-478f-b38d-049d816a58d6',
  '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
  'IX_OrderShipment_LabelCreatedAt',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
      AND "existing"."Name" = 'IX_OrderShipment_LabelCreatedAt'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '63796a9e-078f-4341-8016-842c61416001',
  "ei"."ID",
  'A40E74D7-0EBE-4AED-889A-D2F76338BC37',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'IX_OrderShipment_LabelCreatedAt'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '58423e89-a93a-43a6-88a8-1fdd9023786b',
  "ei"."ID",
  '7E5DA9F4-2E27-4AEE-8B0E-1E2C74B45239',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'IX_OrderShipment_LabelCreatedAt'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '9b86eb97-88ba-4486-baba-5db016773424',
  '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
  'IX_OrderShipment_Open_Track',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  '([Status] IN (''LabelCreated'', ''InTransit'', ''OutForDelivery'', ''Exception''))',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
      AND "existing"."Name" = 'IX_OrderShipment_Open_Track'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e9ad57be-5b0b-4851-9772-5610fc6f1f16',
  "ei"."ID",
  'A40E74D7-0EBE-4AED-889A-D2F76338BC37',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'IX_OrderShipment_Open_Track'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '175d6814-5505-4908-90ac-f8340978e0a2',
  "ei"."ID",
  '446FD0E0-BED5-4766-8648-AF2E7F63504C',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'IX_OrderShipment_Open_Track'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'e37e4ace-10b5-44de-996b-20108a94b52b',
  '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
  'IX_OrderShipment_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
      AND "existing"."Name" = 'IX_OrderShipment_OrderHeaderID'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '2bce4428-2296-4863-8728-6a07db586009',
  "ei"."ID",
  '375A97D3-76AE-4C32-8966-F1B03469D576',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'IX_OrderShipment_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '6c4803ab-d4d4-4318-ad35-8a9cbb6a7fd2',
  '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
  'PK_OrderShipment',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
      AND "existing"."Name" = 'PK_OrderShipment'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cf7c8e7a-e6ce-4d85-8e3c-bac84bf44329',
  "ei"."ID",
  'FCEC901A-B430-49A0-8904-4A658D8A101A',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'PK_OrderShipment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '60ccdd42-8997-4821-b362-db06da84e6bf',
  '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
  'UQ_OrderShipment_Account_Tracking',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([TrackingNumber] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
      AND "existing"."Name" = 'UQ_OrderShipment_Account_Tracking'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5c5a7f1b-e78c-456e-9cf3-94aeb63592f1',
  "ei"."ID",
  'A40E74D7-0EBE-4AED-889A-D2F76338BC37',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'UQ_OrderShipment_Account_Tracking'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f8882364-4e36-45b5-a925-7643e46ad71f',
  "ei"."ID",
  '10B984B1-D3C8-43FC-856C-5352369EE555',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'UQ_OrderShipment_Account_Tracking'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '0780ab22-5343-4c3b-a24b-448506da72f5',
  '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
  'UQ_OrderShipment_IdempotencyKey',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
      AND "existing"."Name" = 'UQ_OrderShipment_IdempotencyKey'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'dd16aab1-241f-4824-9f93-b5bca9ba5676',
  "ei"."ID",
  '705E46AB-D0F6-4362-83B9-6735D5DBB63F',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'UQ_OrderShipment_IdempotencyKey'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '89842719-e785-496f-9ea1-ee1f3d4e4285',
  '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3',
  'UQ_OrderShipment_Order_Package',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
      AND "existing"."Name" = 'UQ_OrderShipment_Order_Package'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6c240e01-cd7f-49a3-af84-72ddbf015deb',
  "ei"."ID",
  '375A97D3-76AE-4C32-8966-F1B03469D576',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'UQ_OrderShipment_Order_Package'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1609ec4d-0a27-4997-80f9-c650337e1257',
  "ei"."ID",
  'FBB47AFB-A7E3-4FA2-8171-C9EE1F7CA9ED',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3'
  AND "ei"."Name" = 'UQ_OrderShipment_Order_Package'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'fe58a58d-04c5-493f-95b9-d1b09c26b989',
  '76C86153-0719-47BF-8257-5030F0A599C4',
  'PK_ShipmentEventType',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '76C86153-0719-47BF-8257-5030F0A599C4'
      AND "existing"."Name" = 'PK_ShipmentEventType'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bbbebe5a-f039-4c61-8bbc-a4d79f22322f',
  "ei"."ID",
  '9399F397-B9E2-47C5-8C1A-6B330CC6EB4F',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '76C86153-0719-47BF-8257-5030F0A599C4'
  AND "ei"."Name" = 'PK_ShipmentEventType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'f6fdf994-b3bb-46e6-b505-13215d78fefa',
  '76C86153-0719-47BF-8257-5030F0A599C4',
  'UQ_ShipmentEventType_Code',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '76C86153-0719-47BF-8257-5030F0A599C4'
      AND "existing"."Name" = 'UQ_ShipmentEventType_Code'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1f5e1fae-48b5-4072-bff3-eca4bfd1362c',
  "ei"."ID",
  '7CD91F1C-FBC0-4780-8A6B-BF29B41EEED8',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '76C86153-0719-47BF-8257-5030F0A599C4'
  AND "ei"."Name" = 'UQ_ShipmentEventType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '5fd3f77c-528e-4358-8dce-341e7c62fd36',
  '7D063663-B23F-451F-8665-8B6C73E7DD56',
  'IX_SOF_Held',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  '([Status]=''Held'')',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
      AND "existing"."Name" = 'IX_SOF_Held'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f5a9f4fb-469c-40ca-b0d0-31d9fce7520f',
  "ei"."ID",
  '0F2A1572-06BD-412B-8E7C-C3D655027AC7',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
  AND "ei"."Name" = 'IX_SOF_Held'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '0232b71f-54f0-46da-ab7f-6d2a325ac620',
  '7D063663-B23F-451F-8665-8B6C73E7DD56',
  'IX_SOF_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
      AND "existing"."Name" = 'IX_SOF_OrderHeaderID'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '240b04c3-6afb-4e70-9bd5-3b83dbb0cd18',
  "ei"."ID",
  'F9AF7CB4-3D82-4EE4-8396-33450FC68C73',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
  AND "ei"."Name" = 'IX_SOF_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'f002b257-5729-493f-b076-f1947df70ae7',
  '7D063663-B23F-451F-8665-8B6C73E7DD56',
  'PK_StandingOrderFulfillment',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
      AND "existing"."Name" = 'PK_StandingOrderFulfillment'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '46b545b2-f1f0-4e8e-bb34-bbb546a7705a',
  "ei"."ID",
  'DCE908E2-1254-4B7B-8A92-591EDFF0C152',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
  AND "ei"."Name" = 'PK_StandingOrderFulfillment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '4125830d-b537-425f-bf26-426de3373f56',
  '7D063663-B23F-451F-8665-8B6C73E7DD56',
  'UQ_StandingOrderFulfillment_Line_Product',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
      AND "existing"."Name" = 'UQ_StandingOrderFulfillment_Line_Product'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '70de9f03-e60b-41d0-931d-ae26dfb335b9',
  "ei"."ID",
  'D6E4C70F-A0FF-443F-8A2D-F0408DF830E1',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
  AND "ei"."Name" = 'UQ_StandingOrderFulfillment_Line_Product'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4fa028e9-ba19-48a2-9378-94c4d4dd9efc',
  "ei"."ID",
  '016CA8FF-5971-46F3-84C4-3EE691BE025B',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56'
  AND "ei"."Name" = 'UQ_StandingOrderFulfillment_Line_Product'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '0901acb4-6eaf-4a03-b98a-ae099bc26ba2',
  'A1E3A058-B64D-416E-8C7B-8D0AAFF11658',
  'IX_StandingOrder_BillToOrg',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
      AND "existing"."Name" = 'IX_StandingOrder_BillToOrg'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0728065a-2b4d-4c70-9cd6-51fdfbdf7f43',
  "ei"."ID",
  '704E4E8C-C89A-4A24-802B-98F916DAF29D',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
  AND "ei"."Name" = 'IX_StandingOrder_BillToOrg'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '815913a1-3150-43fb-a3c8-fc8876ce28da',
  'A1E3A058-B64D-416E-8C7B-8D0AAFF11658',
  'IX_StandingOrder_BillToPerson',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
      AND "existing"."Name" = 'IX_StandingOrder_BillToPerson'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '957bd802-2103-4771-8b8a-5972763ca317',
  "ei"."ID",
  '6EB4695B-666A-4929-8848-78768B1E5DC7',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
  AND "ei"."Name" = 'IX_StandingOrder_BillToPerson'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'b9b6b71f-fb45-463e-9b62-fb721a6b1fa2',
  'A1E3A058-B64D-416E-8C7B-8D0AAFF11658',
  'IX_StandingOrder_CPM',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
      AND "existing"."Name" = 'IX_StandingOrder_CPM'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '34441a21-56ab-4fbc-873f-e6276f05e47b',
  "ei"."ID",
  'DA28A7EE-C1C1-4B7D-86AB-F358B889E31D',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
  AND "ei"."Name" = 'IX_StandingOrder_CPM'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '341b0ece-334b-4287-9d60-74eda7cee338',
  'A1E3A058-B64D-416E-8C7B-8D0AAFF11658',
  'IX_StandingOrder_Status',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
      AND "existing"."Name" = 'IX_StandingOrder_Status'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1827262f-c2df-4598-bbc0-131cbfbdbfed',
  "ei"."ID",
  '7EC370E1-8129-4EC5-8660-FC2C161A7C6F',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
  AND "ei"."Name" = 'IX_StandingOrder_Status'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1c95b143-ebcb-47d3-98ad-5a5b0f9c3b3f',
  "ei"."ID",
  '91E3A4C1-0B60-4075-81A1-33D43472B88B',
  NULL,
  2,
  'Include',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
  AND "ei"."Name" = 'IX_StandingOrder_Status'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4c96c044-f1f2-433f-be02-43385fc223b6',
  "ei"."ID",
  '8C73CF84-6527-4570-85B7-0B24914A1E11',
  NULL,
  3,
  'Include',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
  AND "ei"."Name" = 'IX_StandingOrder_Status'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 3
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'aa1a4a08-1a6c-4123-a4e0-09d47f32423e',
  'A1E3A058-B64D-416E-8C7B-8D0AAFF11658',
  'PK_StandingOrder',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
      AND "existing"."Name" = 'PK_StandingOrder'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9ac94dc2-b94c-4efd-8df1-0e6041e96824',
  "ei"."ID",
  '940A8F53-FF25-4DB1-8A8E-85DFCCA24E7D',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
  AND "ei"."Name" = 'PK_StandingOrder'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'ed5884ab-eb4f-45d4-b31f-2432c6794542',
  'A1E3A058-B64D-416E-8C7B-8D0AAFF11658',
  'UQ_StandingOrder_Number',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
      AND "existing"."Name" = 'UQ_StandingOrder_Number'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3fa74a54-8c14-42ab-adc4-53df53c47bb4',
  "ei"."ID",
  'D7C380FE-746F-4B30-84A2-D4102191F067',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'
  AND "ei"."Name" = 'UQ_StandingOrder_Number'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '8b2e6252-bb98-49c0-b365-ad0277c991e9',
  'A27B912A-865A-4A94-8659-47A0A4FAC2DB',
  'PK_ShippingProvider',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB'
      AND "existing"."Name" = 'PK_ShippingProvider'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4be8d542-7c73-4c0d-90de-7a831f5fa4be',
  "ei"."ID",
  'DB28F403-DA96-4180-8EFC-4E935F61C8EB',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB'
  AND "ei"."Name" = 'PK_ShippingProvider'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '88964eb8-50a4-4022-bf77-44b85eba552e',
  'A27B912A-865A-4A94-8659-47A0A4FAC2DB',
  'UQ_ShippingProvider_Code',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB'
      AND "existing"."Name" = 'UQ_ShippingProvider_Code'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ea70b7f1-839a-4679-955c-c936f92cf028',
  "ei"."ID",
  'A44DA4AC-834F-4342-8E9A-073CB9DB46A5',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB'
  AND "ei"."Name" = 'UQ_ShippingProvider_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '29c25f67-a18d-4e10-8264-025870fcdbff',
  'A5BEE297-F932-4F69-8A03-1FFD72E57E52',
  'IX_StandingOrderLine_TrackedProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'
      AND "existing"."Name" = 'IX_StandingOrderLine_TrackedProductID'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '301a9cb6-b4dd-41b7-8e98-a4e075a4b60c',
  "ei"."ID",
  '6296E937-12FD-4138-87DA-9051268F61B3',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'
  AND "ei"."Name" = 'IX_StandingOrderLine_TrackedProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'd8b59f78-19b8-46e2-8a55-655686bdf42a',
  'A5BEE297-F932-4F69-8A03-1FFD72E57E52',
  'PK_StandingOrderLine',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'
      AND "existing"."Name" = 'PK_StandingOrderLine'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'af85918d-40c5-4394-8910-fd5f0683f6a9',
  "ei"."ID",
  '7F78C314-EC4D-4246-8A0A-D1F32C319448',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'
  AND "ei"."Name" = 'PK_StandingOrderLine'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '496d3f6e-6861-438f-85e9-9f816ff493bf',
  'A5BEE297-F932-4F69-8A03-1FFD72E57E52',
  'UQ_StandingOrderLine_Order_LineNumber',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'
      AND "existing"."Name" = 'UQ_StandingOrderLine_Order_LineNumber'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9f6139b5-3da6-468b-b842-8bcd790f96db',
  "ei"."ID",
  'A759852D-AC76-4557-8B68-EAAF7613F98B',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'
  AND "ei"."Name" = 'UQ_StandingOrderLine_Order_LineNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '760b7ee2-703b-4665-8396-0f23b14a0b24',
  "ei"."ID",
  '75CC7E57-BA15-4607-8C0A-BCF33398DAE8',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'
  AND "ei"."Name" = 'UQ_StandingOrderLine_Order_LineNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '6f0d1bc8-41c8-42be-8d42-cd044202d96c',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'IX_Product_SuccessorProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  '([SuccessorProductID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'IX_Product_SuccessorProductID'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4ebe3580-5c26-41e5-9f1a-169e2ed7c073',
  "ei"."ID",
  '374CBCD0-42B9-489C-8CE4-65E0BB7EB526',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'IX_Product_SuccessorProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'fc24ffb9-27c6-423f-98c2-685830a52e19',
  'C77B0926-26A9-4452-8ED4-D72F96A66729',
  'IX_SPA_Company_Provider',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
      AND "existing"."Name" = 'IX_SPA_Company_Provider'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5c5d885e-7a61-4cff-8e30-20693550d931',
  "ei"."ID",
  'B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
  AND "ei"."Name" = 'IX_SPA_Company_Provider'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ede222b4-bf23-42a2-b86e-3813e30ca949',
  "ei"."ID",
  '62C09E0B-3207-4F89-85A3-CA62D9EC3DFF',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
  AND "ei"."Name" = 'IX_SPA_Company_Provider'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '175a27dd-d870-449a-bfff-adb8ce5c2ee5',
  "ei"."ID",
  '881BD189-D661-40E9-893D-9E80EA26F11B',
  NULL,
  3,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
  AND "ei"."Name" = 'IX_SPA_Company_Provider'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 3
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'f534d736-0d1f-496d-9c94-c7f5875d0284',
  'C77B0926-26A9-4452-8ED4-D72F96A66729',
  'PK_ShippingProviderAccount',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
      AND "existing"."Name" = 'PK_ShippingProviderAccount'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5cb07ea8-91a2-4fcf-97c0-a4e69c565692',
  "ei"."ID",
  '5C427828-1E53-4896-832A-48A0F717F6E5',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
  AND "ei"."Name" = 'PK_ShippingProviderAccount'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'dcfa045b-6af3-43bc-8ee8-b6dfd742cf70',
  'C77B0926-26A9-4452-8ED4-D72F96A66729',
  'UQ_SPA_Company_Default',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([IsDefault]=(1))',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
      AND "existing"."Name" = 'UQ_SPA_Company_Default'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a25d705d-ff8e-4e57-9eb0-382cf9af5aa5',
  "ei"."ID",
  'B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
  AND "ei"."Name" = 'UQ_SPA_Company_Default'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '2edda4db-2c94-4736-8324-47e977c4b610',
  'C77B0926-26A9-4452-8ED4-D72F96A66729',
  'UQ_SPA_Company_Name',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
      AND "existing"."Name" = 'UQ_SPA_Company_Name'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8ebd7800-b2f8-42f0-a375-b208532f766a',
  "ei"."ID",
  'B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
  AND "ei"."Name" = 'UQ_SPA_Company_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f3fa391a-05b2-43d7-a202-6c2484c30e9b',
  "ei"."ID",
  'ED847347-30DF-4068-89E3-E3B649EC69CD',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729'
  AND "ei"."Name" = 'UQ_SPA_Company_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '007b3022-974d-4a28-a6a1-d35994c59794',
  'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F',
  'IX_OrderShipmentEvent_Shipment_EventAt',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F'
      AND "existing"."Name" = 'IX_OrderShipmentEvent_Shipment_EventAt'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e54b94b5-52c7-410c-8176-de11ae0e83e0',
  "ei"."ID",
  '9E2D437F-F4F3-41D2-8866-E846B237CCF9',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F'
  AND "ei"."Name" = 'IX_OrderShipmentEvent_Shipment_EventAt'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '672d89bb-ec35-4bf1-b385-ffd25b66c5fe',
  "ei"."ID",
  'F22BFFD3-3F60-4FFD-85AA-1B6615CED15F',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F'
  AND "ei"."Name" = 'IX_OrderShipmentEvent_Shipment_EventAt'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  'b698f06c-fbeb-4dd9-a4af-1b2506b5efdb',
  'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F',
  'PK_OrderShipmentEvent',
  'BTree',
  'CLUSTERED',
  TRUE,
  TRUE,
  TRUE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F'
      AND "existing"."Name" = 'PK_OrderShipmentEvent'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '541f352f-fe50-4ee0-a18c-f069f32209dc',
  "ei"."ID",
  'F60D702E-28C2-492B-83FA-46AA5E95704F',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F'
  AND "ei"."Name" = 'PK_OrderShipmentEvent'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndex" (
  "ID",
  "EntityID",
  "Name",
  "IndexType",
  "NativeType",
  "IsUnique",
  "IsPrimaryKey",
  "IsClustered",
  "FilterDefinition",
  "HasExpressions",
  "Source",
  "Status",
  "Description"
)
SELECT
  '97e44b67-c6dd-462d-95d0-52aa7b87e85e',
  'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F',
  'UQ_OrderShipmentEvent_Dedup',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F'
      AND "existing"."Name" = 'UQ_OrderShipmentEvent_Dedup'
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6544bee4-6441-4f3c-981b-f8b438ad07c6',
  "ei"."ID",
  '9E2D437F-F4F3-41D2-8866-E846B237CCF9',
  NULL,
  1,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F'
  AND "ei"."Name" = 'UQ_OrderShipmentEvent_Dedup'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "__mj"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fe3fd678-c243-4446-8270-d9af368cdf7d',
  "ei"."ID",
  '2A46A94B-D30B-4C60-802E-9C3EEE96F3C9',
  NULL,
  2,
  'Key',
  'ASC'
FROM "__mj"."EntityIndex" AS "ei"
WHERE
  "ei"."EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F'
  AND "ei"."Name" = 'UQ_OrderShipmentEvent_Dedup'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "__mj"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
/* Create IS-A parent field GiftMessage on MJ_BizApps_Orders: Event Order Lines */;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = '1d1050a6-7d8a-4e80-b6d6-6815c610d885' OR ("EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'GiftMessage')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Name", "Type", "AllowsNull", "Length", "Precision", "Scale", "Sequence", "IsVirtual", "AllowUpdateAPI", "IsPrimaryKey", "IsUnique", "RelatedEntityID", "RelatedEntityFieldName", "RelatedEntityDisplayType", "IncludeRelatedEntityNameFieldInBaseView", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('1d1050a6-7d8a-4e80-b6d6-6815c610d885', '90A1060F-35D6-44A7-9076-A9053BBF60E6', 'GiftMessage', 'nvarchar', TRUE, 2000, 0, 0, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'), TRUE, TRUE, FALSE, FALSE, NULL, NULL, 'Search', FALSE, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = 'c7e88586-ea97-4b74-a2c0-aff920344c23' OR ("EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'GiftCardSignature')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Name", "Type", "AllowsNull", "Length", "Precision", "Scale", "Sequence", "IsVirtual", "AllowUpdateAPI", "IsPrimaryKey", "IsUnique", "RelatedEntityID", "RelatedEntityFieldName", "RelatedEntityDisplayType", "IncludeRelatedEntityNameFieldInBaseView", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('c7e88586-ea97-4b74-a2c0-aff920344c23', '90A1060F-35D6-44A7-9076-A9053BBF60E6', 'GiftCardSignature', 'nvarchar', TRUE, 500, 0, 0, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'), TRUE, TRUE, FALSE, FALSE, NULL, NULL, 'Search', FALSE, NOW(), NOW());
  END IF;
END $$;

/* Update entity timestamp for MJ_BizApps_Orders: Event Order Lines after IS-A field sync */
UPDATE "__mj"."Entity" SET "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6';
/* Create IS-A parent field EditionNumber on MJ_BizApps_Orders: Event Products */;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityField" WHERE "ID" = '2d4ee534-b32f-4408-8298-7ef2b83931f5' OR ("EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651' AND "Name" = 'EditionNumber')) THEN
    INSERT INTO "__mj"."EntityField" ("ID", "EntityID", "Name", "Type", "AllowsNull", "Length", "Precision", "Scale", "Sequence", "IsVirtual", "AllowUpdateAPI", "IsPrimaryKey", "IsUnique", "RelatedEntityID", "RelatedEntityFieldName", "RelatedEntityDisplayType", "IncludeRelatedEntityNameFieldInBaseView", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('2d4ee534-b32f-4408-8298-7ef2b83931f5', 'B090A662-A97A-4748-B109-2FA716C14651', 'EditionNumber', 'int', TRUE, 4, 10, 0, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "__mj"."EntityField" WHERE "EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651'), TRUE, TRUE, FALSE, FALSE, NULL, NULL, 'Search', FALSE, NOW(), NOW());
  END IF;
END $$;

/* Update entity timestamp for MJ_BizApps_Orders: Event Products after IS-A field sync */
UPDATE "__mj"."Entity" SET "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'B090A662-A97A-4748-B109-2FA716C14651';
/* SQL text to update display name for field EditionNumber */
UPDATE "__mj"."EntityField" SET "__mj_UpdatedAt" = NOW(), "DisplayName" = 'Edition Number'
WHERE
  "ID" = '2D4EE534-B32F-4408-8298-7EF2B83931F5';
/* SQL text to update display name for field GiftMessage */
UPDATE "__mj"."EntityField" SET "__mj_UpdatedAt" = NOW(), "DisplayName" = 'Gift Message'
WHERE
  "ID" = '1D1050A6-7D8A-4E80-B6D6-6815C610D885';
/* SQL text to update display name for field GiftCardSignature */
UPDATE "__mj"."EntityField" SET "__mj_UpdatedAt" = NOW(), "DisplayName" = 'Gift Card Signature'
WHERE
  "ID" = 'C7E88586-EA97-4B74-A2C0-AFF920344C23';
/* SQL text to sync 3 entity field value row(s) for entity field ID 7EC370E1-8129-4EC5-8660-FC2C161A7C6F */
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9F770C89-5D81-44ED-8D51-ACB27FBD5B43';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 2, "Source" = 'Check'
WHERE
  "ID" = '53979257-9181-4EB0-8D4B-117D28728F24';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = '6D8AA73C-5B48-4B2A-8FE7-FAB90A9046AA';
/* SQL text to sync 4 entity field value row(s) for entity field ID FD097C01-299D-42D3-8574-316A04A297DD */
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 1, "Source" = 'Check'
WHERE
  "ID" = '50575759-722B-492C-8CC2-B5CD2409F4BD';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 2, "Source" = 'Check'
WHERE
  "ID" = '4A79D589-1229-46C6-8841-66A355A6F46A';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = 'B3DB6DA1-1401-418C-8C8C-CB303DBA9A37';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 4, "Source" = 'Check'
WHERE
  "ID" = '435C6672-6654-4C88-8E61-326E90602444';
/* SQL text to sync 3 entity field value row(s) for entity field ID F08CB325-97E8-4C7D-8E15-901135BEDC6B */
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5322CAE3-E7AE-4F16-8195-0AF0657FB514';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 2, "Source" = 'Check'
WHERE
  "ID" = '84369E9C-89EF-4833-8EFB-511A5CF854A4';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = '095CFBF2-496B-4A06-81A7-81820B62DCEE';
/* SQL text to sync 3 entity field value row(s) for entity field ID FF564E77-8608-4D61-8965-EE37E1368D24 */
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '277044C0-1876-46F8-828A-302AEA8828AB';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6AD4046C-CA5E-4941-8726-7E8046ABE6FF';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3C3E3F4B-68E4-4A78-8EDE-912428125924';
/* SQL text to sync 3 entity field value row(s) for entity field ID 5A4CE57B-E97C-4FA0-8237-F8B0F44F836D */
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6514AC59-AFE2-40DF-828E-457B7A952C70';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 2, "Source" = 'Check'
WHERE
  "ID" = 'B9F5C666-9972-4794-8E00-2599564B4510';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = '7ABAEBF2-5BC5-4984-8B64-1CB696372804';
/* SQL text to sync 4 entity field value row(s) for entity field ID 3828C901-A4C9-419B-871D-ACFB9ABB1EB0 */
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 1, "Source" = 'Check'
WHERE
  "ID" = '0646C769-90B5-4398-80AA-049D78EAFB15';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 2, "Source" = 'Check'
WHERE
  "ID" = 'FDF14BA7-EA45-4CE6-8536-9A9003F40B49';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = 'E7205336-BFBE-4325-8693-9F8EE70DDA89';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 4, "Source" = 'Check'
WHERE
  "ID" = '0A28B3E0-05B9-4B49-8886-D4137312057E';
/* SQL text to sync 4 entity field value row(s) for entity field ID 0F2A1572-06BD-412B-8E7C-C3D655027AC7 */
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 1, "Source" = 'Check'
WHERE
  "ID" = 'EDA8DB41-C358-4B82-8AE7-4F939C46C5E9';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C50F1F51-C00D-4CE6-8DCE-BC36198D4DE2';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = '82DA3A91-DE8C-4DDA-867E-FD1C9E79B5F3';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 4, "Source" = 'Check'
WHERE
  "ID" = 'E3DB0603-7D34-4E69-8D97-0B5B9ACC21DE';
/* SQL text to sync 11 entity field value row(s) for entity field ID 99D33A32-40D7-44A5-8D70-073483B0F0B2 */
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 1, "Source" = 'Check'
WHERE
  "ID" = '9E0F8320-09B8-47FB-8C4D-630EA0316B30';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 2, "Source" = 'Check'
WHERE
  "ID" = '2C0D3121-9242-4D80-8872-5BAD6CB8DD5D';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = '9021C115-DB9B-4120-853B-A0A3E0E64074';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 4, "Source" = 'Check'
WHERE
  "ID" = 'C99DDB96-69D2-484E-8698-82FBDB4AE19B';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '55C0779B-312F-46C1-861C-57A8ECC25364';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 6, "Source" = 'Check'
WHERE
  "ID" = 'FB75D33D-D6C9-43AC-873E-81A644BA7E70';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 7, "Source" = 'Check'
WHERE
  "ID" = 'BC96E0B1-ABE9-4542-8A2E-E1EBB9D85BDC';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 8, "Source" = 'Check'
WHERE
  "ID" = '6C307023-BA21-4CB9-87CF-F5BF285E6006';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 9, "Source" = 'Check'
WHERE
  "ID" = 'A1EA55B3-FC49-449D-862C-368F6BDBFA51';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 10, "Source" = 'Check'
WHERE
  "ID" = '70666DD6-5DB8-4285-8E8E-E80F73DF7C64';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '52F6F483-103A-432A-87FD-8AD3FA383F25';
/* SQL text to sync 3 entity field value row(s) for entity field ID DB2CCB5E-5DFE-41B3-80C0-9BF8027EA2B2 */
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E391DD30-403A-4FA2-85A4-EEB9263D7865';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '238CB0CC-A7C3-40D6-8431-F1CBEBB0FFEF';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D484CF75-B0D2-4513-807E-C61D9872D28C';
/* SQL text to sync 2 entity field value row(s) for entity field ID 368110A2-3847-4589-81C7-C69E39C03B03 */
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 1, "Source" = 'Check'
WHERE
  "ID" = '0103CD7F-BE1F-4185-8E11-DF5C2E608C65';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 2, "Source" = 'Check'
WHERE
  "ID" = '5AFDAC68-2BB0-4F5F-8F07-C1B134D46E35';
/* SQL text to sync 3 entity field value row(s) for entity field ID 5214C1CF-7583-469C-AA86-D1699063A784 */
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'AA963DF3-6519-41F0-8ED2-8A922E29170B';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B4695A3D-36E3-4F7F-9832-85A31C3B8327';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '868C353E-0ED6-45F2-9978-EC196BE0A12E';
/* SQL text to sync 7 entity field value row(s) for entity field ID 5F675CC0-A55E-481B-8A2B-BA8D2729C43E */
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 1, "Source" = 'Check'
WHERE
  "ID" = 'BCE4F1D7-D6E6-4FC6-8EED-BBFD3439194B';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 2, "Source" = 'Check'
WHERE
  "ID" = '0961A149-D3FC-49B1-8720-B003E35A91A5';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = '6837402A-BFF9-45A9-8606-87C179AF3DCE';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 4, "Source" = 'Check'
WHERE
  "ID" = '055B5B30-AA3A-4637-8547-F93222176BFE';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 5, "Source" = 'Check'
WHERE
  "ID" = 'CAE5C7B6-78CC-46F8-8FAA-409D3B5409B1';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 6, "Source" = 'Check'
WHERE
  "ID" = 'E88675AE-6FD3-4C5F-872C-032713DE956B';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5E1CF689-E3BE-45D4-8977-B7738ABE2872';
/* SQL text to sync 4 entity field value row(s) for entity field ID 7D5AF92A-7775-4671-8119-F953777E4080 */
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 1, "Source" = 'Check'
WHERE
  "ID" = 'B8B31D0A-1F42-48CF-8AD6-DF912EE97669';
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '47CF2FB5-3D4A-4F05-8E73-070F83BD08D3';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 3, "Source" = 'Check'
WHERE
  "ID" = '21500835-548E-4509-8507-77352ADCFCFB';
UPDATE "__mj"."EntityFieldValue" SET "Sequence" = 4, "Source" = 'Check'
WHERE
  "ID" = 'AB75C2B1-C57F-4998-8F23-295AC69C8AD2';
/* SQL text to sync 1 entity field value row(s) for entity field ID 65BC9DF4-88EC-46F9-BE8C-E66740B7EAD1 */
UPDATE "__mj"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '296D0888-AC0F-4AA4-87E1-9B6E47CEEF91';
/* Deterministic search-flag hygiene — clear AllowUserSearchAPI */
UPDATE "__mj"."Entity" SET "AllowUserSearchAPI" = FALSE
WHERE
  "ID" IN (
    SELECT
      "e"."ID"
    FROM "__mj"."Entity" AS "e"
    WHERE
      "e"."AllowUserSearchAPI" = TRUE
      AND "e"."AutoUpdateAllowUserSearchAPI" = TRUE
      AND "e"."VirtualEntity" = FALSE
      AND COALESCE("e"."FullTextSearchEnabled", FALSE) = FALSE
      AND "e"."SchemaName" IN ('__mj_BizAppsOrders')
      AND NOT EXISTS(
        SELECT
          1
        FROM "__mj"."EntityField" AS "f2"
        WHERE
          "f2"."EntityID" = "e"."ID" AND "f2"."IncludeInUserSearchAPI" = TRUE
      )
  );
/* Create Entity Relationship: MJ_BizApps_Orders: Standing Order Lines -> MJ_BizApps_Orders: Standing Order Fulfillments (One To Many via StandingOrderLineID) */;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '16f38b2d-b73f-44fd-9770-32d3bec28e8a' OR ("EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "RelatedEntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "RelatedEntityJoinField" = 'StandingOrderLineID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('16f38b2d-b73f-44fd-9770-32d3bec28e8a', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'StandingOrderLineID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '0413ae30-476d-462b-b700-a7f366014483' OR ("EntityID" = 'D512FF2E-A140-45A2-979A-20657AB77137' AND "RelatedEntityID" = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND "RelatedEntityJoinField" = 'CredentialTypeID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('0413ae30-476d-462b-b700-a7f366014483', 'D512FF2E-A140-45A2-979A-20657AB77137', 'A27B912A-865A-4A94-8659-47A0A4FAC2DB', 'CredentialTypeID', 'One To Many', TRUE, TRUE, 8, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '33711aad-f3dc-471e-bdfd-9a9a7c6d6fa6' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "RelatedEntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "RelatedEntityJoinField" = 'OrderHeaderID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('33711aad-f3dc-471e-bdfd-9a9a7c6d6fa6', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'OrderHeaderID', 'One To Many', TRUE, TRUE, 17, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'b3906781-d502-4d3a-b0ff-2fcabfa7fc00' OR ("EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "RelatedEntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityJoinField" = 'OrderHeaderID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('b3906781-d502-4d3a-b0ff-2fcabfa7fc00', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'OrderHeaderID', 'One To Many', TRUE, TRUE, 18, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '45c6804b-9fe6-42db-ab07-efdede75c8e2' OR ("EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5' AND "RelatedEntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "RelatedEntityJoinField" = 'TrackedProductID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('45c6804b-9fe6-42db-ab07-efdede75c8e2', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'TrackedProductID', 'One To Many', TRUE, TRUE, 12, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '478f1f72-0811-433a-ae0f-c2d0bcdc280a' OR ("EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5' AND "RelatedEntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "RelatedEntityJoinField" = 'FulfilledProductID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('478f1f72-0811-433a-ae0f-c2d0bcdc280a', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'FulfilledProductID', 'One To Many', TRUE, TRUE, 13, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '05952e86-abc2-474d-a9b9-eaddc4899e92' OR ("EntityID" = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND "RelatedEntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "RelatedEntityJoinField" = 'ShippingProviderID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('05952e86-abc2-474d-a9b9-eaddc4899e92', 'A27B912A-865A-4A94-8659-47A0A4FAC2DB', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'ShippingProviderID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '03622d0b-0700-4c86-95cd-5e1ffdff11c1' OR ("EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'CustomerPaymentMethodID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('03622d0b-0700-4c86-95cd-5e1ffdff11c1', 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'CustomerPaymentMethodID', 'One To Many', TRUE, TRUE, 3, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '0ff2f45c-ac81-4189-bfd4-5921e7de0f91' OR ("EntityID" = '76C86153-0719-47BF-8257-5030F0A599C4' AND "RelatedEntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND "RelatedEntityJoinField" = 'ShipmentEventTypeID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('0ff2f45c-ac81-4189-bfd4-5921e7de0f91', '76C86153-0719-47BF-8257-5030F0A599C4', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'ShipmentEventTypeID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '14fea7cb-042a-4875-ae0e-5ce518c09c9a' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "RelatedEntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND "RelatedEntityJoinField" = 'OrderLineID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('14fea7cb-042a-4875-ae0e-5ce518c09c9a', '66D82C24-9C9F-4CD6-B019-53C20274AB00', '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB', 'OrderLineID', 'One To Many', TRUE, TRUE, 19, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '6471ac1c-0170-4223-ab1d-5a8fe3bb175e' OR ("EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "RelatedEntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "RelatedEntityJoinField" = 'OrderLineID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('6471ac1c-0170-4223-ab1d-5a8fe3bb175e', '66D82C24-9C9F-4CD6-B019-53C20274AB00', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'OrderLineID', 'One To Many', TRUE, TRUE, 20, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '30512b08-7a94-434c-93e7-60991436360b' OR ("EntityID" = 'D4238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'CompanyID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('30512b08-7a94-434c-93e7-60991436360b', 'D4238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'CompanyID', 'One To Many', TRUE, TRUE, 42, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '635d45a7-9594-4f6d-af62-da0546437377' OR ("EntityID" = 'D4238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "RelatedEntityJoinField" = 'CompanyID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('635d45a7-9594-4f6d-af62-da0546437377', 'D4238F34-2837-EF11-86D4-6045BDEE16E6', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'CompanyID', 'One To Many', TRUE, TRUE, 43, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '229a2d7c-896b-40a6-bf4a-906675a32ad5' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "RelatedEntityJoinField" = 'PausedByUserID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('229a2d7c-896b-40a6-bf4a-906675a32ad5', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'PausedByUserID', 'One To Many', TRUE, TRUE, 207, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'e94922a6-bcc9-4745-96f5-e576ea51d2fa' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "RelatedEntityJoinField" = 'ResolvedByUserID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('e94922a6-bcc9-4745-96f5-e576ea51d2fa', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'ResolvedByUserID', 'One To Many', TRUE, TRUE, 208, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '84d39462-e74e-41e5-bcee-da368c7014ba' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'PausedByUserID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('84d39462-e74e-41e5-bcee-da368c7014ba', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'PausedByUserID', 'One To Many', TRUE, TRUE, 209, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '9179698f-e032-4c93-9100-3327a9430cbb' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'OwnerUserID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('9179698f-e032-4c93-9100-3327a9430cbb', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'OwnerUserID', 'One To Many', TRUE, TRUE, 210, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '237aae0b-0dec-47e9-aaeb-e168753d16a9' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'SalesRepUserID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('237aae0b-0dec-47e9-aaeb-e168753d16a9', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'SalesRepUserID', 'One To Many', TRUE, TRUE, 211, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '6087d178-85d2-4d0c-9c7e-d1e687f59b30' OR ("EntityID" = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND "RelatedEntityJoinField" = 'RecordedByUserID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('6087d178-85d2-4d0c-9c7e-d1e687f59b30', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'RecordedByUserID', 'One To Many', TRUE, TRUE, 212, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '14ee0f94-b4b1-4dd3-a97a-45a76c9931a2' OR ("EntityID" = '29248F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityJoinField" = 'LabelFileID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('14ee0f94-b4b1-4dd3-a97a-45a76c9931a2', '29248F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'LabelFileID', 'One To Many', TRUE, TRUE, 18, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'be716c9b-35c2-40fc-9758-52e474f9c8d2' OR ("EntityID" = '29248F34-2837-EF11-86D4-6045BDEE16E6' AND "RelatedEntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityJoinField" = 'PackingSlipFileID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('be716c9b-35c2-40fc-9758-52e474f9c8d2', '29248F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'PackingSlipFileID', 'One To Many', TRUE, TRUE, 19, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '9c616069-5200-49ec-b9da-542f39bd51fa' OR ("EntityID" = 'F6B29704-686E-47BF-B01C-61F7B99BDFFD' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'PaymentTermsTypeID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('9c616069-5200-49ec-b9da-542f39bd51fa', 'F6B29704-686E-47BF-B01C-61F7B99BDFFD', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'PaymentTermsTypeID', 'One To Many', TRUE, TRUE, 5, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'ad58150d-b352-44ea-b541-936024d8fca8' OR ("EntityID" = 'C70448F9-9792-41D7-A82C-784B66429D54' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'BillToOrganizationID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('ad58150d-b352-44ea-b541-936024d8fca8', 'C70448F9-9792-41D7-A82C-784B66429D54', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'BillToOrganizationID', 'One To Many', TRUE, TRUE, 22, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '91f8b196-3435-49fd-a5f6-266c494b56cd' OR ("EntityID" = 'C70448F9-9792-41D7-A82C-784B66429D54' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'ShipToOrganizationID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('91f8b196-3435-49fd-a5f6-266c494b56cd', 'C70448F9-9792-41D7-A82C-784B66429D54', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'ShipToOrganizationID', 'One To Many', TRUE, TRUE, 23, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'f31d64f7-1c0f-44f0-b9f4-5e817ca407d6' OR ("EntityID" = 'C70448F9-9792-41D7-A82C-784B66429D54' AND "RelatedEntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityJoinField" = 'ShipToOrganizationID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('f31d64f7-1c0f-44f0-b9f4-5e817ca407d6', 'C70448F9-9792-41D7-A82C-784B66429D54', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'ShipToOrganizationID', 'One To Many', TRUE, TRUE, 24, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'd679090a-991e-4d11-a64d-f14256d97ca0' OR ("EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "RelatedEntityJoinField" = 'StandingOrderID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('d679090a-991e-4d11-a64d-f14256d97ca0', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'StandingOrderID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '073eaa45-e042-40e1-a2f6-6c0dfc8240d7' OR ("EntityID" = '7E023DDF-82C6-4B0C-9650-8D35699B9FD0' AND "RelatedEntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "RelatedEntityJoinField" = 'CredentialID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('073eaa45-e042-40e1-a2f6-6c0dfc8240d7', '7E023DDF-82C6-4B0C-9650-8D35699B9FD0', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'CredentialID', 'One To Many', TRUE, TRUE, 21, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '2eb18f19-dc38-4c82-b2a1-1b3bcfac1b20' OR ("EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "RelatedEntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityJoinField" = 'ShippingProviderAccountID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('2eb18f19-dc38-4c82-b2a1-1b3bcfac1b20', 'C77B0926-26A9-4452-8ED4-D72F96A66729', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'ShippingProviderAccountID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '55409061-ce3a-4d78-ba22-8cee47e544a8' OR ("EntityID" = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'BillToPersonID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('55409061-ce3a-4d78-ba22-8cee47e544a8', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'BillToPersonID', 'One To Many', TRUE, TRUE, 46, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'acfde37c-5607-4e50-97ef-1b025ee804e2' OR ("EntityID" = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'ShipToPersonID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('acfde37c-5607-4e50-97ef-1b025ee804e2', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'ShipToPersonID', 'One To Many', TRUE, TRUE, 47, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '3ff63a12-0e7e-4013-869e-5a539cc09b62' OR ("EntityID" = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND "RelatedEntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityJoinField" = 'ShipToPersonID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('3ff63a12-0e7e-4013-869e-5a539cc09b62', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'ShipToPersonID', 'One To Many', TRUE, TRUE, 48, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'e799fc68-5f4c-461b-81e0-7d446ce68b38' OR ("EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "RelatedEntityJoinField" = 'OrderShipmentID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('e799fc68-5f4c-461b-81e0-7d446ce68b38', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', '154DCE03-C019-43B0-B293-1E6D93E303A2', 'OrderShipmentID', 'One To Many', TRUE, TRUE, 1, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'ab351763-5234-4d46-9183-e455d9b4a358' OR ("EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityID" = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND "RelatedEntityJoinField" = 'OrderShipmentID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('ab351763-5234-4d46-9183-e455d9b4a358', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB', 'OrderShipmentID', 'One To Many', TRUE, TRUE, 2, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '4196fe9e-cc2d-4411-b0ae-72be9388e21c' OR ("EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND "RelatedEntityJoinField" = 'OrderShipmentID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('4196fe9e-cc2d-4411-b0ae-72be9388e21c', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'OrderShipmentID', 'One To Many', TRUE, TRUE, 3, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '2f8a358c-40fe-4ae1-846e-7ac550e3d948' OR ("EntityID" = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'ShipToAddressID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('2f8a358c-40fe-4ae1-846e-7ac550e3d948', '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'ShipToAddressID', 'One To Many', TRUE, TRUE, 7, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '0b237df2-dfd2-45c6-8c77-d2bc586ac1ea' OR ("EntityID" = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E' AND "RelatedEntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "RelatedEntityJoinField" = 'BillToAddressID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('0b237df2-dfd2-45c6-8c77-d2bc586ac1ea', '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'BillToAddressID', 'One To Many', TRUE, TRUE, 8, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = 'cea57f17-f524-4b87-8808-0200a4e2c935' OR ("EntityID" = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E' AND "RelatedEntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "RelatedEntityJoinField" = 'ShipFromAddressID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('cea57f17-f524-4b87-8808-0200a4e2c935', '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'ShipFromAddressID', 'One To Many', TRUE, TRUE, 9, NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntityRelationship" WHERE "ID" = '6a2b973b-9819-4c73-9e53-7a5a3457acf2' OR ("EntityID" = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E' AND "RelatedEntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "RelatedEntityJoinField" = 'ShipToAddressID')) THEN
    INSERT INTO "__mj"."EntityRelationship" ("ID", "EntityID", "RelatedEntityID", "RelatedEntityJoinField", "Type", "BundleInAPI", "DisplayInForm", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('6a2b973b-9819-4c73-9e53-7a5a3457acf2', '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'ShipToAddressID', 'One To Many', TRUE, TRUE, 10, NOW(), NOW());
  END IF;
END $$;

/* Set field properties for entity */
UPDATE "__mj"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = '5FB43DE9-CF79-4EE7-B748-F6E9B4C955D6' AND "AutoUpdateIsNameField" = TRUE;

/* Set field properties for entity */
UPDATE "__mj"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = 'FDD786DB-4B3F-40E0-9D1E-6408F030A5A9' AND "AutoUpdateIsNameField" = TRUE;

/* Set categories for 2 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Lines.GiftMessage */
UPDATE "__mj"."EntityField" SET "Category" = 'Line Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '45C9A425-AA59-4CF5-9FC1-E37FD2BA30EA';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Lines.GiftCardSignature */
UPDATE "__mj"."EntityField" SET "Category" = 'Line Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '41359604-106D-4C14-AF7C-466E74715BEE';

/* Set categories for 2 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Order Lines.GiftMessage */
UPDATE "__mj"."EntityField" SET "Category" = 'Order Lines', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1D1050A6-7D8A-4E80-B6D6-6815C610D885';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Order Lines.GiftCardSignature */
UPDATE "__mj"."EntityField" SET "Category" = 'Order Lines', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C7E88586-EA97-4B74-A2C0-AFF920344C23';

/* Set categories for 4 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.IsFreeOrder */
UPDATE "__mj"."EntityField" SET "Category" = 'Order Identification', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '437A93B6-B286-4508-A1CD-F3E2D4B4AFED';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.FreeOrderReason */
UPDATE "__mj"."EntityField" SET "Category" = 'Order Identification', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '47667501-0710-49CB-82B3-3B849E3CE8F1';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.GiftMessage */
UPDATE "__mj"."EntityField" SET "Category" = 'Order Identification', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '5C4D0595-ED4F-4A89-B958-7CD394113CE7';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.GiftCardSignature */
UPDATE "__mj"."EntityField" SET "Category" = 'Order Identification', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'CFD05068-768B-4CDF-B9D8-BCAABEA75F49';

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Products.EditionNumber */
UPDATE "__mj"."EntityField" SET "Category" = 'Product Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2D4EE534-B32F-4408-8298-7EF2B83931F5';

/* Set categories for 21 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.ID */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F60D702E-28C2-492B-83FA-46AA5E95704F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.OrderShipmentID */
UPDATE "__mj"."EntityField" SET "Category" = 'Event & Shipment Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '9E2D437F-F4F3-41D2-8866-E846B237CCF9';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.ShipmentEventTypeID */
UPDATE "__mj"."EntityField" SET "Category" = 'Event & Shipment Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '4D3AA77E-4096-493D-8473-4FD501DF75A1';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.EventAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Event & Shipment Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F22BFFD3-3F60-4FFD-85AA-1B6615CED15F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.ReceivedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Event & Shipment Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '62D9D17F-EF27-4974-8401-C76A2C6425F4';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.Source */
UPDATE "__mj"."EntityField" SET "Category" = 'Event & Shipment Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7D5AF92A-7775-4671-8119-F953777E4080';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.CarrierEventKey */
UPDATE "__mj"."EntityField" SET "Category" = 'Carrier Tracking Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2A46A94B-D30B-4C60-802E-9C3EEE96F3C9';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.CarrierEventCode */
UPDATE "__mj"."EntityField" SET "Category" = 'Carrier Tracking Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2EB16CA8-1B11-463C-87FB-809C60457456';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.CarrierDescription */
UPDATE "__mj"."EntityField" SET "Category" = 'Carrier Tracking Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'CAC6DEEF-D0E5-4CC7-898F-23E68ED4C2A5';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.LocationCity */
UPDATE "__mj"."EntityField" SET "Category" = 'Scan Location', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '089D8F1C-EEBD-49D0-8FE2-00ED00067B21';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.LocationStateProvince */
UPDATE "__mj"."EntityField" SET "Category" = 'Scan Location', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '05E12A22-D664-49C7-8EEC-A9B65DEC6CC0';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.LocationPostalCode */
UPDATE "__mj"."EntityField" SET "Category" = 'Scan Location', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '60440E7C-D229-405C-843E-487089F278E4';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.LocationCountry */
UPDATE "__mj"."EntityField" SET "Category" = 'Scan Location', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '210D6B95-BE20-4137-87AA-2419610F76D1';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.SignedBy */
UPDATE "__mj"."EntityField" SET "Category" = 'Delivery Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '3576A8F0-7502-44EF-8C77-E6A0D0B563EF';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.RawPayloadJSON */
UPDATE "__mj"."EntityField" SET "Category" = 'Technical Data', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '8F1041FB-66E2-4859-834E-72AA1A86F4E5';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.RecordedByUserID */
UPDATE "__mj"."EntityField" SET "Category" = 'Delivery Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1003B1C1-3675-49CB-8E93-50E07386D118';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.__mj_CreatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '50C0B37C-9EC9-4AD0-89C5-097D9D661C1C';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.__mj_UpdatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FB882EFC-E699-42F2-8BE9-226BE9C7FEAA';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.OrderShipment */
UPDATE "__mj"."EntityField" SET "Category" = 'Event & Shipment Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '8C317815-3DA0-4C41-8465-E50DE9DCC58B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.ShipmentEventType */
UPDATE "__mj"."EntityField" SET "Category" = 'Event & Shipment Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C0DD0EDE-F34D-418E-8CE7-A140C6265727';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.RecordedByUser */
UPDATE "__mj"."EntityField" SET "Category" = 'Delivery Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '434598BB-6FD3-4C3B-8148-C68E8696B4B1';

/* Set entity icon to fa fa-shipping-fast */
UPDATE "__mj"."Entity" SET "Icon" = 'fa fa-shipping-fast', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND "Name" = 'FieldCategoryInfo') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('97b74e8a-9b20-5645-a334-668e56ec0e3d', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'FieldCategoryInfo', '{
  "Carrier Tracking Information": {
    "description": "Raw carrier tracking codes, keys, and descriptions",
    "icon": "fa fa-truck"
  },
  "Delivery Details": {
    "description": "Recipient signatures and manual recording user information",
    "icon": "fa fa-user-check"
  },
  "Event & Shipment Details": {
    "description": "Core shipment tracking event identification and timestamps",
    "icon": "fa fa-shipping-fast"
  },
  "Scan Location": {
    "description": "Geographic location information for the tracking scan",
    "icon": "fa fa-map-marker-alt"
  },
  "System Metadata": {
    "description": "System-managed audit and tracking fields",
    "icon": "fa fa-cog"
  },
  "Technical Data": {
    "description": "Technical raw payloads and integration data",
    "icon": "fa fa-code"
  }
}', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND "Name" = 'FieldCategoryIcons') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('6a06db40-3a02-5991-bd0e-bf3e30461c5a', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'FieldCategoryIcons', '{
  "Carrier Tracking Information": "fa fa-truck",
  "Delivery Details": "fa fa-user-check",
  "Event & Shipment Details": "fa fa-shipping-fast",
  "Scan Location": "fa fa-map-marker-alt",
  "System Metadata": "fa fa-cog",
  "Technical Data": "fa fa-code"
}', NOW(), NOW());
  END IF;
END $$;

/* Set field properties for entity */
UPDATE "__mj"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = 'F7A75E3E-A639-40B6-8079-778D86D9BF0D'
  AND "AutoUpdateDefaultInView" = TRUE;
UPDATE "__mj"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '17B5B810-9668-4DF5-8A3F-5A8F45684F09'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 24 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ID */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '5C427828-1E53-4896-832A-48A0F717F6E5';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ShippingProviderID */
UPDATE "__mj"."EntityField" SET "Category" = 'Account Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '62C09E0B-3207-4F89-85A3-CA62D9EC3DFF';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.CompanyID */
UPDATE "__mj"."EntityField" SET "Category" = 'Account Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Name */
UPDATE "__mj"."EntityField" SET "Category" = 'Account Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'ED847347-30DF-4068-89E3-E3B649EC69CD';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.CredentialID */
UPDATE "__mj"."EntityField" SET "Category" = 'Security and Credentials', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C43DA495-D2F1-4FD3-8CB6-FE85888E4E52';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.CarrierAccountNumber */
UPDATE "__mj"."EntityField" SET "Category" = 'Account Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'CE5A961B-9E0B-49DF-8B6C-0E8E4555E5D7';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.IsLiveMode */
UPDATE "__mj"."EntityField" SET "Category" = 'Account Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '64E7DE3E-2E6D-4CAA-8191-5E1AD3D55407';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Status */
UPDATE "__mj"."EntityField" SET "Category" = 'Account Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F08CB325-97E8-4C7D-8E15-901135BEDC6B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Priority */
UPDATE "__mj"."EntityField" SET "Category" = 'Routing and Throttling', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '881BD189-D661-40E9-893D-9E80EA26F11B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.StartsAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Routing and Throttling', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '769F5E5A-8F71-4D37-8968-AE6A88D9E41D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.EndsAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Routing and Throttling', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '45BD5336-C94A-4AA9-8E13-DFF1BB03FCA8';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.IsDefault */
UPDATE "__mj"."EntityField" SET "Category" = 'Routing and Throttling', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '49FB5B7C-CC2A-4C30-80FB-6596FA30E216';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.WeeklyLabelLimit */
UPDATE "__mj"."EntityField" SET "Category" = 'Routing and Throttling', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DB992EBB-9DD1-44CD-8804-EC55C48A4359';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ShipFromAddressID */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Preferences', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FD811A00-35BD-4675-863B-D0C98FD957AE';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.DefaultServiceLevel */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Preferences', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '662D665A-4F94-4C20-882C-CDABC38531B7';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.LabelFormat */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Preferences', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FF564E77-8608-4D61-8965-EE37E1368D24';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ConfigJSON */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Preferences', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '0EC4E764-9E17-4853-8CA9-F659BB9DD961';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Comments */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Preferences', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '92E3542E-8AB8-4D73-8107-379268676228';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.__mj_CreatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F5651DFC-DC03-4DA2-8552-872DEA2E0D66';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.__mj_UpdatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '9B2CBD7A-B131-4FD8-8BA9-9BDC796577CF';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ShippingProvider */
UPDATE "__mj"."EntityField" SET "Category" = 'Account Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F7A75E3E-A639-40B6-8079-778D86D9BF0D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Company */
UPDATE "__mj"."EntityField" SET "Category" = 'Account Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '17B5B810-9668-4DF5-8A3F-5A8F45684F09';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Credential */
UPDATE "__mj"."EntityField" SET "Category" = 'Security and Credentials', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'AB34AD27-3CF2-4AB1-838D-B4E6D122DFA3';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ShipFromAddress */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Preferences', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A52E53BE-2405-4A35-8E07-86417F309BEB';

/* Set entity icon to fa fa-truck */
UPDATE "__mj"."Entity" SET "Icon" = 'fa fa-truck', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729';

/* Set categories for 49 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ID */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FCEC901A-B430-49A0-8904-4A658D8A101A';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.OrderHeaderID */
UPDATE "__mj"."EntityField" SET "Category" = 'Order and Provider Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '375A97D3-76AE-4C32-8966-F1B03469D576';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShippingProviderAccountID */
UPDATE "__mj"."EntityField" SET "Category" = 'Order and Provider Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A40E74D7-0EBE-4AED-889A-D2F76338BC37';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CarrierCode */
UPDATE "__mj"."EntityField" SET "Category" = 'Order and Provider Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '392310A3-1BD2-456A-8F61-2C761E33F062';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.PackageSequence */
UPDATE "__mj"."EntityField" SET "Category" = 'Order and Provider Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FBB47AFB-A7E3-4FA2-8171-C9EE1F7CA9ED';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ServiceLevel */
UPDATE "__mj"."EntityField" SET "Category" = 'Order and Provider Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FB797D2D-198E-4BE7-8B5B-BF680D2EFF0D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.Status */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '99D33A32-40D7-44A5-8D70-073483B0F0B2';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.IdempotencyKey */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '705E46AB-D0F6-4362-83B9-6735D5DBB63F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelAttempt */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '71353FCD-0249-4609-8144-57101A667D69';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.TrackingNumber */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '10B984B1-D3C8-43FC-856C-5352369EE555';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.MasterTrackingNumber */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D55A4DF7-80BC-47FE-8B58-EBFA5AFB253B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CarrierShipmentRef */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D4ACEF1F-8521-406A-81F0-DD5DF851712B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelFormat */
UPDATE "__mj"."EntityField" SET "Category" = 'Documents and Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DB2CCB5E-5DFE-41B3-80C0-9BF8027EA2B2';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelURL */
UPDATE "__mj"."EntityField" SET "Category" = 'Documents and Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '88DC9083-F1AD-4A48-89B5-66AEBB622DB5';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelFileID */
UPDATE "__mj"."EntityField" SET "Category" = 'Documents and Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F50EC604-5FC3-4000-849E-C5194CD7A53F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.PackingSlipFileID */
UPDATE "__mj"."EntityField" SET "Category" = 'Documents and Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '512153DA-023E-46A5-8EB7-C0AFB39EF7CE';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.WeightValue */
UPDATE "__mj"."EntityField" SET "Category" = 'Package and Pricing', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FF260E3D-BEA5-40FC-894F-9083CE9F5D79';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.WeightUnit */
UPDATE "__mj"."EntityField" SET "Category" = 'Package and Pricing', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '368110A2-3847-4589-81C7-C69E39C03B03';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.DimensionsJSON */
UPDATE "__mj"."EntityField" SET "Category" = 'Package and Pricing', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FC573A4E-CA04-442C-8EF6-6FC38577BC3B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CarrierChargeAmount */
UPDATE "__mj"."EntityField" SET "Category" = 'Package and Pricing', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '436514EA-56C8-4C68-8000-78C044C0D212';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToAddressID */
UPDATE "__mj"."EntityField" SET "Category" = 'Destination Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2CC2DA67-CCDD-41DA-8E02-91A4806EC71C';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToAddressSnapshot */
UPDATE "__mj"."EntityField" SET "Category" = 'Destination Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'B060F3FF-8678-4C7D-8C46-5A6941A5DA24';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToPersonID */
UPDATE "__mj"."EntityField" SET "Category" = 'Destination Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D2C528E0-A4C5-4295-8BDB-2E378F4A10B3';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToOrganizationID */
UPDATE "__mj"."EntityField" SET "Category" = 'Destination Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '3BC94464-84B8-4FA7-8A62-77AAD6BE43B2';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelCreatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7E5DA9F4-2E27-4AEE-8B0E-1E2C74B45239';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CarrierAcceptedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2A79087A-0F21-4856-82DC-08B791E2ED68';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShippedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'AE9659C7-EE24-4C22-846D-9862F28F1028';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.EstimatedDeliveryAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '43F5320E-3D9D-428A-83AB-A8DD3DAC3430';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.DeliveredAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '246CFCBE-1EF9-4C62-8608-91E63665571A';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.SignedBy */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '453B8076-60F7-413D-8381-BA04F31886E9';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CancelledAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '8E17EC0B-4D4A-4AAD-8F00-BD90FCCE9751';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CancelReason */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Diagnostics', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '5A16DAE5-5270-4402-8CD0-6B682DC6F641';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.Attempts */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Diagnostics', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '16CBF78C-672D-48DE-8EA9-4D1EDDEBF774';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.NextAttemptAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1052BBDC-DA40-44A7-8411-748CEDFCE74B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LeaseUntil */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Diagnostics', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2B53F77B-9900-4A43-85D1-28C16EFF776C';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LastAttemptAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '47593615-988F-4F6C-8FBE-12AD14C5FA79';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LastErrorCode */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Diagnostics', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'B931D047-5038-4128-8B2C-8FB053AB218F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LastError */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Diagnostics', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '528022A4-7AF0-447D-83B8-05F8ACE745C3';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LastTrackedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Dates and Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '446FD0E0-BED5-4766-8648-AF2E7F63504C';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.Notes */
UPDATE "__mj"."EntityField" SET "Category" = 'Tracking and Diagnostics', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '43D1326E-19BA-4FDC-83EE-AD6A9FE88531';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.__mj_CreatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '9662621A-1357-456B-8657-408BA0F1FFA2';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.__mj_UpdatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '40BBB63D-6670-48F5-8835-D10FAF19DCB0';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.OrderHeader */
UPDATE "__mj"."EntityField" SET "Category" = 'Order and Provider Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FB834B07-D302-4CD1-8996-D573DCE62AEE';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShippingProviderAccount */
UPDATE "__mj"."EntityField" SET "Category" = 'Order and Provider Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2DAF0542-722A-4320-84B6-C5061119902D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelFile */
UPDATE "__mj"."EntityField" SET "Category" = 'Documents and Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '35DA1F83-FA50-4D33-879C-7BC8AE3025B5';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.PackingSlipFile */
UPDATE "__mj"."EntityField" SET "Category" = 'Documents and Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7B4FD031-A40D-44C7-8E36-4E6EBBC501D6';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToAddress */
UPDATE "__mj"."EntityField" SET "Category" = 'Destination Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '15D72A4F-2D3C-49ED-8A95-C1DF6B400DEE';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToPerson */
UPDATE "__mj"."EntityField" SET "Category" = 'Destination Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '70753EA7-4CA6-4DE6-886B-1C8D8E0A6111';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToOrganization */
UPDATE "__mj"."EntityField" SET "Category" = 'Destination Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2D541031-AE76-4426-876E-72DB58ED2680';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "Name" = 'FieldCategoryInfo') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('56ae71a8-6362-579e-a281-7f3b3aa8157e', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'FieldCategoryInfo', '{
  "Account Configuration": {
    "description": "Core account identification, provider links, status, and naming details",
    "icon": "fa fa-sliders-h"
  },
  "Routing and Throttling": {
    "description": "Priority routing settings, effective date windows, and rate limits",
    "icon": "fa fa-tachometer-alt"
  },
  "Security and Credentials": {
    "description": "Carrier API credentials and secure access configurations",
    "icon": "fa fa-shield-alt"
  },
  "Shipping Preferences": {
    "description": "Default origin addresses, service levels, label formats, and driver settings",
    "icon": "fa fa-box"
  },
  "System Metadata": {
    "description": "System-managed audit and tracking fields",
    "icon": "fa fa-cog"
  }
}', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "Name" = 'FieldCategoryIcons') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('396db358-6dac-5436-b3f8-797ed2094241', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'FieldCategoryIcons', '{
  "Account Configuration": "fa fa-sliders-h",
  "Routing and Throttling": "fa fa-tachometer-alt",
  "Security and Credentials": "fa fa-shield-alt",
  "Shipping Preferences": "fa fa-box",
  "System Metadata": "fa fa-cog"
}', NOW(), NOW());
  END IF;
END $$;

/* Set entity icon to fa fa-shipping-fast */
UPDATE "__mj"."Entity" SET "Icon" = 'fa fa-shipping-fast', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "Name" = 'FieldCategoryInfo') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('8db2eccc-4d63-577c-b756-f539dc6fefe9', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'FieldCategoryInfo', '{
  "Dates and Timeline": {
    "description": "Timestamps for shipment creation, scanning, transit, and delivery",
    "icon": "fa fa-calendar-alt"
  },
  "Destination Information": {
    "description": "Recipient address, organization, and contact details",
    "icon": "fa fa-map-marker-alt"
  },
  "Documents and Labels": {
    "description": "Shipping labels, packing slips, and document formats",
    "icon": "fa fa-file-invoice"
  },
  "Order and Provider Details": {
    "description": "Information linking the shipment to orders and provider accounts",
    "icon": "fa fa-box"
  },
  "Package and Pricing": {
    "description": "Package weight, dimensions, and carrier postage costs",
    "icon": "fa fa-weight-hanging"
  },
  "Tracking and Diagnostics": {
    "description": "Error codes, retry attempts, lease states, and internal notes",
    "icon": "fa fa-exclamation-triangle"
  },
  "Tracking and Lifecycle": {
    "description": "Shipment status, tracking numbers, and carrier reference identifiers",
    "icon": "fa fa-shipping-fast"
  }
}', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "Name" = 'FieldCategoryIcons') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('79671ae1-7a08-58f5-bc4b-d7d0d6237630', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'FieldCategoryIcons', '{
  "Dates and Timeline": "fa fa-calendar-alt",
  "Destination Information": "fa fa-map-marker-alt",
  "Documents and Labels": "fa fa-file-invoice",
  "Order and Provider Details": "fa fa-box",
  "Package and Pricing": "fa fa-weight-hanging",
  "Tracking and Diagnostics": "fa fa-exclamation-triangle",
  "Tracking and Lifecycle": "fa fa-shipping-fast"
}', NOW(), NOW());
  END IF;
END $$;

/* Set field properties for entity */
UPDATE "__mj"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = 'F1D31EB9-E1B2-4EC2-86E0-C590DF57C3CF'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set field properties for entity */
UPDATE "__mj"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '1F3EDC99-8B94-4B77-832B-804D8D8CDA2A'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set field properties for entity */
UPDATE "__mj"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = 'F9A595EF-C57E-4BE4-8793-1964AFAA7612'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 43 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ID */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '940A8F53-FF25-4DB1-8A8E-85DFCCA24E7D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.StandingOrderNumber */
UPDATE "__mj"."EntityField" SET "Category" = 'Standing Order Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D7C380FE-746F-4B30-84A2-D4102191F067';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.CompanyID */
UPDATE "__mj"."EntityField" SET "Category" = 'Relationships', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D63964CC-0586-4025-8EF1-A47DFEFAE9A8';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.Company */
UPDATE "__mj"."EntityField" SET "Category" = 'Relationships', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F1D31EB9-E1B2-4EC2-86E0-C590DF57C3CF';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToPersonID */
UPDATE "__mj"."EntityField" SET "Category" = 'Billing Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '6EB4695B-666A-4929-8848-78768B1E5DC7';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToPerson */
UPDATE "__mj"."EntityField" SET "Category" = 'Billing Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '49A7A1FF-E30E-49B3-8111-063C2507111D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToOrganizationID */
UPDATE "__mj"."EntityField" SET "Category" = 'Billing Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '704E4E8C-C89A-4A24-802B-98F916DAF29D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToOrganization */
UPDATE "__mj"."EntityField" SET "Category" = 'Billing Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C32BDAA5-5FAB-4706-8BCB-20C97A4F2050';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToAddressID */
UPDATE "__mj"."EntityField" SET "Category" = 'Billing Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '0B4D7EBF-EA65-4A04-82A2-375C31CAA555';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToAddress */
UPDATE "__mj"."EntityField" SET "Category" = 'Billing Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C0B76B87-E603-47EB-8DEE-CA272135748C';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToPersonID */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '8ABAF68D-A46D-4896-8FBA-4E2BBF307052';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToPerson */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '3B99E96E-F01B-4973-82F6-BDA8AC028F8C';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToOrganizationID */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'E466137C-89D5-45FF-8CF5-91AD2F34AED3';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToOrganization */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '728D84E8-AA85-42A0-8252-4E4F571348B8';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToAddressID */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '95F550ED-09DF-4F89-856E-E566CD313CC1';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToAddress */
UPDATE "__mj"."EntityField" SET "Category" = 'Shipping Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '5515C2E1-AA50-404F-8CA2-EBA603B90556';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.IsFreeOrder */
UPDATE "__mj"."EntityField" SET "Category" = 'Payment and Terms', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '3DE15676-E07A-42BF-8152-DC1E5176A45E';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.FreeOrderReason */
UPDATE "__mj"."EntityField" SET "Category" = 'Payment and Terms', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '3390A6A0-3C23-4FB3-882E-E5B01B0EC98F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.CustomerPaymentMethodID */
UPDATE "__mj"."EntityField" SET "Category" = 'Payment and Terms', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DA28A7EE-C1C1-4B7D-86AB-F358B889E31D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.CustomerPaymentMethod */
UPDATE "__mj"."EntityField" SET "Category" = 'Payment and Terms', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '6855CE46-C2CA-4032-8FE4-1C761CDFD271';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PaymentTermsTypeID */
UPDATE "__mj"."EntityField" SET "Category" = 'Payment and Terms', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '6100A671-7DA0-47BF-8E7F-920BAC8CCFF4';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PaymentTermsType */
UPDATE "__mj"."EntityField" SET "Category" = 'Payment and Terms', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A82DEA39-BAD1-4D97-8041-867A92476307';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.MaxEditions */
UPDATE "__mj"."EntityField" SET "Category" = 'Standing Order Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '67FBD89D-70A4-4613-8F18-26760A86759B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.StartDate */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '91E3A4C1-0B60-4075-81A1-33D43472B88B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.EndDate */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '8C73CF84-6527-4570-85B7-0B24914A1E11';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.Status */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7EC370E1-8129-4EC5-8660-FC2C161A7C6F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PauseReason */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7F69D380-166B-48A4-8643-C38E7F6D0D25';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PauseSource */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FD097C01-299D-42D3-8574-316A04A297DD';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PausedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'E1A14BC1-9984-4B76-8B70-6FB56DC91DE0';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PausedByUserID */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'AA51B1AE-DD2F-4DC1-8C2D-9DEFD4E9B33E';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PausedByUser */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '9B09EC00-2683-4958-86AE-81644780A7CA';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.EndedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '06F2E27A-2F8B-4C65-89F8-84750EAC00A4';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.EndReason */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1194BBE0-3C79-442C-8821-D542DB3328D2';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.LastRunAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule and Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '07BAF2AA-71DF-4FA5-8B16-BEAC54FE3595';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.OwnerUserID */
UPDATE "__mj"."EntityField" SET "Category" = 'Ownership and Notes', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '82102E27-D35F-4DB7-85C0-64537D5FD9B4';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.OwnerUser */
UPDATE "__mj"."EntityField" SET "Category" = 'Ownership and Notes', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '0CF7A76B-7473-4714-86F2-8F2959A2A277';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.SalesRepUserID */
UPDATE "__mj"."EntityField" SET "Category" = 'Ownership and Notes', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '36A8D667-9703-4AA8-8224-23C34433437B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.SalesRepUser */
UPDATE "__mj"."EntityField" SET "Category" = 'Ownership and Notes', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '58B782CA-D8A9-4E07-8B31-7EFFA3628D04';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.Notes */
UPDATE "__mj"."EntityField" SET "Category" = 'Ownership and Notes', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F4964859-31AB-4527-804A-AB30F0B7FCA5';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.GiftMessage */
UPDATE "__mj"."EntityField" SET "Category" = 'Gifting Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '0A876EC6-AB31-4955-9222-23710DBB3833';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.GiftCardSignature */
UPDATE "__mj"."EntityField" SET "Category" = 'Gifting Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '04ABDD10-80E3-4611-9661-8F9E5903D595';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.__mj_CreatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DB621F6A-E0F2-4C34-8263-30FF3D27BCEA';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.__mj_UpdatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A958F10D-7E50-40EE-8961-3C4F19238885';

/* Set entity icon to fa fa-redo */
UPDATE "__mj"."Entity" SET "Icon" = 'fa fa-redo', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "Name" = 'FieldCategoryInfo') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('cf8b401b-1bb8-5ff9-9bb1-c79c44a299a8', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'FieldCategoryInfo', '{
  "Billing Information": {
    "description": "Bill-to contacts, organizations, and billing addresses",
    "icon": "fa fa-file-invoice"
  },
  "Gifting Information": {
    "description": "Default gift message and card signature settings",
    "icon": "fa fa-gift"
  },
  "Ownership and Notes": {
    "description": "Assigned users, sales reps, and internal notes",
    "icon": "fa fa-user-tie"
  },
  "Payment and Terms": {
    "description": "Payment modes, methods, terms, and complimentary order settings",
    "icon": "fa fa-credit-card"
  },
  "Relationships": {
    "description": "Selling company and primary entity relationships",
    "icon": "fa fa-building"
  },
  "Schedule and Lifecycle": {
    "description": "Dates, status tracking, pause information, and execution history",
    "icon": "fa fa-calendar-alt"
  },
  "Shipping Information": {
    "description": "Ship-to recipients and shipping address details",
    "icon": "fa fa-truck"
  },
  "Standing Order Details": {
    "description": "Core standing order identifiers and edition limits",
    "icon": "fa fa-redo"
  }
}', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "Name" = 'FieldCategoryIcons') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a80ad470-b135-5599-a4c6-d9339d9e4633', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'FieldCategoryIcons', '{
  "Billing Information": "fa fa-file-invoice",
  "Gifting Information": "fa fa-gift",
  "Ownership and Notes": "fa fa-user-tie",
  "Payment and Terms": "fa fa-credit-card",
  "Relationships": "fa fa-building",
  "Schedule and Lifecycle": "fa fa-calendar-alt",
  "Shipping Information": "fa fa-truck",
  "Standing Order Details": "fa fa-redo"
}', NOW(), NOW());
  END IF;
END $$;

/* Set categories for 25 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.ID */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7F78C314-EC4D-4246-8A0A-D1F32C319448';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.StandingOrderID */
UPDATE "__mj"."EntityField" SET "Category" = 'Standing Order Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A759852D-AC76-4557-8B68-EAAF7613F98B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.LineNumber */
UPDATE "__mj"."EntityField" SET "Category" = 'Standing Order Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '75CC7E57-BA15-4607-8C0A-BCF33398DAE8';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.StandingOrder */
UPDATE "__mj"."EntityField" SET "Category" = 'Standing Order Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '199E6E81-3334-479B-8BF4-4676745EC186';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.TrackedProductID */
UPDATE "__mj"."EntityField" SET "Category" = 'Product & Edition Settings', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '6296E937-12FD-4138-87DA-9051268F61B3';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.IncludeCurrentEdition */
UPDATE "__mj"."EntityField" SET "Category" = 'Product & Edition Settings', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'E950D258-3FAA-42EE-8CC5-1DF6A78F8DC9';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.TrackedProduct */
UPDATE "__mj"."EntityField" SET "Category" = 'Product & Edition Settings', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1F3EDC99-8B94-4B77-832B-804D8D8CDA2A';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.Quantity */
UPDATE "__mj"."EntityField" SET "Category" = 'Quantity & Pricing Limits', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'E3F08D1A-0C13-4EB9-81FA-23168AAD795B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.MinQuantity */
UPDATE "__mj"."EntityField" SET "Category" = 'Quantity & Pricing Limits', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '6062CB19-32F3-4C49-8A32-DE48D3667288';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.MaxQuantity */
UPDATE "__mj"."EntityField" SET "Category" = 'Quantity & Pricing Limits', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F50B7E34-5107-46B0-87C8-0FE620D9812F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.MaxUnitPrice */
UPDATE "__mj"."EntityField" SET "Category" = 'Quantity & Pricing Limits', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '04416851-A4A2-4DCB-80FC-B76491E085B6';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.Status */
UPDATE "__mj"."EntityField" SET "Category" = 'Status & Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '5A4CE57B-E97C-4FA0-8237-F8B0F44F836D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PauseReason */
UPDATE "__mj"."EntityField" SET "Category" = 'Status & Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FC0017A7-D893-46F4-817D-628E72C5F3DD';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PauseSource */
UPDATE "__mj"."EntityField" SET "Category" = 'Status & Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '3828C901-A4C9-419B-871D-ACFB9ABB1EB0';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PausedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Status & Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '0C3DEF88-A6A8-4DC1-829C-0E159B92C3C9';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PausedByUserID */
UPDATE "__mj"."EntityField" SET "Category" = 'Status & Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C042B320-CEE8-43E2-8C67-1E0F4706098B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PausedByUser */
UPDATE "__mj"."EntityField" SET "Category" = 'Status & Lifecycle', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '695D1D91-5C81-467D-85C7-73B5B94826CC';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.StartDate */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule & Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '930668D2-9B62-4CF9-8D11-FEE519A2EDC0';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.EndDate */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule & Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '63BC7A9F-A601-49E6-8BAA-0FF287FE7036';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.MaxEditions */
UPDATE "__mj"."EntityField" SET "Category" = 'Schedule & Timeline', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '735913D0-9EC2-4765-8CC6-915F8FA32A26';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.Notes */
UPDATE "__mj"."EntityField" SET "Category" = 'Notes & Messaging', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '565E2E8F-23A3-4FD0-85A5-5A88B2993DEE';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.GiftMessage */
UPDATE "__mj"."EntityField" SET "Category" = 'Notes & Messaging', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C0F0BF56-A511-4E9D-97A9-61EB14F315F7';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.GiftCardSignature */
UPDATE "__mj"."EntityField" SET "Category" = 'Notes & Messaging', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'AFD35452-845E-42E8-BC5F-519FB30AB9EB';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.__mj_CreatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A4DA9FF9-1E8B-4950-810C-DFCE679594F8';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.__mj_UpdatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C504C93E-5269-413F-8319-06EA871D6DDD';

/* Set entity icon to fa fa-list-ol */
UPDATE "__mj"."Entity" SET "Icon" = 'fa fa-list-ol', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "Name" = 'FieldCategoryInfo') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('eee71ced-8023-5373-bb41-e369430a8b20', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'FieldCategoryInfo', '{
  "Notes & Messaging": {
    "description": "Internal notes, gift messages, and signatures",
    "icon": "fa fa-comment"
  },
  "Product & Edition Settings": {
    "description": "Product edition configuration and inclusion rules",
    "icon": "fa fa-box"
  },
  "Quantity & Pricing Limits": {
    "description": "Quantity bounds, pricing caps, and limits",
    "icon": "fa fa-dollar-sign"
  },
  "Schedule & Timeline": {
    "description": "Start and end dates along with edition caps",
    "icon": "fa fa-calendar"
  },
  "Standing Order Details": {
    "description": "Parent standing order association and line positioning",
    "icon": "fa fa-file-invoice"
  },
  "Status & Lifecycle": {
    "description": "Line-level status overrides, pause details, and lifecycle tracking",
    "icon": "fa fa-flag"
  },
  "System Metadata": {
    "description": "System-managed audit and tracking fields",
    "icon": "fa fa-cog"
  }
}', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "Name" = 'FieldCategoryIcons') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('79ac17a1-9e85-59ba-8a1d-789f891f165c', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'FieldCategoryIcons', '{
  "Notes & Messaging": "fa fa-comment",
  "Product & Edition Settings": "fa fa-box",
  "Quantity & Pricing Limits": "fa fa-dollar-sign",
  "Schedule & Timeline": "fa fa-calendar",
  "Standing Order Details": "fa fa-file-invoice",
  "Status & Lifecycle": "fa fa-flag",
  "System Metadata": "fa fa-cog"
}', NOW(), NOW());
  END IF;
END $$;

/* Set categories for 21 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ID */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DCE908E2-1254-4B7B-8A92-591EDFF0C152';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.StandingOrderLineID */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D6E4C70F-A0FF-443F-8A2D-F0408DF830E1';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.FulfilledProductID */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '016CA8FF-5971-46F3-84C4-3EE691BE025B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.EditionNumber */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '866E78E6-82DD-4574-8E48-4DD848B28641';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.Status */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '0F2A1572-06BD-412B-8E7C-C3D655027AC7';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.HoldReason */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FBB23172-955A-4538-810E-EBB9BFB9AB00';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.SkipReason */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '53E8EA53-4038-46BE-8539-57465003B8A0';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.Quantity */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'CC5C8264-5BCC-493F-8AA3-04F5722DAC75';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.UnitPrice */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2CCF4861-5D00-4FA8-80B9-FCE026ADD645';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.FulfilledProduct */
UPDATE "__mj"."EntityField" SET "Category" = 'Fulfillment Decisions', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F9A595EF-C57E-4BE4-8793-1964AFAA7612';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.OrderHeaderID */
UPDATE "__mj"."EntityField" SET "Category" = 'Order References', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F9AF7CB4-3D82-4EE4-8396-33450FC68C73';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.OrderLineID */
UPDATE "__mj"."EntityField" SET "Category" = 'Order References', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'AAFBC1DD-3C7A-43B1-8A18-2CBEA2B0C8B4';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.OrderHeader */
UPDATE "__mj"."EntityField" SET "Category" = 'Order References', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '8F741F7A-C279-4838-898A-3F8FD4B3F86C';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.RunAsOfDate */
UPDATE "__mj"."EntityField" SET "Category" = 'Timeline and Resolution', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FBD62DFC-FD70-4DB5-8084-DC41E33E7146';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ProcessedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Timeline and Resolution', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '83973A47-8D8E-4526-83C3-25E61E32D75E';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ResolvedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'Timeline and Resolution', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '406044FB-5BAF-4FDC-888A-13249476E222';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ResolvedByUserID */
UPDATE "__mj"."EntityField" SET "Category" = 'Timeline and Resolution', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '08B48E97-6020-4762-8FFB-C54918C76AA6';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ResolvedByUser */
UPDATE "__mj"."EntityField" SET "Category" = 'Timeline and Resolution', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C2B3AE21-BBEF-48E1-85E1-FC562D394842';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.Notes */
UPDATE "__mj"."EntityField" SET "Category" = 'Timeline and Resolution', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FEE9ADB6-40C0-49EC-8DC5-27DBD21110D7';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.__mj_CreatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'E8D92297-4924-48D7-8E09-9BEEB3063DB0';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.__mj_UpdatedAt */
UPDATE "__mj"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '85CA008B-F1AB-4800-8268-2FB1707675EE';

/* Set entity icon to fa fa-tasks */
UPDATE "__mj"."Entity" SET "Icon" = 'fa fa-tasks', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '7D063663-B23F-451F-8665-8B6C73E7DD56';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "Name" = 'FieldCategoryInfo') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('c4d57ede-0d11-50b2-9dc4-bcf582acd567', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'FieldCategoryInfo', '{
  "Fulfillment Decisions": {
    "description": "Decision state, product details, quantities, and reasons for standing order fulfillments",
    "icon": "fa fa-check-circle"
  },
  "Order References": {
    "description": "Generated order headers and order lines linked to the fulfillment",
    "icon": "fa fa-file-invoice"
  },
  "System Metadata": {
    "description": "System-managed audit and tracking fields",
    "icon": "fa fa-cog"
  },
  "Timeline and Resolution": {
    "description": "Execution dates, processing timestamps, resolution tracking, and internal notes",
    "icon": "fa fa-clock"
  }
}', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."EntitySetting" WHERE "EntityID" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "Name" = 'FieldCategoryIcons') THEN
    INSERT INTO "__mj"."EntitySetting" ("ID", "EntityID", "Name", "Value", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('0e46af69-456e-59ea-b2fa-4c119749dfc4', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'FieldCategoryIcons', '{
  "Fulfillment Decisions": "fa fa-check-circle",
  "Order References": "fa fa-file-invoice",
  "System Metadata": "fa fa-cog",
  "Timeline and Resolution": "fa fa-clock"
}', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND "Name" = 'ValidateFreeOrderReasonRequiredWhenIsFreeOrder') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('4b88303d-d518-4678-9fd4-ef9f41a97b4c', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([IsFreeOrder]=(0) OR [FreeOrderReason] IS NOT NULL AND len(ltrim(rtrim([FreeOrderReason])))>(0))', 'public ValidateFreeOrderReasonRequiredWhenIsFreeOrder(result: ValidationResult) {
	if (this.IsFreeOrder && (this.FreeOrderReason == null || this.FreeOrderReason.trim().length === 0)) {
		result.Errors.push(new ValidationErrorInfo(
			"FreeOrderReason",
			"A reason must be provided when the order is marked as a free order.",
			this.FreeOrderReason,
			ValidationErrorType.Failure
		));
	}
}', 'Free orders must include a non-empty reason explaining why the order is free', 'ValidateFreeOrderReasonRequiredWhenIsFreeOrder', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '8F1041FB-66E2-4859-834E-72AA1A86F4E5') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('c3d30751-2acd-4902-8bd5-6a6fbffe257a', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([RawPayloadJSON] IS NULL OR isjson([RawPayloadJSON])=(1))', 'public ValidateRawPayloadJSONFormat(result: ValidationResult) {
	if (this.RawPayloadJSON != null) {
		try {
			JSON.parse(this.RawPayloadJSON);
		} catch {
			result.Errors.push(new ValidationErrorInfo(
				"RawPayloadJSON",
				"Raw payload must be valid JSON.",
				this.RawPayloadJSON,
				ValidationErrorType.Failure
			));
		}
	}
}', 'Raw payload data, when provided, must be valid JSON', 'ValidateRawPayloadJSONFormat', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '8F1041FB-66E2-4859-834E-72AA1A86F4E5');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '283A2F33-28A9-4AA1-8DD5-5444FA3E488C') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('a2291552-1d21-4258-9f9b-abd7696d8989', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Quantity]>(0))', 'public ValidateQuantityGreaterThanZero(result: ValidationResult) {
	if (this.Quantity <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"Quantity",
			"Quantity must be greater than zero.",
			this.Quantity,
			ValidationErrorType.Failure
		));
	}
}', 'Quantity must be greater than zero', 'ValidateQuantityGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '283A2F33-28A9-4AA1-8DD5-5444FA3E488C');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'FC573A4E-CA04-442C-8EF6-6FC38577BC3B') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('dea363ed-af0d-409e-a18b-571592c336d1', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DimensionsJSON] IS NULL OR isjson([DimensionsJSON])=(1))', 'public ValidateDimensionsJSONIsValidJSON(result: ValidationResult) {
	if (this.DimensionsJSON != null) {
		try {
			JSON.parse(this.DimensionsJSON);
		} catch (e) {
			result.Errors.push(new ValidationErrorInfo(
				"DimensionsJSON",
				"DimensionsJSON must be valid JSON.",
				this.DimensionsJSON,
				ValidationErrorType.Failure
			));
		}
	}
}', 'DimensionsJSON, when provided, must be valid JSON', 'ValidateDimensionsJSONIsValidJSON', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'FC573A4E-CA04-442C-8EF6-6FC38577BC3B');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'B060F3FF-8678-4C7D-8C46-5A6941A5DA24') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('4da8f6de-9a0a-49ec-a02c-0a5f10bcda16', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '(isjson([ShipToAddressSnapshot])=(1))', 'public ValidateShipToAddressSnapshotIsJson(result: ValidationResult) {
	if (this.ShipToAddressSnapshot != null) {
		try {
			JSON.parse(this.ShipToAddressSnapshot);
		} catch (e) {
			result.Errors.push(new ValidationErrorInfo(
				"ShipToAddressSnapshot",
				"Ship to address snapshot must be valid JSON.",
				this.ShipToAddressSnapshot,
				ValidationErrorType.Failure
			));
		}
	}
}', 'The shipping address snapshot must be formatted as valid JSON to ensure address data can be properly parsed.', 'ValidateShipToAddressSnapshotIsJson', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'B060F3FF-8678-4C7D-8C46-5A6941A5DA24');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "Name" = 'ValidateAttemptsAndLabelAttemptNonNegative') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('62538bc0-e2cb-42ca-993c-fc4799d999c0', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Attempts]>=(0) AND [LabelAttempt]>=(0))', 'public ValidateAttemptsAndLabelAttemptNonNegative(result: ValidationResult) {
	if (this.Attempts < 0) {
		result.Errors.push(new ValidationErrorInfo(
			"Attempts",
			"Attempts must be zero or greater.",
			this.Attempts,
			ValidationErrorType.Failure
		));
	}
	if (this.LabelAttempt < 0) {
		result.Errors.push(new ValidationErrorInfo(
			"LabelAttempt",
			"Label attempt must be zero or greater.",
			this.LabelAttempt,
			ValidationErrorType.Failure
		));
	}
}', 'Attempts and label attempt counts must be zero or greater', 'ValidateAttemptsAndLabelAttemptNonNegative', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "Name" = 'ValidateDeliveredAtWhenStatusIsDelivered') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('836fcf2a-aa7c-40b8-8bbc-d4ce806a631b', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]<>''Delivered'' OR [DeliveredAt] IS NOT NULL)', 'public ValidateDeliveredAtWhenStatusIsDelivered(result: ValidationResult) {
	if (this.Status === ''Delivered'' && this.DeliveredAt == null) {
		result.Errors.push(new ValidationErrorInfo(
			"DeliveredAt",
			"Delivery timestamp is required when status is Delivered.",
			this.DeliveredAt,
			ValidationErrorType.Failure
		));
	}
}', 'When a shipment''s status is Delivered, a delivery timestamp must be recorded.', 'ValidateDeliveredAtWhenStatusIsDelivered', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND "Name" = 'ValidateTrackingNumberRequiredForStatus') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('218e7f36-c988-4f84-98a3-174b8bfff309', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]=''CancelRequested'' OR [Status]=''Cancelled'' OR [Status]=''LabelFailed'' OR [Status]=''LabelRequested'' OR [Status]=''Pending'' OR [TrackingNumber] IS NOT NULL)', 'public ValidateTrackingNumberRequiredForStatus(result: ValidationResult) {
	const allowedStatusesWithoutTracking = ["CancelRequested", "Cancelled", "LabelFailed", "LabelRequested", "Pending"];
	if (!allowedStatusesWithoutTracking.includes(this.Status) && this.TrackingNumber == null) {
		result.Errors.push(new ValidationErrorInfo(
			"TrackingNumber",
			"Tracking number is required unless the shipment status is Pending, LabelRequested, LabelFailed, CancelRequested, or Cancelled.",
			this.TrackingNumber,
			ValidationErrorType.Failure
		));
	}
}', 'A tracking number is required for all shipments unless the status is Pending, LabelRequested, LabelFailed, CancelRequested, or Cancelled.', 'ValidateTrackingNumberRequiredForStatus', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'ValidateEventTypeAndRequiredReferences') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('6781cb36-757c-4432-b09a-3563f9ab473d', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([EventType]=''OrderConfirmed'' AND [OrderHeaderID] IS NOT NULL OR [EventType]=''GrantStatusChanged'' AND [EntitlementGrantID] IS NOT NULL OR [EventType]=''ShipmentStatusChanged'' AND [OrderShipmentID] IS NOT NULL AND [OrderHeaderID] IS NOT NULL)', 'public ValidateEventTypeAndRequiredReferences(result: ValidationResult) {
	const isOrderConfirmedValid = this.EventType === ''OrderConfirmed'' && this.OrderHeaderID != null;
	const isGrantStatusChangedValid = this.EventType === ''GrantStatusChanged'' && this.EntitlementGrantID != null;
	const isShipmentStatusChangedValid = this.EventType === ''ShipmentStatusChanged'' && this.OrderShipmentID != null && this.OrderHeaderID != null;

	if (!isOrderConfirmedValid && !isGrantStatusChangedValid && !isShipmentStatusChangedValid) {
		result.Errors.push(new ValidationErrorInfo(
			"EventType",
			"Event type must be OrderConfirmed (with OrderHeaderID), GrantStatusChanged (with EntitlementGrantID), or ShipmentStatusChanged (with both OrderShipmentID and OrderHeaderID).",
			this.EventType,
			ValidationErrorType.Failure
		));
	}
}', 'Events must have a valid event type and the required associated records: OrderConfirmed events require an order header, GrantStatusChanged events require an entitlement grant, and ShipmentStatusChanged events require both an order shipment and an order header.', 'ValidateEventTypeAndRequiredReferences', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '154DCE03-C019-43B0-B293-1E6D93E303A2');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '45872510-638D-4BD5-89AD-2EAE5BFF5905') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('077357a1-3770-4541-a8fe-27985668e85c', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([EditionNumber] IS NULL OR [EditionNumber]>(0))', 'public ValidateEditionNumberPositive(result: ValidationResult) {
	if (this.EditionNumber != null && this.EditionNumber <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"EditionNumber",
			"Edition number must be greater than 0.",
			this.EditionNumber,
			ValidationErrorType.Failure
		));
	}
}', 'Edition number must be greater than 0 when provided', 'ValidateEditionNumberPositive', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '45872510-638D-4BD5-89AD-2EAE5BFF5905');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '0EC4E764-9E17-4853-8CA9-F659BB9DD961') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('c14ecfc2-5887-4ec3-b406-21aa149b96fd', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([ConfigJSON] IS NULL OR isjson([ConfigJSON])=(1))', 'public ValidateConfigJSONIsValidJSON(result: ValidationResult) {
	if (this.ConfigJSON != null) {
		try {
			JSON.parse(this.ConfigJSON);
		} catch {
			result.Errors.push(new ValidationErrorInfo(
				"ConfigJSON",
				"ConfigJSON must be valid JSON.",
				this.ConfigJSON,
				ValidationErrorType.Failure
			));
		}
	}
}', 'Configuration JSON must be valid JSON format when provided', 'ValidateConfigJSONIsValidJSON', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '0EC4E764-9E17-4853-8CA9-F659BB9DD961');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'DB992EBB-9DD1-44CD-8804-EC55C48A4359') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('41978099-9821-416b-bdc9-9c4692ad8c05', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([WeeklyLabelLimit] IS NULL OR [WeeklyLabelLimit]>=(0))', 'public ValidateWeeklyLabelLimitNonNegative(result: ValidationResult) {
	if (this.WeeklyLabelLimit != null && this.WeeklyLabelLimit < 0) {
		result.Errors.push(new ValidationErrorInfo(
			"WeeklyLabelLimit",
			"Weekly label limit must be 0 or greater.",
			this.WeeklyLabelLimit,
			ValidationErrorType.Failure
		));
	}
}', 'Weekly label limit must be zero or greater when specified', 'ValidateWeeklyLabelLimitNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'DB992EBB-9DD1-44CD-8804-EC55C48A4359');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "Name" = 'ValidateDefaultStatusIsActive') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('1cd00a17-5997-40cb-af8e-ee4166de9303', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([IsDefault]=(0) OR [Status]=''Active'')', 'public ValidateDefaultStatusIsActive(result: ValidationResult) {
	if (this.IsDefault && this.Status !== "Active") {
		result.Errors.push(new ValidationErrorInfo(
			"Status",
			"A default shipping configuration must have an Active status.",
			this.Status,
			ValidationErrorType.Failure
		));
	}
}', 'A default shipping configuration must have an Active status.', 'ValidateDefaultStatusIsActive', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'C77B0926-26A9-4452-8ED4-D72F96A66729');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND "Name" = 'ValidateEndsAtAfterStartsAt') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('21cf0601-f883-486d-9118-8146a474d815', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([EndsAt] IS NULL OR [StartsAt] IS NULL OR [EndsAt]>[StartsAt])', 'public ValidateEndsAtAfterStartsAt(result: ValidationResult) {
	if (this.EndsAt != null && this.StartsAt != null && this.EndsAt <= this.StartsAt) {
		result.Errors.push(new ValidationErrorInfo(
			"EndsAt",
			"End date must be after start date.",
			this.EndsAt,
			ValidationErrorType.Failure
		));
	}
}', 'End date must be after start date when both dates are specified', 'ValidateEndsAtAfterStartsAt', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'C77B0926-26A9-4452-8ED4-D72F96A66729');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'CC5C8264-5BCC-493F-8AA3-04F5722DAC75') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('5972d4ec-8ef7-4f65-9001-56ae549b8a54', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Quantity]>(0))', 'public ValidateQuantityGreaterThanZero(result: ValidationResult) {
	if (this.Quantity <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"Quantity",
			"Quantity must be greater than zero.",
			this.Quantity,
			ValidationErrorType.Failure
		));
	}
}', 'Quantity must be greater than zero', 'ValidateQuantityGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'CC5C8264-5BCC-493F-8AA3-04F5722DAC75');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "Name" = 'ValidateHoldReasonRequiredWhenHeld') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('6543fc1d-2a17-4247-a79d-e8dc9499336c', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]<>''Held'' OR [HoldReason] IS NOT NULL)', 'public ValidateHoldReasonRequiredWhenHeld(result: ValidationResult) {
	if (this.Status === ''Held'' && this.HoldReason == null) {
		result.Errors.push(new ValidationErrorInfo(
			"HoldReason",
			"Hold reason is required when status is Held.",
			this.HoldReason,
			ValidationErrorType.Failure
		));
	}
}', 'A hold reason must be provided whenever the status is set to Held', 'ValidateHoldReasonRequiredWhenHeld', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '7D063663-B23F-451F-8665-8B6C73E7DD56');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "Name" = 'ValidateOrderFieldsWhenStatusIsOrdered') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('5801b51e-91a2-41ac-98c6-9962eb8983af', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]<>''Ordered'' OR [OrderHeaderID] IS NOT NULL AND [OrderLineID] IS NOT NULL)', 'public ValidateOrderFieldsWhenStatusIsOrdered(result: ValidationResult) {
	if (this.Status === ''Ordered'' && (this.OrderHeaderID == null || this.OrderLineID == null)) {
		if (this.OrderHeaderID == null) {
			result.Errors.push(new ValidationErrorInfo(
				"OrderHeaderID",
				"Order Header is required when Status is Ordered.",
				this.OrderHeaderID,
				ValidationErrorType.Failure
			));
		}
		if (this.OrderLineID == null) {
			result.Errors.push(new ValidationErrorInfo(
				"OrderLineID",
				"Order Line is required when Status is Ordered.",
				this.OrderLineID,
				ValidationErrorType.Failure
			));
		}
	}
}', 'When the status is Ordered, both an Order Header and an Order Line must be specified to ensure the order reference is complete', 'ValidateOrderFieldsWhenStatusIsOrdered', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '7D063663-B23F-451F-8665-8B6C73E7DD56');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND "Name" = 'ValidateSkipReasonRequiredWhenSkipped') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('27c5d752-1135-40e7-8dbb-0088c3dc6c0a', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]<>''Skipped'' OR [SkipReason] IS NOT NULL)', 'public ValidateSkipReasonRequiredWhenSkipped(result: ValidationResult) {
	if (this.Status === ''Skipped'' && this.SkipReason == null) {
		result.Errors.push(new ValidationErrorInfo(
			"SkipReason",
			"A skip reason is required when the status is Skipped.",
			this.SkipReason,
			ValidationErrorType.Failure
		));
	}
}', 'A skip reason must be provided whenever the status is set to Skipped.', 'ValidateSkipReasonRequiredWhenSkipped', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '7D063663-B23F-451F-8665-8B6C73E7DD56');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '735913D0-9EC2-4765-8CC6-915F8FA32A26') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('1768e9b3-6c59-4331-8c43-8e803d4d0124', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([MaxEditions] IS NULL OR [MaxEditions]>(0))', 'public ValidateMaxEditionsGreaterThanZero(result: ValidationResult) {
	if (this.MaxEditions != null && this.MaxEditions <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"MaxEditions",
			"Max editions must be greater than 0.",
			this.MaxEditions,
			ValidationErrorType.Failure
		));
	}
}', 'Maximum editions, when specified, must be greater than zero', 'ValidateMaxEditionsGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '735913D0-9EC2-4765-8CC6-915F8FA32A26');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '04416851-A4A2-4DCB-80FC-B76491E085B6') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('df8a23a0-cb33-4479-963f-dce844311ad6', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([MaxUnitPrice] IS NULL OR [MaxUnitPrice]>=(0))', 'public ValidateMaxUnitPriceNonNegative(result: ValidationResult) {
	if (this.MaxUnitPrice != null && this.MaxUnitPrice < 0) {
		result.Errors.push(new ValidationErrorInfo(
			"MaxUnitPrice",
			"Max unit price must be zero or greater.",
			this.MaxUnitPrice,
			ValidationErrorType.Failure
		));
	}
}', 'Maximum unit price must be zero or greater when specified.', 'ValidateMaxUnitPriceNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '04416851-A4A2-4DCB-80FC-B76491E085B6');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'E3F08D1A-0C13-4EB9-81FA-23168AAD795B') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('e5d4ad45-3c02-47c6-8c36-2648a7015d4a', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Quantity]>(0))', 'public ValidateQuantityGreaterThanZero(result: ValidationResult) {
	if (this.Quantity <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"Quantity",
			"Quantity must be greater than 0.",
			this.Quantity,
			ValidationErrorType.Failure
		));
	}
}', 'Quantity must be greater than zero to ensure valid order quantities', 'ValidateQuantityGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'E3F08D1A-0C13-4EB9-81FA-23168AAD795B');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "Name" = 'ValidateEndDateOnOrAfterStartDate') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('3964ebe4-9f45-414c-ab90-005baee99782', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([EndDate] IS NULL OR [StartDate] IS NULL OR [EndDate]>=[StartDate])', 'public ValidateEndDateOnOrAfterStartDate(result: ValidationResult) {
	if (this.EndDate != null && this.StartDate != null && this.EndDate < this.StartDate) {
		result.Errors.push(new ValidationErrorInfo(
			"EndDate",
			"End date must be on or after the start date.",
			this.EndDate,
			ValidationErrorType.Failure
		));
	}
}', 'When both a start date and an end date are provided, the end date must be on or after the start date.', 'ValidateEndDateOnOrAfterStartDate', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "Name" = 'ValidatePausedStatusRequiresReasonAndTimestamp') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('890d0ef1-fb61-4877-ae59-b66664d3bd57', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status] IS NULL OR [Status]<>''Paused'' OR [PauseReason] IS NOT NULL AND [PausedAt] IS NOT NULL)', 'public ValidatePausedStatusRequiresReasonAndTimestamp(result: ValidationResult) {
	if (this.Status === ''Paused'' && (this.PauseReason == null || this.PausedAt == null)) {
		result.Errors.push(new ValidationErrorInfo(
			"Status",
			"When Status is Paused, both PauseReason and PausedAt must be provided.",
			this.Status,
			ValidationErrorType.Failure
		));
	}
}', 'When a standing order item has a status of Paused, both a pause reason and a paused timestamp must be provided to document why and when it was paused.', 'ValidatePausedStatusRequiresReasonAndTimestamp', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND "Name" = 'ValidateQuantityBounds') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('dd670e02-8585-4b57-8da0-f6aa2e390ada', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '(([MinQuantity] IS NULL OR [MinQuantity]>(0) AND [MinQuantity]<=[Quantity]) AND ([MaxQuantity] IS NULL OR [MaxQuantity]>=[Quantity]))', 'public ValidateQuantityBounds(result: ValidationResult) {
	if (this.MinQuantity != null && (this.MinQuantity <= 0 || this.MinQuantity > this.Quantity)) {
		result.Errors.push(new ValidationErrorInfo(
			"MinQuantity",
			"Minimum quantity must be greater than 0 and less than or equal to the quantity.",
			this.MinQuantity,
			ValidationErrorType.Failure
		));
	}
	if (this.MaxQuantity != null && this.MaxQuantity < this.Quantity) {
		result.Errors.push(new ValidationErrorInfo(
			"MaxQuantity",
			"Maximum quantity must be greater than or equal to the quantity.",
			this.MaxQuantity,
			ValidationErrorType.Failure
		));
	}
}', 'If specified, minimum quantity must be greater than zero and no more than the order quantity, and maximum quantity must be at least the order quantity', 'ValidateQuantityBounds', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '67FBD89D-70A4-4613-8F18-26760A86759B') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('163f3f8b-de95-43d1-a9ca-0bcf4cde7cdd', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([MaxEditions] IS NULL OR [MaxEditions]>(0))', 'public ValidateMaxEditionsGreaterThanZero(result: ValidationResult) {
	if (this.MaxEditions != null && this.MaxEditions <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"MaxEditions",
			"Maximum editions must be greater than zero.",
			this.MaxEditions,
			ValidationErrorType.Failure
		));
	}
}', 'Maximum editions must be greater than zero when specified', 'ValidateMaxEditionsGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '67FBD89D-70A4-4613-8F18-26760A86759B');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "Name" = 'ValidateBillToPersonOrOrganization') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('4b647d1f-cdf6-413c-a577-230504ad40b8', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([BillToPersonID] IS NOT NULL OR [BillToOrganizationID] IS NOT NULL)', 'public ValidateBillToPersonOrOrganization(result: ValidationResult) {
	if (this.BillToPersonID == null && this.BillToOrganizationID == null) {
		result.Errors.push(new ValidationErrorInfo(
			"BillToPersonID",
			"Either Bill-To Person or Bill-To Organization must be specified.",
			this.BillToPersonID,
			ValidationErrorType.Failure
		));
	}
}', 'A standing order must have either a Bill-To Person or a Bill-To Organization specified.', 'ValidateBillToPersonOrOrganization', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "Name" = 'ValidateEndDateOnOrAfterStartDate') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('ee768f78-2a35-4035-a33a-502126d849ca', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([EndDate] IS NULL OR [EndDate]>=[StartDate])', 'public ValidateEndDateOnOrAfterStartDate(result: ValidationResult) {
	if (this.EndDate != null && this.StartDate != null && this.EndDate < this.StartDate) {
		result.Errors.push(new ValidationErrorInfo(
			"EndDate",
			"End date must be on or after the start date.",
			this.EndDate,
			ValidationErrorType.Failure
		));
	}
}', 'End date must be on or after the start date when an end date is provided', 'ValidateEndDateOnOrAfterStartDate', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "Name" = 'ValidatePauseReasonAndPausedAtWhenPaused') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('66b68c55-19d5-4684-8c75-3650d13b85de', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]<>''Paused'' OR [PauseReason] IS NOT NULL AND [PausedAt] IS NOT NULL)', 'public ValidatePauseReasonAndPausedAtWhenPaused(result: ValidationResult) {
	if (this.Status === ''Paused'') {
		if (this.PauseReason == null) {
			result.Errors.push(new ValidationErrorInfo(
				"PauseReason",
				"Pause reason is required when the status is Paused.",
				this.PauseReason,
				ValidationErrorType.Failure
			));
		}
		if (this.PausedAt == null) {
			result.Errors.push(new ValidationErrorInfo(
				"PausedAt",
				"Paused date and time is required when the status is Paused.",
				this.PausedAt,
				ValidationErrorType.Failure
			));
		}
	}
}', 'When a standing order''s status is Paused, both the pause reason and the paused date/time must be provided', 'ValidatePauseReasonAndPausedAtWhenPaused', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "__mj"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND "Name" = 'ValidatePaymentAndFreeOrderDetails') THEN
    INSERT INTO "__mj"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('1e394e27-d368-4a6e-b7ab-ac743e47b6cc', (SELECT "ID" FROM "__mj"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([IsFreeOrder]=(1) AND [FreeOrderReason] IS NOT NULL AND [CustomerPaymentMethodID] IS NULL AND [PaymentTermsTypeID] IS NULL OR [IsFreeOrder]=(0) AND [CustomerPaymentMethodID] IS NOT NULL AND [PaymentTermsTypeID] IS NULL OR [IsFreeOrder]=(0) AND [CustomerPaymentMethodID] IS NULL AND [PaymentTermsTypeID] IS NOT NULL)', 'public ValidatePaymentAndFreeOrderDetails(result: ValidationResult) {
	if (this.IsFreeOrder) {
		if (this.FreeOrderReason == null) {
			result.Errors.push(new ValidationErrorInfo(
				"FreeOrderReason",
				"A free order reason must be provided when the order is marked as free.",
				this.FreeOrderReason,
				ValidationErrorType.Failure
			));
		}
		if (this.CustomerPaymentMethodID != null) {
			result.Errors.push(new ValidationErrorInfo(
				"CustomerPaymentMethodID",
				"Customer payment method cannot be set when the order is marked as free.",
				this.CustomerPaymentMethodID,
				ValidationErrorType.Failure
			));
		}
		if (this.PaymentTermsTypeID != null) {
			result.Errors.push(new ValidationErrorInfo(
				"PaymentTermsTypeID",
				"Payment terms type cannot be set when the order is marked as free.",
				this.PaymentTermsTypeID,
				ValidationErrorType.Failure
			));
		}
	} else {
		const hasPaymentMethod = this.CustomerPaymentMethodID != null;
		const hasPaymentTerms = this.PaymentTermsTypeID != null;
		if (hasPaymentMethod === hasPaymentTerms) {
			result.Errors.push(new ValidationErrorInfo(
				"CustomerPaymentMethodID",
				"Paid orders must specify either a customer payment method or payment terms type, but not both.",
				this.CustomerPaymentMethodID,
				ValidationErrorType.Failure
			));
		}
	}
}', 'Free orders must include a free order reason and cannot have a customer payment method or payment terms specified; paid orders must specify either a customer payment method or payment terms type, but not both', 'ValidatePaymentAndFreeOrderDetails', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658');
  END IF;
END $$;

-- ===================== CodeGen (native PG, baked) =====================

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'EventOrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'PersonID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_event_order_line_person_id"
            ON "__mj_bizappsorders"."EventOrderLine" ("PersonID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: vwEventOrderLines
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Event Order Lines
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  EventOrderLine
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwEventOrderLines"
AS
SELECT
    e.*,
    __mj_isa_p1."OrderHeaderID",
    __mj_isa_p1."ProductID",
    __mj_isa_p1."CompanyID",
    __mj_isa_p1."LineNumber",
    __mj_isa_p1."Quantity",
    __mj_isa_p1."UnitPrice",
    __mj_isa_p1."ProductPriceID",
    __mj_isa_p1."DiscountPct",
    __mj_isa_p1."DiscountAmount",
    __mj_isa_p1."LineTotalNet",
    __mj_isa_p1."ChargeAmount",
    __mj_isa_p1."LineTax",
    __mj_isa_p1."LineTotalGross",
    __mj_isa_p1."ShipToAddressID",
    __mj_isa_p1."ShipToOrganizationID",
    __mj_isa_p1."ShipToPersonID",
    __mj_isa_p1."RenewsSubscriptionID",
    __mj_isa_p1."ServicePeriodStart",
    __mj_isa_p1."ServicePeriodEnd",
    __mj_isa_p1."FulfillmentStatus",
    __mj_isa_p1."ReversesOrderLineID",
    __mj_isa_p1."SourceBundleProductID",
    __mj_isa_p1."ParentOrderLineID",
    __mj_isa_p1."IsRollupParent",
    __mj_isa_p1."IsQuantityOverridden",
    __mj_isa_p1."SubscriptionID",
    __mj_isa_p1."Description",
    __mj_isa_p1."JournalEntryID",
    __mj_isa_p1."PriceOverridden",
    __mj_isa_p1."PriceOverrideReason",
    __mj_isa_p1."DimensionID",
    __mj_isa_p1."DimensionValueID",
    __mj_isa_p1."BilledToDate",
    __mj_isa_p1."RecognizedToDate",
    __mj_isa_p1."ShipToAddressSnapshot",
    __mj_isa_p1."SubscriptionAction",
    __mj_isa_p1."AcknowledgesCoverageOverlap",
    __mj_isa_p1."ExtendedAmount",
    __mj_isa_p1."CoverageOverlapReason",
    __mj_isa_p1."ScheduleReduction",
    __mj_isa_p1."CreditMemoAmount",
    __mj_isa_p1."InvoiceText",
    __mj_isa_p1."GiftMessage",
    __mj_isa_p1."GiftCardSignature",
    mjBizAppsCommonPerson_PersonID."DisplayName" AS "Person"
FROM
    "__mj_bizappsorders"."EventOrderLine" AS e
INNER JOIN
    "__mj_bizappsorders"."OrderLine" AS __mj_isa_p1
  ON
    "e"."ID" = __mj_isa_p1."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Person" AS mjBizAppsCommonPerson_PersonID
  ON
    "e"."PersonID" = mjBizAppsCommonPerson_PersonID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwEventOrderLines'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwEventOrderLines', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwEventOrderLines'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwEventOrderLines');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwEventOrderLines'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwEventOrderLines'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwEventOrderLines" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwEventOrderLines', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwEventOrderLines'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwEventOrderLines');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwEventOrderLines" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwEventOrderLines" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwEventOrderLines" FROM "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwEventOrderLines" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwEventOrderLines" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwEventOrderLines" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwEventOrderLines" TO "cdp_UI"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."EventOrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwEventOrderLines'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Integration"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_UI"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spCreateEventOrderLine
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR EventOrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateEventOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateEventOrderLine"(
    p_id UUID DEFAULT NULL,
    p_checkinat_clear boolean DEFAULT false,
    p_checkinat TIMESTAMPTZ DEFAULT NULL,
    p_personid UUID DEFAULT NULL,
    p_dietarypreferences_clear boolean DEFAULT false,
    p_dietarypreferences varchar(500) DEFAULT NULL,
    p_allergies_clear boolean DEFAULT false,
    p_allergies varchar(500) DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments varchar(2000) DEFAULT NULL,
    p_attendancestatus varchar(20) DEFAULT NULL,
    p_badgeprintedat_clear boolean DEFAULT false,
    p_badgeprintedat TIMESTAMPTZ DEFAULT NULL,
    p_badgename_clear boolean DEFAULT false,
    p_badgename varchar(200) DEFAULT NULL,
    p_badgecompany_clear boolean DEFAULT false,
    p_badgecompany varchar(200) DEFAULT NULL,
    p_badgetitle_clear boolean DEFAULT false,
    p_badgetitle varchar(200) DEFAULT NULL,
    p_tickettier_clear boolean DEFAULT false,
    p_tickettier varchar(50) DEFAULT NULL,
    p_tableassignment_clear boolean DEFAULT false,
    p_tableassignment varchar(100) DEFAULT NULL,
    p_specialrequests_clear boolean DEFAULT false,
    p_specialrequests varchar(2000) DEFAULT NULL,
    p_checkinnotes_clear boolean DEFAULT false,
    p_checkinnotes varchar(2000) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwEventOrderLines" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."EventOrderLine"
        (
            "ID",
            "CheckInAt",
                "PersonID",
                "DietaryPreferences",
                "Allergies",
                "Comments",
                "AttendanceStatus",
                "BadgePrintedAt",
                "BadgeName",
                "BadgeCompany",
                "BadgeTitle",
                "TicketTier",
                "TableAssignment",
                "SpecialRequests",
                "CheckInNotes"
        )
    VALUES
        (
            v_new_id,
            CASE WHEN p_checkinat_clear = true THEN NULL ELSE COALESCE(p_checkinat, NULL) END,
                p_personid,
                CASE WHEN p_dietarypreferences_clear = true THEN NULL ELSE COALESCE(p_dietarypreferences, NULL) END,
                CASE WHEN p_allergies_clear = true THEN NULL ELSE COALESCE(p_allergies, NULL) END,
                CASE WHEN p_comments_clear = true THEN NULL ELSE COALESCE(p_comments, NULL) END,
                COALESCE(p_attendancestatus, 'Registered'),
                CASE WHEN p_badgeprintedat_clear = true THEN NULL ELSE COALESCE(p_badgeprintedat, NULL) END,
                CASE WHEN p_badgename_clear = true THEN NULL ELSE COALESCE(p_badgename, NULL) END,
                CASE WHEN p_badgecompany_clear = true THEN NULL ELSE COALESCE(p_badgecompany, NULL) END,
                CASE WHEN p_badgetitle_clear = true THEN NULL ELSE COALESCE(p_badgetitle, NULL) END,
                CASE WHEN p_tickettier_clear = true THEN NULL ELSE COALESCE(p_tickettier, NULL) END,
                CASE WHEN p_tableassignment_clear = true THEN NULL ELSE COALESCE(p_tableassignment, NULL) END,
                CASE WHEN p_specialrequests_clear = true THEN NULL ELSE COALESCE(p_specialrequests, NULL) END,
                CASE WHEN p_checkinnotes_clear = true THEN NULL ELSE COALESCE(p_checkinnotes, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwEventOrderLines"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateEventOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."EventOrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."EventOrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateEventOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateEventOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spUpdateEventOrderLine
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR EventOrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateEventOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateEventOrderLine"(
    p_id UUID,
    p_checkinat_clear boolean DEFAULT false,
    p_checkinat TIMESTAMPTZ DEFAULT NULL,
    p_personid UUID DEFAULT NULL,
    p_dietarypreferences_clear boolean DEFAULT false,
    p_dietarypreferences varchar(500) DEFAULT NULL,
    p_allergies_clear boolean DEFAULT false,
    p_allergies varchar(500) DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments varchar(2000) DEFAULT NULL,
    p_attendancestatus varchar(20) DEFAULT NULL,
    p_badgeprintedat_clear boolean DEFAULT false,
    p_badgeprintedat TIMESTAMPTZ DEFAULT NULL,
    p_badgename_clear boolean DEFAULT false,
    p_badgename varchar(200) DEFAULT NULL,
    p_badgecompany_clear boolean DEFAULT false,
    p_badgecompany varchar(200) DEFAULT NULL,
    p_badgetitle_clear boolean DEFAULT false,
    p_badgetitle varchar(200) DEFAULT NULL,
    p_tickettier_clear boolean DEFAULT false,
    p_tickettier varchar(50) DEFAULT NULL,
    p_tableassignment_clear boolean DEFAULT false,
    p_tableassignment varchar(100) DEFAULT NULL,
    p_specialrequests_clear boolean DEFAULT false,
    p_specialrequests varchar(2000) DEFAULT NULL,
    p_checkinnotes_clear boolean DEFAULT false,
    p_checkinnotes varchar(2000) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwEventOrderLines" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."EventOrderLine"
    SET
        "CheckInAt" = CASE WHEN p_checkinat_clear = true THEN NULL ELSE COALESCE(p_checkinat, "CheckInAt") END,
        "PersonID" = COALESCE(p_personid, "PersonID"),
        "DietaryPreferences" = CASE WHEN p_dietarypreferences_clear = true THEN NULL ELSE COALESCE(p_dietarypreferences, "DietaryPreferences") END,
        "Allergies" = CASE WHEN p_allergies_clear = true THEN NULL ELSE COALESCE(p_allergies, "Allergies") END,
        "Comments" = CASE WHEN p_comments_clear = true THEN NULL ELSE COALESCE(p_comments, "Comments") END,
        "AttendanceStatus" = COALESCE(p_attendancestatus, "AttendanceStatus"),
        "BadgePrintedAt" = CASE WHEN p_badgeprintedat_clear = true THEN NULL ELSE COALESCE(p_badgeprintedat, "BadgePrintedAt") END,
        "BadgeName" = CASE WHEN p_badgename_clear = true THEN NULL ELSE COALESCE(p_badgename, "BadgeName") END,
        "BadgeCompany" = CASE WHEN p_badgecompany_clear = true THEN NULL ELSE COALESCE(p_badgecompany, "BadgeCompany") END,
        "BadgeTitle" = CASE WHEN p_badgetitle_clear = true THEN NULL ELSE COALESCE(p_badgetitle, "BadgeTitle") END,
        "TicketTier" = CASE WHEN p_tickettier_clear = true THEN NULL ELSE COALESCE(p_tickettier, "TicketTier") END,
        "TableAssignment" = CASE WHEN p_tableassignment_clear = true THEN NULL ELSE COALESCE(p_tableassignment, "TableAssignment") END,
        "SpecialRequests" = CASE WHEN p_specialrequests_clear = true THEN NULL ELSE COALESCE(p_specialrequests, "SpecialRequests") END,
        "CheckInNotes" = CASE WHEN p_checkinnotes_clear = true THEN NULL ELSE COALESCE(p_checkinnotes, "CheckInNotes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwEventOrderLines"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateEventOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."EventOrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."EventOrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateEventOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "CheckInAt", "PersonID", "DietaryPreferences", "Allergies", "Comments", "AttendanceStatus", "BadgePrintedAt", "BadgeName", "BadgeCompany", "BadgeTitle", "TicketTier", "TableAssignment", "SpecialRequests", "CheckInNotes") ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateEventOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "CheckInAt", "PersonID", "DietaryPreferences", "Allergies", "Comments", "AttendanceStatus", "BadgePrintedAt", "BadgeName", "BadgeCompany", "BadgeTitle", "TicketTier", "TableAssignment", "SpecialRequests", "CheckInNotes") ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the EventOrderLine table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_event_order_line"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_event_order_line" ON "__mj_bizappsorders"."EventOrderLine";

CREATE TRIGGER "trg_update_event_order_line"
BEFORE UPDATE ON "__mj_bizappsorders"."EventOrderLine"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_event_order_line"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spDeleteEventOrderLine
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR EventOrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteEventOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteEventOrderLine"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."EventOrderLine"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteEventOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."EventOrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."EventOrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteEventOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteEventOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."EventOrderLine" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Products
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'EventProduct'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'VenueAddressID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_event_product_venue_address_id"
            ON "__mj_bizappsorders"."EventProduct" ("VenueAddressID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Products
-- Item: vwEventProducts
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Event Products
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  EventProduct
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwEventProducts"
AS
SELECT
    e.*,
    __mj_isa_p1."Name",
    __mj_isa_p1."SKU",
    __mj_isa_p1."ProductTypeID",
    __mj_isa_p1."ProductCategoryID",
    __mj_isa_p1."CompanyID",
    __mj_isa_p1."Status",
    __mj_isa_p1."SuccessorProductID",
    __mj_isa_p1."AvailableFrom",
    __mj_isa_p1."AvailableTo",
    __mj_isa_p1."RevenueRecognitionTypeID",
    __mj_isa_p1."StandaloneSellingPrice",
    __mj_isa_p1."SubscriptionTypeID",
    __mj_isa_p1."IsTaxable",
    __mj_isa_p1."Description",
    __mj_isa_p1."TaxCategory",
    __mj_isa_p1."EntitlementGrantTiming",
    __mj_isa_p1."EntitlementQuantityMode",
    __mj_isa_p1."EntitlementValidityMode",
    __mj_isa_p1."PricingDriverClass",
    __mj_isa_p1."MaxQuantityPerLine",
    __mj_isa_p1."SubscriptionFamilyID",
    __mj_isa_p1."RenewalIncreasePercent",
    __mj_isa_p1."RequiresSaleApproval",
    __mj_isa_p1."IsSellableNew",
    __mj_isa_p1."EditionNumber",
    mjBizAppsCommonAddress_VenueAddressID."DisplayName" AS "VenueAddress"
FROM
    "__mj_bizappsorders"."EventProduct" AS e
INNER JOIN
    "__mj_bizappsorders"."Product" AS __mj_isa_p1
  ON
    "e"."ID" = __mj_isa_p1."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS mjBizAppsCommonAddress_VenueAddressID
  ON
    "e"."VenueAddressID" = mjBizAppsCommonAddress_VenueAddressID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwEventProducts'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwEventProducts', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwEventProducts'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwEventProducts');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwEventProducts'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwEventProducts'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwEventProducts" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwEventProducts', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwEventProducts'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwEventProducts');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwEventProducts" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwEventProducts" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwEventProducts" FROM "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwEventProducts" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwEventProducts" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwEventProducts" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwEventProducts" TO "cdp_UI"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."EventProduct" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwEventProducts'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Integration"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_UI"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Products
-- Item: spCreateEventProduct
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR EventProduct
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateEventProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateEventProduct"(
    p_id UUID DEFAULT NULL,
    p_eventstartsat TIMESTAMPTZ DEFAULT NULL,
    p_eventendsat_clear boolean DEFAULT false,
    p_eventendsat TIMESTAMPTZ DEFAULT NULL,
    p_venuename_clear boolean DEFAULT false,
    p_venuename varchar(300) DEFAULT NULL,
    p_venueaddressid_clear boolean DEFAULT false,
    p_venueaddressid UUID DEFAULT NULL,
    p_capacity_clear boolean DEFAULT false,
    p_capacity int DEFAULT NULL,
    p_requiresattendeeinfo BOOLEAN DEFAULT NULL,
    p_eventformat varchar(20) DEFAULT NULL,
    p_virtualmeetingurl_clear boolean DEFAULT false,
    p_virtualmeetingurl varchar(1000) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwEventProducts" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."EventProduct"
        (
            "ID",
            "EventStartsAt",
                "EventEndsAt",
                "VenueName",
                "VenueAddressID",
                "Capacity",
                "RequiresAttendeeInfo",
                "EventFormat",
                "VirtualMeetingUrl"
        )
    VALUES
        (
            v_new_id,
            p_eventstartsat,
                CASE WHEN p_eventendsat_clear = true THEN NULL ELSE COALESCE(p_eventendsat, NULL) END,
                CASE WHEN p_venuename_clear = true THEN NULL ELSE COALESCE(p_venuename, NULL) END,
                CASE WHEN p_venueaddressid_clear = true THEN NULL ELSE COALESCE(p_venueaddressid, NULL) END,
                CASE WHEN p_capacity_clear = true THEN NULL ELSE COALESCE(p_capacity, NULL) END,
                COALESCE(p_requiresattendeeinfo, TRUE),
                COALESCE(p_eventformat, 'In-Person'),
                CASE WHEN p_virtualmeetingurl_clear = true THEN NULL ELSE COALESCE(p_virtualmeetingurl, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwEventProducts"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateEventProduct'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."EventProduct" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."EventProduct" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateEventProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateEventProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Products
-- Item: spUpdateEventProduct
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR EventProduct
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateEventProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateEventProduct"(
    p_id UUID,
    p_eventstartsat TIMESTAMPTZ DEFAULT NULL,
    p_eventendsat_clear boolean DEFAULT false,
    p_eventendsat TIMESTAMPTZ DEFAULT NULL,
    p_venuename_clear boolean DEFAULT false,
    p_venuename varchar(300) DEFAULT NULL,
    p_venueaddressid_clear boolean DEFAULT false,
    p_venueaddressid UUID DEFAULT NULL,
    p_capacity_clear boolean DEFAULT false,
    p_capacity int DEFAULT NULL,
    p_requiresattendeeinfo BOOLEAN DEFAULT NULL,
    p_eventformat varchar(20) DEFAULT NULL,
    p_virtualmeetingurl_clear boolean DEFAULT false,
    p_virtualmeetingurl varchar(1000) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwEventProducts" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."EventProduct"
    SET
        "EventStartsAt" = COALESCE(p_eventstartsat, "EventStartsAt"),
        "EventEndsAt" = CASE WHEN p_eventendsat_clear = true THEN NULL ELSE COALESCE(p_eventendsat, "EventEndsAt") END,
        "VenueName" = CASE WHEN p_venuename_clear = true THEN NULL ELSE COALESCE(p_venuename, "VenueName") END,
        "VenueAddressID" = CASE WHEN p_venueaddressid_clear = true THEN NULL ELSE COALESCE(p_venueaddressid, "VenueAddressID") END,
        "Capacity" = CASE WHEN p_capacity_clear = true THEN NULL ELSE COALESCE(p_capacity, "Capacity") END,
        "RequiresAttendeeInfo" = COALESCE(p_requiresattendeeinfo, "RequiresAttendeeInfo"),
        "EventFormat" = COALESCE(p_eventformat, "EventFormat"),
        "VirtualMeetingUrl" = CASE WHEN p_virtualmeetingurl_clear = true THEN NULL ELSE COALESCE(p_virtualmeetingurl, "VirtualMeetingUrl") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwEventProducts"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateEventProduct'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."EventProduct" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."EventProduct" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateEventProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "EventStartsAt", "EventEndsAt", "VenueName", "VenueAddressID", "Capacity", "RequiresAttendeeInfo", "EventFormat", "VirtualMeetingUrl") ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateEventProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "EventStartsAt", "EventEndsAt", "VenueName", "VenueAddressID", "Capacity", "RequiresAttendeeInfo", "EventFormat", "VirtualMeetingUrl") ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the EventProduct table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_event_product"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_event_product" ON "__mj_bizappsorders"."EventProduct";

CREATE TRIGGER "trg_update_event_product"
BEFORE UPDATE ON "__mj_bizappsorders"."EventProduct"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_event_product"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Event Products
-- Item: spDeleteEventProduct
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR EventProduct
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteEventProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteEventProduct"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."EventProduct"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteEventProduct'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."EventProduct" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."EventProduct" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteEventProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteEventProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."EventProduct" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Headers
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CompanyID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_company_id"
            ON "__mj_bizappsorders"."OrderHeader" ("CompanyID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'BillToPersonID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_bill_to_person_id"
            ON "__mj_bizappsorders"."OrderHeader" ("BillToPersonID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'BillToOrganizationID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_bill_to_organization_id"
            ON "__mj_bizappsorders"."OrderHeader" ("BillToOrganizationID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'SalesRepUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_sales_rep_user_id"
            ON "__mj_bizappsorders"."OrderHeader" ("SalesRepUserID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'BillToAddressID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_bill_to_address_id"
            ON "__mj_bizappsorders"."OrderHeader" ("BillToAddressID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToAddressID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_ship_to_address_id"
            ON "__mj_bizappsorders"."OrderHeader" ("ShipToAddressID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToOrganizationID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_ship_to_organization_id"
            ON "__mj_bizappsorders"."OrderHeader" ("ShipToOrganizationID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToPersonID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_ship_to_person_id"
            ON "__mj_bizappsorders"."OrderHeader" ("ShipToPersonID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'PaymentTermsTypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_payment_terms_type_id"
            ON "__mj_bizappsorders"."OrderHeader" ("PaymentTermsTypeID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'InitialPaymentTypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_initial_payment_type_id"
            ON "__mj_bizappsorders"."OrderHeader" ("InitialPaymentTypeID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'InitialPaymentDetailID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_initial_payment_detail_id"
            ON "__mj_bizappsorders"."OrderHeader" ("InitialPaymentDetailID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'PostedByUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_posted_by_user_id"
            ON "__mj_bizappsorders"."OrderHeader" ("PostedByUserID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ReversesOrderHeaderID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_reverses_order_header_id"
            ON "__mj_bizappsorders"."OrderHeader" ("ReversesOrderHeaderID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ApprovalTaskID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_approval_task_id"
            ON "__mj_bizappsorders"."OrderHeader" ("ApprovalTaskID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'SourceCheckoutWidgetID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_source_checkout_widget_id"
            ON "__mj_bizappsorders"."OrderHeader" ("SourceCheckoutWidgetID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderHeader'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ConfirmedByUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_header_confirmed_by_user_id"
            ON "__mj_bizappsorders"."OrderHeader" ("ConfirmedByUserID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Headers
-- Item: vwOrderHeadersGenerated
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Headers
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  OrderHeader
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwOrderHeadersGenerated"
AS
SELECT
    o.*,
    MJCompany_CompanyID."Name" AS "Company",
    mjBizAppsCommonPerson_BillToPersonID."DisplayName" AS "BillToPerson",
    mjBizAppsCommonOrganization_BillToOrganizationID."Name" AS "BillToOrganization",
    MJUser_SalesRepUserID."Name" AS "SalesRepUser",
    mjBizAppsCommonAddress_BillToAddressID."DisplayName" AS "BillToAddress",
    mjBizAppsCommonAddress_ShipToAddressID."DisplayName" AS "ShipToAddress",
    mjBizAppsCommonOrganization_ShipToOrganizationID."Name" AS "ShipToOrganization",
    mjBizAppsCommonPerson_ShipToPersonID."DisplayName" AS "ShipToPerson",
    mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID."Name" AS "PaymentTermsType",
    mjBizAppsOrdersPaymentType_InitialPaymentTypeID."Name" AS "InitialPaymentType",
    mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID."Last4" AS "InitialPaymentDetail",
    MJUser_PostedByUserID."Name" AS "PostedByUser",
    mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID."OrderNumber" AS "ReversesOrderHeader",
    mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID."Name" AS "SourceCheckoutWidget",
    MJUser_ConfirmedByUserID."Name" AS "ConfirmedByUser",
    __mj_emb_BillToAddressID."Latitude" AS "__mj_Latitude_BillToAddressID",
    __mj_emb_BillToAddressID."Longitude" AS "__mj_Longitude_BillToAddressID",
    __mj_emb_ShipToAddressID."Latitude" AS "__mj_Latitude_ShipToAddressID",
    __mj_emb_ShipToAddressID."Longitude" AS "__mj_Longitude_ShipToAddressID"
FROM
    "__mj_bizappsorders"."OrderHeader" AS o
LEFT OUTER JOIN
    "__mj"."Company" AS MJCompany_CompanyID
  ON
    "o"."CompanyID" = MJCompany_CompanyID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Person" AS mjBizAppsCommonPerson_BillToPersonID
  ON
    "o"."BillToPersonID" = mjBizAppsCommonPerson_BillToPersonID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Organization" AS mjBizAppsCommonOrganization_BillToOrganizationID
  ON
    "o"."BillToOrganizationID" = mjBizAppsCommonOrganization_BillToOrganizationID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_SalesRepUserID
  ON
    "o"."SalesRepUserID" = MJUser_SalesRepUserID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS mjBizAppsCommonAddress_BillToAddressID
  ON
    "o"."BillToAddressID" = mjBizAppsCommonAddress_BillToAddressID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS mjBizAppsCommonAddress_ShipToAddressID
  ON
    "o"."ShipToAddressID" = mjBizAppsCommonAddress_ShipToAddressID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Organization" AS mjBizAppsCommonOrganization_ShipToOrganizationID
  ON
    "o"."ShipToOrganizationID" = mjBizAppsCommonOrganization_ShipToOrganizationID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Person" AS mjBizAppsCommonPerson_ShipToPersonID
  ON
    "o"."ShipToPersonID" = mjBizAppsCommonPerson_ShipToPersonID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."PaymentTermsType" AS mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID
  ON
    "o"."PaymentTermsTypeID" = mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."PaymentType" AS mjBizAppsOrdersPaymentType_InitialPaymentTypeID
  ON
    "o"."InitialPaymentTypeID" = mjBizAppsOrdersPaymentType_InitialPaymentTypeID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."PaymentDetail" AS mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID
  ON
    "o"."InitialPaymentDetailID" = mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_PostedByUserID
  ON
    "o"."PostedByUserID" = MJUser_PostedByUserID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."OrderHeader" AS mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID
  ON
    "o"."ReversesOrderHeaderID" = mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."CheckoutWidget" AS mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID
  ON
    "o"."SourceCheckoutWidgetID" = mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_ConfirmedByUserID
  ON
    "o"."ConfirmedByUserID" = MJUser_ConfirmedByUserID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS __mj_emb_BillToAddressID
  ON
    "o"."BillToAddressID" = __mj_emb_BillToAddressID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS __mj_emb_ShipToAddressID
  ON
    "o"."ShipToAddressID" = __mj_emb_ShipToAddressID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwOrderHeadersGenerated'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderHeadersGenerated', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderHeadersGenerated'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderHeadersGenerated');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwOrderHeadersGenerated'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwOrderHeadersGenerated'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwOrderHeadersGenerated" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderHeadersGenerated', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderHeadersGenerated'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderHeadersGenerated');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;

DO $if_view_exists$
BEGIN
  IF to_regclass('"__mj_bizappsorders"."vwOrderHeaders"') IS NOT NULL THEN
    EXECUTE 'REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderHeaders" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderHeaders" FROM "cdp_Developer"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderHeaders" FROM "cdp_Integration"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderHeaders" FROM "cdp_UI"'';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappsorders"."vwOrderHeaders" TO "cdp_Developer"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappsorders"."vwOrderHeaders" TO "cdp_Integration"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappsorders"."vwOrderHeaders" TO "cdp_UI"'';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."OrderHeader" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = ''__mj_bizappsorders''
          AND vc.relname = ''vwOrderHeaders''
          AND vc.relkind = ''v''
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN (''security_invoker=true'', ''security_invoker=on'', ''security_invoker=1'')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Developer"'';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Integration"'';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_UI"'';
        END IF;
    END IF;
END $$;';
  END IF;
END
$if_view_exists$;


DO $if_view_exists$
BEGIN
  IF to_regclass('"__mj_bizappsorders"."vwOrderHeaders"') IS NOT NULL THEN
    EXECUTE 'SELECT "__mj"."spRebindLayeredOuterView"(''__mj_bizappsorders'', ''vwOrderHeaders'', ''vwOrderHeadersGenerated'');';
  END IF;
END
$if_view_exists$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Headers
-- Item: Permissions for vwOrderHeaders
-- ============================================================
DO $if_view_exists$
BEGIN
  IF to_regclass('"__mj_bizappsorders"."vwOrderHeaders"') IS NOT NULL THEN
    EXECUTE 'REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderHeaders" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderHeaders" FROM "cdp_Developer"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderHeaders" FROM "cdp_Integration"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
        EXECUTE ''REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderHeaders" FROM "cdp_UI"'';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappsorders"."vwOrderHeaders" TO "cdp_Developer"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappsorders"."vwOrderHeaders" TO "cdp_Integration"'';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
        EXECUTE ''GRANT SELECT ON "__mj_bizappsorders"."vwOrderHeaders" TO "cdp_UI"'';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."OrderHeader" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = ''__mj_bizappsorders''
          AND vc.relname = ''vwOrderHeaders''
          AND vc.relkind = ''v''
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN (''security_invoker=true'', ''security_invoker=on'', ''security_invoker=1'')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Developer'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Developer"'';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_Integration'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Integration"'';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = ''cdp_UI'') THEN
            EXECUTE ''GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_UI"'';
        END IF;
    END IF;
END $$;';
  END IF;
END
$if_view_exists$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Headers
-- Item: spCreateOrderHeader
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR OrderHeader
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateOrderHeader"(
    p_id UUID DEFAULT NULL,
    p_ordernumber varchar(40) DEFAULT NULL,
    p_ordertype varchar(20) DEFAULT NULL,
    p_orderdate date DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid UUID DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid UUID DEFAULT NULL,
    p_salesrepuserid_clear boolean DEFAULT false,
    p_salesrepuserid UUID DEFAULT NULL,
    p_billtoaddressid_clear boolean DEFAULT false,
    p_billtoaddressid UUID DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid UUID DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid UUID DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid UUID DEFAULT NULL,
    p_paymenttermstypeid_clear boolean DEFAULT false,
    p_paymenttermstypeid UUID DEFAULT NULL,
    p_totalgross_clear boolean DEFAULT false,
    p_totalgross decimal(18, 2) DEFAULT NULL,
    p_amountpaid decimal(18, 2) DEFAULT NULL,
    p_balance_clear boolean DEFAULT false,
    p_balance decimal(18, 2) DEFAULT NULL,
    p_duedate_clear boolean DEFAULT false,
    p_duedate date DEFAULT NULL,
    p_externaldocumentnumber_clear boolean DEFAULT false,
    p_externaldocumentnumber varchar(80) DEFAULT NULL,
    p_initialpaymenttypeid_clear boolean DEFAULT false,
    p_initialpaymenttypeid UUID DEFAULT NULL,
    p_initialpaymentamount decimal(18, 2) DEFAULT NULL,
    p_initialpaymentdetailid_clear boolean DEFAULT false,
    p_initialpaymentdetailid UUID DEFAULT NULL,
    p_postedat_clear boolean DEFAULT false,
    p_postedat TIMESTAMPTZ DEFAULT NULL,
    p_postedbyuserid_clear boolean DEFAULT false,
    p_postedbyuserid UUID DEFAULT NULL,
    p_reversesorderheaderid_clear boolean DEFAULT false,
    p_reversesorderheaderid UUID DEFAULT NULL,
    p_reversalreason_clear boolean DEFAULT false,
    p_reversalreason TEXT DEFAULT NULL,
    p_requesteddeliverydate_clear boolean DEFAULT false,
    p_requesteddeliverydate date DEFAULT NULL,
    p_approvaltaskid_clear boolean DEFAULT false,
    p_approvaltaskid UUID DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL,
    p_confirmedat_clear boolean DEFAULT false,
    p_confirmedat TIMESTAMPTZ DEFAULT NULL,
    p_origin varchar(50) DEFAULT NULL,
    p_sourcecheckoutwidgetid_clear boolean DEFAULT false,
    p_sourcecheckoutwidgetid UUID DEFAULT NULL,
    p_fulfillmentstatus varchar(20) DEFAULT NULL,
    p_billtoaddresssnapshot_clear boolean DEFAULT false,
    p_billtoaddresssnapshot TEXT DEFAULT NULL,
    p_shiptoaddresssnapshot_clear boolean DEFAULT false,
    p_shiptoaddresssnapshot TEXT DEFAULT NULL,
    p_confirmedbyuserid_clear boolean DEFAULT false,
    p_confirmedbyuserid UUID DEFAULT NULL,
    p_ipcountry_clear boolean DEFAULT false,
    p_ipcountry char(2) DEFAULT NULL,
    p_cardissuingcountry_clear boolean DEFAULT false,
    p_cardissuingcountry char(2) DEFAULT NULL,
    p_initialpaymentreceiveddate_clear boolean DEFAULT false,
    p_initialpaymentreceiveddate date DEFAULT NULL,
    p_expectedpaymentdate_clear boolean DEFAULT false,
    p_expectedpaymentdate date DEFAULT NULL,
    p_expectedpaymentsource_clear boolean DEFAULT false,
    p_expectedpaymentsource varchar(30) DEFAULT NULL,
    p_expectedpaymentnote_clear boolean DEFAULT false,
    p_expectedpaymentnote varchar(500) DEFAULT NULL,
    p_isfreeorder BOOLEAN DEFAULT NULL,
    p_freeorderreason_clear boolean DEFAULT false,
    p_freeorderreason varchar(500) DEFAULT NULL,
    p_giftmessage_clear boolean DEFAULT false,
    p_giftmessage varchar(1000) DEFAULT NULL,
    p_giftcardsignature_clear boolean DEFAULT false,
    p_giftcardsignature varchar(250) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderHeaders" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."OrderHeader"
        (
            "ID",
            "OrderNumber",
                "OrderType",
                "OrderDate",
                "Status",
                "CompanyID",
                "BillToPersonID",
                "BillToOrganizationID",
                "SalesRepUserID",
                "BillToAddressID",
                "ShipToAddressID",
                "ShipToOrganizationID",
                "ShipToPersonID",
                "PaymentTermsTypeID",
                "TotalGross",
                "AmountPaid",
                "Balance",
                "DueDate",
                "ExternalDocumentNumber",
                "InitialPaymentTypeID",
                "InitialPaymentAmount",
                "InitialPaymentDetailID",
                "PostedAt",
                "PostedByUserID",
                "ReversesOrderHeaderID",
                "ReversalReason",
                "RequestedDeliveryDate",
                "ApprovalTaskID",
                "Description",
                "Notes",
                "ConfirmedAt",
                "Origin",
                "SourceCheckoutWidgetID",
                "FulfillmentStatus",
                "BillToAddressSnapshot",
                "ShipToAddressSnapshot",
                "ConfirmedByUserID",
                "IPCountry",
                "CardIssuingCountry",
                "InitialPaymentReceivedDate",
                "ExpectedPaymentDate",
                "ExpectedPaymentSource",
                "ExpectedPaymentNote",
                "IsFreeOrder",
                "FreeOrderReason",
                "GiftMessage",
                "GiftCardSignature"
        )
    VALUES
        (
            v_new_id,
            p_ordernumber,
                COALESCE(p_ordertype, 'Sale'),
                p_orderdate,
                COALESCE(p_status, 'Draft'),
                p_companyid,
                CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE COALESCE(p_billtopersonid, NULL) END,
                CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE COALESCE(p_billtoorganizationid, NULL) END,
                CASE WHEN p_salesrepuserid_clear = true THEN NULL ELSE COALESCE(p_salesrepuserid, NULL) END,
                CASE WHEN p_billtoaddressid_clear = true THEN NULL ELSE COALESCE(p_billtoaddressid, NULL) END,
                CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, NULL) END,
                CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, NULL) END,
                CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, NULL) END,
                CASE WHEN p_paymenttermstypeid_clear = true THEN NULL ELSE COALESCE(p_paymenttermstypeid, NULL) END,
                CASE WHEN p_totalgross_clear = true THEN NULL ELSE COALESCE(p_totalgross, NULL) END,
                COALESCE(p_amountpaid, 0),
                CASE WHEN p_balance_clear = true THEN NULL ELSE COALESCE(p_balance, NULL) END,
                CASE WHEN p_duedate_clear = true THEN NULL ELSE COALESCE(p_duedate, NULL) END,
                CASE WHEN p_externaldocumentnumber_clear = true THEN NULL ELSE COALESCE(p_externaldocumentnumber, NULL) END,
                CASE WHEN p_initialpaymenttypeid_clear = true THEN NULL ELSE COALESCE(p_initialpaymenttypeid, NULL) END,
                COALESCE(p_initialpaymentamount, 0),
                CASE WHEN p_initialpaymentdetailid_clear = true THEN NULL ELSE COALESCE(p_initialpaymentdetailid, NULL) END,
                CASE WHEN p_postedat_clear = true THEN NULL ELSE COALESCE(p_postedat, NULL) END,
                CASE WHEN p_postedbyuserid_clear = true THEN NULL ELSE COALESCE(p_postedbyuserid, NULL) END,
                CASE WHEN p_reversesorderheaderid_clear = true THEN NULL ELSE COALESCE(p_reversesorderheaderid, NULL) END,
                CASE WHEN p_reversalreason_clear = true THEN NULL ELSE COALESCE(p_reversalreason, NULL) END,
                CASE WHEN p_requesteddeliverydate_clear = true THEN NULL ELSE COALESCE(p_requesteddeliverydate, NULL) END,
                CASE WHEN p_approvaltaskid_clear = true THEN NULL ELSE COALESCE(p_approvaltaskid, NULL) END,
                CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, NULL) END,
                CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, NULL) END,
                CASE WHEN p_confirmedat_clear = true THEN NULL ELSE COALESCE(p_confirmedat, NULL) END,
                COALESCE(p_origin, 'Direct'),
                CASE WHEN p_sourcecheckoutwidgetid_clear = true THEN NULL ELSE COALESCE(p_sourcecheckoutwidgetid, NULL) END,
                COALESCE(p_fulfillmentstatus, 'Pending'),
                CASE WHEN p_billtoaddresssnapshot_clear = true THEN NULL ELSE COALESCE(p_billtoaddresssnapshot, NULL) END,
                CASE WHEN p_shiptoaddresssnapshot_clear = true THEN NULL ELSE COALESCE(p_shiptoaddresssnapshot, NULL) END,
                CASE WHEN p_confirmedbyuserid_clear = true THEN NULL ELSE COALESCE(p_confirmedbyuserid, NULL) END,
                CASE WHEN p_ipcountry_clear = true THEN NULL ELSE COALESCE(p_ipcountry, NULL) END,
                CASE WHEN p_cardissuingcountry_clear = true THEN NULL ELSE COALESCE(p_cardissuingcountry, NULL) END,
                CASE WHEN p_initialpaymentreceiveddate_clear = true THEN NULL ELSE COALESCE(p_initialpaymentreceiveddate, NULL) END,
                CASE WHEN p_expectedpaymentdate_clear = true THEN NULL ELSE COALESCE(p_expectedpaymentdate, NULL) END,
                CASE WHEN p_expectedpaymentsource_clear = true THEN NULL ELSE COALESCE(p_expectedpaymentsource, NULL) END,
                CASE WHEN p_expectedpaymentnote_clear = true THEN NULL ELSE COALESCE(p_expectedpaymentnote, NULL) END,
                COALESCE(p_isfreeorder, FALSE),
                CASE WHEN p_freeorderreason_clear = true THEN NULL ELSE COALESCE(p_freeorderreason, NULL) END,
                CASE WHEN p_giftmessage_clear = true THEN NULL ELSE COALESCE(p_giftmessage, NULL) END,
                CASE WHEN p_giftcardsignature_clear = true THEN NULL ELSE COALESCE(p_giftcardsignature, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderHeaders"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateOrderHeader'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderHeader" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderHeader" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderHeader" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderHeader" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Headers
-- Item: spUpdateOrderHeader
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR OrderHeader
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateOrderHeader"(
    p_id UUID,
    p_ordernumber varchar(40) DEFAULT NULL,
    p_ordertype varchar(20) DEFAULT NULL,
    p_orderdate date DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid UUID DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid UUID DEFAULT NULL,
    p_salesrepuserid_clear boolean DEFAULT false,
    p_salesrepuserid UUID DEFAULT NULL,
    p_billtoaddressid_clear boolean DEFAULT false,
    p_billtoaddressid UUID DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid UUID DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid UUID DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid UUID DEFAULT NULL,
    p_paymenttermstypeid_clear boolean DEFAULT false,
    p_paymenttermstypeid UUID DEFAULT NULL,
    p_totalgross_clear boolean DEFAULT false,
    p_totalgross decimal(18, 2) DEFAULT NULL,
    p_amountpaid decimal(18, 2) DEFAULT NULL,
    p_balance_clear boolean DEFAULT false,
    p_balance decimal(18, 2) DEFAULT NULL,
    p_duedate_clear boolean DEFAULT false,
    p_duedate date DEFAULT NULL,
    p_externaldocumentnumber_clear boolean DEFAULT false,
    p_externaldocumentnumber varchar(80) DEFAULT NULL,
    p_initialpaymenttypeid_clear boolean DEFAULT false,
    p_initialpaymenttypeid UUID DEFAULT NULL,
    p_initialpaymentamount decimal(18, 2) DEFAULT NULL,
    p_initialpaymentdetailid_clear boolean DEFAULT false,
    p_initialpaymentdetailid UUID DEFAULT NULL,
    p_postedat_clear boolean DEFAULT false,
    p_postedat TIMESTAMPTZ DEFAULT NULL,
    p_postedbyuserid_clear boolean DEFAULT false,
    p_postedbyuserid UUID DEFAULT NULL,
    p_reversesorderheaderid_clear boolean DEFAULT false,
    p_reversesorderheaderid UUID DEFAULT NULL,
    p_reversalreason_clear boolean DEFAULT false,
    p_reversalreason TEXT DEFAULT NULL,
    p_requesteddeliverydate_clear boolean DEFAULT false,
    p_requesteddeliverydate date DEFAULT NULL,
    p_approvaltaskid_clear boolean DEFAULT false,
    p_approvaltaskid UUID DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL,
    p_confirmedat_clear boolean DEFAULT false,
    p_confirmedat TIMESTAMPTZ DEFAULT NULL,
    p_origin varchar(50) DEFAULT NULL,
    p_sourcecheckoutwidgetid_clear boolean DEFAULT false,
    p_sourcecheckoutwidgetid UUID DEFAULT NULL,
    p_fulfillmentstatus varchar(20) DEFAULT NULL,
    p_billtoaddresssnapshot_clear boolean DEFAULT false,
    p_billtoaddresssnapshot TEXT DEFAULT NULL,
    p_shiptoaddresssnapshot_clear boolean DEFAULT false,
    p_shiptoaddresssnapshot TEXT DEFAULT NULL,
    p_confirmedbyuserid_clear boolean DEFAULT false,
    p_confirmedbyuserid UUID DEFAULT NULL,
    p_ipcountry_clear boolean DEFAULT false,
    p_ipcountry char(2) DEFAULT NULL,
    p_cardissuingcountry_clear boolean DEFAULT false,
    p_cardissuingcountry char(2) DEFAULT NULL,
    p_initialpaymentreceiveddate_clear boolean DEFAULT false,
    p_initialpaymentreceiveddate date DEFAULT NULL,
    p_expectedpaymentdate_clear boolean DEFAULT false,
    p_expectedpaymentdate date DEFAULT NULL,
    p_expectedpaymentsource_clear boolean DEFAULT false,
    p_expectedpaymentsource varchar(30) DEFAULT NULL,
    p_expectedpaymentnote_clear boolean DEFAULT false,
    p_expectedpaymentnote varchar(500) DEFAULT NULL,
    p_isfreeorder BOOLEAN DEFAULT NULL,
    p_freeorderreason_clear boolean DEFAULT false,
    p_freeorderreason varchar(500) DEFAULT NULL,
    p_giftmessage_clear boolean DEFAULT false,
    p_giftmessage varchar(1000) DEFAULT NULL,
    p_giftcardsignature_clear boolean DEFAULT false,
    p_giftcardsignature varchar(250) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderHeaders" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."OrderHeader"
    SET
        "OrderNumber" = COALESCE(p_ordernumber, "OrderNumber"),
        "OrderType" = COALESCE(p_ordertype, "OrderType"),
        "OrderDate" = COALESCE(p_orderdate, "OrderDate"),
        "Status" = COALESCE(p_status, "Status"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "BillToPersonID" = CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE COALESCE(p_billtopersonid, "BillToPersonID") END,
        "BillToOrganizationID" = CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE COALESCE(p_billtoorganizationid, "BillToOrganizationID") END,
        "SalesRepUserID" = CASE WHEN p_salesrepuserid_clear = true THEN NULL ELSE COALESCE(p_salesrepuserid, "SalesRepUserID") END,
        "BillToAddressID" = CASE WHEN p_billtoaddressid_clear = true THEN NULL ELSE COALESCE(p_billtoaddressid, "BillToAddressID") END,
        "ShipToAddressID" = CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, "ShipToAddressID") END,
        "ShipToOrganizationID" = CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, "ShipToOrganizationID") END,
        "ShipToPersonID" = CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, "ShipToPersonID") END,
        "PaymentTermsTypeID" = CASE WHEN p_paymenttermstypeid_clear = true THEN NULL ELSE COALESCE(p_paymenttermstypeid, "PaymentTermsTypeID") END,
        "TotalGross" = CASE WHEN p_totalgross_clear = true THEN NULL ELSE COALESCE(p_totalgross, "TotalGross") END,
        "AmountPaid" = COALESCE(p_amountpaid, "AmountPaid"),
        "Balance" = CASE WHEN p_balance_clear = true THEN NULL ELSE COALESCE(p_balance, "Balance") END,
        "DueDate" = CASE WHEN p_duedate_clear = true THEN NULL ELSE COALESCE(p_duedate, "DueDate") END,
        "ExternalDocumentNumber" = CASE WHEN p_externaldocumentnumber_clear = true THEN NULL ELSE COALESCE(p_externaldocumentnumber, "ExternalDocumentNumber") END,
        "InitialPaymentTypeID" = CASE WHEN p_initialpaymenttypeid_clear = true THEN NULL ELSE COALESCE(p_initialpaymenttypeid, "InitialPaymentTypeID") END,
        "InitialPaymentAmount" = COALESCE(p_initialpaymentamount, "InitialPaymentAmount"),
        "InitialPaymentDetailID" = CASE WHEN p_initialpaymentdetailid_clear = true THEN NULL ELSE COALESCE(p_initialpaymentdetailid, "InitialPaymentDetailID") END,
        "PostedAt" = CASE WHEN p_postedat_clear = true THEN NULL ELSE COALESCE(p_postedat, "PostedAt") END,
        "PostedByUserID" = CASE WHEN p_postedbyuserid_clear = true THEN NULL ELSE COALESCE(p_postedbyuserid, "PostedByUserID") END,
        "ReversesOrderHeaderID" = CASE WHEN p_reversesorderheaderid_clear = true THEN NULL ELSE COALESCE(p_reversesorderheaderid, "ReversesOrderHeaderID") END,
        "ReversalReason" = CASE WHEN p_reversalreason_clear = true THEN NULL ELSE COALESCE(p_reversalreason, "ReversalReason") END,
        "RequestedDeliveryDate" = CASE WHEN p_requesteddeliverydate_clear = true THEN NULL ELSE COALESCE(p_requesteddeliverydate, "RequestedDeliveryDate") END,
        "ApprovalTaskID" = CASE WHEN p_approvaltaskid_clear = true THEN NULL ELSE COALESCE(p_approvaltaskid, "ApprovalTaskID") END,
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "ConfirmedAt" = CASE WHEN p_confirmedat_clear = true THEN NULL ELSE COALESCE(p_confirmedat, "ConfirmedAt") END,
        "Origin" = COALESCE(p_origin, "Origin"),
        "SourceCheckoutWidgetID" = CASE WHEN p_sourcecheckoutwidgetid_clear = true THEN NULL ELSE COALESCE(p_sourcecheckoutwidgetid, "SourceCheckoutWidgetID") END,
        "FulfillmentStatus" = COALESCE(p_fulfillmentstatus, "FulfillmentStatus"),
        "BillToAddressSnapshot" = CASE WHEN p_billtoaddresssnapshot_clear = true THEN NULL ELSE COALESCE(p_billtoaddresssnapshot, "BillToAddressSnapshot") END,
        "ShipToAddressSnapshot" = CASE WHEN p_shiptoaddresssnapshot_clear = true THEN NULL ELSE COALESCE(p_shiptoaddresssnapshot, "ShipToAddressSnapshot") END,
        "ConfirmedByUserID" = CASE WHEN p_confirmedbyuserid_clear = true THEN NULL ELSE COALESCE(p_confirmedbyuserid, "ConfirmedByUserID") END,
        "IPCountry" = CASE WHEN p_ipcountry_clear = true THEN NULL ELSE COALESCE(p_ipcountry, "IPCountry") END,
        "CardIssuingCountry" = CASE WHEN p_cardissuingcountry_clear = true THEN NULL ELSE COALESCE(p_cardissuingcountry, "CardIssuingCountry") END,
        "InitialPaymentReceivedDate" = CASE WHEN p_initialpaymentreceiveddate_clear = true THEN NULL ELSE COALESCE(p_initialpaymentreceiveddate, "InitialPaymentReceivedDate") END,
        "ExpectedPaymentDate" = CASE WHEN p_expectedpaymentdate_clear = true THEN NULL ELSE COALESCE(p_expectedpaymentdate, "ExpectedPaymentDate") END,
        "ExpectedPaymentSource" = CASE WHEN p_expectedpaymentsource_clear = true THEN NULL ELSE COALESCE(p_expectedpaymentsource, "ExpectedPaymentSource") END,
        "ExpectedPaymentNote" = CASE WHEN p_expectedpaymentnote_clear = true THEN NULL ELSE COALESCE(p_expectedpaymentnote, "ExpectedPaymentNote") END,
        "IsFreeOrder" = COALESCE(p_isfreeorder, "IsFreeOrder"),
        "FreeOrderReason" = CASE WHEN p_freeorderreason_clear = true THEN NULL ELSE COALESCE(p_freeorderreason, "FreeOrderReason") END,
        "GiftMessage" = CASE WHEN p_giftmessage_clear = true THEN NULL ELSE COALESCE(p_giftmessage, "GiftMessage") END,
        "GiftCardSignature" = CASE WHEN p_giftcardsignature_clear = true THEN NULL ELSE COALESCE(p_giftcardsignature, "GiftCardSignature") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderHeaders"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateOrderHeader'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderHeader" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderHeader" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderHeader" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "OrderNumber", "OrderType", "OrderDate", "Status", "CompanyID", "BillToPersonID", "BillToOrganizationID", "SalesRepUserID", "BillToAddressID", "ShipToAddressID", "ShipToOrganizationID", "ShipToPersonID", "PaymentTermsTypeID", "TotalGross", "AmountPaid", "Balance", "DueDate", "ExternalDocumentNumber", "InitialPaymentTypeID", "InitialPaymentAmount", "InitialPaymentDetailID", "PostedAt", "PostedByUserID", "ReversesOrderHeaderID", "ReversalReason", "RequestedDeliveryDate", "ApprovalTaskID", "Description", "Notes", "ConfirmedAt", "Origin", "SourceCheckoutWidgetID", "FulfillmentStatus", "BillToAddressSnapshot", "ShipToAddressSnapshot", "ConfirmedByUserID", "IPCountry", "CardIssuingCountry", "InitialPaymentReceivedDate", "ExpectedPaymentDate", "ExpectedPaymentSource", "ExpectedPaymentNote", "IsFreeOrder", "FreeOrderReason", "GiftMessage", "GiftCardSignature") ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderHeader" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "OrderNumber", "OrderType", "OrderDate", "Status", "CompanyID", "BillToPersonID", "BillToOrganizationID", "SalesRepUserID", "BillToAddressID", "ShipToAddressID", "ShipToOrganizationID", "ShipToPersonID", "PaymentTermsTypeID", "TotalGross", "AmountPaid", "Balance", "DueDate", "ExternalDocumentNumber", "InitialPaymentTypeID", "InitialPaymentAmount", "InitialPaymentDetailID", "PostedAt", "PostedByUserID", "ReversesOrderHeaderID", "ReversalReason", "RequestedDeliveryDate", "ApprovalTaskID", "Description", "Notes", "ConfirmedAt", "Origin", "SourceCheckoutWidgetID", "FulfillmentStatus", "BillToAddressSnapshot", "ShipToAddressSnapshot", "ConfirmedByUserID", "IPCountry", "CardIssuingCountry", "InitialPaymentReceivedDate", "ExpectedPaymentDate", "ExpectedPaymentSource", "ExpectedPaymentNote", "IsFreeOrder", "FreeOrderReason", "GiftMessage", "GiftCardSignature") ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderHeader table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_header"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_order_header" ON "__mj_bizappsorders"."OrderHeader";

CREATE TRIGGER "trg_update_order_header"
BEFORE UPDATE ON "__mj_bizappsorders"."OrderHeader"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_header"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Headers
-- Item: spDeleteOrderHeader
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR OrderHeader
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderHeader'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteOrderHeader"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."OrderHeader"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteOrderHeader'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderHeader" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderHeader" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderHeader" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderHeader" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderHeader" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderHeaderID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_order_header_id"
            ON "__mj_bizappsorders"."OrderLine" ("OrderHeaderID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ProductID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_product_id"
            ON "__mj_bizappsorders"."OrderLine" ("ProductID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CompanyID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_company_id"
            ON "__mj_bizappsorders"."OrderLine" ("CompanyID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ProductPriceID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_product_price_id"
            ON "__mj_bizappsorders"."OrderLine" ("ProductPriceID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToAddressID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_ship_to_address_id"
            ON "__mj_bizappsorders"."OrderLine" ("ShipToAddressID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToOrganizationID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_ship_to_organization_id"
            ON "__mj_bizappsorders"."OrderLine" ("ShipToOrganizationID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToPersonID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_ship_to_person_id"
            ON "__mj_bizappsorders"."OrderLine" ("ShipToPersonID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ReversesOrderLineID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_reverses_order_line_id"
            ON "__mj_bizappsorders"."OrderLine" ("ReversesOrderLineID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'SourceBundleProductID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_source_bundle_product_id"
            ON "__mj_bizappsorders"."OrderLine" ("SourceBundleProductID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ParentOrderLineID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_parent_order_line_id"
            ON "__mj_bizappsorders"."OrderLine" ("ParentOrderLineID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'SubscriptionID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_subscription_id"
            ON "__mj_bizappsorders"."OrderLine" ("SubscriptionID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'JournalEntryID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_journal_entry_id"
            ON "__mj_bizappsorders"."OrderLine" ("JournalEntryID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'DimensionID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_dimension_id"
            ON "__mj_bizappsorders"."OrderLine" ("DimensionID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'DimensionValueID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_line_dimension_value_id"
            ON "__mj_bizappsorders"."OrderLine" ("DimensionValueID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: fn_order_line_parent_order_line_id_get_hierarchy_meta
-- ============================================================

------------------------------------------------------------
----- HIERARCHY METADATA FUNCTION FOR: OrderLine.ParentOrderLineID
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_order_line_parent_order_line_id_get_hierarchy_meta"(
    p_record_id UUID,
    p_parent_id UUID
) RETURNS TABLE (
    "RootID" UUID,
    "Depth" INTEGER,
    "Path" TEXT,
    "IsLeaf" BOOLEAN,
    "ChildCount" INTEGER
) AS $$
    WITH RECURSIVE cte_ancestors AS (
        SELECT
            "ID",
            "ParentOrderLineID",
            0 AS depth,
            '/' || "ID"::TEXT || '/' AS path
        FROM
            "__mj_bizappsorders"."OrderLine"
        WHERE
            "ID" = p_record_id

        UNION ALL

        SELECT
            p."ID",
            p."ParentOrderLineID",
            c.depth + 1 AS depth,
            '/' || p."ID"::TEXT || c.path AS path
        FROM
            "__mj_bizappsorders"."OrderLine" p
        INNER JOIN
            cte_ancestors c ON p."ID" = c."ParentOrderLineID"
        WHERE
            c.depth < 100
    )
    SELECT
        a."ID" AS "RootID",
        a.depth::INTEGER AS "Depth",
        a.path::TEXT AS "Path",
        (ch.child_count = 0)::BOOLEAN AS "IsLeaf",
        ch.child_count AS "ChildCount"
    FROM
        cte_ancestors a
    CROSS JOIN LATERAL (
        SELECT COUNT(1)::INTEGER AS child_count
        FROM "__mj_bizappsorders"."OrderLine"
        WHERE "ParentOrderLineID" = p_record_id
    ) ch
    WHERE
        a."ParentOrderLineID" IS NULL OR p_parent_id IS NULL
    ORDER BY
        a.depth DESC
    LIMIT 1;
$$ LANGUAGE sql STABLE;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: fn_order_line_parent_order_line_id_get_descendants
-- ============================================================

------------------------------------------------------------
----- DESCENDANTS FUNCTION FOR: OrderLine.ParentOrderLineID
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_order_line_parent_order_line_id_get_descendants"(
    p_root_id UUID,
    p_max_depth INTEGER DEFAULT NULL
) RETURNS TABLE (
    "ID" UUID,
    "Depth" INTEGER,
    "Path" TEXT,
    "IsLeaf" BOOLEAN,
    "ChildCount" INTEGER
) AS $$
    WITH RECURSIVE cte_descendants AS (
        SELECT
            "ID",
            "ParentOrderLineID",
            0 AS relative_depth,
            '/' || "ID"::TEXT || '/' AS path
        FROM
            "__mj_bizappsorders"."OrderLine"
        WHERE
            "ID" = p_root_id

        UNION ALL

        SELECT
            c."ID",
            c."ParentOrderLineID",
            p.relative_depth + 1 AS relative_depth,
            p.path || c."ID"::TEXT || '/' AS path
        FROM
            "__mj_bizappsorders"."OrderLine" c
        INNER JOIN
            cte_descendants p ON c."ParentOrderLineID" = p."ID"
        WHERE
            (p_max_depth IS NULL OR p.relative_depth < p_max_depth)
            AND p.relative_depth < 100
    )
    SELECT
        d."ID" AS "ID",
        d.relative_depth AS "Depth",
        d.path AS "Path",
        (NOT EXISTS (SELECT 1 FROM "__mj_bizappsorders"."OrderLine" WHERE "ParentOrderLineID" = d."ID"))::BOOLEAN AS "IsLeaf",
        (SELECT COUNT(1)::INTEGER FROM "__mj_bizappsorders"."OrderLine" WHERE "ParentOrderLineID" = d."ID") AS "ChildCount"
    FROM
        cte_descendants d;
$$ LANGUAGE sql STABLE;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: fn_order_line_parent_order_line_id_get_ancestors
-- ============================================================

------------------------------------------------------------
----- ANCESTORS FUNCTION FOR: OrderLine.ParentOrderLineID
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_order_line_parent_order_line_id_get_ancestors"(
    p_record_id UUID
) RETURNS TABLE (
    "ID" UUID,
    "LevelUp" INTEGER,
    "Path" TEXT
) AS $$
    WITH RECURSIVE cte_ancestors AS (
        SELECT
            "ID",
            "ParentOrderLineID",
            0 AS level_up,
            '/' || "ID"::TEXT || '/' AS path
        FROM
            "__mj_bizappsorders"."OrderLine"
        WHERE
            "ID" = p_record_id

        UNION ALL

        SELECT
            p."ID",
            p."ParentOrderLineID",
            c.level_up + 1 AS level_up,
            '/' || p."ID"::TEXT || c.path AS path
        FROM
            "__mj_bizappsorders"."OrderLine" p
        INNER JOIN
            cte_ancestors c ON p."ID" = c."ParentOrderLineID"
        WHERE
            c.level_up < 100
    )
    SELECT
        a."ID" AS "ID",
        a.level_up AS "LevelUp",
        a.path AS "Path"
    FROM
        cte_ancestors a;
$$ LANGUAGE sql STABLE;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: fn_order_line_parent_order_line_id_get_root_id
-- ============================================================

------------------------------------------------------------
----- ROOT ID FUNCTION FOR: OrderLine.ParentOrderLineID
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_order_line_parent_order_line_id_get_root_id"(
    p_record_id UUID,
    p_parent_id UUID
) RETURNS UUID AS $$
    WITH RECURSIVE cte_root_parent AS (
        -- Anchor: Start from p_parent_id if not null, otherwise start from p_record_id
        SELECT
            "ID",
            "ParentOrderLineID",
            "ID" AS root_parent_id,
            0 AS depth
        FROM
            "__mj_bizappsorders"."OrderLine"
        WHERE
            "ID" = COALESCE(p_parent_id, p_record_id)

        UNION ALL

        -- Recursive: Keep going up the hierarchy
        SELECT
            c."ID",
            c."ParentOrderLineID",
            c."ID" AS root_parent_id,
            p.depth + 1 AS depth
        FROM
            "__mj_bizappsorders"."OrderLine" c
        INNER JOIN
            cte_root_parent p ON c."ID" = p."ParentOrderLineID"
        WHERE
            p.depth < 100  -- Prevent infinite loops
    )
    SELECT root_parent_id
    FROM cte_root_parent
    WHERE "ParentOrderLineID" IS NULL
    ORDER BY root_parent_id
    LIMIT 1;
$$ LANGUAGE sql STABLE;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: vwOrderLines
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Lines
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  OrderLine
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwOrderLines"
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID."OrderNumber" AS "OrderHeader",
    mjBizAppsOrdersProduct_ProductID."Name" AS "Product",
    MJCompany_CompanyID."Name" AS "Company",
    mjBizAppsOrdersProductPrice_ProductPriceID."Name" AS "ProductPrice",
    mjBizAppsCommonOrganization_ShipToOrganizationID."Name" AS "ShipToOrganization",
    mjBizAppsCommonPerson_ShipToPersonID."DisplayName" AS "ShipToPerson",
    mjBizAppsOrdersProduct_SourceBundleProductID."Name" AS "SourceBundleProduct",
    mjBizAppsOrdersSubscription_SubscriptionID."SubscriptionNumber" AS "Subscription",
    mjBizAppsAccountingJournalEntry_JournalEntryID."EntryNumber" AS "JournalEntry",
    mjBizAppsAccountingDimension_DimensionID."Name" AS "Dimension",
    mjBizAppsAccountingDimensionValue_DimensionValueID."Name" AS "DimensionValue",
    hier_ParentOrderLineID."RootID" AS "RootParentOrderLineID",
    hier_ParentOrderLineID."Depth" AS "ParentOrderLineIDDepth",
    hier_ParentOrderLineID."Path" AS "ParentOrderLineIDPath",
    hier_ParentOrderLineID."IsLeaf" AS "ParentOrderLineIDIsLeaf",
    hier_ParentOrderLineID."ChildCount" AS "ParentOrderLineIDChildCount"
FROM
    "__mj_bizappsorders"."OrderLine" AS o
LEFT OUTER JOIN
    "__mj_bizappsorders"."OrderHeader" AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    "o"."OrderHeaderID" = mjBizAppsOrdersOrderHeader_OrderHeaderID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."Product" AS mjBizAppsOrdersProduct_ProductID
  ON
    "o"."ProductID" = mjBizAppsOrdersProduct_ProductID."ID"
LEFT OUTER JOIN
    "__mj"."Company" AS MJCompany_CompanyID
  ON
    "o"."CompanyID" = MJCompany_CompanyID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."ProductPrice" AS mjBizAppsOrdersProductPrice_ProductPriceID
  ON
    "o"."ProductPriceID" = mjBizAppsOrdersProductPrice_ProductPriceID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Organization" AS mjBizAppsCommonOrganization_ShipToOrganizationID
  ON
    "o"."ShipToOrganizationID" = mjBizAppsCommonOrganization_ShipToOrganizationID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Person" AS mjBizAppsCommonPerson_ShipToPersonID
  ON
    "o"."ShipToPersonID" = mjBizAppsCommonPerson_ShipToPersonID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."Product" AS mjBizAppsOrdersProduct_SourceBundleProductID
  ON
    "o"."SourceBundleProductID" = mjBizAppsOrdersProduct_SourceBundleProductID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."Subscription" AS mjBizAppsOrdersSubscription_SubscriptionID
  ON
    "o"."SubscriptionID" = mjBizAppsOrdersSubscription_SubscriptionID."ID"
LEFT OUTER JOIN
    "__mj_bizappsaccounting"."JournalEntry" AS mjBizAppsAccountingJournalEntry_JournalEntryID
  ON
    "o"."JournalEntryID" = mjBizAppsAccountingJournalEntry_JournalEntryID."ID"
LEFT OUTER JOIN
    "__mj_bizappsaccounting"."Dimension" AS mjBizAppsAccountingDimension_DimensionID
  ON
    "o"."DimensionID" = mjBizAppsAccountingDimension_DimensionID."ID"
LEFT OUTER JOIN
    "__mj_bizappsaccounting"."DimensionValue" AS mjBizAppsAccountingDimensionValue_DimensionValueID
  ON
    "o"."DimensionValueID" = mjBizAppsAccountingDimensionValue_DimensionValueID."ID"

LEFT JOIN LATERAL "__mj_bizappsorders"."fn_order_line_parent_order_line_id_get_hierarchy_meta"(o."ID", o."ParentOrderLineID") AS hier_ParentOrderLineID ON true
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwOrderLines'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderLines', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderLines'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderLines');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwOrderLines'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwOrderLines'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwOrderLines" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderLines', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderLines'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderLines');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderLines" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderLines" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderLines" FROM "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderLines" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderLines" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderLines" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderLines" TO "cdp_UI"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."OrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwOrderLines'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Integration"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_UI"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: spCreateOrderLine
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR OrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateOrderLine"(
    p_id UUID DEFAULT NULL,
    p_orderheaderid UUID DEFAULT NULL,
    p_productid UUID DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_linenumber int DEFAULT NULL,
    p_quantity decimal(18, 4) DEFAULT NULL,
    p_unitprice decimal(19, 4) DEFAULT NULL,
    p_productpriceid_clear boolean DEFAULT false,
    p_productpriceid UUID DEFAULT NULL,
    p_discountpct decimal(7, 4) DEFAULT NULL,
    p_discountamount decimal(19, 4) DEFAULT NULL,
    p_linetotalnet_clear boolean DEFAULT false,
    p_linetotalnet decimal(18, 2) DEFAULT NULL,
    p_chargeamount decimal(18, 2) DEFAULT NULL,
    p_linetax decimal(18, 2) DEFAULT NULL,
    p_linetotalgross_clear boolean DEFAULT false,
    p_linetotalgross decimal(18, 2) DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid UUID DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid UUID DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid UUID DEFAULT NULL,
    p_renewssubscriptionid_clear boolean DEFAULT false,
    p_renewssubscriptionid UUID DEFAULT NULL,
    p_serviceperiodstart_clear boolean DEFAULT false,
    p_serviceperiodstart date DEFAULT NULL,
    p_serviceperiodend_clear boolean DEFAULT false,
    p_serviceperiodend date DEFAULT NULL,
    p_fulfillmentstatus_clear boolean DEFAULT false,
    p_fulfillmentstatus varchar(20) DEFAULT NULL,
    p_reversesorderlineid_clear boolean DEFAULT false,
    p_reversesorderlineid UUID DEFAULT NULL,
    p_sourcebundleproductid_clear boolean DEFAULT false,
    p_sourcebundleproductid UUID DEFAULT NULL,
    p_parentorderlineid_clear boolean DEFAULT false,
    p_parentorderlineid UUID DEFAULT NULL,
    p_isrollupparent BOOLEAN DEFAULT NULL,
    p_isquantityoverridden BOOLEAN DEFAULT NULL,
    p_subscriptionid_clear boolean DEFAULT false,
    p_subscriptionid UUID DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description varchar(500) DEFAULT NULL,
    p_journalentryid_clear boolean DEFAULT false,
    p_journalentryid UUID DEFAULT NULL,
    p_priceoverridden BOOLEAN DEFAULT NULL,
    p_priceoverridereason_clear boolean DEFAULT false,
    p_priceoverridereason TEXT DEFAULT NULL,
    p_dimensionid_clear boolean DEFAULT false,
    p_dimensionid UUID DEFAULT NULL,
    p_dimensionvalueid_clear boolean DEFAULT false,
    p_dimensionvalueid UUID DEFAULT NULL,
    p_billedtodate decimal(18, 2) DEFAULT NULL,
    p_recognizedtodate decimal(18, 2) DEFAULT NULL,
    p_shiptoaddresssnapshot_clear boolean DEFAULT false,
    p_shiptoaddresssnapshot TEXT DEFAULT NULL,
    p_subscriptionaction_clear boolean DEFAULT false,
    p_subscriptionaction varchar(20) DEFAULT NULL,
    p_acknowledgescoverageoverlap BOOLEAN DEFAULT NULL,
    p_extendedamount_clear boolean DEFAULT false,
    p_extendedamount decimal(18, 2) DEFAULT NULL,
    p_coverageoverlapreason_clear boolean DEFAULT false,
    p_coverageoverlapreason varchar(1000) DEFAULT NULL,
    p_schedulereduction_clear boolean DEFAULT false,
    p_schedulereduction decimal(18, 2) DEFAULT NULL,
    p_creditmemoamount_clear boolean DEFAULT false,
    p_creditmemoamount decimal(18, 2) DEFAULT NULL,
    p_invoicetext_clear boolean DEFAULT false,
    p_invoicetext varchar(500) DEFAULT NULL,
    p_giftmessage_clear boolean DEFAULT false,
    p_giftmessage varchar(1000) DEFAULT NULL,
    p_giftcardsignature_clear boolean DEFAULT false,
    p_giftcardsignature varchar(250) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderLines" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."OrderLine"
        (
            "ID",
            "OrderHeaderID",
                "ProductID",
                "CompanyID",
                "LineNumber",
                "Quantity",
                "UnitPrice",
                "ProductPriceID",
                "DiscountPct",
                "DiscountAmount",
                "LineTotalNet",
                "ChargeAmount",
                "LineTax",
                "LineTotalGross",
                "ShipToAddressID",
                "ShipToOrganizationID",
                "ShipToPersonID",
                "RenewsSubscriptionID",
                "ServicePeriodStart",
                "ServicePeriodEnd",
                "FulfillmentStatus",
                "ReversesOrderLineID",
                "SourceBundleProductID",
                "ParentOrderLineID",
                "IsRollupParent",
                "IsQuantityOverridden",
                "SubscriptionID",
                "Description",
                "JournalEntryID",
                "PriceOverridden",
                "PriceOverrideReason",
                "DimensionID",
                "DimensionValueID",
                "BilledToDate",
                "RecognizedToDate",
                "ShipToAddressSnapshot",
                "SubscriptionAction",
                "AcknowledgesCoverageOverlap",
                "ExtendedAmount",
                "CoverageOverlapReason",
                "ScheduleReduction",
                "CreditMemoAmount",
                "InvoiceText",
                "GiftMessage",
                "GiftCardSignature"
        )
    VALUES
        (
            v_new_id,
            p_orderheaderid,
                p_productid,
                p_companyid,
                p_linenumber,
                p_quantity,
                p_unitprice,
                CASE WHEN p_productpriceid_clear = true THEN NULL ELSE COALESCE(p_productpriceid, NULL) END,
                COALESCE(p_discountpct, 0),
                COALESCE(p_discountamount, 0),
                CASE WHEN p_linetotalnet_clear = true THEN NULL ELSE COALESCE(p_linetotalnet, NULL) END,
                COALESCE(p_chargeamount, 0),
                COALESCE(p_linetax, 0),
                CASE WHEN p_linetotalgross_clear = true THEN NULL ELSE COALESCE(p_linetotalgross, NULL) END,
                CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, NULL) END,
                CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, NULL) END,
                CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, NULL) END,
                CASE WHEN p_renewssubscriptionid_clear = true THEN NULL ELSE COALESCE(p_renewssubscriptionid, NULL) END,
                CASE WHEN p_serviceperiodstart_clear = true THEN NULL ELSE COALESCE(p_serviceperiodstart, NULL) END,
                CASE WHEN p_serviceperiodend_clear = true THEN NULL ELSE COALESCE(p_serviceperiodend, NULL) END,
                CASE WHEN p_fulfillmentstatus_clear = true THEN NULL ELSE COALESCE(p_fulfillmentstatus, NULL) END,
                CASE WHEN p_reversesorderlineid_clear = true THEN NULL ELSE COALESCE(p_reversesorderlineid, NULL) END,
                CASE WHEN p_sourcebundleproductid_clear = true THEN NULL ELSE COALESCE(p_sourcebundleproductid, NULL) END,
                CASE WHEN p_parentorderlineid_clear = true THEN NULL ELSE COALESCE(p_parentorderlineid, NULL) END,
                COALESCE(p_isrollupparent, FALSE),
                COALESCE(p_isquantityoverridden, FALSE),
                CASE WHEN p_subscriptionid_clear = true THEN NULL ELSE COALESCE(p_subscriptionid, NULL) END,
                CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, NULL) END,
                CASE WHEN p_journalentryid_clear = true THEN NULL ELSE COALESCE(p_journalentryid, NULL) END,
                COALESCE(p_priceoverridden, FALSE),
                CASE WHEN p_priceoverridereason_clear = true THEN NULL ELSE COALESCE(p_priceoverridereason, NULL) END,
                CASE WHEN p_dimensionid_clear = true THEN NULL ELSE COALESCE(p_dimensionid, NULL) END,
                CASE WHEN p_dimensionvalueid_clear = true THEN NULL ELSE COALESCE(p_dimensionvalueid, NULL) END,
                COALESCE(p_billedtodate, 0),
                COALESCE(p_recognizedtodate, 0),
                CASE WHEN p_shiptoaddresssnapshot_clear = true THEN NULL ELSE COALESCE(p_shiptoaddresssnapshot, NULL) END,
                CASE WHEN p_subscriptionaction_clear = true THEN NULL ELSE COALESCE(p_subscriptionaction, NULL) END,
                COALESCE(p_acknowledgescoverageoverlap, FALSE),
                CASE WHEN p_extendedamount_clear = true THEN NULL ELSE COALESCE(p_extendedamount, NULL) END,
                CASE WHEN p_coverageoverlapreason_clear = true THEN NULL ELSE COALESCE(p_coverageoverlapreason, NULL) END,
                CASE WHEN p_schedulereduction_clear = true THEN NULL ELSE COALESCE(p_schedulereduction, NULL) END,
                CASE WHEN p_creditmemoamount_clear = true THEN NULL ELSE COALESCE(p_creditmemoamount, NULL) END,
                CASE WHEN p_invoicetext_clear = true THEN NULL ELSE COALESCE(p_invoicetext, NULL) END,
                CASE WHEN p_giftmessage_clear = true THEN NULL ELSE COALESCE(p_giftmessage, NULL) END,
                CASE WHEN p_giftcardsignature_clear = true THEN NULL ELSE COALESCE(p_giftcardsignature, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderLines"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: spUpdateOrderLine
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR OrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateOrderLine"(
    p_id UUID,
    p_orderheaderid UUID DEFAULT NULL,
    p_productid UUID DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_linenumber int DEFAULT NULL,
    p_quantity decimal(18, 4) DEFAULT NULL,
    p_unitprice decimal(19, 4) DEFAULT NULL,
    p_productpriceid_clear boolean DEFAULT false,
    p_productpriceid UUID DEFAULT NULL,
    p_discountpct decimal(7, 4) DEFAULT NULL,
    p_discountamount decimal(19, 4) DEFAULT NULL,
    p_linetotalnet_clear boolean DEFAULT false,
    p_linetotalnet decimal(18, 2) DEFAULT NULL,
    p_chargeamount decimal(18, 2) DEFAULT NULL,
    p_linetax decimal(18, 2) DEFAULT NULL,
    p_linetotalgross_clear boolean DEFAULT false,
    p_linetotalgross decimal(18, 2) DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid UUID DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid UUID DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid UUID DEFAULT NULL,
    p_renewssubscriptionid_clear boolean DEFAULT false,
    p_renewssubscriptionid UUID DEFAULT NULL,
    p_serviceperiodstart_clear boolean DEFAULT false,
    p_serviceperiodstart date DEFAULT NULL,
    p_serviceperiodend_clear boolean DEFAULT false,
    p_serviceperiodend date DEFAULT NULL,
    p_fulfillmentstatus_clear boolean DEFAULT false,
    p_fulfillmentstatus varchar(20) DEFAULT NULL,
    p_reversesorderlineid_clear boolean DEFAULT false,
    p_reversesorderlineid UUID DEFAULT NULL,
    p_sourcebundleproductid_clear boolean DEFAULT false,
    p_sourcebundleproductid UUID DEFAULT NULL,
    p_parentorderlineid_clear boolean DEFAULT false,
    p_parentorderlineid UUID DEFAULT NULL,
    p_isrollupparent BOOLEAN DEFAULT NULL,
    p_isquantityoverridden BOOLEAN DEFAULT NULL,
    p_subscriptionid_clear boolean DEFAULT false,
    p_subscriptionid UUID DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description varchar(500) DEFAULT NULL,
    p_journalentryid_clear boolean DEFAULT false,
    p_journalentryid UUID DEFAULT NULL,
    p_priceoverridden BOOLEAN DEFAULT NULL,
    p_priceoverridereason_clear boolean DEFAULT false,
    p_priceoverridereason TEXT DEFAULT NULL,
    p_dimensionid_clear boolean DEFAULT false,
    p_dimensionid UUID DEFAULT NULL,
    p_dimensionvalueid_clear boolean DEFAULT false,
    p_dimensionvalueid UUID DEFAULT NULL,
    p_billedtodate decimal(18, 2) DEFAULT NULL,
    p_recognizedtodate decimal(18, 2) DEFAULT NULL,
    p_shiptoaddresssnapshot_clear boolean DEFAULT false,
    p_shiptoaddresssnapshot TEXT DEFAULT NULL,
    p_subscriptionaction_clear boolean DEFAULT false,
    p_subscriptionaction varchar(20) DEFAULT NULL,
    p_acknowledgescoverageoverlap BOOLEAN DEFAULT NULL,
    p_extendedamount_clear boolean DEFAULT false,
    p_extendedamount decimal(18, 2) DEFAULT NULL,
    p_coverageoverlapreason_clear boolean DEFAULT false,
    p_coverageoverlapreason varchar(1000) DEFAULT NULL,
    p_schedulereduction_clear boolean DEFAULT false,
    p_schedulereduction decimal(18, 2) DEFAULT NULL,
    p_creditmemoamount_clear boolean DEFAULT false,
    p_creditmemoamount decimal(18, 2) DEFAULT NULL,
    p_invoicetext_clear boolean DEFAULT false,
    p_invoicetext varchar(500) DEFAULT NULL,
    p_giftmessage_clear boolean DEFAULT false,
    p_giftmessage varchar(1000) DEFAULT NULL,
    p_giftcardsignature_clear boolean DEFAULT false,
    p_giftcardsignature varchar(250) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderLines" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."OrderLine"
    SET
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "ProductID" = COALESCE(p_productid, "ProductID"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "LineNumber" = COALESCE(p_linenumber, "LineNumber"),
        "Quantity" = COALESCE(p_quantity, "Quantity"),
        "UnitPrice" = COALESCE(p_unitprice, "UnitPrice"),
        "ProductPriceID" = CASE WHEN p_productpriceid_clear = true THEN NULL ELSE COALESCE(p_productpriceid, "ProductPriceID") END,
        "DiscountPct" = COALESCE(p_discountpct, "DiscountPct"),
        "DiscountAmount" = COALESCE(p_discountamount, "DiscountAmount"),
        "LineTotalNet" = CASE WHEN p_linetotalnet_clear = true THEN NULL ELSE COALESCE(p_linetotalnet, "LineTotalNet") END,
        "ChargeAmount" = COALESCE(p_chargeamount, "ChargeAmount"),
        "LineTax" = COALESCE(p_linetax, "LineTax"),
        "LineTotalGross" = CASE WHEN p_linetotalgross_clear = true THEN NULL ELSE COALESCE(p_linetotalgross, "LineTotalGross") END,
        "ShipToAddressID" = CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, "ShipToAddressID") END,
        "ShipToOrganizationID" = CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, "ShipToOrganizationID") END,
        "ShipToPersonID" = CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, "ShipToPersonID") END,
        "RenewsSubscriptionID" = CASE WHEN p_renewssubscriptionid_clear = true THEN NULL ELSE COALESCE(p_renewssubscriptionid, "RenewsSubscriptionID") END,
        "ServicePeriodStart" = CASE WHEN p_serviceperiodstart_clear = true THEN NULL ELSE COALESCE(p_serviceperiodstart, "ServicePeriodStart") END,
        "ServicePeriodEnd" = CASE WHEN p_serviceperiodend_clear = true THEN NULL ELSE COALESCE(p_serviceperiodend, "ServicePeriodEnd") END,
        "FulfillmentStatus" = CASE WHEN p_fulfillmentstatus_clear = true THEN NULL ELSE COALESCE(p_fulfillmentstatus, "FulfillmentStatus") END,
        "ReversesOrderLineID" = CASE WHEN p_reversesorderlineid_clear = true THEN NULL ELSE COALESCE(p_reversesorderlineid, "ReversesOrderLineID") END,
        "SourceBundleProductID" = CASE WHEN p_sourcebundleproductid_clear = true THEN NULL ELSE COALESCE(p_sourcebundleproductid, "SourceBundleProductID") END,
        "ParentOrderLineID" = CASE WHEN p_parentorderlineid_clear = true THEN NULL ELSE COALESCE(p_parentorderlineid, "ParentOrderLineID") END,
        "IsRollupParent" = COALESCE(p_isrollupparent, "IsRollupParent"),
        "IsQuantityOverridden" = COALESCE(p_isquantityoverridden, "IsQuantityOverridden"),
        "SubscriptionID" = CASE WHEN p_subscriptionid_clear = true THEN NULL ELSE COALESCE(p_subscriptionid, "SubscriptionID") END,
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "JournalEntryID" = CASE WHEN p_journalentryid_clear = true THEN NULL ELSE COALESCE(p_journalentryid, "JournalEntryID") END,
        "PriceOverridden" = COALESCE(p_priceoverridden, "PriceOverridden"),
        "PriceOverrideReason" = CASE WHEN p_priceoverridereason_clear = true THEN NULL ELSE COALESCE(p_priceoverridereason, "PriceOverrideReason") END,
        "DimensionID" = CASE WHEN p_dimensionid_clear = true THEN NULL ELSE COALESCE(p_dimensionid, "DimensionID") END,
        "DimensionValueID" = CASE WHEN p_dimensionvalueid_clear = true THEN NULL ELSE COALESCE(p_dimensionvalueid, "DimensionValueID") END,
        "BilledToDate" = COALESCE(p_billedtodate, "BilledToDate"),
        "RecognizedToDate" = COALESCE(p_recognizedtodate, "RecognizedToDate"),
        "ShipToAddressSnapshot" = CASE WHEN p_shiptoaddresssnapshot_clear = true THEN NULL ELSE COALESCE(p_shiptoaddresssnapshot, "ShipToAddressSnapshot") END,
        "SubscriptionAction" = CASE WHEN p_subscriptionaction_clear = true THEN NULL ELSE COALESCE(p_subscriptionaction, "SubscriptionAction") END,
        "AcknowledgesCoverageOverlap" = COALESCE(p_acknowledgescoverageoverlap, "AcknowledgesCoverageOverlap"),
        "ExtendedAmount" = CASE WHEN p_extendedamount_clear = true THEN NULL ELSE COALESCE(p_extendedamount, "ExtendedAmount") END,
        "CoverageOverlapReason" = CASE WHEN p_coverageoverlapreason_clear = true THEN NULL ELSE COALESCE(p_coverageoverlapreason, "CoverageOverlapReason") END,
        "ScheduleReduction" = CASE WHEN p_schedulereduction_clear = true THEN NULL ELSE COALESCE(p_schedulereduction, "ScheduleReduction") END,
        "CreditMemoAmount" = CASE WHEN p_creditmemoamount_clear = true THEN NULL ELSE COALESCE(p_creditmemoamount, "CreditMemoAmount") END,
        "InvoiceText" = CASE WHEN p_invoicetext_clear = true THEN NULL ELSE COALESCE(p_invoicetext, "InvoiceText") END,
        "GiftMessage" = CASE WHEN p_giftmessage_clear = true THEN NULL ELSE COALESCE(p_giftmessage, "GiftMessage") END,
        "GiftCardSignature" = CASE WHEN p_giftcardsignature_clear = true THEN NULL ELSE COALESCE(p_giftcardsignature, "GiftCardSignature") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderLines"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "OrderHeaderID", "ProductID", "CompanyID", "LineNumber", "Quantity", "UnitPrice", "ProductPriceID", "DiscountPct", "DiscountAmount", "LineTotalNet", "ChargeAmount", "LineTax", "LineTotalGross", "ShipToAddressID", "ShipToOrganizationID", "ShipToPersonID", "RenewsSubscriptionID", "ServicePeriodStart", "ServicePeriodEnd", "FulfillmentStatus", "ReversesOrderLineID", "SourceBundleProductID", "ParentOrderLineID", "IsRollupParent", "IsQuantityOverridden", "SubscriptionID", "Description", "JournalEntryID", "PriceOverridden", "PriceOverrideReason", "DimensionID", "DimensionValueID", "BilledToDate", "RecognizedToDate", "ShipToAddressSnapshot", "SubscriptionAction", "AcknowledgesCoverageOverlap", "ExtendedAmount", "CoverageOverlapReason", "ScheduleReduction", "CreditMemoAmount", "InvoiceText", "GiftMessage", "GiftCardSignature") ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "OrderHeaderID", "ProductID", "CompanyID", "LineNumber", "Quantity", "UnitPrice", "ProductPriceID", "DiscountPct", "DiscountAmount", "LineTotalNet", "ChargeAmount", "LineTax", "LineTotalGross", "ShipToAddressID", "ShipToOrganizationID", "ShipToPersonID", "RenewsSubscriptionID", "ServicePeriodStart", "ServicePeriodEnd", "FulfillmentStatus", "ReversesOrderLineID", "SourceBundleProductID", "ParentOrderLineID", "IsRollupParent", "IsQuantityOverridden", "SubscriptionID", "Description", "JournalEntryID", "PriceOverridden", "PriceOverrideReason", "DimensionID", "DimensionValueID", "BilledToDate", "RecognizedToDate", "ShipToAddressSnapshot", "SubscriptionAction", "AcknowledgesCoverageOverlap", "ExtendedAmount", "CoverageOverlapReason", "ScheduleReduction", "CreditMemoAmount", "InvoiceText", "GiftMessage", "GiftCardSignature") ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderLine table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_line"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_order_line" ON "__mj_bizappsorders"."OrderLine";

CREATE TRIGGER "trg_update_order_line"
BEFORE UPDATE ON "__mj_bizappsorders"."OrderLine"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_line"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Lines
-- Item: spDeleteOrderLine
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR OrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteOrderLine"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."OrderLine"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderLine" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipmentEvent'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderShipmentID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_event_order_shipment_id"
            ON "__mj_bizappsorders"."OrderShipmentEvent" ("OrderShipmentID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipmentEvent'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipmentEventTypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_event_shipment_event_type_id"
            ON "__mj_bizappsorders"."OrderShipmentEvent" ("ShipmentEventTypeID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipmentEvent'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'RecordedByUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_event_recorded_by_user_id"
            ON "__mj_bizappsorders"."OrderShipmentEvent" ("RecordedByUserID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: vwOrderShipmentEvents
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Shipment Events
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  OrderShipmentEvent
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwOrderShipmentEvents"
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderShipment_OrderShipmentID."TrackingNumber" AS "OrderShipment",
    mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID."Name" AS "ShipmentEventType",
    MJUser_RecordedByUserID."Name" AS "RecordedByUser"
FROM
    "__mj_bizappsorders"."OrderShipmentEvent" AS o
LEFT OUTER JOIN
    "__mj_bizappsorders"."OrderShipment" AS mjBizAppsOrdersOrderShipment_OrderShipmentID
  ON
    "o"."OrderShipmentID" = mjBizAppsOrdersOrderShipment_OrderShipmentID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."ShipmentEventType" AS mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID
  ON
    "o"."ShipmentEventTypeID" = mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_RecordedByUserID
  ON
    "o"."RecordedByUserID" = MJUser_RecordedByUserID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwOrderShipmentEvents'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderShipmentEvents', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderShipmentEvents'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderShipmentEvents');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwOrderShipmentEvents'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwOrderShipmentEvents'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwOrderShipmentEvents" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderShipmentEvents', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderShipmentEvents'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderShipmentEvents');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipmentEvents" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipmentEvents" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipmentEvents" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipmentEvents" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipmentEvents" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipmentEvents" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipmentEvents" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwOrderShipmentEvents'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: spCreateOrderShipmentEvent
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR OrderShipmentEvent
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderShipmentEvent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateOrderShipmentEvent"(
    p_id UUID DEFAULT NULL,
    p_ordershipmentid UUID DEFAULT NULL,
    p_shipmenteventtypeid UUID DEFAULT NULL,
    p_eventat TIMESTAMPTZ DEFAULT NULL,
    p_receivedat TIMESTAMPTZ DEFAULT NULL,
    p_source varchar(20) DEFAULT NULL,
    p_carriereventkey varchar(200) DEFAULT NULL,
    p_carriereventcode_clear boolean DEFAULT false,
    p_carriereventcode varchar(60) DEFAULT NULL,
    p_carrierdescription_clear boolean DEFAULT false,
    p_carrierdescription varchar(500) DEFAULT NULL,
    p_locationcity_clear boolean DEFAULT false,
    p_locationcity varchar(100) DEFAULT NULL,
    p_locationstateprovince_clear boolean DEFAULT false,
    p_locationstateprovince varchar(100) DEFAULT NULL,
    p_locationpostalcode_clear boolean DEFAULT false,
    p_locationpostalcode varchar(20) DEFAULT NULL,
    p_locationcountry_clear boolean DEFAULT false,
    p_locationcountry varchar(2) DEFAULT NULL,
    p_signedby_clear boolean DEFAULT false,
    p_signedby varchar(200) DEFAULT NULL,
    p_rawpayloadjson_clear boolean DEFAULT false,
    p_rawpayloadjson TEXT DEFAULT NULL,
    p_recordedbyuserid_clear boolean DEFAULT false,
    p_recordedbyuserid UUID DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderShipmentEvents" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."OrderShipmentEvent"
        (
            "ID",
            "OrderShipmentID",
                "ShipmentEventTypeID",
                "EventAt",
                "ReceivedAt",
                "Source",
                "CarrierEventKey",
                "CarrierEventCode",
                "CarrierDescription",
                "LocationCity",
                "LocationStateProvince",
                "LocationPostalCode",
                "LocationCountry",
                "SignedBy",
                "RawPayloadJSON",
                "RecordedByUserID"
        )
    VALUES
        (
            v_new_id,
            p_ordershipmentid,
                p_shipmenteventtypeid,
                p_eventat,
                COALESCE(p_receivedat, NOW()),
                p_source,
                p_carriereventkey,
                CASE WHEN p_carriereventcode_clear = true THEN NULL ELSE COALESCE(p_carriereventcode, NULL) END,
                CASE WHEN p_carrierdescription_clear = true THEN NULL ELSE COALESCE(p_carrierdescription, NULL) END,
                CASE WHEN p_locationcity_clear = true THEN NULL ELSE COALESCE(p_locationcity, NULL) END,
                CASE WHEN p_locationstateprovince_clear = true THEN NULL ELSE COALESCE(p_locationstateprovince, NULL) END,
                CASE WHEN p_locationpostalcode_clear = true THEN NULL ELSE COALESCE(p_locationpostalcode, NULL) END,
                CASE WHEN p_locationcountry_clear = true THEN NULL ELSE COALESCE(p_locationcountry, NULL) END,
                CASE WHEN p_signedby_clear = true THEN NULL ELSE COALESCE(p_signedby, NULL) END,
                CASE WHEN p_rawpayloadjson_clear = true THEN NULL ELSE COALESCE(p_rawpayloadjson, NULL) END,
                CASE WHEN p_recordedbyuserid_clear = true THEN NULL ELSE COALESCE(p_recordedbyuserid, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderShipmentEvents"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateOrderShipmentEvent'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderShipmentEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderShipmentEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: spUpdateOrderShipmentEvent
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR OrderShipmentEvent
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderShipmentEvent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateOrderShipmentEvent"(
    p_id UUID,
    p_ordershipmentid UUID DEFAULT NULL,
    p_shipmenteventtypeid UUID DEFAULT NULL,
    p_eventat TIMESTAMPTZ DEFAULT NULL,
    p_receivedat TIMESTAMPTZ DEFAULT NULL,
    p_source varchar(20) DEFAULT NULL,
    p_carriereventkey varchar(200) DEFAULT NULL,
    p_carriereventcode_clear boolean DEFAULT false,
    p_carriereventcode varchar(60) DEFAULT NULL,
    p_carrierdescription_clear boolean DEFAULT false,
    p_carrierdescription varchar(500) DEFAULT NULL,
    p_locationcity_clear boolean DEFAULT false,
    p_locationcity varchar(100) DEFAULT NULL,
    p_locationstateprovince_clear boolean DEFAULT false,
    p_locationstateprovince varchar(100) DEFAULT NULL,
    p_locationpostalcode_clear boolean DEFAULT false,
    p_locationpostalcode varchar(20) DEFAULT NULL,
    p_locationcountry_clear boolean DEFAULT false,
    p_locationcountry varchar(2) DEFAULT NULL,
    p_signedby_clear boolean DEFAULT false,
    p_signedby varchar(200) DEFAULT NULL,
    p_rawpayloadjson_clear boolean DEFAULT false,
    p_rawpayloadjson TEXT DEFAULT NULL,
    p_recordedbyuserid_clear boolean DEFAULT false,
    p_recordedbyuserid UUID DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderShipmentEvents" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."OrderShipmentEvent"
    SET
        "OrderShipmentID" = COALESCE(p_ordershipmentid, "OrderShipmentID"),
        "ShipmentEventTypeID" = COALESCE(p_shipmenteventtypeid, "ShipmentEventTypeID"),
        "EventAt" = COALESCE(p_eventat, "EventAt"),
        "ReceivedAt" = COALESCE(p_receivedat, "ReceivedAt"),
        "Source" = COALESCE(p_source, "Source"),
        "CarrierEventKey" = COALESCE(p_carriereventkey, "CarrierEventKey"),
        "CarrierEventCode" = CASE WHEN p_carriereventcode_clear = true THEN NULL ELSE COALESCE(p_carriereventcode, "CarrierEventCode") END,
        "CarrierDescription" = CASE WHEN p_carrierdescription_clear = true THEN NULL ELSE COALESCE(p_carrierdescription, "CarrierDescription") END,
        "LocationCity" = CASE WHEN p_locationcity_clear = true THEN NULL ELSE COALESCE(p_locationcity, "LocationCity") END,
        "LocationStateProvince" = CASE WHEN p_locationstateprovince_clear = true THEN NULL ELSE COALESCE(p_locationstateprovince, "LocationStateProvince") END,
        "LocationPostalCode" = CASE WHEN p_locationpostalcode_clear = true THEN NULL ELSE COALESCE(p_locationpostalcode, "LocationPostalCode") END,
        "LocationCountry" = CASE WHEN p_locationcountry_clear = true THEN NULL ELSE COALESCE(p_locationcountry, "LocationCountry") END,
        "SignedBy" = CASE WHEN p_signedby_clear = true THEN NULL ELSE COALESCE(p_signedby, "SignedBy") END,
        "RawPayloadJSON" = CASE WHEN p_rawpayloadjson_clear = true THEN NULL ELSE COALESCE(p_rawpayloadjson, "RawPayloadJSON") END,
        "RecordedByUserID" = CASE WHEN p_recordedbyuserid_clear = true THEN NULL ELSE COALESCE(p_recordedbyuserid, "RecordedByUserID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderShipmentEvents"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateOrderShipmentEvent'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderShipmentEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "OrderShipmentID", "ShipmentEventTypeID", "EventAt", "ReceivedAt", "Source", "CarrierEventKey", "CarrierEventCode", "CarrierDescription", "LocationCity", "LocationStateProvince", "LocationPostalCode", "LocationCountry", "SignedBy", "RawPayloadJSON", "RecordedByUserID") ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderShipmentEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "OrderShipmentID", "ShipmentEventTypeID", "EventAt", "ReceivedAt", "Source", "CarrierEventKey", "CarrierEventCode", "CarrierDescription", "LocationCity", "LocationStateProvince", "LocationPostalCode", "LocationCountry", "SignedBy", "RawPayloadJSON", "RecordedByUserID") ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderShipmentEvent table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_shipment_event"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_order_shipment_event" ON "__mj_bizappsorders"."OrderShipmentEvent";

CREATE TRIGGER "trg_update_order_shipment_event"
BEFORE UPDATE ON "__mj_bizappsorders"."OrderShipmentEvent"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_shipment_event"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: spDeleteOrderShipmentEvent
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR OrderShipmentEvent
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderShipmentEvent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteOrderShipmentEvent"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."OrderShipmentEvent"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteOrderShipmentEvent'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderShipmentEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderShipmentEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipmentEvent" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipmentLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderShipmentID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_line_order_shipment_id"
            ON "__mj_bizappsorders"."OrderShipmentLine" ("OrderShipmentID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipmentLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderLineID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_line_order_line_id"
            ON "__mj_bizappsorders"."OrderShipmentLine" ("OrderLineID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: vwOrderShipmentLines
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Shipment Lines
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  OrderShipmentLine
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwOrderShipmentLines"
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderShipment_OrderShipmentID."TrackingNumber" AS "OrderShipment"
FROM
    "__mj_bizappsorders"."OrderShipmentLine" AS o
LEFT OUTER JOIN
    "__mj_bizappsorders"."OrderShipment" AS mjBizAppsOrdersOrderShipment_OrderShipmentID
  ON
    "o"."OrderShipmentID" = mjBizAppsOrdersOrderShipment_OrderShipmentID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwOrderShipmentLines'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderShipmentLines', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderShipmentLines'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderShipmentLines');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwOrderShipmentLines'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwOrderShipmentLines'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwOrderShipmentLines" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderShipmentLines', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderShipmentLines'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderShipmentLines');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipmentLines" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipmentLines" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipmentLines" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipmentLines" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipmentLines" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipmentLines" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipmentLines" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."OrderShipmentLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwOrderShipmentLines'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: spCreateOrderShipmentLine
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR OrderShipmentLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderShipmentLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateOrderShipmentLine"(
    p_id UUID DEFAULT NULL,
    p_ordershipmentid UUID DEFAULT NULL,
    p_orderlineid UUID DEFAULT NULL,
    p_quantity decimal(18, 4) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderShipmentLines" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."OrderShipmentLine"
        (
            "ID",
            "OrderShipmentID",
                "OrderLineID",
                "Quantity"
        )
    VALUES
        (
            v_new_id,
            p_ordershipmentid,
                p_orderlineid,
                p_quantity
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderShipmentLines"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateOrderShipmentLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderShipmentLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderShipmentLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderShipmentLine" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderShipmentLine" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: spUpdateOrderShipmentLine
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR OrderShipmentLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderShipmentLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateOrderShipmentLine"(
    p_id UUID,
    p_ordershipmentid UUID DEFAULT NULL,
    p_orderlineid UUID DEFAULT NULL,
    p_quantity decimal(18, 4) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderShipmentLines" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."OrderShipmentLine"
    SET
        "OrderShipmentID" = COALESCE(p_ordershipmentid, "OrderShipmentID"),
        "OrderLineID" = COALESCE(p_orderlineid, "OrderLineID"),
        "Quantity" = COALESCE(p_quantity, "Quantity"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderShipmentLines"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateOrderShipmentLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderShipmentLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderShipmentLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderShipmentLine" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "OrderShipmentID", "OrderLineID", "Quantity") ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderShipmentLine" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "OrderShipmentID", "OrderLineID", "Quantity") ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderShipmentLine table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_shipment_line"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_order_shipment_line" ON "__mj_bizappsorders"."OrderShipmentLine";

CREATE TRIGGER "trg_update_order_shipment_line"
BEFORE UPDATE ON "__mj_bizappsorders"."OrderShipmentLine"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_shipment_line"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: spDeleteOrderShipmentLine
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR OrderShipmentLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderShipmentLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteOrderShipmentLine"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."OrderShipmentLine"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteOrderShipmentLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderShipmentLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderShipmentLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderShipmentLine" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderShipmentLine" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipmentLine" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipments
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderHeaderID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_order_header_id"
            ON "__mj_bizappsorders"."OrderShipment" ("OrderHeaderID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShippingProviderAccountID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_shipping_provider_account_id"
            ON "__mj_bizappsorders"."OrderShipment" ("ShippingProviderAccountID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'LabelFileID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_label_file_id"
            ON "__mj_bizappsorders"."OrderShipment" ("LabelFileID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'PackingSlipFileID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_packing_slip_file_id"
            ON "__mj_bizappsorders"."OrderShipment" ("PackingSlipFileID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToAddressID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_ship_to_address_id"
            ON "__mj_bizappsorders"."OrderShipment" ("ShipToAddressID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToPersonID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_ship_to_person_id"
            ON "__mj_bizappsorders"."OrderShipment" ("ShipToPersonID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OrderShipment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToOrganizationID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_order_shipment_ship_to_organization_id"
            ON "__mj_bizappsorders"."OrderShipment" ("ShipToOrganizationID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipments
-- Item: vwOrderShipments
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Shipments
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  OrderShipment
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwOrderShipments"
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID."OrderNumber" AS "OrderHeader",
    mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID."Name" AS "ShippingProviderAccount",
    MJFile_LabelFileID."Name" AS "LabelFile",
    MJFile_PackingSlipFileID."Name" AS "PackingSlipFile",
    mjBizAppsCommonAddress_ShipToAddressID."DisplayName" AS "ShipToAddress",
    mjBizAppsCommonPerson_ShipToPersonID."DisplayName" AS "ShipToPerson",
    mjBizAppsCommonOrganization_ShipToOrganizationID."Name" AS "ShipToOrganization"
FROM
    "__mj_bizappsorders"."OrderShipment" AS o
LEFT OUTER JOIN
    "__mj_bizappsorders"."OrderHeader" AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    "o"."OrderHeaderID" = mjBizAppsOrdersOrderHeader_OrderHeaderID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."ShippingProviderAccount" AS mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID
  ON
    "o"."ShippingProviderAccountID" = mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID."ID"
LEFT OUTER JOIN
    "__mj"."File" AS MJFile_LabelFileID
  ON
    "o"."LabelFileID" = MJFile_LabelFileID."ID"
LEFT OUTER JOIN
    "__mj"."File" AS MJFile_PackingSlipFileID
  ON
    "o"."PackingSlipFileID" = MJFile_PackingSlipFileID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS mjBizAppsCommonAddress_ShipToAddressID
  ON
    "o"."ShipToAddressID" = mjBizAppsCommonAddress_ShipToAddressID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Person" AS mjBizAppsCommonPerson_ShipToPersonID
  ON
    "o"."ShipToPersonID" = mjBizAppsCommonPerson_ShipToPersonID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Organization" AS mjBizAppsCommonOrganization_ShipToOrganizationID
  ON
    "o"."ShipToOrganizationID" = mjBizAppsCommonOrganization_ShipToOrganizationID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwOrderShipments'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderShipments', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderShipments'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderShipments');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwOrderShipments'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwOrderShipments'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwOrderShipments" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOrderShipments', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOrderShipments'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOrderShipments');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipments" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipments" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipments" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOrderShipments" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipments" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipments" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOrderShipments" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."OrderShipment" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwOrderShipments'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipments
-- Item: spCreateOrderShipment
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR OrderShipment
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOrderShipment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateOrderShipment"(
    p_id UUID DEFAULT NULL,
    p_orderheaderid UUID DEFAULT NULL,
    p_shippingprovideraccountid UUID DEFAULT NULL,
    p_carriercode_clear boolean DEFAULT false,
    p_carriercode varchar(40) DEFAULT NULL,
    p_packagesequence int DEFAULT NULL,
    p_servicelevel_clear boolean DEFAULT false,
    p_servicelevel varchar(60) DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_idempotencykey varchar(100) DEFAULT NULL,
    p_labelattempt int DEFAULT NULL,
    p_trackingnumber_clear boolean DEFAULT false,
    p_trackingnumber varchar(60) DEFAULT NULL,
    p_mastertrackingnumber_clear boolean DEFAULT false,
    p_mastertrackingnumber varchar(60) DEFAULT NULL,
    p_carriershipmentref_clear boolean DEFAULT false,
    p_carriershipmentref varchar(100) DEFAULT NULL,
    p_labelformat_clear boolean DEFAULT false,
    p_labelformat varchar(10) DEFAULT NULL,
    p_labelurl_clear boolean DEFAULT false,
    p_labelurl varchar(1000) DEFAULT NULL,
    p_labelfileid_clear boolean DEFAULT false,
    p_labelfileid UUID DEFAULT NULL,
    p_packingslipfileid_clear boolean DEFAULT false,
    p_packingslipfileid UUID DEFAULT NULL,
    p_weightvalue_clear boolean DEFAULT false,
    p_weightvalue decimal(10, 3) DEFAULT NULL,
    p_weightunit_clear boolean DEFAULT false,
    p_weightunit varchar(4) DEFAULT NULL,
    p_dimensionsjson_clear boolean DEFAULT false,
    p_dimensionsjson TEXT DEFAULT NULL,
    p_carrierchargeamount_clear boolean DEFAULT false,
    p_carrierchargeamount decimal(18, 2) DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid UUID DEFAULT NULL,
    p_shiptoaddresssnapshot TEXT DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid UUID DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid UUID DEFAULT NULL,
    p_labelcreatedat_clear boolean DEFAULT false,
    p_labelcreatedat TIMESTAMPTZ DEFAULT NULL,
    p_carrieracceptedat_clear boolean DEFAULT false,
    p_carrieracceptedat TIMESTAMPTZ DEFAULT NULL,
    p_shippedat_clear boolean DEFAULT false,
    p_shippedat TIMESTAMPTZ DEFAULT NULL,
    p_estimateddeliveryat_clear boolean DEFAULT false,
    p_estimateddeliveryat TIMESTAMPTZ DEFAULT NULL,
    p_deliveredat_clear boolean DEFAULT false,
    p_deliveredat TIMESTAMPTZ DEFAULT NULL,
    p_signedby_clear boolean DEFAULT false,
    p_signedby varchar(200) DEFAULT NULL,
    p_cancelledat_clear boolean DEFAULT false,
    p_cancelledat TIMESTAMPTZ DEFAULT NULL,
    p_cancelreason_clear boolean DEFAULT false,
    p_cancelreason varchar(500) DEFAULT NULL,
    p_attempts int DEFAULT NULL,
    p_nextattemptat_clear boolean DEFAULT false,
    p_nextattemptat TIMESTAMPTZ DEFAULT NULL,
    p_leaseuntil_clear boolean DEFAULT false,
    p_leaseuntil TIMESTAMPTZ DEFAULT NULL,
    p_lastattemptat_clear boolean DEFAULT false,
    p_lastattemptat TIMESTAMPTZ DEFAULT NULL,
    p_lasterrorcode_clear boolean DEFAULT false,
    p_lasterrorcode varchar(60) DEFAULT NULL,
    p_lasterror_clear boolean DEFAULT false,
    p_lasterror varchar(2000) DEFAULT NULL,
    p_lasttrackedat_clear boolean DEFAULT false,
    p_lasttrackedat TIMESTAMPTZ DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderShipments" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."OrderShipment"
        (
            "ID",
            "OrderHeaderID",
                "ShippingProviderAccountID",
                "CarrierCode",
                "PackageSequence",
                "ServiceLevel",
                "Status",
                "IdempotencyKey",
                "LabelAttempt",
                "TrackingNumber",
                "MasterTrackingNumber",
                "CarrierShipmentRef",
                "LabelFormat",
                "LabelURL",
                "LabelFileID",
                "PackingSlipFileID",
                "WeightValue",
                "WeightUnit",
                "DimensionsJSON",
                "CarrierChargeAmount",
                "ShipToAddressID",
                "ShipToAddressSnapshot",
                "ShipToPersonID",
                "ShipToOrganizationID",
                "LabelCreatedAt",
                "CarrierAcceptedAt",
                "ShippedAt",
                "EstimatedDeliveryAt",
                "DeliveredAt",
                "SignedBy",
                "CancelledAt",
                "CancelReason",
                "Attempts",
                "NextAttemptAt",
                "LeaseUntil",
                "LastAttemptAt",
                "LastErrorCode",
                "LastError",
                "LastTrackedAt",
                "Notes"
        )
    VALUES
        (
            v_new_id,
            p_orderheaderid,
                p_shippingprovideraccountid,
                CASE WHEN p_carriercode_clear = true THEN NULL ELSE COALESCE(p_carriercode, NULL) END,
                p_packagesequence,
                CASE WHEN p_servicelevel_clear = true THEN NULL ELSE COALESCE(p_servicelevel, NULL) END,
                COALESCE(p_status, 'Pending'),
                p_idempotencykey,
                COALESCE(p_labelattempt, 0),
                CASE WHEN p_trackingnumber_clear = true THEN NULL ELSE COALESCE(p_trackingnumber, NULL) END,
                CASE WHEN p_mastertrackingnumber_clear = true THEN NULL ELSE COALESCE(p_mastertrackingnumber, NULL) END,
                CASE WHEN p_carriershipmentref_clear = true THEN NULL ELSE COALESCE(p_carriershipmentref, NULL) END,
                CASE WHEN p_labelformat_clear = true THEN NULL ELSE COALESCE(p_labelformat, NULL) END,
                CASE WHEN p_labelurl_clear = true THEN NULL ELSE COALESCE(p_labelurl, NULL) END,
                CASE WHEN p_labelfileid_clear = true THEN NULL ELSE COALESCE(p_labelfileid, NULL) END,
                CASE WHEN p_packingslipfileid_clear = true THEN NULL ELSE COALESCE(p_packingslipfileid, NULL) END,
                CASE WHEN p_weightvalue_clear = true THEN NULL ELSE COALESCE(p_weightvalue, NULL) END,
                CASE WHEN p_weightunit_clear = true THEN NULL ELSE COALESCE(p_weightunit, NULL) END,
                CASE WHEN p_dimensionsjson_clear = true THEN NULL ELSE COALESCE(p_dimensionsjson, NULL) END,
                CASE WHEN p_carrierchargeamount_clear = true THEN NULL ELSE COALESCE(p_carrierchargeamount, NULL) END,
                CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, NULL) END,
                p_shiptoaddresssnapshot,
                CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, NULL) END,
                CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, NULL) END,
                CASE WHEN p_labelcreatedat_clear = true THEN NULL ELSE COALESCE(p_labelcreatedat, NULL) END,
                CASE WHEN p_carrieracceptedat_clear = true THEN NULL ELSE COALESCE(p_carrieracceptedat, NULL) END,
                CASE WHEN p_shippedat_clear = true THEN NULL ELSE COALESCE(p_shippedat, NULL) END,
                CASE WHEN p_estimateddeliveryat_clear = true THEN NULL ELSE COALESCE(p_estimateddeliveryat, NULL) END,
                CASE WHEN p_deliveredat_clear = true THEN NULL ELSE COALESCE(p_deliveredat, NULL) END,
                CASE WHEN p_signedby_clear = true THEN NULL ELSE COALESCE(p_signedby, NULL) END,
                CASE WHEN p_cancelledat_clear = true THEN NULL ELSE COALESCE(p_cancelledat, NULL) END,
                CASE WHEN p_cancelreason_clear = true THEN NULL ELSE COALESCE(p_cancelreason, NULL) END,
                COALESCE(p_attempts, 0),
                CASE WHEN p_nextattemptat_clear = true THEN NULL ELSE COALESCE(p_nextattemptat, NULL) END,
                CASE WHEN p_leaseuntil_clear = true THEN NULL ELSE COALESCE(p_leaseuntil, NULL) END,
                CASE WHEN p_lastattemptat_clear = true THEN NULL ELSE COALESCE(p_lastattemptat, NULL) END,
                CASE WHEN p_lasterrorcode_clear = true THEN NULL ELSE COALESCE(p_lasterrorcode, NULL) END,
                CASE WHEN p_lasterror_clear = true THEN NULL ELSE COALESCE(p_lasterror, NULL) END,
                CASE WHEN p_lasttrackedat_clear = true THEN NULL ELSE COALESCE(p_lasttrackedat, NULL) END,
                CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderShipments"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateOrderShipment'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderShipment" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."OrderShipment" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderShipment" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOrderShipment" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipments
-- Item: spUpdateOrderShipment
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR OrderShipment
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOrderShipment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateOrderShipment"(
    p_id UUID,
    p_orderheaderid UUID DEFAULT NULL,
    p_shippingprovideraccountid UUID DEFAULT NULL,
    p_carriercode_clear boolean DEFAULT false,
    p_carriercode varchar(40) DEFAULT NULL,
    p_packagesequence int DEFAULT NULL,
    p_servicelevel_clear boolean DEFAULT false,
    p_servicelevel varchar(60) DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_idempotencykey varchar(100) DEFAULT NULL,
    p_labelattempt int DEFAULT NULL,
    p_trackingnumber_clear boolean DEFAULT false,
    p_trackingnumber varchar(60) DEFAULT NULL,
    p_mastertrackingnumber_clear boolean DEFAULT false,
    p_mastertrackingnumber varchar(60) DEFAULT NULL,
    p_carriershipmentref_clear boolean DEFAULT false,
    p_carriershipmentref varchar(100) DEFAULT NULL,
    p_labelformat_clear boolean DEFAULT false,
    p_labelformat varchar(10) DEFAULT NULL,
    p_labelurl_clear boolean DEFAULT false,
    p_labelurl varchar(1000) DEFAULT NULL,
    p_labelfileid_clear boolean DEFAULT false,
    p_labelfileid UUID DEFAULT NULL,
    p_packingslipfileid_clear boolean DEFAULT false,
    p_packingslipfileid UUID DEFAULT NULL,
    p_weightvalue_clear boolean DEFAULT false,
    p_weightvalue decimal(10, 3) DEFAULT NULL,
    p_weightunit_clear boolean DEFAULT false,
    p_weightunit varchar(4) DEFAULT NULL,
    p_dimensionsjson_clear boolean DEFAULT false,
    p_dimensionsjson TEXT DEFAULT NULL,
    p_carrierchargeamount_clear boolean DEFAULT false,
    p_carrierchargeamount decimal(18, 2) DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid UUID DEFAULT NULL,
    p_shiptoaddresssnapshot TEXT DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid UUID DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid UUID DEFAULT NULL,
    p_labelcreatedat_clear boolean DEFAULT false,
    p_labelcreatedat TIMESTAMPTZ DEFAULT NULL,
    p_carrieracceptedat_clear boolean DEFAULT false,
    p_carrieracceptedat TIMESTAMPTZ DEFAULT NULL,
    p_shippedat_clear boolean DEFAULT false,
    p_shippedat TIMESTAMPTZ DEFAULT NULL,
    p_estimateddeliveryat_clear boolean DEFAULT false,
    p_estimateddeliveryat TIMESTAMPTZ DEFAULT NULL,
    p_deliveredat_clear boolean DEFAULT false,
    p_deliveredat TIMESTAMPTZ DEFAULT NULL,
    p_signedby_clear boolean DEFAULT false,
    p_signedby varchar(200) DEFAULT NULL,
    p_cancelledat_clear boolean DEFAULT false,
    p_cancelledat TIMESTAMPTZ DEFAULT NULL,
    p_cancelreason_clear boolean DEFAULT false,
    p_cancelreason varchar(500) DEFAULT NULL,
    p_attempts int DEFAULT NULL,
    p_nextattemptat_clear boolean DEFAULT false,
    p_nextattemptat TIMESTAMPTZ DEFAULT NULL,
    p_leaseuntil_clear boolean DEFAULT false,
    p_leaseuntil TIMESTAMPTZ DEFAULT NULL,
    p_lastattemptat_clear boolean DEFAULT false,
    p_lastattemptat TIMESTAMPTZ DEFAULT NULL,
    p_lasterrorcode_clear boolean DEFAULT false,
    p_lasterrorcode varchar(60) DEFAULT NULL,
    p_lasterror_clear boolean DEFAULT false,
    p_lasterror varchar(2000) DEFAULT NULL,
    p_lasttrackedat_clear boolean DEFAULT false,
    p_lasttrackedat TIMESTAMPTZ DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwOrderShipments" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."OrderShipment"
    SET
        "OrderHeaderID" = COALESCE(p_orderheaderid, "OrderHeaderID"),
        "ShippingProviderAccountID" = COALESCE(p_shippingprovideraccountid, "ShippingProviderAccountID"),
        "CarrierCode" = CASE WHEN p_carriercode_clear = true THEN NULL ELSE COALESCE(p_carriercode, "CarrierCode") END,
        "PackageSequence" = COALESCE(p_packagesequence, "PackageSequence"),
        "ServiceLevel" = CASE WHEN p_servicelevel_clear = true THEN NULL ELSE COALESCE(p_servicelevel, "ServiceLevel") END,
        "Status" = COALESCE(p_status, "Status"),
        "IdempotencyKey" = COALESCE(p_idempotencykey, "IdempotencyKey"),
        "LabelAttempt" = COALESCE(p_labelattempt, "LabelAttempt"),
        "TrackingNumber" = CASE WHEN p_trackingnumber_clear = true THEN NULL ELSE COALESCE(p_trackingnumber, "TrackingNumber") END,
        "MasterTrackingNumber" = CASE WHEN p_mastertrackingnumber_clear = true THEN NULL ELSE COALESCE(p_mastertrackingnumber, "MasterTrackingNumber") END,
        "CarrierShipmentRef" = CASE WHEN p_carriershipmentref_clear = true THEN NULL ELSE COALESCE(p_carriershipmentref, "CarrierShipmentRef") END,
        "LabelFormat" = CASE WHEN p_labelformat_clear = true THEN NULL ELSE COALESCE(p_labelformat, "LabelFormat") END,
        "LabelURL" = CASE WHEN p_labelurl_clear = true THEN NULL ELSE COALESCE(p_labelurl, "LabelURL") END,
        "LabelFileID" = CASE WHEN p_labelfileid_clear = true THEN NULL ELSE COALESCE(p_labelfileid, "LabelFileID") END,
        "PackingSlipFileID" = CASE WHEN p_packingslipfileid_clear = true THEN NULL ELSE COALESCE(p_packingslipfileid, "PackingSlipFileID") END,
        "WeightValue" = CASE WHEN p_weightvalue_clear = true THEN NULL ELSE COALESCE(p_weightvalue, "WeightValue") END,
        "WeightUnit" = CASE WHEN p_weightunit_clear = true THEN NULL ELSE COALESCE(p_weightunit, "WeightUnit") END,
        "DimensionsJSON" = CASE WHEN p_dimensionsjson_clear = true THEN NULL ELSE COALESCE(p_dimensionsjson, "DimensionsJSON") END,
        "CarrierChargeAmount" = CASE WHEN p_carrierchargeamount_clear = true THEN NULL ELSE COALESCE(p_carrierchargeamount, "CarrierChargeAmount") END,
        "ShipToAddressID" = CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, "ShipToAddressID") END,
        "ShipToAddressSnapshot" = COALESCE(p_shiptoaddresssnapshot, "ShipToAddressSnapshot"),
        "ShipToPersonID" = CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, "ShipToPersonID") END,
        "ShipToOrganizationID" = CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, "ShipToOrganizationID") END,
        "LabelCreatedAt" = CASE WHEN p_labelcreatedat_clear = true THEN NULL ELSE COALESCE(p_labelcreatedat, "LabelCreatedAt") END,
        "CarrierAcceptedAt" = CASE WHEN p_carrieracceptedat_clear = true THEN NULL ELSE COALESCE(p_carrieracceptedat, "CarrierAcceptedAt") END,
        "ShippedAt" = CASE WHEN p_shippedat_clear = true THEN NULL ELSE COALESCE(p_shippedat, "ShippedAt") END,
        "EstimatedDeliveryAt" = CASE WHEN p_estimateddeliveryat_clear = true THEN NULL ELSE COALESCE(p_estimateddeliveryat, "EstimatedDeliveryAt") END,
        "DeliveredAt" = CASE WHEN p_deliveredat_clear = true THEN NULL ELSE COALESCE(p_deliveredat, "DeliveredAt") END,
        "SignedBy" = CASE WHEN p_signedby_clear = true THEN NULL ELSE COALESCE(p_signedby, "SignedBy") END,
        "CancelledAt" = CASE WHEN p_cancelledat_clear = true THEN NULL ELSE COALESCE(p_cancelledat, "CancelledAt") END,
        "CancelReason" = CASE WHEN p_cancelreason_clear = true THEN NULL ELSE COALESCE(p_cancelreason, "CancelReason") END,
        "Attempts" = COALESCE(p_attempts, "Attempts"),
        "NextAttemptAt" = CASE WHEN p_nextattemptat_clear = true THEN NULL ELSE COALESCE(p_nextattemptat, "NextAttemptAt") END,
        "LeaseUntil" = CASE WHEN p_leaseuntil_clear = true THEN NULL ELSE COALESCE(p_leaseuntil, "LeaseUntil") END,
        "LastAttemptAt" = CASE WHEN p_lastattemptat_clear = true THEN NULL ELSE COALESCE(p_lastattemptat, "LastAttemptAt") END,
        "LastErrorCode" = CASE WHEN p_lasterrorcode_clear = true THEN NULL ELSE COALESCE(p_lasterrorcode, "LastErrorCode") END,
        "LastError" = CASE WHEN p_lasterror_clear = true THEN NULL ELSE COALESCE(p_lasterror, "LastError") END,
        "LastTrackedAt" = CASE WHEN p_lasttrackedat_clear = true THEN NULL ELSE COALESCE(p_lasttrackedat, "LastTrackedAt") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwOrderShipments"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateOrderShipment'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderShipment" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OrderShipment" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderShipment" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "OrderHeaderID", "ShippingProviderAccountID", "CarrierCode", "PackageSequence", "ServiceLevel", "Status", "IdempotencyKey", "LabelAttempt", "TrackingNumber", "MasterTrackingNumber", "CarrierShipmentRef", "LabelFormat", "LabelURL", "LabelFileID", "PackingSlipFileID", "WeightValue", "WeightUnit", "DimensionsJSON", "CarrierChargeAmount", "ShipToAddressID", "ShipToAddressSnapshot", "ShipToPersonID", "ShipToOrganizationID", "LabelCreatedAt", "CarrierAcceptedAt", "ShippedAt", "EstimatedDeliveryAt", "DeliveredAt", "SignedBy", "CancelledAt", "CancelReason", "Attempts", "NextAttemptAt", "LeaseUntil", "LastAttemptAt", "LastErrorCode", "LastError", "LastTrackedAt", "Notes") ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOrderShipment" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "OrderHeaderID", "ShippingProviderAccountID", "CarrierCode", "PackageSequence", "ServiceLevel", "Status", "IdempotencyKey", "LabelAttempt", "TrackingNumber", "MasterTrackingNumber", "CarrierShipmentRef", "LabelFormat", "LabelURL", "LabelFileID", "PackingSlipFileID", "WeightValue", "WeightUnit", "DimensionsJSON", "CarrierChargeAmount", "ShipToAddressID", "ShipToAddressSnapshot", "ShipToPersonID", "ShipToOrganizationID", "LabelCreatedAt", "CarrierAcceptedAt", "ShippedAt", "EstimatedDeliveryAt", "DeliveredAt", "SignedBy", "CancelledAt", "CancelReason", "Attempts", "NextAttemptAt", "LeaseUntil", "LastAttemptAt", "LastErrorCode", "LastError", "LastTrackedAt", "Notes") ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderShipment table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_shipment"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_order_shipment" ON "__mj_bizappsorders"."OrderShipment";

CREATE TRIGGER "trg_update_order_shipment"
BEFORE UPDATE ON "__mj_bizappsorders"."OrderShipment"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_order_shipment"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Order Shipments
-- Item: spDeleteOrderShipment
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR OrderShipment
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOrderShipment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteOrderShipment"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."OrderShipment"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteOrderShipment'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderShipment" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."OrderShipment" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderShipment" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOrderShipment" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OrderShipment" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Outbound Events
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OutboundEvent'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderHeaderID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_outbound_event_order_header_id"
            ON "__mj_bizappsorders"."OutboundEvent" ("OrderHeaderID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OutboundEvent'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'EntitlementGrantID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_outbound_event_entitlement_grant_id"
            ON "__mj_bizappsorders"."OutboundEvent" ("EntitlementGrantID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'OutboundEvent'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderShipmentID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_outbound_event_order_shipment_id"
            ON "__mj_bizappsorders"."OutboundEvent" ("OrderShipmentID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Outbound Events
-- Item: vwOutboundEvents
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Outbound Events
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  OutboundEvent
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwOutboundEvents"
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID."OrderNumber" AS "OrderHeader",
    mjBizAppsOrdersOrderShipment_OrderShipmentID."TrackingNumber" AS "OrderShipment"
FROM
    "__mj_bizappsorders"."OutboundEvent" AS o
LEFT OUTER JOIN
    "__mj_bizappsorders"."OrderHeader" AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    "o"."OrderHeaderID" = mjBizAppsOrdersOrderHeader_OrderHeaderID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."OrderShipment" AS mjBizAppsOrdersOrderShipment_OrderShipmentID
  ON
    "o"."OrderShipmentID" = mjBizAppsOrdersOrderShipment_OrderShipmentID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwOutboundEvents'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOutboundEvents', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOutboundEvents'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOutboundEvents');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwOutboundEvents'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwOutboundEvents'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwOutboundEvents" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwOutboundEvents', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwOutboundEvents'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwOutboundEvents');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOutboundEvents" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOutboundEvents" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOutboundEvents" FROM "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwOutboundEvents" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOutboundEvents" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOutboundEvents" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwOutboundEvents" TO "cdp_UI"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."OutboundEvent" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwOutboundEvents'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Integration"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_UI"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spCreateOutboundEvent
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR OutboundEvent
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateOutboundEvent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateOutboundEvent"(
    p_id UUID DEFAULT NULL,
    p_eventtype varchar(40) DEFAULT NULL,
    p_orderheaderid_clear boolean DEFAULT false,
    p_orderheaderid UUID DEFAULT NULL,
    p_entitlementgrantid_clear boolean DEFAULT false,
    p_entitlementgrantid UUID DEFAULT NULL,
    p_payloadjson TEXT DEFAULT NULL,
    p_occurredat TIMESTAMPTZ DEFAULT NULL,
    p_ordershipmentid_clear boolean DEFAULT false,
    p_ordershipmentid UUID DEFAULT NULL
) RETURNS TABLE("ID" UUID, "__mj_CreatedAt" TIMESTAMPTZ, "__mj_UpdatedAt" TIMESTAMPTZ) AS $$
#variable_conflict use_column
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."OutboundEvent"
        (
            "ID",
            "EventType",
                "OrderHeaderID",
                "EntitlementGrantID",
                "PayloadJSON",
                "OccurredAt",
                "OrderShipmentID"
        )
    VALUES
        (
            v_new_id,
            p_eventtype,
                CASE WHEN p_orderheaderid_clear = true THEN NULL ELSE COALESCE(p_orderheaderid, NULL) END,
                CASE WHEN p_entitlementgrantid_clear = true THEN NULL ELSE COALESCE(p_entitlementgrantid, NULL) END,
                p_payloadjson,
                COALESCE(p_occurredat, NOW()),
                CASE WHEN p_ordershipmentid_clear = true THEN NULL ELSE COALESCE(p_ordershipmentid, NULL) END
        )
    ;

    RETURN QUERY
    SELECT "ID", "__mj_CreatedAt", "__mj_UpdatedAt" FROM "__mj_bizappsorders"."OutboundEvent"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateOutboundEvent'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."OutboundEvent" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."OutboundEvent" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOutboundEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "__mj_CreatedAt", "__mj_UpdatedAt") ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateOutboundEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "__mj_CreatedAt", "__mj_UpdatedAt") ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spUpdateOutboundEvent
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR OutboundEvent
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateOutboundEvent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateOutboundEvent"(
    p_id UUID,
    p_eventtype varchar(40) DEFAULT NULL,
    p_orderheaderid_clear boolean DEFAULT false,
    p_orderheaderid UUID DEFAULT NULL,
    p_entitlementgrantid_clear boolean DEFAULT false,
    p_entitlementgrantid UUID DEFAULT NULL,
    p_payloadjson TEXT DEFAULT NULL,
    p_occurredat TIMESTAMPTZ DEFAULT NULL,
    p_ordershipmentid_clear boolean DEFAULT false,
    p_ordershipmentid UUID DEFAULT NULL
) RETURNS TABLE("ID" UUID, "__mj_CreatedAt" TIMESTAMPTZ, "__mj_UpdatedAt" TIMESTAMPTZ) AS $$
#variable_conflict use_column
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."OutboundEvent"
    SET
        "EventType" = COALESCE(p_eventtype, "EventType"),
        "OrderHeaderID" = CASE WHEN p_orderheaderid_clear = true THEN NULL ELSE COALESCE(p_orderheaderid, "OrderHeaderID") END,
        "EntitlementGrantID" = CASE WHEN p_entitlementgrantid_clear = true THEN NULL ELSE COALESCE(p_entitlementgrantid, "EntitlementGrantID") END,
        "PayloadJSON" = COALESCE(p_payloadjson, "PayloadJSON"),
        "OccurredAt" = COALESCE(p_occurredat, "OccurredAt"),
        "OrderShipmentID" = CASE WHEN p_ordershipmentid_clear = true THEN NULL ELSE COALESCE(p_ordershipmentid, "OrderShipmentID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT "ID", "__mj_CreatedAt", "__mj_UpdatedAt" FROM "__mj_bizappsorders"."OutboundEvent"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateOutboundEvent'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OutboundEvent" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."OutboundEvent" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOutboundEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "__mj_CreatedAt", "__mj_UpdatedAt", "EventType", "OrderHeaderID", "EntitlementGrantID", "PayloadJSON", "OccurredAt", "OrderShipmentID") ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateOutboundEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "__mj_CreatedAt", "__mj_UpdatedAt", "EventType", "OrderHeaderID", "EntitlementGrantID", "PayloadJSON", "OccurredAt", "OrderShipmentID") ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OutboundEvent table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_outbound_event"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_outbound_event" ON "__mj_bizappsorders"."OutboundEvent";

CREATE TRIGGER "trg_update_outbound_event"
BEFORE UPDATE ON "__mj_bizappsorders"."OutboundEvent"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_outbound_event"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spDeleteOutboundEvent
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR OutboundEvent
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteOutboundEvent'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteOutboundEvent"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."OutboundEvent"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteOutboundEvent'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."OutboundEvent" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."OutboundEvent" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOutboundEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteOutboundEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."OutboundEvent" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Products
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'Product'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ProductTypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_product_product_type_id"
            ON "__mj_bizappsorders"."Product" ("ProductTypeID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'Product'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ProductCategoryID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_product_product_category_id"
            ON "__mj_bizappsorders"."Product" ("ProductCategoryID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'Product'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CompanyID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_product_company_id"
            ON "__mj_bizappsorders"."Product" ("CompanyID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'Product'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'SuccessorProductID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_product_successor_product_id"
            ON "__mj_bizappsorders"."Product" ("SuccessorProductID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'Product'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'RevenueRecognitionTypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_product_revenue_recognition_type_id"
            ON "__mj_bizappsorders"."Product" ("RevenueRecognitionTypeID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'Product'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'SubscriptionTypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_product_subscription_type_id"
            ON "__mj_bizappsorders"."Product" ("SubscriptionTypeID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'Product'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'SubscriptionFamilyID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_product_subscription_family_id"
            ON "__mj_bizappsorders"."Product" ("SubscriptionFamilyID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Products
-- Item: vwProducts
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Products
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  Product
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwProducts"
AS
SELECT
    p.*,
    mjBizAppsOrdersProductType_ProductTypeID."Name" AS "ProductType",
    mjBizAppsOrdersProductCategory_ProductCategoryID."Name" AS "ProductCategory",
    MJCompany_CompanyID."Name" AS "Company",
    mjBizAppsOrdersProduct_SuccessorProductID."Name" AS "SuccessorProduct",
    mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID."Name" AS "RevenueRecognitionType",
    mjBizAppsOrdersSubscriptionType_SubscriptionTypeID."Name" AS "SubscriptionType",
    mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID."Name" AS "SubscriptionFamily"
FROM
    "__mj_bizappsorders"."Product" AS p
LEFT OUTER JOIN
    "__mj_bizappsorders"."ProductType" AS mjBizAppsOrdersProductType_ProductTypeID
  ON
    "p"."ProductTypeID" = mjBizAppsOrdersProductType_ProductTypeID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."ProductCategory" AS mjBizAppsOrdersProductCategory_ProductCategoryID
  ON
    "p"."ProductCategoryID" = mjBizAppsOrdersProductCategory_ProductCategoryID."ID"
LEFT OUTER JOIN
    "__mj"."Company" AS MJCompany_CompanyID
  ON
    "p"."CompanyID" = MJCompany_CompanyID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."Product" AS mjBizAppsOrdersProduct_SuccessorProductID
  ON
    "p"."SuccessorProductID" = mjBizAppsOrdersProduct_SuccessorProductID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."RevenueRecognitionType" AS mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID
  ON
    "p"."RevenueRecognitionTypeID" = mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."SubscriptionType" AS mjBizAppsOrdersSubscriptionType_SubscriptionTypeID
  ON
    "p"."SubscriptionTypeID" = mjBizAppsOrdersSubscriptionType_SubscriptionTypeID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."SubscriptionFamily" AS mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID
  ON
    "p"."SubscriptionFamilyID" = mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwProducts'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwProducts', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwProducts'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwProducts');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwProducts'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwProducts'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwProducts" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwProducts', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwProducts'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwProducts');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwProducts" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwProducts" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwProducts" FROM "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwProducts" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwProducts" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwProducts" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwProducts" TO "cdp_UI"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."Product" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwProducts'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Integration"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."Product" TO "cdp_UI"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Products
-- Item: spCreateProduct
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR Product
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateProduct"(
    p_id UUID DEFAULT NULL,
    p_name varchar(200) DEFAULT NULL,
    p_sku_clear boolean DEFAULT false,
    p_sku varchar(80) DEFAULT NULL,
    p_producttypeid UUID DEFAULT NULL,
    p_productcategoryid UUID DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_successorproductid_clear boolean DEFAULT false,
    p_successorproductid UUID DEFAULT NULL,
    p_availablefrom_clear boolean DEFAULT false,
    p_availablefrom date DEFAULT NULL,
    p_availableto_clear boolean DEFAULT false,
    p_availableto date DEFAULT NULL,
    p_revenuerecognitiontypeid UUID DEFAULT NULL,
    p_standalonesellingprice_clear boolean DEFAULT false,
    p_standalonesellingprice decimal(19, 4) DEFAULT NULL,
    p_subscriptiontypeid_clear boolean DEFAULT false,
    p_subscriptiontypeid UUID DEFAULT NULL,
    p_istaxable_clear boolean DEFAULT false,
    p_istaxable BOOLEAN DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_taxcategory_clear boolean DEFAULT false,
    p_taxcategory varchar(50) DEFAULT NULL,
    p_entitlementgranttiming_clear boolean DEFAULT false,
    p_entitlementgranttiming varchar(20) DEFAULT NULL,
    p_entitlementquantitymode_clear boolean DEFAULT false,
    p_entitlementquantitymode varchar(20) DEFAULT NULL,
    p_entitlementvaliditymode_clear boolean DEFAULT false,
    p_entitlementvaliditymode varchar(20) DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass varchar(255) DEFAULT NULL,
    p_maxquantityperline_clear boolean DEFAULT false,
    p_maxquantityperline decimal(18, 4) DEFAULT NULL,
    p_subscriptionfamilyid_clear boolean DEFAULT false,
    p_subscriptionfamilyid UUID DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent decimal(7, 4) DEFAULT NULL,
    p_requiressaleapproval_clear boolean DEFAULT false,
    p_requiressaleapproval BOOLEAN DEFAULT NULL,
    p_issellablenew BOOLEAN DEFAULT NULL,
    p_editionnumber_clear boolean DEFAULT false,
    p_editionnumber int DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwProducts" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."Product"
        (
            "ID",
            "Name",
                "SKU",
                "ProductTypeID",
                "ProductCategoryID",
                "CompanyID",
                "Status",
                "SuccessorProductID",
                "AvailableFrom",
                "AvailableTo",
                "RevenueRecognitionTypeID",
                "StandaloneSellingPrice",
                "SubscriptionTypeID",
                "IsTaxable",
                "Description",
                "TaxCategory",
                "EntitlementGrantTiming",
                "EntitlementQuantityMode",
                "EntitlementValidityMode",
                "PricingDriverClass",
                "MaxQuantityPerLine",
                "SubscriptionFamilyID",
                "RenewalIncreasePercent",
                "RequiresSaleApproval",
                "IsSellableNew",
                "EditionNumber"
        )
    VALUES
        (
            v_new_id,
            p_name,
                CASE WHEN p_sku_clear = true THEN NULL ELSE COALESCE(p_sku, NULL) END,
                p_producttypeid,
                p_productcategoryid,
                p_companyid,
                COALESCE(p_status, 'Draft'),
                CASE WHEN p_successorproductid_clear = true THEN NULL ELSE COALESCE(p_successorproductid, NULL) END,
                CASE WHEN p_availablefrom_clear = true THEN NULL ELSE COALESCE(p_availablefrom, NULL) END,
                CASE WHEN p_availableto_clear = true THEN NULL ELSE COALESCE(p_availableto, NULL) END,
                p_revenuerecognitiontypeid,
                CASE WHEN p_standalonesellingprice_clear = true THEN NULL ELSE COALESCE(p_standalonesellingprice, NULL) END,
                CASE WHEN p_subscriptiontypeid_clear = true THEN NULL ELSE COALESCE(p_subscriptiontypeid, NULL) END,
                CASE WHEN p_istaxable_clear = true THEN NULL ELSE COALESCE(p_istaxable, NULL) END,
                CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, NULL) END,
                CASE WHEN p_taxcategory_clear = true THEN NULL ELSE COALESCE(p_taxcategory, NULL) END,
                CASE WHEN p_entitlementgranttiming_clear = true THEN NULL ELSE COALESCE(p_entitlementgranttiming, NULL) END,
                CASE WHEN p_entitlementquantitymode_clear = true THEN NULL ELSE COALESCE(p_entitlementquantitymode, NULL) END,
                CASE WHEN p_entitlementvaliditymode_clear = true THEN NULL ELSE COALESCE(p_entitlementvaliditymode, NULL) END,
                CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE COALESCE(p_pricingdriverclass, NULL) END,
                CASE WHEN p_maxquantityperline_clear = true THEN NULL ELSE COALESCE(p_maxquantityperline, NULL) END,
                CASE WHEN p_subscriptionfamilyid_clear = true THEN NULL ELSE COALESCE(p_subscriptionfamilyid, NULL) END,
                CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE COALESCE(p_renewalincreasepercent, NULL) END,
                CASE WHEN p_requiressaleapproval_clear = true THEN NULL ELSE COALESCE(p_requiressaleapproval, NULL) END,
                COALESCE(p_issellablenew, TRUE),
                CASE WHEN p_editionnumber_clear = true THEN NULL ELSE COALESCE(p_editionnumber, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwProducts"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateProduct'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."Product" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."Product" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Products
-- Item: spUpdateProduct
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR Product
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateProduct"(
    p_id UUID,
    p_name varchar(200) DEFAULT NULL,
    p_sku_clear boolean DEFAULT false,
    p_sku varchar(80) DEFAULT NULL,
    p_producttypeid UUID DEFAULT NULL,
    p_productcategoryid UUID DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_successorproductid_clear boolean DEFAULT false,
    p_successorproductid UUID DEFAULT NULL,
    p_availablefrom_clear boolean DEFAULT false,
    p_availablefrom date DEFAULT NULL,
    p_availableto_clear boolean DEFAULT false,
    p_availableto date DEFAULT NULL,
    p_revenuerecognitiontypeid UUID DEFAULT NULL,
    p_standalonesellingprice_clear boolean DEFAULT false,
    p_standalonesellingprice decimal(19, 4) DEFAULT NULL,
    p_subscriptiontypeid_clear boolean DEFAULT false,
    p_subscriptiontypeid UUID DEFAULT NULL,
    p_istaxable_clear boolean DEFAULT false,
    p_istaxable BOOLEAN DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_taxcategory_clear boolean DEFAULT false,
    p_taxcategory varchar(50) DEFAULT NULL,
    p_entitlementgranttiming_clear boolean DEFAULT false,
    p_entitlementgranttiming varchar(20) DEFAULT NULL,
    p_entitlementquantitymode_clear boolean DEFAULT false,
    p_entitlementquantitymode varchar(20) DEFAULT NULL,
    p_entitlementvaliditymode_clear boolean DEFAULT false,
    p_entitlementvaliditymode varchar(20) DEFAULT NULL,
    p_pricingdriverclass_clear boolean DEFAULT false,
    p_pricingdriverclass varchar(255) DEFAULT NULL,
    p_maxquantityperline_clear boolean DEFAULT false,
    p_maxquantityperline decimal(18, 4) DEFAULT NULL,
    p_subscriptionfamilyid_clear boolean DEFAULT false,
    p_subscriptionfamilyid UUID DEFAULT NULL,
    p_renewalincreasepercent_clear boolean DEFAULT false,
    p_renewalincreasepercent decimal(7, 4) DEFAULT NULL,
    p_requiressaleapproval_clear boolean DEFAULT false,
    p_requiressaleapproval BOOLEAN DEFAULT NULL,
    p_issellablenew BOOLEAN DEFAULT NULL,
    p_editionnumber_clear boolean DEFAULT false,
    p_editionnumber int DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwProducts" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."Product"
    SET
        "Name" = COALESCE(p_name, "Name"),
        "SKU" = CASE WHEN p_sku_clear = true THEN NULL ELSE COALESCE(p_sku, "SKU") END,
        "ProductTypeID" = COALESCE(p_producttypeid, "ProductTypeID"),
        "ProductCategoryID" = COALESCE(p_productcategoryid, "ProductCategoryID"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "Status" = COALESCE(p_status, "Status"),
        "SuccessorProductID" = CASE WHEN p_successorproductid_clear = true THEN NULL ELSE COALESCE(p_successorproductid, "SuccessorProductID") END,
        "AvailableFrom" = CASE WHEN p_availablefrom_clear = true THEN NULL ELSE COALESCE(p_availablefrom, "AvailableFrom") END,
        "AvailableTo" = CASE WHEN p_availableto_clear = true THEN NULL ELSE COALESCE(p_availableto, "AvailableTo") END,
        "RevenueRecognitionTypeID" = COALESCE(p_revenuerecognitiontypeid, "RevenueRecognitionTypeID"),
        "StandaloneSellingPrice" = CASE WHEN p_standalonesellingprice_clear = true THEN NULL ELSE COALESCE(p_standalonesellingprice, "StandaloneSellingPrice") END,
        "SubscriptionTypeID" = CASE WHEN p_subscriptiontypeid_clear = true THEN NULL ELSE COALESCE(p_subscriptiontypeid, "SubscriptionTypeID") END,
        "IsTaxable" = CASE WHEN p_istaxable_clear = true THEN NULL ELSE COALESCE(p_istaxable, "IsTaxable") END,
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "TaxCategory" = CASE WHEN p_taxcategory_clear = true THEN NULL ELSE COALESCE(p_taxcategory, "TaxCategory") END,
        "EntitlementGrantTiming" = CASE WHEN p_entitlementgranttiming_clear = true THEN NULL ELSE COALESCE(p_entitlementgranttiming, "EntitlementGrantTiming") END,
        "EntitlementQuantityMode" = CASE WHEN p_entitlementquantitymode_clear = true THEN NULL ELSE COALESCE(p_entitlementquantitymode, "EntitlementQuantityMode") END,
        "EntitlementValidityMode" = CASE WHEN p_entitlementvaliditymode_clear = true THEN NULL ELSE COALESCE(p_entitlementvaliditymode, "EntitlementValidityMode") END,
        "PricingDriverClass" = CASE WHEN p_pricingdriverclass_clear = true THEN NULL ELSE COALESCE(p_pricingdriverclass, "PricingDriverClass") END,
        "MaxQuantityPerLine" = CASE WHEN p_maxquantityperline_clear = true THEN NULL ELSE COALESCE(p_maxquantityperline, "MaxQuantityPerLine") END,
        "SubscriptionFamilyID" = CASE WHEN p_subscriptionfamilyid_clear = true THEN NULL ELSE COALESCE(p_subscriptionfamilyid, "SubscriptionFamilyID") END,
        "RenewalIncreasePercent" = CASE WHEN p_renewalincreasepercent_clear = true THEN NULL ELSE COALESCE(p_renewalincreasepercent, "RenewalIncreasePercent") END,
        "RequiresSaleApproval" = CASE WHEN p_requiressaleapproval_clear = true THEN NULL ELSE COALESCE(p_requiressaleapproval, "RequiresSaleApproval") END,
        "IsSellableNew" = COALESCE(p_issellablenew, "IsSellableNew"),
        "EditionNumber" = CASE WHEN p_editionnumber_clear = true THEN NULL ELSE COALESCE(p_editionnumber, "EditionNumber") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwProducts"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateProduct'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."Product" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."Product" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "Name", "SKU", "ProductTypeID", "ProductCategoryID", "CompanyID", "Status", "SuccessorProductID", "AvailableFrom", "AvailableTo", "RevenueRecognitionTypeID", "StandaloneSellingPrice", "SubscriptionTypeID", "IsTaxable", "Description", "TaxCategory", "EntitlementGrantTiming", "EntitlementQuantityMode", "EntitlementValidityMode", "PricingDriverClass", "MaxQuantityPerLine", "SubscriptionFamilyID", "RenewalIncreasePercent", "RequiresSaleApproval", "IsSellableNew", "EditionNumber") ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "Name", "SKU", "ProductTypeID", "ProductCategoryID", "CompanyID", "Status", "SuccessorProductID", "AvailableFrom", "AvailableTo", "RevenueRecognitionTypeID", "StandaloneSellingPrice", "SubscriptionTypeID", "IsTaxable", "Description", "TaxCategory", "EntitlementGrantTiming", "EntitlementQuantityMode", "EntitlementValidityMode", "PricingDriverClass", "MaxQuantityPerLine", "SubscriptionFamilyID", "RenewalIncreasePercent", "RequiresSaleApproval", "IsSellableNew", "EditionNumber") ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the Product table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_product"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_product" ON "__mj_bizappsorders"."Product";

CREATE TRIGGER "trg_update_product"
BEFORE UPDATE ON "__mj_bizappsorders"."Product"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_product"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Products
-- Item: spDeleteProduct
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR Product
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteProduct'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteProduct"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."Product"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteProduct'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."Product" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."Product" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteProduct" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteProduct" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."Product" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: Index for Foreign Keys
-- ============================================================


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: vwShipmentEventTypes
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Shipment Event Types
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  ShipmentEventType
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwShipmentEventTypes"
AS
SELECT
    s.*
FROM
    "__mj_bizappsorders"."ShipmentEventType" AS s
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwShipmentEventTypes'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwShipmentEventTypes', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwShipmentEventTypes'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwShipmentEventTypes');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwShipmentEventTypes'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwShipmentEventTypes'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwShipmentEventTypes" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwShipmentEventTypes', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwShipmentEventTypes'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwShipmentEventTypes');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShipmentEventTypes" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShipmentEventTypes" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShipmentEventTypes" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShipmentEventTypes" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShipmentEventTypes" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShipmentEventTypes" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShipmentEventTypes" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."ShipmentEventType" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwShipmentEventTypes'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: spCreateShipmentEventType
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR ShipmentEventType
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateShipmentEventType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateShipmentEventType"(
    p_id UUID DEFAULT NULL,
    p_code varchar(40) DEFAULT NULL,
    p_name varchar(100) DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_sequence int DEFAULT NULL,
    p_resultingstatus varchar(20) DEFAULT NULL,
    p_iscarrierpossession BOOLEAN DEFAULT NULL,
    p_isterminal BOOLEAN DEFAULT NULL,
    p_isexception BOOLEAN DEFAULT NULL,
    p_raisesoutboundevent BOOLEAN DEFAULT NULL,
    p_isactive BOOLEAN DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwShipmentEventTypes" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."ShipmentEventType"
        (
            "ID",
            "Code",
                "Name",
                "Description",
                "Sequence",
                "ResultingStatus",
                "IsCarrierPossession",
                "IsTerminal",
                "IsException",
                "RaisesOutboundEvent",
                "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_code,
                p_name,
                CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, NULL) END,
                p_sequence,
                p_resultingstatus,
                COALESCE(p_iscarrierpossession, FALSE),
                COALESCE(p_isterminal, FALSE),
                COALESCE(p_isexception, FALSE),
                COALESCE(p_raisesoutboundevent, TRUE),
                COALESCE(p_isactive, TRUE)
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwShipmentEventTypes"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateShipmentEventType'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."ShipmentEventType" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."ShipmentEventType" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateShipmentEventType" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateShipmentEventType" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: spUpdateShipmentEventType
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR ShipmentEventType
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateShipmentEventType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateShipmentEventType"(
    p_id UUID,
    p_code varchar(40) DEFAULT NULL,
    p_name varchar(100) DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_sequence int DEFAULT NULL,
    p_resultingstatus varchar(20) DEFAULT NULL,
    p_iscarrierpossession BOOLEAN DEFAULT NULL,
    p_isterminal BOOLEAN DEFAULT NULL,
    p_isexception BOOLEAN DEFAULT NULL,
    p_raisesoutboundevent BOOLEAN DEFAULT NULL,
    p_isactive BOOLEAN DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwShipmentEventTypes" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."ShipmentEventType"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "ResultingStatus" = COALESCE(p_resultingstatus, "ResultingStatus"),
        "IsCarrierPossession" = COALESCE(p_iscarrierpossession, "IsCarrierPossession"),
        "IsTerminal" = COALESCE(p_isterminal, "IsTerminal"),
        "IsException" = COALESCE(p_isexception, "IsException"),
        "RaisesOutboundEvent" = COALESCE(p_raisesoutboundevent, "RaisesOutboundEvent"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwShipmentEventTypes"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateShipmentEventType'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."ShipmentEventType" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."ShipmentEventType" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateShipmentEventType" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "Code", "Name", "Description", "Sequence", "ResultingStatus", "IsCarrierPossession", "IsTerminal", "IsException", "RaisesOutboundEvent", "IsActive") ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateShipmentEventType" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "Code", "Name", "Description", "Sequence", "ResultingStatus", "IsCarrierPossession", "IsTerminal", "IsException", "RaisesOutboundEvent", "IsActive") ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the ShipmentEventType table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_shipment_event_type"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_shipment_event_type" ON "__mj_bizappsorders"."ShipmentEventType";

CREATE TRIGGER "trg_update_shipment_event_type"
BEFORE UPDATE ON "__mj_bizappsorders"."ShipmentEventType"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_shipment_event_type"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: spDeleteShipmentEventType
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR ShipmentEventType
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteShipmentEventType'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteShipmentEventType"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."ShipmentEventType"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteShipmentEventType'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."ShipmentEventType" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."ShipmentEventType" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteShipmentEventType" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteShipmentEventType" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShipmentEventType" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'ShippingProviderAccount'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShippingProviderID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_shipping_provider_account_shipping_provider_id"
            ON "__mj_bizappsorders"."ShippingProviderAccount" ("ShippingProviderID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'ShippingProviderAccount'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CompanyID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_shipping_provider_account_company_id"
            ON "__mj_bizappsorders"."ShippingProviderAccount" ("CompanyID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'ShippingProviderAccount'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CredentialID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_shipping_provider_account_credential_id"
            ON "__mj_bizappsorders"."ShippingProviderAccount" ("CredentialID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'ShippingProviderAccount'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipFromAddressID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_shipping_provider_account_ship_from_address_id"
            ON "__mj_bizappsorders"."ShippingProviderAccount" ("ShipFromAddressID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: vwShippingProviderAccounts
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Shipping Provider Accounts
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  ShippingProviderAccount
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwShippingProviderAccounts"
AS
SELECT
    s.*,
    mjBizAppsOrdersShippingProvider_ShippingProviderID."Name" AS "ShippingProvider",
    MJCompany_CompanyID."Name" AS "Company",
    MJCredential_CredentialID."Name" AS "Credential",
    mjBizAppsCommonAddress_ShipFromAddressID."DisplayName" AS "ShipFromAddress"
FROM
    "__mj_bizappsorders"."ShippingProviderAccount" AS s
LEFT OUTER JOIN
    "__mj_bizappsorders"."ShippingProvider" AS mjBizAppsOrdersShippingProvider_ShippingProviderID
  ON
    "s"."ShippingProviderID" = mjBizAppsOrdersShippingProvider_ShippingProviderID."ID"
LEFT OUTER JOIN
    "__mj"."Company" AS MJCompany_CompanyID
  ON
    "s"."CompanyID" = MJCompany_CompanyID."ID"
LEFT OUTER JOIN
    "__mj"."Credential" AS MJCredential_CredentialID
  ON
    "s"."CredentialID" = MJCredential_CredentialID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS mjBizAppsCommonAddress_ShipFromAddressID
  ON
    "s"."ShipFromAddressID" = mjBizAppsCommonAddress_ShipFromAddressID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwShippingProviderAccounts'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwShippingProviderAccounts', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwShippingProviderAccounts'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwShippingProviderAccounts');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwShippingProviderAccounts'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwShippingProviderAccounts'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwShippingProviderAccounts" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwShippingProviderAccounts', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwShippingProviderAccounts'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwShippingProviderAccounts');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShippingProviderAccounts" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShippingProviderAccounts" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShippingProviderAccounts" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShippingProviderAccounts" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShippingProviderAccounts" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShippingProviderAccounts" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShippingProviderAccounts" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwShippingProviderAccounts'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: spCreateShippingProviderAccount
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR ShippingProviderAccount
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateShippingProviderAccount'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateShippingProviderAccount"(
    p_id UUID DEFAULT NULL,
    p_shippingproviderid UUID DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_name varchar(200) DEFAULT NULL,
    p_credentialid_clear boolean DEFAULT false,
    p_credentialid UUID DEFAULT NULL,
    p_carrieraccountnumber_clear boolean DEFAULT false,
    p_carrieraccountnumber varchar(50) DEFAULT NULL,
    p_islivemode BOOLEAN DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_priority int DEFAULT NULL,
    p_startsat_clear boolean DEFAULT false,
    p_startsat TIMESTAMPTZ DEFAULT NULL,
    p_endsat_clear boolean DEFAULT false,
    p_endsat TIMESTAMPTZ DEFAULT NULL,
    p_isdefault BOOLEAN DEFAULT NULL,
    p_weeklylabellimit_clear boolean DEFAULT false,
    p_weeklylabellimit int DEFAULT NULL,
    p_shipfromaddressid_clear boolean DEFAULT false,
    p_shipfromaddressid UUID DEFAULT NULL,
    p_defaultservicelevel_clear boolean DEFAULT false,
    p_defaultservicelevel varchar(60) DEFAULT NULL,
    p_labelformat varchar(10) DEFAULT NULL,
    p_configjson_clear boolean DEFAULT false,
    p_configjson TEXT DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments TEXT DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwShippingProviderAccounts" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."ShippingProviderAccount"
        (
            "ID",
            "ShippingProviderID",
                "CompanyID",
                "Name",
                "CredentialID",
                "CarrierAccountNumber",
                "IsLiveMode",
                "Status",
                "Priority",
                "StartsAt",
                "EndsAt",
                "IsDefault",
                "WeeklyLabelLimit",
                "ShipFromAddressID",
                "DefaultServiceLevel",
                "LabelFormat",
                "ConfigJSON",
                "Comments"
        )
    VALUES
        (
            v_new_id,
            p_shippingproviderid,
                p_companyid,
                p_name,
                CASE WHEN p_credentialid_clear = true THEN NULL ELSE COALESCE(p_credentialid, NULL) END,
                CASE WHEN p_carrieraccountnumber_clear = true THEN NULL ELSE COALESCE(p_carrieraccountnumber, NULL) END,
                COALESCE(p_islivemode, FALSE),
                COALESCE(p_status, 'Pending'),
                COALESCE(p_priority, 100),
                CASE WHEN p_startsat_clear = true THEN NULL ELSE COALESCE(p_startsat, NULL) END,
                CASE WHEN p_endsat_clear = true THEN NULL ELSE COALESCE(p_endsat, NULL) END,
                COALESCE(p_isdefault, FALSE),
                CASE WHEN p_weeklylabellimit_clear = true THEN NULL ELSE COALESCE(p_weeklylabellimit, NULL) END,
                CASE WHEN p_shipfromaddressid_clear = true THEN NULL ELSE COALESCE(p_shipfromaddressid, NULL) END,
                CASE WHEN p_defaultservicelevel_clear = true THEN NULL ELSE COALESCE(p_defaultservicelevel, NULL) END,
                COALESCE(p_labelformat, 'PDF'),
                CASE WHEN p_configjson_clear = true THEN NULL ELSE COALESCE(p_configjson, NULL) END,
                CASE WHEN p_comments_clear = true THEN NULL ELSE COALESCE(p_comments, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwShippingProviderAccounts"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateShippingProviderAccount'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateShippingProviderAccount" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateShippingProviderAccount" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: spUpdateShippingProviderAccount
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR ShippingProviderAccount
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateShippingProviderAccount'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateShippingProviderAccount"(
    p_id UUID,
    p_shippingproviderid UUID DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_name varchar(200) DEFAULT NULL,
    p_credentialid_clear boolean DEFAULT false,
    p_credentialid UUID DEFAULT NULL,
    p_carrieraccountnumber_clear boolean DEFAULT false,
    p_carrieraccountnumber varchar(50) DEFAULT NULL,
    p_islivemode BOOLEAN DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_priority int DEFAULT NULL,
    p_startsat_clear boolean DEFAULT false,
    p_startsat TIMESTAMPTZ DEFAULT NULL,
    p_endsat_clear boolean DEFAULT false,
    p_endsat TIMESTAMPTZ DEFAULT NULL,
    p_isdefault BOOLEAN DEFAULT NULL,
    p_weeklylabellimit_clear boolean DEFAULT false,
    p_weeklylabellimit int DEFAULT NULL,
    p_shipfromaddressid_clear boolean DEFAULT false,
    p_shipfromaddressid UUID DEFAULT NULL,
    p_defaultservicelevel_clear boolean DEFAULT false,
    p_defaultservicelevel varchar(60) DEFAULT NULL,
    p_labelformat varchar(10) DEFAULT NULL,
    p_configjson_clear boolean DEFAULT false,
    p_configjson TEXT DEFAULT NULL,
    p_comments_clear boolean DEFAULT false,
    p_comments TEXT DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwShippingProviderAccounts" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."ShippingProviderAccount"
    SET
        "ShippingProviderID" = COALESCE(p_shippingproviderid, "ShippingProviderID"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "Name" = COALESCE(p_name, "Name"),
        "CredentialID" = CASE WHEN p_credentialid_clear = true THEN NULL ELSE COALESCE(p_credentialid, "CredentialID") END,
        "CarrierAccountNumber" = CASE WHEN p_carrieraccountnumber_clear = true THEN NULL ELSE COALESCE(p_carrieraccountnumber, "CarrierAccountNumber") END,
        "IsLiveMode" = COALESCE(p_islivemode, "IsLiveMode"),
        "Status" = COALESCE(p_status, "Status"),
        "Priority" = COALESCE(p_priority, "Priority"),
        "StartsAt" = CASE WHEN p_startsat_clear = true THEN NULL ELSE COALESCE(p_startsat, "StartsAt") END,
        "EndsAt" = CASE WHEN p_endsat_clear = true THEN NULL ELSE COALESCE(p_endsat, "EndsAt") END,
        "IsDefault" = COALESCE(p_isdefault, "IsDefault"),
        "WeeklyLabelLimit" = CASE WHEN p_weeklylabellimit_clear = true THEN NULL ELSE COALESCE(p_weeklylabellimit, "WeeklyLabelLimit") END,
        "ShipFromAddressID" = CASE WHEN p_shipfromaddressid_clear = true THEN NULL ELSE COALESCE(p_shipfromaddressid, "ShipFromAddressID") END,
        "DefaultServiceLevel" = CASE WHEN p_defaultservicelevel_clear = true THEN NULL ELSE COALESCE(p_defaultservicelevel, "DefaultServiceLevel") END,
        "LabelFormat" = COALESCE(p_labelformat, "LabelFormat"),
        "ConfigJSON" = CASE WHEN p_configjson_clear = true THEN NULL ELSE COALESCE(p_configjson, "ConfigJSON") END,
        "Comments" = CASE WHEN p_comments_clear = true THEN NULL ELSE COALESCE(p_comments, "Comments") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwShippingProviderAccounts"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateShippingProviderAccount'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateShippingProviderAccount" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "ShippingProviderID", "CompanyID", "Name", "CredentialID", "CarrierAccountNumber", "IsLiveMode", "Status", "Priority", "StartsAt", "EndsAt", "IsDefault", "WeeklyLabelLimit", "ShipFromAddressID", "DefaultServiceLevel", "LabelFormat", "ConfigJSON", "Comments") ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateShippingProviderAccount" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "ShippingProviderID", "CompanyID", "Name", "CredentialID", "CarrierAccountNumber", "IsLiveMode", "Status", "Priority", "StartsAt", "EndsAt", "IsDefault", "WeeklyLabelLimit", "ShipFromAddressID", "DefaultServiceLevel", "LabelFormat", "ConfigJSON", "Comments") ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the ShippingProviderAccount table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_shipping_provider_account"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_shipping_provider_account" ON "__mj_bizappsorders"."ShippingProviderAccount";

CREATE TRIGGER "trg_update_shipping_provider_account"
BEFORE UPDATE ON "__mj_bizappsorders"."ShippingProviderAccount"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_shipping_provider_account"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: spDeleteShippingProviderAccount
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR ShippingProviderAccount
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteShippingProviderAccount'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteShippingProviderAccount"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."ShippingProviderAccount"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteShippingProviderAccount'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteShippingProviderAccount" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteShippingProviderAccount" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShippingProviderAccount" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'ShippingProvider'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CredentialTypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_shipping_provider_credential_type_id"
            ON "__mj_bizappsorders"."ShippingProvider" ("CredentialTypeID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: vwShippingProviders
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Shipping Providers
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  ShippingProvider
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwShippingProviders"
AS
SELECT
    s.*,
    MJCredentialType_CredentialTypeID."Name" AS "CredentialType"
FROM
    "__mj_bizappsorders"."ShippingProvider" AS s
LEFT OUTER JOIN
    "__mj"."CredentialType" AS MJCredentialType_CredentialTypeID
  ON
    "s"."CredentialTypeID" = MJCredentialType_CredentialTypeID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwShippingProviders'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwShippingProviders', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwShippingProviders'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwShippingProviders');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwShippingProviders'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwShippingProviders'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwShippingProviders" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwShippingProviders', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwShippingProviders'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwShippingProviders');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShippingProviders" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShippingProviders" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShippingProviders" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwShippingProviders" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShippingProviders" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShippingProviders" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwShippingProviders" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."ShippingProvider" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwShippingProviders'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: spCreateShippingProvider
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR ShippingProvider
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateShippingProvider'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateShippingProvider"(
    p_id UUID DEFAULT NULL,
    p_code varchar(40) DEFAULT NULL,
    p_name varchar(100) DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_credentialtypeid_clear boolean DEFAULT false,
    p_credentialtypeid UUID DEFAULT NULL,
    p_isaggregator BOOLEAN DEFAULT NULL,
    p_supportslabels BOOLEAN DEFAULT NULL,
    p_supportsvoid BOOLEAN DEFAULT NULL,
    p_supportswebhooks BOOLEAN DEFAULT NULL,
    p_supportsaddressvalidation BOOLEAN DEFAULT NULL,
    p_trackingurltemplate_clear boolean DEFAULT false,
    p_trackingurltemplate varchar(500) DEFAULT NULL,
    p_sequence int DEFAULT NULL,
    p_isactive BOOLEAN DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwShippingProviders" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."ShippingProvider"
        (
            "ID",
            "Code",
                "Name",
                "Description",
                "CredentialTypeID",
                "IsAggregator",
                "SupportsLabels",
                "SupportsVoid",
                "SupportsWebhooks",
                "SupportsAddressValidation",
                "TrackingUrlTemplate",
                "Sequence",
                "IsActive"
        )
    VALUES
        (
            v_new_id,
            p_code,
                p_name,
                CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, NULL) END,
                CASE WHEN p_credentialtypeid_clear = true THEN NULL ELSE COALESCE(p_credentialtypeid, NULL) END,
                COALESCE(p_isaggregator, FALSE),
                COALESCE(p_supportslabels, TRUE),
                COALESCE(p_supportsvoid, TRUE),
                COALESCE(p_supportswebhooks, FALSE),
                COALESCE(p_supportsaddressvalidation, FALSE),
                CASE WHEN p_trackingurltemplate_clear = true THEN NULL ELSE COALESCE(p_trackingurltemplate, NULL) END,
                COALESCE(p_sequence, 0),
                COALESCE(p_isactive, TRUE)
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwShippingProviders"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateShippingProvider'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."ShippingProvider" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."ShippingProvider" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateShippingProvider" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateShippingProvider" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: spUpdateShippingProvider
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR ShippingProvider
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateShippingProvider'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateShippingProvider"(
    p_id UUID,
    p_code varchar(40) DEFAULT NULL,
    p_name varchar(100) DEFAULT NULL,
    p_description_clear boolean DEFAULT false,
    p_description TEXT DEFAULT NULL,
    p_credentialtypeid_clear boolean DEFAULT false,
    p_credentialtypeid UUID DEFAULT NULL,
    p_isaggregator BOOLEAN DEFAULT NULL,
    p_supportslabels BOOLEAN DEFAULT NULL,
    p_supportsvoid BOOLEAN DEFAULT NULL,
    p_supportswebhooks BOOLEAN DEFAULT NULL,
    p_supportsaddressvalidation BOOLEAN DEFAULT NULL,
    p_trackingurltemplate_clear boolean DEFAULT false,
    p_trackingurltemplate varchar(500) DEFAULT NULL,
    p_sequence int DEFAULT NULL,
    p_isactive BOOLEAN DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwShippingProviders" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."ShippingProvider"
    SET
        "Code" = COALESCE(p_code, "Code"),
        "Name" = COALESCE(p_name, "Name"),
        "Description" = CASE WHEN p_description_clear = true THEN NULL ELSE COALESCE(p_description, "Description") END,
        "CredentialTypeID" = CASE WHEN p_credentialtypeid_clear = true THEN NULL ELSE COALESCE(p_credentialtypeid, "CredentialTypeID") END,
        "IsAggregator" = COALESCE(p_isaggregator, "IsAggregator"),
        "SupportsLabels" = COALESCE(p_supportslabels, "SupportsLabels"),
        "SupportsVoid" = COALESCE(p_supportsvoid, "SupportsVoid"),
        "SupportsWebhooks" = COALESCE(p_supportswebhooks, "SupportsWebhooks"),
        "SupportsAddressValidation" = COALESCE(p_supportsaddressvalidation, "SupportsAddressValidation"),
        "TrackingUrlTemplate" = CASE WHEN p_trackingurltemplate_clear = true THEN NULL ELSE COALESCE(p_trackingurltemplate, "TrackingUrlTemplate") END,
        "Sequence" = COALESCE(p_sequence, "Sequence"),
        "IsActive" = COALESCE(p_isactive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwShippingProviders"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateShippingProvider'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."ShippingProvider" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."ShippingProvider" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateShippingProvider" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "Code", "Name", "Description", "CredentialTypeID", "IsAggregator", "SupportsLabels", "SupportsVoid", "SupportsWebhooks", "SupportsAddressValidation", "TrackingUrlTemplate", "Sequence", "IsActive") ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateShippingProvider" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "Code", "Name", "Description", "CredentialTypeID", "IsAggregator", "SupportsLabels", "SupportsVoid", "SupportsWebhooks", "SupportsAddressValidation", "TrackingUrlTemplate", "Sequence", "IsActive") ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the ShippingProvider table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_shipping_provider"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_shipping_provider" ON "__mj_bizappsorders"."ShippingProvider";

CREATE TRIGGER "trg_update_shipping_provider"
BEFORE UPDATE ON "__mj_bizappsorders"."ShippingProvider"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_shipping_provider"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: spDeleteShippingProvider
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR ShippingProvider
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteShippingProvider'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteShippingProvider"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."ShippingProvider"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteShippingProvider'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."ShippingProvider" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."ShippingProvider" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteShippingProvider" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteShippingProvider" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."ShippingProvider" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrderFulfillment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'StandingOrderLineID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_fulfillment_standing_order_line"
            ON "__mj_bizappsorders"."StandingOrderFulfillment" ("StandingOrderLineID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrderFulfillment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'FulfilledProductID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_fulfillment_fulfilled_product_i"
            ON "__mj_bizappsorders"."StandingOrderFulfillment" ("FulfilledProductID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrderFulfillment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderHeaderID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_fulfillment_order_header_id"
            ON "__mj_bizappsorders"."StandingOrderFulfillment" ("OrderHeaderID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrderFulfillment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OrderLineID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_fulfillment_order_line_id"
            ON "__mj_bizappsorders"."StandingOrderFulfillment" ("OrderLineID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrderFulfillment'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ResolvedByUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_fulfillment_resolved_by_user_id"
            ON "__mj_bizappsorders"."StandingOrderFulfillment" ("ResolvedByUserID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: vwStandingOrderFulfillments
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Standing Order Fulfillments
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  StandingOrderFulfillment
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwStandingOrderFulfillments"
AS
SELECT
    s.*,
    mjBizAppsOrdersProduct_FulfilledProductID."Name" AS "FulfilledProduct",
    mjBizAppsOrdersOrderHeader_OrderHeaderID."OrderNumber" AS "OrderHeader",
    MJUser_ResolvedByUserID."Name" AS "ResolvedByUser"
FROM
    "__mj_bizappsorders"."StandingOrderFulfillment" AS s
LEFT OUTER JOIN
    "__mj_bizappsorders"."Product" AS mjBizAppsOrdersProduct_FulfilledProductID
  ON
    "s"."FulfilledProductID" = mjBizAppsOrdersProduct_FulfilledProductID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."OrderHeader" AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    "s"."OrderHeaderID" = mjBizAppsOrdersOrderHeader_OrderHeaderID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_ResolvedByUserID
  ON
    "s"."ResolvedByUserID" = MJUser_ResolvedByUserID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwStandingOrderFulfillments'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwStandingOrderFulfillments', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwStandingOrderFulfillments'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwStandingOrderFulfillments');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwStandingOrderFulfillments'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwStandingOrderFulfillments'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwStandingOrderFulfillments" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwStandingOrderFulfillments', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwStandingOrderFulfillments'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwStandingOrderFulfillments');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrderFulfillments" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrderFulfillments" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrderFulfillments" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrderFulfillments" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrderFulfillments" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrderFulfillments" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrderFulfillments" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwStandingOrderFulfillments'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: spCreateStandingOrderFulfillment
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR StandingOrderFulfillment
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateStandingOrderFulfillment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateStandingOrderFulfillment"(
    p_id UUID DEFAULT NULL,
    p_standingorderlineid UUID DEFAULT NULL,
    p_fulfilledproductid UUID DEFAULT NULL,
    p_editionnumber_clear boolean DEFAULT false,
    p_editionnumber int DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_holdreason_clear boolean DEFAULT false,
    p_holdreason varchar(30) DEFAULT NULL,
    p_skipreason_clear boolean DEFAULT false,
    p_skipreason varchar(30) DEFAULT NULL,
    p_orderheaderid_clear boolean DEFAULT false,
    p_orderheaderid UUID DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid UUID DEFAULT NULL,
    p_quantity decimal(18, 4) DEFAULT NULL,
    p_unitprice_clear boolean DEFAULT false,
    p_unitprice decimal(19, 4) DEFAULT NULL,
    p_runasofdate date DEFAULT NULL,
    p_processedat TIMESTAMPTZ DEFAULT NULL,
    p_resolvedat_clear boolean DEFAULT false,
    p_resolvedat TIMESTAMPTZ DEFAULT NULL,
    p_resolvedbyuserid_clear boolean DEFAULT false,
    p_resolvedbyuserid UUID DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwStandingOrderFulfillments" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."StandingOrderFulfillment"
        (
            "ID",
            "StandingOrderLineID",
                "FulfilledProductID",
                "EditionNumber",
                "Status",
                "HoldReason",
                "SkipReason",
                "OrderHeaderID",
                "OrderLineID",
                "Quantity",
                "UnitPrice",
                "RunAsOfDate",
                "ProcessedAt",
                "ResolvedAt",
                "ResolvedByUserID",
                "Notes"
        )
    VALUES
        (
            v_new_id,
            p_standingorderlineid,
                p_fulfilledproductid,
                CASE WHEN p_editionnumber_clear = true THEN NULL ELSE COALESCE(p_editionnumber, NULL) END,
                p_status,
                CASE WHEN p_holdreason_clear = true THEN NULL ELSE COALESCE(p_holdreason, NULL) END,
                CASE WHEN p_skipreason_clear = true THEN NULL ELSE COALESCE(p_skipreason, NULL) END,
                CASE WHEN p_orderheaderid_clear = true THEN NULL ELSE COALESCE(p_orderheaderid, NULL) END,
                CASE WHEN p_orderlineid_clear = true THEN NULL ELSE COALESCE(p_orderlineid, NULL) END,
                p_quantity,
                CASE WHEN p_unitprice_clear = true THEN NULL ELSE COALESCE(p_unitprice, NULL) END,
                p_runasofdate,
                COALESCE(p_processedat, NOW()),
                CASE WHEN p_resolvedat_clear = true THEN NULL ELSE COALESCE(p_resolvedat, NULL) END,
                CASE WHEN p_resolvedbyuserid_clear = true THEN NULL ELSE COALESCE(p_resolvedbyuserid, NULL) END,
                CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwStandingOrderFulfillments"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateStandingOrderFulfillment'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateStandingOrderFulfillment" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateStandingOrderFulfillment" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: spUpdateStandingOrderFulfillment
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR StandingOrderFulfillment
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateStandingOrderFulfillment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateStandingOrderFulfillment"(
    p_id UUID,
    p_standingorderlineid UUID DEFAULT NULL,
    p_fulfilledproductid UUID DEFAULT NULL,
    p_editionnumber_clear boolean DEFAULT false,
    p_editionnumber int DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_holdreason_clear boolean DEFAULT false,
    p_holdreason varchar(30) DEFAULT NULL,
    p_skipreason_clear boolean DEFAULT false,
    p_skipreason varchar(30) DEFAULT NULL,
    p_orderheaderid_clear boolean DEFAULT false,
    p_orderheaderid UUID DEFAULT NULL,
    p_orderlineid_clear boolean DEFAULT false,
    p_orderlineid UUID DEFAULT NULL,
    p_quantity decimal(18, 4) DEFAULT NULL,
    p_unitprice_clear boolean DEFAULT false,
    p_unitprice decimal(19, 4) DEFAULT NULL,
    p_runasofdate date DEFAULT NULL,
    p_processedat TIMESTAMPTZ DEFAULT NULL,
    p_resolvedat_clear boolean DEFAULT false,
    p_resolvedat TIMESTAMPTZ DEFAULT NULL,
    p_resolvedbyuserid_clear boolean DEFAULT false,
    p_resolvedbyuserid UUID DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwStandingOrderFulfillments" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."StandingOrderFulfillment"
    SET
        "StandingOrderLineID" = COALESCE(p_standingorderlineid, "StandingOrderLineID"),
        "FulfilledProductID" = COALESCE(p_fulfilledproductid, "FulfilledProductID"),
        "EditionNumber" = CASE WHEN p_editionnumber_clear = true THEN NULL ELSE COALESCE(p_editionnumber, "EditionNumber") END,
        "Status" = COALESCE(p_status, "Status"),
        "HoldReason" = CASE WHEN p_holdreason_clear = true THEN NULL ELSE COALESCE(p_holdreason, "HoldReason") END,
        "SkipReason" = CASE WHEN p_skipreason_clear = true THEN NULL ELSE COALESCE(p_skipreason, "SkipReason") END,
        "OrderHeaderID" = CASE WHEN p_orderheaderid_clear = true THEN NULL ELSE COALESCE(p_orderheaderid, "OrderHeaderID") END,
        "OrderLineID" = CASE WHEN p_orderlineid_clear = true THEN NULL ELSE COALESCE(p_orderlineid, "OrderLineID") END,
        "Quantity" = COALESCE(p_quantity, "Quantity"),
        "UnitPrice" = CASE WHEN p_unitprice_clear = true THEN NULL ELSE COALESCE(p_unitprice, "UnitPrice") END,
        "RunAsOfDate" = COALESCE(p_runasofdate, "RunAsOfDate"),
        "ProcessedAt" = COALESCE(p_processedat, "ProcessedAt"),
        "ResolvedAt" = CASE WHEN p_resolvedat_clear = true THEN NULL ELSE COALESCE(p_resolvedat, "ResolvedAt") END,
        "ResolvedByUserID" = CASE WHEN p_resolvedbyuserid_clear = true THEN NULL ELSE COALESCE(p_resolvedbyuserid, "ResolvedByUserID") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwStandingOrderFulfillments"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateStandingOrderFulfillment'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateStandingOrderFulfillment" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "StandingOrderLineID", "FulfilledProductID", "EditionNumber", "Status", "HoldReason", "SkipReason", "OrderHeaderID", "OrderLineID", "Quantity", "UnitPrice", "RunAsOfDate", "ProcessedAt", "ResolvedAt", "ResolvedByUserID", "Notes") ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateStandingOrderFulfillment" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "StandingOrderLineID", "FulfilledProductID", "EditionNumber", "Status", "HoldReason", "SkipReason", "OrderHeaderID", "OrderLineID", "Quantity", "UnitPrice", "RunAsOfDate", "ProcessedAt", "ResolvedAt", "ResolvedByUserID", "Notes") ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the StandingOrderFulfillment table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_standing_order_fulfillment"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_standing_order_fulfillment" ON "__mj_bizappsorders"."StandingOrderFulfillment";

CREATE TRIGGER "trg_update_standing_order_fulfillment"
BEFORE UPDATE ON "__mj_bizappsorders"."StandingOrderFulfillment"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_standing_order_fulfillment"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: spDeleteStandingOrderFulfillment
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR StandingOrderFulfillment
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteStandingOrderFulfillment'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteStandingOrderFulfillment"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."StandingOrderFulfillment"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteStandingOrderFulfillment'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteStandingOrderFulfillment" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteStandingOrderFulfillment" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrderFulfillment" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'StandingOrderID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_line_standing_order_id"
            ON "__mj_bizappsorders"."StandingOrderLine" ("StandingOrderID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'TrackedProductID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_line_tracked_product_id"
            ON "__mj_bizappsorders"."StandingOrderLine" ("TrackedProductID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrderLine'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'PausedByUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_line_paused_by_user_id"
            ON "__mj_bizappsorders"."StandingOrderLine" ("PausedByUserID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: vwStandingOrderLines
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Standing Order Lines
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  StandingOrderLine
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwStandingOrderLines"
AS
SELECT
    s.*,
    mjBizAppsOrdersStandingOrder_StandingOrderID."StandingOrderNumber" AS "StandingOrder",
    mjBizAppsOrdersProduct_TrackedProductID."Name" AS "TrackedProduct",
    MJUser_PausedByUserID."Name" AS "PausedByUser"
FROM
    "__mj_bizappsorders"."StandingOrderLine" AS s
LEFT OUTER JOIN
    "__mj_bizappsorders"."StandingOrder" AS mjBizAppsOrdersStandingOrder_StandingOrderID
  ON
    "s"."StandingOrderID" = mjBizAppsOrdersStandingOrder_StandingOrderID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."Product" AS mjBizAppsOrdersProduct_TrackedProductID
  ON
    "s"."TrackedProductID" = mjBizAppsOrdersProduct_TrackedProductID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_PausedByUserID
  ON
    "s"."PausedByUserID" = MJUser_PausedByUserID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwStandingOrderLines'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwStandingOrderLines', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwStandingOrderLines'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwStandingOrderLines');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwStandingOrderLines'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwStandingOrderLines'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwStandingOrderLines" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwStandingOrderLines', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwStandingOrderLines'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwStandingOrderLines');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrderLines" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrderLines" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrderLines" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrderLines" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrderLines" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrderLines" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrderLines" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."StandingOrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwStandingOrderLines'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: spCreateStandingOrderLine
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR StandingOrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateStandingOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateStandingOrderLine"(
    p_id UUID DEFAULT NULL,
    p_standingorderid UUID DEFAULT NULL,
    p_linenumber int DEFAULT NULL,
    p_trackedproductid UUID DEFAULT NULL,
    p_includecurrentedition BOOLEAN DEFAULT NULL,
    p_quantity decimal(18, 4) DEFAULT NULL,
    p_minquantity_clear boolean DEFAULT false,
    p_minquantity decimal(18, 4) DEFAULT NULL,
    p_maxquantity_clear boolean DEFAULT false,
    p_maxquantity decimal(18, 4) DEFAULT NULL,
    p_maxunitprice_clear boolean DEFAULT false,
    p_maxunitprice decimal(19, 4) DEFAULT NULL,
    p_status_clear boolean DEFAULT false,
    p_status varchar(20) DEFAULT NULL,
    p_pausereason_clear boolean DEFAULT false,
    p_pausereason varchar(500) DEFAULT NULL,
    p_pausesource_clear boolean DEFAULT false,
    p_pausesource varchar(20) DEFAULT NULL,
    p_pausedat_clear boolean DEFAULT false,
    p_pausedat TIMESTAMPTZ DEFAULT NULL,
    p_pausedbyuserid_clear boolean DEFAULT false,
    p_pausedbyuserid UUID DEFAULT NULL,
    p_startdate_clear boolean DEFAULT false,
    p_startdate date DEFAULT NULL,
    p_enddate_clear boolean DEFAULT false,
    p_enddate date DEFAULT NULL,
    p_maxeditions_clear boolean DEFAULT false,
    p_maxeditions int DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL,
    p_giftmessage_clear boolean DEFAULT false,
    p_giftmessage varchar(1000) DEFAULT NULL,
    p_giftcardsignature_clear boolean DEFAULT false,
    p_giftcardsignature varchar(250) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwStandingOrderLines" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."StandingOrderLine"
        (
            "ID",
            "StandingOrderID",
                "LineNumber",
                "TrackedProductID",
                "IncludeCurrentEdition",
                "Quantity",
                "MinQuantity",
                "MaxQuantity",
                "MaxUnitPrice",
                "Status",
                "PauseReason",
                "PauseSource",
                "PausedAt",
                "PausedByUserID",
                "StartDate",
                "EndDate",
                "MaxEditions",
                "Notes",
                "GiftMessage",
                "GiftCardSignature"
        )
    VALUES
        (
            v_new_id,
            p_standingorderid,
                p_linenumber,
                p_trackedproductid,
                COALESCE(p_includecurrentedition, FALSE),
                p_quantity,
                CASE WHEN p_minquantity_clear = true THEN NULL ELSE COALESCE(p_minquantity, NULL) END,
                CASE WHEN p_maxquantity_clear = true THEN NULL ELSE COALESCE(p_maxquantity, NULL) END,
                CASE WHEN p_maxunitprice_clear = true THEN NULL ELSE COALESCE(p_maxunitprice, NULL) END,
                CASE WHEN p_status_clear = true THEN NULL ELSE COALESCE(p_status, NULL) END,
                CASE WHEN p_pausereason_clear = true THEN NULL ELSE COALESCE(p_pausereason, NULL) END,
                CASE WHEN p_pausesource_clear = true THEN NULL ELSE COALESCE(p_pausesource, NULL) END,
                CASE WHEN p_pausedat_clear = true THEN NULL ELSE COALESCE(p_pausedat, NULL) END,
                CASE WHEN p_pausedbyuserid_clear = true THEN NULL ELSE COALESCE(p_pausedbyuserid, NULL) END,
                CASE WHEN p_startdate_clear = true THEN NULL ELSE COALESCE(p_startdate, NULL) END,
                CASE WHEN p_enddate_clear = true THEN NULL ELSE COALESCE(p_enddate, NULL) END,
                CASE WHEN p_maxeditions_clear = true THEN NULL ELSE COALESCE(p_maxeditions, NULL) END,
                CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, NULL) END,
                CASE WHEN p_giftmessage_clear = true THEN NULL ELSE COALESCE(p_giftmessage, NULL) END,
                CASE WHEN p_giftcardsignature_clear = true THEN NULL ELSE COALESCE(p_giftcardsignature, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwStandingOrderLines"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateStandingOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."StandingOrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."StandingOrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateStandingOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateStandingOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: spUpdateStandingOrderLine
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR StandingOrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateStandingOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateStandingOrderLine"(
    p_id UUID,
    p_standingorderid UUID DEFAULT NULL,
    p_linenumber int DEFAULT NULL,
    p_trackedproductid UUID DEFAULT NULL,
    p_includecurrentedition BOOLEAN DEFAULT NULL,
    p_quantity decimal(18, 4) DEFAULT NULL,
    p_minquantity_clear boolean DEFAULT false,
    p_minquantity decimal(18, 4) DEFAULT NULL,
    p_maxquantity_clear boolean DEFAULT false,
    p_maxquantity decimal(18, 4) DEFAULT NULL,
    p_maxunitprice_clear boolean DEFAULT false,
    p_maxunitprice decimal(19, 4) DEFAULT NULL,
    p_status_clear boolean DEFAULT false,
    p_status varchar(20) DEFAULT NULL,
    p_pausereason_clear boolean DEFAULT false,
    p_pausereason varchar(500) DEFAULT NULL,
    p_pausesource_clear boolean DEFAULT false,
    p_pausesource varchar(20) DEFAULT NULL,
    p_pausedat_clear boolean DEFAULT false,
    p_pausedat TIMESTAMPTZ DEFAULT NULL,
    p_pausedbyuserid_clear boolean DEFAULT false,
    p_pausedbyuserid UUID DEFAULT NULL,
    p_startdate_clear boolean DEFAULT false,
    p_startdate date DEFAULT NULL,
    p_enddate_clear boolean DEFAULT false,
    p_enddate date DEFAULT NULL,
    p_maxeditions_clear boolean DEFAULT false,
    p_maxeditions int DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL,
    p_giftmessage_clear boolean DEFAULT false,
    p_giftmessage varchar(1000) DEFAULT NULL,
    p_giftcardsignature_clear boolean DEFAULT false,
    p_giftcardsignature varchar(250) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwStandingOrderLines" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."StandingOrderLine"
    SET
        "StandingOrderID" = COALESCE(p_standingorderid, "StandingOrderID"),
        "LineNumber" = COALESCE(p_linenumber, "LineNumber"),
        "TrackedProductID" = COALESCE(p_trackedproductid, "TrackedProductID"),
        "IncludeCurrentEdition" = COALESCE(p_includecurrentedition, "IncludeCurrentEdition"),
        "Quantity" = COALESCE(p_quantity, "Quantity"),
        "MinQuantity" = CASE WHEN p_minquantity_clear = true THEN NULL ELSE COALESCE(p_minquantity, "MinQuantity") END,
        "MaxQuantity" = CASE WHEN p_maxquantity_clear = true THEN NULL ELSE COALESCE(p_maxquantity, "MaxQuantity") END,
        "MaxUnitPrice" = CASE WHEN p_maxunitprice_clear = true THEN NULL ELSE COALESCE(p_maxunitprice, "MaxUnitPrice") END,
        "Status" = CASE WHEN p_status_clear = true THEN NULL ELSE COALESCE(p_status, "Status") END,
        "PauseReason" = CASE WHEN p_pausereason_clear = true THEN NULL ELSE COALESCE(p_pausereason, "PauseReason") END,
        "PauseSource" = CASE WHEN p_pausesource_clear = true THEN NULL ELSE COALESCE(p_pausesource, "PauseSource") END,
        "PausedAt" = CASE WHEN p_pausedat_clear = true THEN NULL ELSE COALESCE(p_pausedat, "PausedAt") END,
        "PausedByUserID" = CASE WHEN p_pausedbyuserid_clear = true THEN NULL ELSE COALESCE(p_pausedbyuserid, "PausedByUserID") END,
        "StartDate" = CASE WHEN p_startdate_clear = true THEN NULL ELSE COALESCE(p_startdate, "StartDate") END,
        "EndDate" = CASE WHEN p_enddate_clear = true THEN NULL ELSE COALESCE(p_enddate, "EndDate") END,
        "MaxEditions" = CASE WHEN p_maxeditions_clear = true THEN NULL ELSE COALESCE(p_maxeditions, "MaxEditions") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "GiftMessage" = CASE WHEN p_giftmessage_clear = true THEN NULL ELSE COALESCE(p_giftmessage, "GiftMessage") END,
        "GiftCardSignature" = CASE WHEN p_giftcardsignature_clear = true THEN NULL ELSE COALESCE(p_giftcardsignature, "GiftCardSignature") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwStandingOrderLines"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateStandingOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."StandingOrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."StandingOrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateStandingOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "StandingOrderID", "LineNumber", "TrackedProductID", "IncludeCurrentEdition", "Quantity", "MinQuantity", "MaxQuantity", "MaxUnitPrice", "Status", "PauseReason", "PauseSource", "PausedAt", "PausedByUserID", "StartDate", "EndDate", "MaxEditions", "Notes", "GiftMessage", "GiftCardSignature") ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateStandingOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "StandingOrderID", "LineNumber", "TrackedProductID", "IncludeCurrentEdition", "Quantity", "MinQuantity", "MaxQuantity", "MaxUnitPrice", "Status", "PauseReason", "PauseSource", "PausedAt", "PausedByUserID", "StartDate", "EndDate", "MaxEditions", "Notes", "GiftMessage", "GiftCardSignature") ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the StandingOrderLine table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_standing_order_line"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_standing_order_line" ON "__mj_bizappsorders"."StandingOrderLine";

CREATE TRIGGER "trg_update_standing_order_line"
BEFORE UPDATE ON "__mj_bizappsorders"."StandingOrderLine"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_standing_order_line"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: spDeleteStandingOrderLine
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR StandingOrderLine
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteStandingOrderLine'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteStandingOrderLine"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."StandingOrderLine"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteStandingOrderLine'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."StandingOrderLine" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."StandingOrderLine" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteStandingOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteStandingOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrderLine" TO "cdp_Integration"';
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Orders
-- Item: Index for Foreign Keys
-- ============================================================
-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CompanyID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_company_id"
            ON "__mj_bizappsorders"."StandingOrder" ("CompanyID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'BillToPersonID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_bill_to_person_id"
            ON "__mj_bizappsorders"."StandingOrder" ("BillToPersonID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'BillToOrganizationID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_bill_to_organization_id"
            ON "__mj_bizappsorders"."StandingOrder" ("BillToOrganizationID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToPersonID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_ship_to_person_id"
            ON "__mj_bizappsorders"."StandingOrder" ("ShipToPersonID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToOrganizationID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_ship_to_organization_id"
            ON "__mj_bizappsorders"."StandingOrder" ("ShipToOrganizationID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'ShipToAddressID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_ship_to_address_id"
            ON "__mj_bizappsorders"."StandingOrder" ("ShipToAddressID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'BillToAddressID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_bill_to_address_id"
            ON "__mj_bizappsorders"."StandingOrder" ("BillToAddressID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'CustomerPaymentMethodID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_customer_payment_method_id"
            ON "__mj_bizappsorders"."StandingOrder" ("CustomerPaymentMethodID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'PaymentTermsTypeID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_payment_terms_type_id"
            ON "__mj_bizappsorders"."StandingOrder" ("PaymentTermsTypeID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'PausedByUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_paused_by_user_id"
            ON "__mj_bizappsorders"."StandingOrder" ("PausedByUserID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'OwnerUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_owner_user_id"
            ON "__mj_bizappsorders"."StandingOrder" ("OwnerUserID");
    END IF;
END
$$;

-- Skipped when another non-partial index already leads with the column.
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_index ix
        INNER JOIN pg_class t ON t.oid = ix.indrelid
        INNER JOIN pg_namespace n ON n.oid = t.relnamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND t.relname = 'StandingOrder'
          AND ix.indpred IS NULL
          AND ix.indnkeyatts >= 1
              AND ix.indkey[0] = (SELECT a.attnum FROM pg_attribute a WHERE a.attrelid = t.oid AND a.attname = 'SalesRepUserID')
    ) THEN
        CREATE INDEX IF NOT EXISTS "idx_auto_mj_fkey_standing_order_sales_rep_user_id"
            ON "__mj_bizappsorders"."StandingOrder" ("SalesRepUserID");
    END IF;
END
$$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Orders
-- Item: vwStandingOrders
-- ============================================================

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Standing Orders
-----               SCHEMA:      __mj_bizappsorders
-----               BASE TABLE:  StandingOrder
-----               PRIMARY KEY: ID
------------------------------------------------------------
DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "__mj_bizappsorders"."vwStandingOrders"
AS
SELECT
    s.*,
    MJCompany_CompanyID."Name" AS "Company",
    mjBizAppsCommonPerson_BillToPersonID."DisplayName" AS "BillToPerson",
    mjBizAppsCommonOrganization_BillToOrganizationID."Name" AS "BillToOrganization",
    mjBizAppsCommonPerson_ShipToPersonID."DisplayName" AS "ShipToPerson",
    mjBizAppsCommonOrganization_ShipToOrganizationID."Name" AS "ShipToOrganization",
    mjBizAppsCommonAddress_ShipToAddressID."DisplayName" AS "ShipToAddress",
    mjBizAppsCommonAddress_BillToAddressID."DisplayName" AS "BillToAddress",
    mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID."Nickname" AS "CustomerPaymentMethod",
    mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID."Name" AS "PaymentTermsType",
    MJUser_PausedByUserID."Name" AS "PausedByUser",
    MJUser_OwnerUserID."Name" AS "OwnerUser",
    MJUser_SalesRepUserID."Name" AS "SalesRepUser"
FROM
    "__mj_bizappsorders"."StandingOrder" AS s
LEFT OUTER JOIN
    "__mj"."Company" AS MJCompany_CompanyID
  ON
    "s"."CompanyID" = MJCompany_CompanyID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Person" AS mjBizAppsCommonPerson_BillToPersonID
  ON
    "s"."BillToPersonID" = mjBizAppsCommonPerson_BillToPersonID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Organization" AS mjBizAppsCommonOrganization_BillToOrganizationID
  ON
    "s"."BillToOrganizationID" = mjBizAppsCommonOrganization_BillToOrganizationID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Person" AS mjBizAppsCommonPerson_ShipToPersonID
  ON
    "s"."ShipToPersonID" = mjBizAppsCommonPerson_ShipToPersonID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Organization" AS mjBizAppsCommonOrganization_ShipToOrganizationID
  ON
    "s"."ShipToOrganizationID" = mjBizAppsCommonOrganization_ShipToOrganizationID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS mjBizAppsCommonAddress_ShipToAddressID
  ON
    "s"."ShipToAddressID" = mjBizAppsCommonAddress_ShipToAddressID."ID"
LEFT OUTER JOIN
    "__mj_bizappscommon"."Address" AS mjBizAppsCommonAddress_BillToAddressID
  ON
    "s"."BillToAddressID" = mjBizAppsCommonAddress_BillToAddressID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."CustomerPaymentMethod" AS mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID
  ON
    "s"."CustomerPaymentMethodID" = mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID."ID"
LEFT OUTER JOIN
    "__mj_bizappsorders"."PaymentTermsType" AS mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID
  ON
    "s"."PaymentTermsTypeID" = mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_PausedByUserID
  ON
    "s"."PausedByUserID" = MJUser_PausedByUserID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_OwnerUserID
  ON
    "s"."OwnerUserID" = MJUser_OwnerUserID."ID"
LEFT OUTER JOIN
    "__mj"."User" AS MJUser_SalesRepUserID
  ON
    "s"."SalesRepUserID" = MJUser_SalesRepUserID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '__mj_bizappsorders'
    AND c.relname = 'vwStandingOrders'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwStandingOrders', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwStandingOrders'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwStandingOrders');
  END IF;
EXCEPTION WHEN invalid_table_definition THEN
  -- 42P16: column rename/reorder/type change. CREATE OR REPLACE can't handle
  -- non-additive shape changes — must DROP CASCADE + recreate. CASCADE drops
  -- every dependent view (anything that JOINs this view in its body), so we
  -- capture each dependent's definition + grants + reloptions BEFORE the drop and replay
  -- them afterward (best-effort). Without this, on a fresh-DB replay where
  -- one entity's wrapper triggers (e.g. vwAIModelTypes shape changed since
  -- baseline V202605021056), CASCADE wipes downstream views (vwAIModels)
  -- that the wrapper for this entity doesn't know how to recreate, and
  -- those views stay permanently missing.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_deps (
    schema_name TEXT,
    view_name   TEXT,
    relkind     CHAR(1),
    definition  TEXT,
    grants_sql  TEXT,
    reloptions  TEXT[],
    depth       INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_deps;

  -- Every view that DROP ... CASCADE removes: direct dependents AND theirs, transitively.
  -- Capturing only direct dependents restored vwTestRuns after a vwTestSuiteRuns regen but
  -- not vwConversations / vwConversationDetails, which select from vwTestRuns — they and their
  -- CRUD functions stayed permanently missing. depth is the LONGEST path from the target, so
  -- replaying in depth order always recreates a view after every view it reads.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_dep_oids (
    view_oid OID,
    depth    INT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_dep_oids;
  INSERT INTO _vw_regen_dep_oids (view_oid, depth)
  WITH RECURSIVE deps(view_oid, depth) AS (
      SELECT DISTINCT dc.oid, 1
      FROM pg_depend d
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      JOIN pg_class tc ON tc.oid = d.refobjid
      JOIN pg_namespace tn ON tn.oid = tc.relnamespace
      WHERE tn.nspname = '__mj_bizappsorders'
        AND tc.relname = 'vwStandingOrders'
        AND tc.relkind IN ('v', 'm')
        AND dc.oid <> tc.oid
    UNION
      SELECT dc.oid, deps.depth + 1
      FROM deps
      JOIN pg_depend d ON d.refobjid = deps.view_oid
      JOIN pg_rewrite r ON r.oid = d.objid AND d.classid = 'pg_rewrite'::regclass
      JOIN pg_class dc ON dc.oid = r.ev_class AND dc.relkind IN ('v', 'm')
      WHERE dc.oid <> deps.view_oid
        AND deps.depth < 50
  )
  SELECT view_oid, MAX(depth) FROM deps GROUP BY view_oid;

  -- Capture dependent FUNCTIONS too. CASCADE drops every function with
  -- RETURNS SETOF <view> (the codegen-emitted spCreate/spUpdate/spDelete
  -- pattern) when the target view is dropped. Without restoring them,
  -- post-codegen CRUD validation reports those routines as missing —
  -- e.g. "MJ: Recommendation Items → missing create routine
  -- spCreateRecommendationItem" — even though the next codegen pass
  -- emits them. The restored definitions are pg_get_functiondef() output
  -- which is a complete CREATE OR REPLACE FUNCTION statement plus a
  -- trailing semicolon; replaying them verbatim recreates the function
  -- with its original body, parameter list, and return type.
  CREATE TEMP TABLE IF NOT EXISTS _vw_regen_fn_deps (
    schema_name TEXT,
    fn_name     TEXT,
    fn_oid      OID,
    definition  TEXT
  ) ON COMMIT DROP;
  DELETE FROM _vw_regen_fn_deps;

  -- Capture dependents. NOTES on the grants_sql build:
  --   - Resolve role name via pg_get_userbyid(oid) — returns the bare,
  --     unquoted role name (or 'unknown (OID=N)' if the oid no longer
  --     exists). pg_get_userbyid is a public catalog function available to
  --     every database user, including unprivileged accounts on managed
  --     PostgreSQL services (Amazon RDS, Azure Database for PostgreSQL,
  --     Cloud SQL) where pg_authid is restricted to the rds_superuser /
  --     azure_pg_admin / cloudsqlsuperuser group. Earlier revisions joined
  --     to pg_authid which works on self-hosted PG but fails with
  --     "permission denied for table pg_authid" on managed services.
  --   - The earlier (broken) approach cast (aclexplode).grantee::regrole::text
  --     which RETURNS the role name pre-quoted when it contains uppercase
  --     (e.g. cdp_Developer comes back already wrapped); calling quote_ident
  --     on the already-quoted string double-wrapped and the GRANT failed at
  --     replay with "role does not exist". Using
  --     pg_get_userbyid returns a bare name and lets quote_ident wrap it
  --     correctly exactly once.
  --   - PUBLIC is grantee oid 0; pg_get_userbyid(0) returns 'unknown
  --     (OID=0)' so handle the PUBLIC case explicitly and use it as the
  --     literal 'PUBLIC' rather than quote_ident on the synthetic name.
  INSERT INTO _vw_regen_deps (schema_name, view_name, relkind, definition, grants_sql, reloptions, depth)
  SELECT
      dn.nspname,
      dc.relname,
      dc.relkind,
      pg_get_viewdef(dc.oid),
      (SELECT string_agg(
          'GRANT ' || g.privilege || ' ON ' || quote_ident(dn.nspname) || '.' || quote_ident(dc.relname) ||
          ' TO ' || (CASE WHEN g.grantee_oid = 0 THEN 'PUBLIC' ELSE quote_ident(pg_get_userbyid(g.grantee_oid)) END) || ';',
          E'
')
       FROM (
           SELECT (aclexplode(dc.relacl)).grantee AS grantee_oid,
                  (aclexplode(dc.relacl)).privilege_type AS privilege
       ) g
       WHERE g.privilege IN ('SELECT', 'INSERT', 'UPDATE', 'DELETE', 'TRUNCATE', 'REFERENCES', 'TRIGGER')),
      dc.reloptions,
      o.depth
  FROM _vw_regen_dep_oids o
  JOIN pg_class dc ON dc.oid = o.view_oid
  JOIN pg_namespace dn ON dn.oid = dc.relnamespace;

  -- Capture dependent functions. Two paths matter on PG:
  --   1. Functions whose RETURN type references the view (RETURNS SETOF
  --      <view>) — pg_depend records this as type=pg_type → pg_class.
  --   2. Functions whose body references the view (used by sql functions
  --      and by some plpgsql edge cases) — pg_depend records this as
  --      pg_proc → pg_class.
  -- pg_get_functiondef returns a complete CREATE OR REPLACE FUNCTION
  -- statement that we replay verbatim. We DO include RETURNS-only
  -- references because that's the dominant codegen pattern (sp* CRUD
  -- functions all RETURNS SETOF the matching vwX).
  -- The set is the target view plus every view captured above, because CASCADE drops the
  -- functions of each of them, not only the target's.
  INSERT INTO _vw_regen_fn_deps (schema_name, fn_name, fn_oid, definition)
  SELECT DISTINCT
      pn.nspname,
      pp.proname,
      pp.oid,
      pg_get_functiondef(pp.oid)
  FROM pg_proc pp
  JOIN pg_namespace pn ON pn.oid = pp.pronamespace
  WHERE pp.prokind IN ('f', 'p')
    AND EXISTS (
      SELECT 1
      FROM pg_class c
      WHERE (c.oid IN (SELECT view_oid FROM _vw_regen_dep_oids)
             OR c.oid = (SELECT tc.oid FROM pg_class tc
                         JOIN pg_namespace tn ON tn.oid = tc.relnamespace
                         WHERE tn.nspname = '__mj_bizappsorders'
                           AND tc.relname = 'vwStandingOrders'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "__mj_bizappsorders"."vwStandingOrders" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '__mj_bizappsorders', 'vwStandingOrders', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '__mj_bizappsorders'
        AND vc.relname = 'vwStandingOrders'
        AND vc.relkind = 'v'
        AND d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> vc.oid
      UNION
      SELECT DISTINCT d.refobjid
      FROM ref_objs ro
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = ro.obj_oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE d.classid = 'pg_catalog.pg_rewrite'::regclass
        AND d.refclassid = 'pg_catalog.pg_class'::regclass
        AND d.deptype = 'n'
        AND d.refobjid <> ro.obj_oid
    )
    SELECT 1
    FROM ref_objs ro
    JOIN pg_catalog.pg_class tc ON tc.oid = ro.obj_oid
    WHERE tc.relkind IN ('r', 'p')
      AND tc.relrowsecurity = TRUE
      AND EXISTS (
        SELECT 1 FROM pg_catalog.pg_policy p
        WHERE p.polrelid = tc.oid
          AND p.polname LIKE 'pol_rls_%'
          AND p.polcmd = 'r'
          AND COALESCE(pg_catalog.obj_description(p.oid, 'pg_policy'), '') NOT LIKE '%PassThrough%'
      )
  ) INTO v_needs_rls_opts;
  IF v_needs_rls_opts THEN
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '__mj_bizappsorders', 'vwStandingOrders');
  END IF;

  -- Replay captured dependents. Best-effort: log + continue on failure.
  -- IMPORTANT: the CREATE VIEW and the GRANTs run in SEPARATE inner BEGIN
  -- blocks. PL/pgSQL's BEGIN ... EXCEPTION creates an implicit savepoint
  -- and rolls back EVERY statement in the block on any exception. If we
  -- combined CREATE+GRANT in one block and a GRANT failed (e.g. role not
  -- present in target environment), the just-recreated VIEW would also
  -- get rolled back and stay missing — the exact failure mode this
  -- wrapper exists to prevent.
  FOR rec IN SELECT schema_name, view_name, relkind, definition, grants_sql, reloptions FROM _vw_regen_deps ORDER BY depth, view_name LOOP
    BEGIN
      IF rec.relkind = 'm' THEN
        EXECUTE 'CREATE MATERIALIZED VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
      ELSE
        EXECUTE 'CREATE VIEW ' || quote_ident(rec.schema_name) || '.' || quote_ident(rec.view_name) || ' AS ' || rec.definition;
        IF rec.reloptions IS NOT NULL AND array_length(rec.reloptions, 1) > 0 THEN
          EXECUTE format('ALTER VIEW %I.%I SET (%s)', rec.schema_name, rec.view_name, array_to_string(rec.reloptions, ', '));
        END IF;
        IF v_needs_rls_opts AND rec.view_name NOT ILIKE '%_Unfiltered' THEN
          EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', rec.schema_name, rec.view_name);
        END IF;
      END IF;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent %.%: %', rec.schema_name, rec.view_name, SQLERRM;
    END;

    IF rec.grants_sql IS NOT NULL THEN
      BEGIN
        EXECUTE rec.grants_sql;
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'Best-effort grant restore skipped %.%: %', rec.schema_name, rec.view_name, SQLERRM;
      END;
    END IF;
  END LOOP;

  -- Replay captured dependent functions AFTER all dependent views are
  -- restored — most codegen-emitted sp* functions reference both the
  -- target view AND the dependent views in their bodies/return types.
  -- Wrapped per-function in its own savepoint so a single failure
  -- doesn't poison subsequent restores or the just-recreated target.
  FOR rec IN SELECT schema_name, fn_name, definition FROM _vw_regen_fn_deps LOOP
    BEGIN
      EXECUTE rec.definition;
    EXCEPTION WHEN OTHERS THEN
      RAISE NOTICE 'Best-effort restore skipped dependent function %.%: %', rec.schema_name, rec.fn_name, SQLERRM;
    END;
  END LOOP;

  DROP TABLE _vw_regen_deps;
  DROP TABLE _vw_regen_dep_oids;
  DROP TABLE _vw_regen_fn_deps;
END $vw_regen$;
REVOKE SELECT, INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrders" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrders" FROM "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrders" FROM "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'REVOKE INSERT, UPDATE, DELETE ON "__mj_bizappsorders"."vwStandingOrders" FROM "cdp_Integration"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrders" TO "cdp_UI"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrders" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "__mj_bizappsorders"."vwStandingOrders" TO "cdp_Integration"';
    END IF;
END $$;
REVOKE SELECT ON TABLE "__mj_bizappsorders"."StandingOrder" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_catalog.pg_class vc
        JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
        WHERE vn.nspname = '__mj_bizappsorders'
          AND vc.relname = 'vwStandingOrders'
          AND vc.relkind = 'v'
          AND EXISTS (
              SELECT 1
              FROM unnest(vc.reloptions) AS opt
              WHERE lower(opt) IN ('security_invoker=true', 'security_invoker=on', 'security_invoker=1')
          )
    ) THEN
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_UI"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Developer"';
        END IF;
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
            EXECUTE 'GRANT SELECT ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Integration"';
        END IF;
    END IF;
END $$;

-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Orders
-- Item: spCreateStandingOrder
-- ============================================================

------------------------------------------------------------
----- CREATE FUNCTION FOR StandingOrder
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spCreateStandingOrder'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spCreateStandingOrder"(
    p_id UUID DEFAULT NULL,
    p_standingordernumber varchar(40) DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid UUID DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid UUID DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid UUID DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid UUID DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid UUID DEFAULT NULL,
    p_billtoaddressid_clear boolean DEFAULT false,
    p_billtoaddressid UUID DEFAULT NULL,
    p_isfreeorder BOOLEAN DEFAULT NULL,
    p_freeorderreason_clear boolean DEFAULT false,
    p_freeorderreason varchar(500) DEFAULT NULL,
    p_customerpaymentmethodid_clear boolean DEFAULT false,
    p_customerpaymentmethodid UUID DEFAULT NULL,
    p_paymenttermstypeid_clear boolean DEFAULT false,
    p_paymenttermstypeid UUID DEFAULT NULL,
    p_maxeditions_clear boolean DEFAULT false,
    p_maxeditions int DEFAULT NULL,
    p_startdate date DEFAULT NULL,
    p_enddate_clear boolean DEFAULT false,
    p_enddate date DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_pausereason_clear boolean DEFAULT false,
    p_pausereason varchar(500) DEFAULT NULL,
    p_pausesource_clear boolean DEFAULT false,
    p_pausesource varchar(20) DEFAULT NULL,
    p_pausedat_clear boolean DEFAULT false,
    p_pausedat TIMESTAMPTZ DEFAULT NULL,
    p_pausedbyuserid_clear boolean DEFAULT false,
    p_pausedbyuserid UUID DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat TIMESTAMPTZ DEFAULT NULL,
    p_endreason_clear boolean DEFAULT false,
    p_endreason varchar(500) DEFAULT NULL,
    p_owneruserid_clear boolean DEFAULT false,
    p_owneruserid UUID DEFAULT NULL,
    p_salesrepuserid_clear boolean DEFAULT false,
    p_salesrepuserid UUID DEFAULT NULL,
    p_lastrunat_clear boolean DEFAULT false,
    p_lastrunat TIMESTAMPTZ DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL,
    p_giftmessage_clear boolean DEFAULT false,
    p_giftmessage varchar(1000) DEFAULT NULL,
    p_giftcardsignature_clear boolean DEFAULT false,
    p_giftcardsignature varchar(250) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwStandingOrders" AS $$
DECLARE
    v_new_id UUID;
BEGIN
    v_new_id := COALESCE(p_id, gen_random_uuid());
    INSERT INTO "__mj_bizappsorders"."StandingOrder"
        (
            "ID",
            "StandingOrderNumber",
                "CompanyID",
                "BillToPersonID",
                "BillToOrganizationID",
                "ShipToPersonID",
                "ShipToOrganizationID",
                "ShipToAddressID",
                "BillToAddressID",
                "IsFreeOrder",
                "FreeOrderReason",
                "CustomerPaymentMethodID",
                "PaymentTermsTypeID",
                "MaxEditions",
                "StartDate",
                "EndDate",
                "Status",
                "PauseReason",
                "PauseSource",
                "PausedAt",
                "PausedByUserID",
                "EndedAt",
                "EndReason",
                "OwnerUserID",
                "SalesRepUserID",
                "LastRunAt",
                "Notes",
                "GiftMessage",
                "GiftCardSignature"
        )
    VALUES
        (
            v_new_id,
            p_standingordernumber,
                p_companyid,
                CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE COALESCE(p_billtopersonid, NULL) END,
                CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE COALESCE(p_billtoorganizationid, NULL) END,
                CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, NULL) END,
                CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, NULL) END,
                CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, NULL) END,
                CASE WHEN p_billtoaddressid_clear = true THEN NULL ELSE COALESCE(p_billtoaddressid, NULL) END,
                COALESCE(p_isfreeorder, FALSE),
                CASE WHEN p_freeorderreason_clear = true THEN NULL ELSE COALESCE(p_freeorderreason, NULL) END,
                CASE WHEN p_customerpaymentmethodid_clear = true THEN NULL ELSE COALESCE(p_customerpaymentmethodid, NULL) END,
                CASE WHEN p_paymenttermstypeid_clear = true THEN NULL ELSE COALESCE(p_paymenttermstypeid, NULL) END,
                CASE WHEN p_maxeditions_clear = true THEN NULL ELSE COALESCE(p_maxeditions, NULL) END,
                p_startdate,
                CASE WHEN p_enddate_clear = true THEN NULL ELSE COALESCE(p_enddate, NULL) END,
                COALESCE(p_status, 'Active'),
                CASE WHEN p_pausereason_clear = true THEN NULL ELSE COALESCE(p_pausereason, NULL) END,
                CASE WHEN p_pausesource_clear = true THEN NULL ELSE COALESCE(p_pausesource, NULL) END,
                CASE WHEN p_pausedat_clear = true THEN NULL ELSE COALESCE(p_pausedat, NULL) END,
                CASE WHEN p_pausedbyuserid_clear = true THEN NULL ELSE COALESCE(p_pausedbyuserid, NULL) END,
                CASE WHEN p_endedat_clear = true THEN NULL ELSE COALESCE(p_endedat, NULL) END,
                CASE WHEN p_endreason_clear = true THEN NULL ELSE COALESCE(p_endreason, NULL) END,
                CASE WHEN p_owneruserid_clear = true THEN NULL ELSE COALESCE(p_owneruserid, NULL) END,
                CASE WHEN p_salesrepuserid_clear = true THEN NULL ELSE COALESCE(p_salesrepuserid, NULL) END,
                CASE WHEN p_lastrunat_clear = true THEN NULL ELSE COALESCE(p_lastrunat, NULL) END,
                CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, NULL) END,
                CASE WHEN p_giftmessage_clear = true THEN NULL ELSE COALESCE(p_giftmessage, NULL) END,
                CASE WHEN p_giftcardsignature_clear = true THEN NULL ELSE COALESCE(p_giftcardsignature, NULL) END
        )
    ;

    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwStandingOrders"
    WHERE "ID" = v_new_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spCreateStandingOrder'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE INSERT ON TABLE "__mj_bizappsorders"."StandingOrder" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE INSERT ON TABLE "__mj_bizappsorders"."StandingOrder" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateStandingOrder" TO "cdp_Developer"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spCreateStandingOrder" TO "cdp_Integration"';
        EXECUTE 'GRANT INSERT ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Integration"';
    END IF;
END $$;


-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Orders
-- Item: spUpdateStandingOrder
-- ============================================================

------------------------------------------------------------
----- UPDATE FUNCTION FOR StandingOrder
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spUpdateStandingOrder'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spUpdateStandingOrder"(
    p_id UUID,
    p_standingordernumber varchar(40) DEFAULT NULL,
    p_companyid UUID DEFAULT NULL,
    p_billtopersonid_clear boolean DEFAULT false,
    p_billtopersonid UUID DEFAULT NULL,
    p_billtoorganizationid_clear boolean DEFAULT false,
    p_billtoorganizationid UUID DEFAULT NULL,
    p_shiptopersonid_clear boolean DEFAULT false,
    p_shiptopersonid UUID DEFAULT NULL,
    p_shiptoorganizationid_clear boolean DEFAULT false,
    p_shiptoorganizationid UUID DEFAULT NULL,
    p_shiptoaddressid_clear boolean DEFAULT false,
    p_shiptoaddressid UUID DEFAULT NULL,
    p_billtoaddressid_clear boolean DEFAULT false,
    p_billtoaddressid UUID DEFAULT NULL,
    p_isfreeorder BOOLEAN DEFAULT NULL,
    p_freeorderreason_clear boolean DEFAULT false,
    p_freeorderreason varchar(500) DEFAULT NULL,
    p_customerpaymentmethodid_clear boolean DEFAULT false,
    p_customerpaymentmethodid UUID DEFAULT NULL,
    p_paymenttermstypeid_clear boolean DEFAULT false,
    p_paymenttermstypeid UUID DEFAULT NULL,
    p_maxeditions_clear boolean DEFAULT false,
    p_maxeditions int DEFAULT NULL,
    p_startdate date DEFAULT NULL,
    p_enddate_clear boolean DEFAULT false,
    p_enddate date DEFAULT NULL,
    p_status varchar(20) DEFAULT NULL,
    p_pausereason_clear boolean DEFAULT false,
    p_pausereason varchar(500) DEFAULT NULL,
    p_pausesource_clear boolean DEFAULT false,
    p_pausesource varchar(20) DEFAULT NULL,
    p_pausedat_clear boolean DEFAULT false,
    p_pausedat TIMESTAMPTZ DEFAULT NULL,
    p_pausedbyuserid_clear boolean DEFAULT false,
    p_pausedbyuserid UUID DEFAULT NULL,
    p_endedat_clear boolean DEFAULT false,
    p_endedat TIMESTAMPTZ DEFAULT NULL,
    p_endreason_clear boolean DEFAULT false,
    p_endreason varchar(500) DEFAULT NULL,
    p_owneruserid_clear boolean DEFAULT false,
    p_owneruserid UUID DEFAULT NULL,
    p_salesrepuserid_clear boolean DEFAULT false,
    p_salesrepuserid UUID DEFAULT NULL,
    p_lastrunat_clear boolean DEFAULT false,
    p_lastrunat TIMESTAMPTZ DEFAULT NULL,
    p_notes_clear boolean DEFAULT false,
    p_notes TEXT DEFAULT NULL,
    p_giftmessage_clear boolean DEFAULT false,
    p_giftmessage varchar(1000) DEFAULT NULL,
    p_giftcardsignature_clear boolean DEFAULT false,
    p_giftcardsignature varchar(250) DEFAULT NULL
) RETURNS SETOF "__mj_bizappsorders"."vwStandingOrders" AS $$
DECLARE
    v_updated_count INTEGER;
BEGIN
    UPDATE "__mj_bizappsorders"."StandingOrder"
    SET
        "StandingOrderNumber" = COALESCE(p_standingordernumber, "StandingOrderNumber"),
        "CompanyID" = COALESCE(p_companyid, "CompanyID"),
        "BillToPersonID" = CASE WHEN p_billtopersonid_clear = true THEN NULL ELSE COALESCE(p_billtopersonid, "BillToPersonID") END,
        "BillToOrganizationID" = CASE WHEN p_billtoorganizationid_clear = true THEN NULL ELSE COALESCE(p_billtoorganizationid, "BillToOrganizationID") END,
        "ShipToPersonID" = CASE WHEN p_shiptopersonid_clear = true THEN NULL ELSE COALESCE(p_shiptopersonid, "ShipToPersonID") END,
        "ShipToOrganizationID" = CASE WHEN p_shiptoorganizationid_clear = true THEN NULL ELSE COALESCE(p_shiptoorganizationid, "ShipToOrganizationID") END,
        "ShipToAddressID" = CASE WHEN p_shiptoaddressid_clear = true THEN NULL ELSE COALESCE(p_shiptoaddressid, "ShipToAddressID") END,
        "BillToAddressID" = CASE WHEN p_billtoaddressid_clear = true THEN NULL ELSE COALESCE(p_billtoaddressid, "BillToAddressID") END,
        "IsFreeOrder" = COALESCE(p_isfreeorder, "IsFreeOrder"),
        "FreeOrderReason" = CASE WHEN p_freeorderreason_clear = true THEN NULL ELSE COALESCE(p_freeorderreason, "FreeOrderReason") END,
        "CustomerPaymentMethodID" = CASE WHEN p_customerpaymentmethodid_clear = true THEN NULL ELSE COALESCE(p_customerpaymentmethodid, "CustomerPaymentMethodID") END,
        "PaymentTermsTypeID" = CASE WHEN p_paymenttermstypeid_clear = true THEN NULL ELSE COALESCE(p_paymenttermstypeid, "PaymentTermsTypeID") END,
        "MaxEditions" = CASE WHEN p_maxeditions_clear = true THEN NULL ELSE COALESCE(p_maxeditions, "MaxEditions") END,
        "StartDate" = COALESCE(p_startdate, "StartDate"),
        "EndDate" = CASE WHEN p_enddate_clear = true THEN NULL ELSE COALESCE(p_enddate, "EndDate") END,
        "Status" = COALESCE(p_status, "Status"),
        "PauseReason" = CASE WHEN p_pausereason_clear = true THEN NULL ELSE COALESCE(p_pausereason, "PauseReason") END,
        "PauseSource" = CASE WHEN p_pausesource_clear = true THEN NULL ELSE COALESCE(p_pausesource, "PauseSource") END,
        "PausedAt" = CASE WHEN p_pausedat_clear = true THEN NULL ELSE COALESCE(p_pausedat, "PausedAt") END,
        "PausedByUserID" = CASE WHEN p_pausedbyuserid_clear = true THEN NULL ELSE COALESCE(p_pausedbyuserid, "PausedByUserID") END,
        "EndedAt" = CASE WHEN p_endedat_clear = true THEN NULL ELSE COALESCE(p_endedat, "EndedAt") END,
        "EndReason" = CASE WHEN p_endreason_clear = true THEN NULL ELSE COALESCE(p_endreason, "EndReason") END,
        "OwnerUserID" = CASE WHEN p_owneruserid_clear = true THEN NULL ELSE COALESCE(p_owneruserid, "OwnerUserID") END,
        "SalesRepUserID" = CASE WHEN p_salesrepuserid_clear = true THEN NULL ELSE COALESCE(p_salesrepuserid, "SalesRepUserID") END,
        "LastRunAt" = CASE WHEN p_lastrunat_clear = true THEN NULL ELSE COALESCE(p_lastrunat, "LastRunAt") END,
        "Notes" = CASE WHEN p_notes_clear = true THEN NULL ELSE COALESCE(p_notes, "Notes") END,
        "GiftMessage" = CASE WHEN p_giftmessage_clear = true THEN NULL ELSE COALESCE(p_giftmessage, "GiftMessage") END,
        "GiftCardSignature" = CASE WHEN p_giftcardsignature_clear = true THEN NULL ELSE COALESCE(p_giftcardsignature, "GiftCardSignature") END,
        "__mj_UpdatedAt" = NOW()
    WHERE
        "ID" = p_id;

    GET DIAGNOSTICS v_updated_count = ROW_COUNT;

    IF v_updated_count = 0 THEN
        -- Nothing was updated, return empty result set
        RETURN;
    END IF;

    -- Return the updated record from the base view
    RETURN QUERY
    SELECT * FROM "__mj_bizappsorders"."vwStandingOrders"
    WHERE "ID" = p_id;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spUpdateStandingOrder'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE UPDATE ON TABLE "__mj_bizappsorders"."StandingOrder" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE UPDATE ON TABLE "__mj_bizappsorders"."StandingOrder" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateStandingOrder" TO "cdp_Developer"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID", "StandingOrderNumber", "CompanyID", "BillToPersonID", "BillToOrganizationID", "ShipToPersonID", "ShipToOrganizationID", "ShipToAddressID", "BillToAddressID", "IsFreeOrder", "FreeOrderReason", "CustomerPaymentMethodID", "PaymentTermsTypeID", "MaxEditions", "StartDate", "EndDate", "Status", "PauseReason", "PauseSource", "PausedAt", "PausedByUserID", "EndedAt", "EndReason", "OwnerUserID", "SalesRepUserID", "LastRunAt", "Notes", "GiftMessage", "GiftCardSignature") ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spUpdateStandingOrder" TO "cdp_Integration"';
        EXECUTE 'GRANT UPDATE ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID", "StandingOrderNumber", "CompanyID", "BillToPersonID", "BillToOrganizationID", "ShipToPersonID", "ShipToOrganizationID", "ShipToAddressID", "BillToAddressID", "IsFreeOrder", "FreeOrderReason", "CustomerPaymentMethodID", "PaymentTermsTypeID", "MaxEditions", "StartDate", "EndDate", "Status", "PauseReason", "PauseSource", "PausedAt", "PausedByUserID", "EndedAt", "EndReason", "OwnerUserID", "SalesRepUserID", "LastRunAt", "Notes", "GiftMessage", "GiftCardSignature") ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Integration"';
    END IF;
END $$;


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the StandingOrder table
------------------------------------------------------------
CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."fn_trg_update_standing_order"()
RETURNS TRIGGER AS $$
BEGIN
    IF NEW."__mj_UpdatedAt" IS NOT DISTINCT FROM OLD."__mj_UpdatedAt" THEN
        NEW."__mj_UpdatedAt" := NOW();
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trg_update_standing_order" ON "__mj_bizappsorders"."StandingOrder";

CREATE TRIGGER "trg_update_standing_order"
BEFORE UPDATE ON "__mj_bizappsorders"."StandingOrder"
FOR EACH ROW
EXECUTE FUNCTION "__mj_bizappsorders"."fn_trg_update_standing_order"();



-- ============================================================
-- PostgreSQL Generated SQL for Entity: MJ_BizApps_Orders: Standing Orders
-- Item: spDeleteStandingOrder
-- ============================================================

------------------------------------------------------------
----- DELETE FUNCTION FOR StandingOrder
------------------------------------------------------------
DO $do$
DECLARE r RECORD;
BEGIN
    FOR r IN SELECT oid::regprocedure AS sig
             FROM pg_proc
             WHERE proname = 'spDeleteStandingOrder'
               AND pronamespace = '__mj_bizappsorders'::regnamespace
    LOOP
        EXECUTE 'DROP FUNCTION ' || r.sig::text;
    END LOOP;
END
$do$;

CREATE OR REPLACE FUNCTION "__mj_bizappsorders"."spDeleteStandingOrder"(
    p_id UUID
) RETURNS TABLE("ID" UUID) AS $$
#variable_conflict use_column
DECLARE
    v_affected_count INTEGER;
BEGIN

    DELETE FROM "__mj_bizappsorders"."StandingOrder"
    WHERE "ID" = p_id;

    GET DIAGNOSTICS v_affected_count = ROW_COUNT;

    IF v_affected_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "ID";
    ELSE
        RETURN QUERY SELECT p_id AS "ID";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$
DECLARE
    r RECORD;
BEGIN
    FOR r IN
        SELECT p.oid::regprocedure AS sig
        FROM pg_catalog.pg_proc p
        JOIN pg_catalog.pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = '__mj_bizappsorders'
          AND p.proname = 'spDeleteStandingOrder'
          AND p.prokind IN ('f', 'p')
    LOOP
        EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM PUBLIC', r.sig);
        IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
            EXECUTE format('REVOKE EXECUTE ON ROUTINE %s FROM %I', r.sig, 'cdp_UI');
        END IF;
    END LOOP;
END $$;
REVOKE DELETE ON TABLE "__mj_bizappsorders"."StandingOrder" FROM PUBLIC;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'REVOKE DELETE ON TABLE "__mj_bizappsorders"."StandingOrder" FROM "cdp_UI"';
    END IF;
END $$;
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteStandingOrder" TO "cdp_Developer"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Developer"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT EXECUTE ON FUNCTION "__mj_bizappsorders"."spDeleteStandingOrder" TO "cdp_Integration"';
        EXECUTE 'GRANT DELETE ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Integration"';
        EXECUTE 'GRANT SELECT ("ID") ON TABLE "__mj_bizappsorders"."StandingOrder" TO "cdp_Integration"';
    END IF;
END $$;
