-- =============================================================================
-- V202701010930 — Gift Message & Card Signature on Orders and Standing Orders
-- =============================================================================
-- Adds nullable GiftMessage (NVARCHAR(1000)) and GiftCardSignature (NVARCHAR(250))
-- across all four order and standing-order tables to support clean default +
-- per-line override semantics and automatic inheritance when a StandingOrder
-- generates a follow-up OrderHeader / OrderLine:
--
--   1. OrderHeader        (order-level default)
--   2. OrderLine          (per-line override)
--   3. StandingOrder      (standing-order-level default for follow-up shipments)
--   4. StandingOrderLine  (per-line override for follow-up shipments)
--
-- RUN CODEGEN AFTER THIS (pnpm run mj:migrate -> mj sync push ->
-- pnpm run mj:codegen -> scripts/append-codegen.sh) so the entity fields,
-- views, CRUD procs, and generated TypeScript subclasses include these columns.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. OrderHeader: GiftMessage, GiftCardSignature
-- -----------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[OrderHeader]
    ADD [GiftMessage] NVARCHAR(1000) NULL,
        [GiftCardSignature] NVARCHAR(250) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional order-level default gift message printed on the packing slip or gift card unless overridden on an individual OrderLine.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeader',
    @level2type = N'COLUMN', @level2name = N'GiftMessage';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional order-level default gift card signature (for example, sender name or team) printed on the packing slip or gift card unless overridden on an individual OrderLine.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeader',
    @level2type = N'COLUMN', @level2name = N'GiftCardSignature';
GO

-- -----------------------------------------------------------------------------
-- 2. OrderLine: GiftMessage, GiftCardSignature
-- -----------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[OrderLine]
    ADD [GiftMessage] NVARCHAR(1000) NULL,
        [GiftCardSignature] NVARCHAR(250) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional per-line gift message override. When NULL or blank, inherits OrderHeader.GiftMessage.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderLine',
    @level2type = N'COLUMN', @level2name = N'GiftMessage';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional per-line gift card signature override. When NULL or blank, inherits OrderHeader.GiftCardSignature.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderLine',
    @level2type = N'COLUMN', @level2name = N'GiftCardSignature';
GO

-- -----------------------------------------------------------------------------
-- 3. StandingOrder: GiftMessage, GiftCardSignature
-- -----------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[StandingOrder]
    ADD [GiftMessage] NVARCHAR(1000) NULL,
        [GiftCardSignature] NVARCHAR(250) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional standing-order-level default gift message propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'StandingOrder',
    @level2type = N'COLUMN', @level2name = N'GiftMessage';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional standing-order-level default gift card signature propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'StandingOrder',
    @level2type = N'COLUMN', @level2name = N'GiftCardSignature';
GO

-- -----------------------------------------------------------------------------
-- 4. StandingOrderLine: GiftMessage, GiftCardSignature
-- -----------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[StandingOrderLine]
    ADD [GiftMessage] NVARCHAR(1000) NULL,
        [GiftCardSignature] NVARCHAR(250) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional per-line gift message override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftMessage.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'StandingOrderLine',
    @level2type = N'COLUMN', @level2name = N'GiftMessage';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional per-line gift card signature override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftCardSignature.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'StandingOrderLine',
    @level2type = N'COLUMN', @level2name = N'GiftCardSignature';
GO

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- =============================================================================


/* SQL text to insert 8 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c0f0bf56-a511-4e9d-97a9-61eb14f315f7' OR (EntityID = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND Name = 'GiftMessage')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'c0f0bf56-a511-4e9d-97a9-61eb14f315f7',
            'A5BEE297-F932-4F69-8A03-1FFD72E57E52', -- Entity: MJ_BizApps_Orders: Standing Order Lines
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'),
            'GiftMessage',
            'Gift Message',
            'Optional per-line gift message override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftMessage.',
            'nvarchar',
            2000,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'afd35452-845e-42e8-bc5f-519fb30ab9eb' OR (EntityID = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND Name = 'GiftCardSignature')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'afd35452-845e-42e8-bc5f-519fb30ab9eb',
            'A5BEE297-F932-4F69-8A03-1FFD72E57E52', -- Entity: MJ_BizApps_Orders: Standing Order Lines
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52'),
            'GiftCardSignature',
            'Gift Card Signature',
            'Optional per-line gift card signature override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftCardSignature.',
            'nvarchar',
            500,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5c4d0595-ed4f-4a89-b958-7cd394113ce7' OR (EntityID = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND Name = 'GiftMessage')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '5c4d0595-ed4f-4a89-b958-7cd394113ce7',
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- Entity: MJ_BizApps_Orders: Order Headers
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
            'GiftMessage',
            'Gift Message',
            'Optional order-level default gift message printed on the packing slip or gift card unless overridden on an individual OrderLine.',
            'nvarchar',
            2000,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'cfd05068-768b-4cdf-b9d8-bcaabea75f49' OR (EntityID = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND Name = 'GiftCardSignature')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            'cfd05068-768b-4cdf-b9d8-bcaabea75f49',
            'FC529BC8-FF09-44A9-B454-26EAFDAC791B', -- Entity: MJ_BizApps_Orders: Order Headers
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'),
            'GiftCardSignature',
            'Gift Card Signature',
            'Optional order-level default gift card signature (for example, sender name or team) printed on the packing slip or gift card unless overridden on an individual OrderLine.',
            'nvarchar',
            500,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '45c9a425-aa59-4cf5-9fc1-e37fd2ba30ea' OR (EntityID = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND Name = 'GiftMessage')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '45c9a425-aa59-4cf5-9fc1-e37fd2ba30ea',
            '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- Entity: MJ_BizApps_Orders: Order Lines
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
            'GiftMessage',
            'Gift Message',
            'Optional per-line gift message override. When NULL or blank, inherits OrderHeader.GiftMessage.',
            'nvarchar',
            2000,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '41359604-106d-4c14-af7c-466e74715bee' OR (EntityID = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND Name = 'GiftCardSignature')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '41359604-106d-4c14-af7c-466e74715bee',
            '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- Entity: MJ_BizApps_Orders: Order Lines
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
            'GiftCardSignature',
            'Gift Card Signature',
            'Optional per-line gift card signature override. When NULL or blank, inherits OrderHeader.GiftCardSignature.',
            'nvarchar',
            500,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '0a876ec6-ab31-4955-9222-23710dbb3833' OR (EntityID = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND Name = 'GiftMessage')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '0a876ec6-ab31-4955-9222-23710dbb3833',
            'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', -- Entity: MJ_BizApps_Orders: Standing Orders
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'),
            'GiftMessage',
            'Gift Message',
            'Optional standing-order-level default gift message propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.',
            'nvarchar',
            2000,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '04abdd10-80e3-4611-9661-8f9e5903d595' OR (EntityID = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND Name = 'GiftCardSignature')) BEGIN
         INSERT INTO [${mjSchema}].[EntityField]
         (
            [ID],
            [EntityID],
            [Sequence],
            [Name],
            [DisplayName],
            [Description],
            [Type],
            [Length],
            [Precision],
            [Scale],
            [AllowsNull],
            [DefaultValue],
            [AutoIncrement],
            [AllowUpdateAPI],
            [IsVirtual],
            [IsComputed],
            [RelatedEntityID],
            [RelatedEntityFieldName],
            [IsNameField],
            [IncludeInUserSearchAPI],
            [IncludeRelatedEntityNameFieldInBaseView],
            [DefaultInView],
            [IsPrimaryKey],
            [IsUnique],
            [RelatedEntityDisplayType],
            [__mj_CreatedAt],
            [__mj_UpdatedAt]
         )
         VALUES
         (
            '04abdd10-80e3-4611-9661-8f9e5903d595',
            'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', -- Entity: MJ_BizApps_Orders: Standing Orders
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658'),
            'GiftCardSignature',
            'Gift Card Signature',
            'Optional standing-order-level default gift card signature propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.',
            'nvarchar',
            500,
            0,
            0,
            1,
            NULL,
            0,
            1,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

/* SQL text to sync entity unique keys (12 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('62794ce8-970b-4994-981b-bb705f68b466', '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB', 'UQ_OrderShipmentLine_Shipment_Line', 'OrderShipmentID,OrderLineID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('59f52263-a253-49ad-82eb-aa83702bb628', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'UQ_OrderShipment_Account_Tracking', 'ShippingProviderAccountID,TrackingNumber', '([TrackingNumber] IS NOT NULL)');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('e14c4351-742c-4caf-b3a6-7ca4e87bc58b', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'UQ_OrderShipment_IdempotencyKey', 'IdempotencyKey', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('1f035027-76e2-4462-a10b-74edd6f35c0d', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'UQ_OrderShipment_Order_Package', 'OrderHeaderID,PackageSequence', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('8f7fe527-4cd3-4c59-9519-9631786c37aa', '76C86153-0719-47BF-8257-5030F0A599C4', 'UQ_ShipmentEventType_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('945e02c0-1f89-44cf-a3c0-69a50c51964b', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'UQ_StandingOrderFulfillment_Line_Product', 'StandingOrderLineID,FulfilledProductID', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('2fca78e0-c845-49b3-9c29-4c5abfcb81a1', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'UQ_StandingOrder_Number', 'StandingOrderNumber', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('a9f0aaa7-f742-4336-85ad-0e40b1771c68', 'A27B912A-865A-4A94-8659-47A0A4FAC2DB', 'UQ_ShippingProvider_Code', 'Code', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('3fbbf603-64a6-4f46-8672-1409438d69c0', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'UQ_StandingOrderLine_Order_LineNumber', 'StandingOrderID,LineNumber', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('c44acc67-3a8b-4d6f-a88c-4e401337b70e', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'UQ_SPA_Company_Default', 'CompanyID', '([IsDefault]=(1))');
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('f76fe5e0-69c6-4a0e-bc89-3b4292c9730a', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'UQ_SPA_Company_Name', 'CompanyID,Name', NULL);
INSERT INTO [${mjSchema}].[EntityUniqueKey] ([ID], [EntityID], [Name], [FieldNames], [FilterDefinition]) VALUES ('e63f8408-443d-4c63-8fa2-b5d516a1074f', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'UQ_OrderShipmentEvent_Dedup', 'OrderShipmentID,CarrierEventKey', NULL);

/* SQL text to sync entity indexes (37 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '18b3ab2f-ebcd-4b04-99b9-bc8daaa60175', '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB', 'IX_OrderShipmentLine_OrderLineID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND existing.[Name] = 'IX_OrderShipmentLine_OrderLineID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '74f80f9b-de20-40d9-a08d-3d9c4cd6a71a', ei.[ID], 'C201C06A-797B-4C0B-8A12-007577934BBA', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND ei.[Name] = 'IX_OrderShipmentLine_OrderLineID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '7100f154-3c57-4f99-a52c-191022c0b050', '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB', 'PK_OrderShipmentLine', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND existing.[Name] = 'PK_OrderShipmentLine');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '970eebfe-e95f-4e84-ac50-9b07b2e30a6f', ei.[ID], '67C3E1FC-B8C6-48CA-8842-79CDA028E9C4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND ei.[Name] = 'PK_OrderShipmentLine' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9b4c5266-4821-493d-9a1b-967fa3f64783', '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB', 'UQ_OrderShipmentLine_Shipment_Line', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND existing.[Name] = 'UQ_OrderShipmentLine_Shipment_Line');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '72db1c63-c459-48b8-b9c7-d20b15763d33', ei.[ID], '39EA6487-6CEC-4054-8CEC-799106983242', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND ei.[Name] = 'UQ_OrderShipmentLine_Shipment_Line' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b9b608ee-d08b-42d2-ab03-d165af8fd919', ei.[ID], 'C201C06A-797B-4C0B-8A12-007577934BBA', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND ei.[Name] = 'UQ_OrderShipmentLine_Shipment_Line' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0ae40d09-21c1-412a-8ffd-cb5efdd89658', '154DCE03-C019-43B0-B293-1E6D93E303A2', 'IX_OutboundEvent_OrderShipmentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([OrderShipmentID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND existing.[Name] = 'IX_OutboundEvent_OrderShipmentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'd789b207-397b-4091-9a07-2639ccbce08e', ei.[ID], '8EB64802-0045-4BF6-8C01-E5E35DB1D2B9', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND ei.[Name] = 'IX_OutboundEvent_OrderShipmentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '1fb25b08-979c-4574-890c-f4537a6c2968', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IX_OrderShipment_Due', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IX_OrderShipment_Due');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '69b4aa7b-ed4c-4b0e-9b20-d354b91625ca', ei.[ID], '99D33A32-40D7-44A5-8D70-073483B0F0B2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IX_OrderShipment_Due' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '54229e42-1e4f-4305-be48-d6317fb9358b', ei.[ID], '1052BBDC-DA40-44A7-8411-748CEDFCE74B', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IX_OrderShipment_Due' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'bf967d6e-8b97-478f-b38d-049d816a58d6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IX_OrderShipment_LabelCreatedAt', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IX_OrderShipment_LabelCreatedAt');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '63796a9e-078f-4341-8016-842c61416001', ei.[ID], 'A40E74D7-0EBE-4AED-889A-D2F76338BC37', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IX_OrderShipment_LabelCreatedAt' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '58423e89-a93a-43a6-88a8-1fdd9023786b', ei.[ID], '7E5DA9F4-2E27-4AEE-8B0E-1E2C74B45239', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IX_OrderShipment_LabelCreatedAt' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '9b86eb97-88ba-4486-baba-5db016773424', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IX_OrderShipment_Open_Track', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([Status] IN (''LabelCreated'', ''InTransit'', ''OutForDelivery'', ''Exception''))', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IX_OrderShipment_Open_Track');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e9ad57be-5b0b-4851-9772-5610fc6f1f16', ei.[ID], 'A40E74D7-0EBE-4AED-889A-D2F76338BC37', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IX_OrderShipment_Open_Track' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '175d6814-5505-4908-90ac-f8340978e0a2', ei.[ID], '446FD0E0-BED5-4766-8648-AF2E7F63504C', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IX_OrderShipment_Open_Track' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'e37e4ace-10b5-44de-996b-20108a94b52b', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IX_OrderShipment_OrderHeaderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IX_OrderShipment_OrderHeaderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '2bce4428-2296-4863-8728-6a07db586009', ei.[ID], '375A97D3-76AE-4C32-8966-F1B03469D576', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IX_OrderShipment_OrderHeaderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6c4803ab-d4d4-4318-ad35-8a9cbb6a7fd2', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'PK_OrderShipment', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'PK_OrderShipment');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'cf7c8e7a-e6ce-4d85-8e3c-bac84bf44329', ei.[ID], 'FCEC901A-B430-49A0-8904-4A658D8A101A', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'PK_OrderShipment' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '60ccdd42-8997-4821-b362-db06da84e6bf', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'UQ_OrderShipment_Account_Tracking', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([TrackingNumber] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'UQ_OrderShipment_Account_Tracking');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5c5a7f1b-e78c-456e-9cf3-94aeb63592f1', ei.[ID], 'A40E74D7-0EBE-4AED-889A-D2F76338BC37', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'UQ_OrderShipment_Account_Tracking' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f8882364-4e36-45b5-a925-7643e46ad71f', ei.[ID], '10B984B1-D3C8-43FC-856C-5352369EE555', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'UQ_OrderShipment_Account_Tracking' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0780ab22-5343-4c3b-a24b-448506da72f5', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'UQ_OrderShipment_IdempotencyKey', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'UQ_OrderShipment_IdempotencyKey');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'dd16aab1-241f-4824-9f93-b5bca9ba5676', ei.[ID], '705E46AB-D0F6-4362-83B9-6735D5DBB63F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'UQ_OrderShipment_IdempotencyKey' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '89842719-e785-496f-9ea1-ee1f3d4e4285', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'UQ_OrderShipment_Order_Package', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'UQ_OrderShipment_Order_Package');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6c240e01-cd7f-49a3-af84-72ddbf015deb', ei.[ID], '375A97D3-76AE-4C32-8966-F1B03469D576', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'UQ_OrderShipment_Order_Package' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1609ec4d-0a27-4997-80f9-c650337e1257', ei.[ID], 'FBB47AFB-A7E3-4FA2-8171-C9EE1F7CA9ED', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'UQ_OrderShipment_Order_Package' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fe58a58d-04c5-493f-95b9-d1b09c26b989', '76C86153-0719-47BF-8257-5030F0A599C4', 'PK_ShipmentEventType', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '76C86153-0719-47BF-8257-5030F0A599C4' AND existing.[Name] = 'PK_ShipmentEventType');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'bbbebe5a-f039-4c61-8bbc-a4d79f22322f', ei.[ID], '9399F397-B9E2-47C5-8C1A-6B330CC6EB4F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '76C86153-0719-47BF-8257-5030F0A599C4' AND ei.[Name] = 'PK_ShipmentEventType' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f6fdf994-b3bb-46e6-b505-13215d78fefa', '76C86153-0719-47BF-8257-5030F0A599C4', 'UQ_ShipmentEventType_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '76C86153-0719-47BF-8257-5030F0A599C4' AND existing.[Name] = 'UQ_ShipmentEventType_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1f5e1fae-48b5-4072-bff3-eca4bfd1362c', ei.[ID], '7CD91F1C-FBC0-4780-8A6B-BF29B41EEED8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '76C86153-0719-47BF-8257-5030F0A599C4' AND ei.[Name] = 'UQ_ShipmentEventType_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5fd3f77c-528e-4358-8dce-341e7c62fd36', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'IX_SOF_Held', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([Status]=''Held'')', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND existing.[Name] = 'IX_SOF_Held');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f5a9f4fb-469c-40ca-b0d0-31d9fce7520f', ei.[ID], '0F2A1572-06BD-412B-8E7C-C3D655027AC7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND ei.[Name] = 'IX_SOF_Held' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0232b71f-54f0-46da-ab7f-6d2a325ac620', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'IX_SOF_OrderHeaderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND existing.[Name] = 'IX_SOF_OrderHeaderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '240b04c3-6afb-4e70-9bd5-3b83dbb0cd18', ei.[ID], 'F9AF7CB4-3D82-4EE4-8396-33450FC68C73', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND ei.[Name] = 'IX_SOF_OrderHeaderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f002b257-5729-493f-b076-f1947df70ae7', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'PK_StandingOrderFulfillment', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND existing.[Name] = 'PK_StandingOrderFulfillment');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '46b545b2-f1f0-4e8e-bb34-bbb546a7705a', ei.[ID], 'DCE908E2-1254-4B7B-8A92-591EDFF0C152', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND ei.[Name] = 'PK_StandingOrderFulfillment' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '4125830d-b537-425f-bf26-426de3373f56', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'UQ_StandingOrderFulfillment_Line_Product', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND existing.[Name] = 'UQ_StandingOrderFulfillment_Line_Product');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '70de9f03-e60b-41d0-931d-ae26dfb335b9', ei.[ID], 'D6E4C70F-A0FF-443F-8A2D-F0408DF830E1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND ei.[Name] = 'UQ_StandingOrderFulfillment_Line_Product' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4fa028e9-ba19-48a2-9378-94c4d4dd9efc', ei.[ID], '016CA8FF-5971-46F3-84C4-3EE691BE025B', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND ei.[Name] = 'UQ_StandingOrderFulfillment_Line_Product' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0901acb4-6eaf-4a03-b98a-ae099bc26ba2', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IX_StandingOrder_BillToOrg', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IX_StandingOrder_BillToOrg');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0728065a-2b4d-4c70-9cd6-51fdfbdf7f43', ei.[ID], '704E4E8C-C89A-4A24-802B-98F916DAF29D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IX_StandingOrder_BillToOrg' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '815913a1-3150-43fb-a3c8-fc8876ce28da', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IX_StandingOrder_BillToPerson', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IX_StandingOrder_BillToPerson');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '957bd802-2103-4771-8b8a-5972763ca317', ei.[ID], '6EB4695B-666A-4929-8848-78768B1E5DC7', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IX_StandingOrder_BillToPerson' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b9b6b71f-fb45-463e-9b62-fb721a6b1fa2', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IX_StandingOrder_CPM', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IX_StandingOrder_CPM');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '34441a21-56ab-4fbc-873f-e6276f05e47b', ei.[ID], 'DA28A7EE-C1C1-4B7D-86AB-F358B889E31D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IX_StandingOrder_CPM' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '341b0ece-334b-4287-9d60-74eda7cee338', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IX_StandingOrder_Status', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IX_StandingOrder_Status');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1827262f-c2df-4598-bbc0-131cbfbdbfed', ei.[ID], '7EC370E1-8129-4EC5-8660-FC2C161A7C6F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IX_StandingOrder_Status' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '1c95b143-ebcb-47d3-98ad-5a5b0f9c3b3f', ei.[ID], '91E3A4C1-0B60-4075-81A1-33D43472B88B', NULL, 2, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IX_StandingOrder_Status' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4c96c044-f1f2-433f-be02-43385fc223b6', ei.[ID], '8C73CF84-6527-4570-85B7-0B24914A1E11', NULL, 3, 'Include', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IX_StandingOrder_Status' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'aa1a4a08-1a6c-4123-a4e0-09d47f32423e', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'PK_StandingOrder', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'PK_StandingOrder');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9ac94dc2-b94c-4efd-8df1-0e6041e96824', ei.[ID], '940A8F53-FF25-4DB1-8A8E-85DFCCA24E7D', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'PK_StandingOrder' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ed5884ab-eb4f-45d4-b31f-2432c6794542', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'UQ_StandingOrder_Number', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'UQ_StandingOrder_Number');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3fa74a54-8c14-42ab-adc4-53df53c47bb4', ei.[ID], 'D7C380FE-746F-4B30-84A2-D4102191F067', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'UQ_StandingOrder_Number' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8b2e6252-bb98-49c0-b365-ad0277c991e9', 'A27B912A-865A-4A94-8659-47A0A4FAC2DB', 'PK_ShippingProvider', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND existing.[Name] = 'PK_ShippingProvider');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4be8d542-7c73-4c0d-90de-7a831f5fa4be', ei.[ID], 'DB28F403-DA96-4180-8EFC-4E935F61C8EB', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND ei.[Name] = 'PK_ShippingProvider' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '88964eb8-50a4-4022-bf77-44b85eba552e', 'A27B912A-865A-4A94-8659-47A0A4FAC2DB', 'UQ_ShippingProvider_Code', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND existing.[Name] = 'UQ_ShippingProvider_Code');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ea70b7f1-839a-4679-955c-c936f92cf028', ei.[ID], 'A44DA4AC-834F-4342-8E9A-073CB9DB46A5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND ei.[Name] = 'UQ_ShippingProvider_Code' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '29c25f67-a18d-4e10-8264-025870fcdbff', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'IX_StandingOrderLine_TrackedProductID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND existing.[Name] = 'IX_StandingOrderLine_TrackedProductID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '301a9cb6-b4dd-41b7-8e98-a4e075a4b60c', ei.[ID], '6296E937-12FD-4138-87DA-9051268F61B3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND ei.[Name] = 'IX_StandingOrderLine_TrackedProductID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd8b59f78-19b8-46e2-8a55-655686bdf42a', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'PK_StandingOrderLine', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND existing.[Name] = 'PK_StandingOrderLine');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'af85918d-40c5-4394-8910-fd5f0683f6a9', ei.[ID], '7F78C314-EC4D-4246-8A0A-D1F32C319448', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND ei.[Name] = 'PK_StandingOrderLine' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '496d3f6e-6861-438f-85e9-9f816ff493bf', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'UQ_StandingOrderLine_Order_LineNumber', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND existing.[Name] = 'UQ_StandingOrderLine_Order_LineNumber');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '9f6139b5-3da6-468b-b842-8bcd790f96db', ei.[ID], 'A759852D-AC76-4557-8B68-EAAF7613F98B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND ei.[Name] = 'UQ_StandingOrderLine_Order_LineNumber' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '760b7ee2-703b-4665-8396-0f23b14a0b24', ei.[ID], '75CC7E57-BA15-4607-8C0A-BCF33398DAE8', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND ei.[Name] = 'UQ_StandingOrderLine_Order_LineNumber' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '6f0d1bc8-41c8-42be-8d42-cd044202d96c', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5', 'IX_Product_SuccessorProductID', 'BTree', 'NONCLUSTERED', 0, 0, 0, '([SuccessorProductID] IS NOT NULL)', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5' AND existing.[Name] = 'IX_Product_SuccessorProductID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '4ebe3580-5c26-41e5-9f1a-169e2ed7c073', ei.[ID], '374CBCD0-42B9-489C-8CE4-65E0BB7EB526', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5' AND ei.[Name] = 'IX_Product_SuccessorProductID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fc24ffb9-27c6-423f-98c2-685830a52e19', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'IX_SPA_Company_Provider', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND existing.[Name] = 'IX_SPA_Company_Provider');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5c5d885e-7a61-4cff-8e30-20693550d931', ei.[ID], 'B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'IX_SPA_Company_Provider' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ede222b4-bf23-42a2-b86e-3813e30ca949', ei.[ID], '62C09E0B-3207-4F89-85A3-CA62D9EC3DFF', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'IX_SPA_Company_Provider' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '175a27dd-d870-449a-bfff-adb8ce5c2ee5', ei.[ID], '881BD189-D661-40E9-893D-9E80EA26F11B', NULL, 3, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'IX_SPA_Company_Provider' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 3);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f534d736-0d1f-496d-9c94-c7f5875d0284', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'PK_ShippingProviderAccount', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND existing.[Name] = 'PK_ShippingProviderAccount');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5cb07ea8-91a2-4fcf-97c0-a4e69c565692', ei.[ID], '5C427828-1E53-4896-832A-48A0F717F6E5', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'PK_ShippingProviderAccount' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'dcfa045b-6af3-43bc-8ee8-b6dfd742cf70', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'UQ_SPA_Company_Default', 'BTree', 'NONCLUSTERED', 1, 0, 0, '([IsDefault]=(1))', 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND existing.[Name] = 'UQ_SPA_Company_Default');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a25d705d-ff8e-4e57-9eb0-382cf9af5aa5', ei.[ID], 'B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'UQ_SPA_Company_Default' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2edda4db-2c94-4736-8324-47e977c4b610', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'UQ_SPA_Company_Name', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND existing.[Name] = 'UQ_SPA_Company_Name');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8ebd7800-b2f8-42f0-a375-b208532f766a', ei.[ID], 'B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'UQ_SPA_Company_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f3fa391a-05b2-43d7-a202-6c2484c30e9b', ei.[ID], 'ED847347-30DF-4068-89E3-E3B649EC69CD', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'UQ_SPA_Company_Name' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '007b3022-974d-4a28-a6a1-d35994c59794', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'IX_OrderShipmentEvent_Shipment_EventAt', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND existing.[Name] = 'IX_OrderShipmentEvent_Shipment_EventAt');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e54b94b5-52c7-410c-8176-de11ae0e83e0', ei.[ID], '9E2D437F-F4F3-41D2-8866-E846B237CCF9', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND ei.[Name] = 'IX_OrderShipmentEvent_Shipment_EventAt' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '672d89bb-ec35-4bf1-b385-ffd25b66c5fe', ei.[ID], 'F22BFFD3-3F60-4FFD-85AA-1B6615CED15F', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND ei.[Name] = 'IX_OrderShipmentEvent_Shipment_EventAt' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'b698f06c-fbeb-4dd9-a4af-1b2506b5efdb', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'PK_OrderShipmentEvent', 'BTree', 'CLUSTERED', 1, 1, 1, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND existing.[Name] = 'PK_OrderShipmentEvent');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '541f352f-fe50-4ee0-a18c-f069f32209dc', ei.[ID], 'F60D702E-28C2-492B-83FA-46AA5E95704F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND ei.[Name] = 'PK_OrderShipmentEvent' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '97e44b67-c6dd-462d-95d0-52aa7b87e85e', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'UQ_OrderShipmentEvent_Dedup', 'BTree', 'NONCLUSTERED', 1, 0, 0, NULL, 0, 'Database', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND existing.[Name] = 'UQ_OrderShipmentEvent_Dedup');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '6544bee4-6441-4f3c-981b-f8b438ad07c6', ei.[ID], '9E2D437F-F4F3-41D2-8866-E846B237CCF9', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND ei.[Name] = 'UQ_OrderShipmentEvent_Dedup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'fe3fd678-c243-4446-8270-d9af368cdf7d', ei.[ID], '2A46A94B-D30B-4C60-802E-9C3EEE96F3C9', NULL, 2, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND ei.[Name] = 'UQ_OrderShipmentEvent_Dedup' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 2);

/* Create IS-A parent field GiftMessage on MJ_BizApps_Orders: Event Order Lines */
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE [ID] = '1d1050a6-7d8a-4e80-b6d6-6815c610d885' OR ([EntityID] = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND [Name] = 'GiftMessage')) BEGIN
               INSERT INTO [${mjSchema}].[EntityField] (
                  [ID], [EntityID], [Name], [Type], [AllowsNull],
                  [Length], [Precision], [Scale],
                  [Sequence], [IsVirtual], [AllowUpdateAPI],
                  [IsPrimaryKey], [IsUnique],
                  [RelatedEntityID], [RelatedEntityFieldName], [RelatedEntityDisplayType],
                  [IncludeRelatedEntityNameFieldInBaseView],
                  [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES (
                  '1d1050a6-7d8a-4e80-b6d6-6815c610d885', '90A1060F-35D6-44A7-9076-A9053BBF60E6', 'GiftMessage',
                  'nvarchar', 1,
                  2000, 0, 0,
                  (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '90A1060F-35D6-44A7-9076-A9053BBF60E6'), 1, 1, 0, 0,
                  NULL, NULL, 'Search',
                  0,
                  GETUTCDATE(), GETUTCDATE())
               END;

/* Create IS-A parent field GiftCardSignature on MJ_BizApps_Orders: Event Order Lines */
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE [ID] = 'c7e88586-ea97-4b74-a2c0-aff920344c23' OR ([EntityID] = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND [Name] = 'GiftCardSignature')) BEGIN
               INSERT INTO [${mjSchema}].[EntityField] (
                  [ID], [EntityID], [Name], [Type], [AllowsNull],
                  [Length], [Precision], [Scale],
                  [Sequence], [IsVirtual], [AllowUpdateAPI],
                  [IsPrimaryKey], [IsUnique],
                  [RelatedEntityID], [RelatedEntityFieldName], [RelatedEntityDisplayType],
                  [IncludeRelatedEntityNameFieldInBaseView],
                  [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES (
                  'c7e88586-ea97-4b74-a2c0-aff920344c23', '90A1060F-35D6-44A7-9076-A9053BBF60E6', 'GiftCardSignature',
                  'nvarchar', 1,
                  500, 0, 0,
                  (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '90A1060F-35D6-44A7-9076-A9053BBF60E6'), 1, 1, 0, 0,
                  NULL, NULL, 'Search',
                  0,
                  GETUTCDATE(), GETUTCDATE())
               END;

/* Update entity timestamp for MJ_BizApps_Orders: Event Order Lines after IS-A field sync */
UPDATE [${mjSchema}].[Entity] SET [__mj_UpdatedAt]=GETUTCDATE() WHERE ID='90A1060F-35D6-44A7-9076-A9053BBF60E6';

/* Create IS-A parent field EditionNumber on MJ_BizApps_Orders: Event Products */
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE [ID] = '2d4ee534-b32f-4408-8298-7ef2b83931f5' OR ([EntityID] = 'B090A662-A97A-4748-B109-2FA716C14651' AND [Name] = 'EditionNumber')) BEGIN
               INSERT INTO [${mjSchema}].[EntityField] (
                  [ID], [EntityID], [Name], [Type], [AllowsNull],
                  [Length], [Precision], [Scale],
                  [Sequence], [IsVirtual], [AllowUpdateAPI],
                  [IsPrimaryKey], [IsUnique],
                  [RelatedEntityID], [RelatedEntityFieldName], [RelatedEntityDisplayType],
                  [IncludeRelatedEntityNameFieldInBaseView],
                  [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES (
                  '2d4ee534-b32f-4408-8298-7ef2b83931f5', 'B090A662-A97A-4748-B109-2FA716C14651', 'EditionNumber',
                  'int', 1,
                  4, 10, 0,
                  (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B090A662-A97A-4748-B109-2FA716C14651'), 1, 1, 0, 0,
                  NULL, NULL, 'Search',
                  0,
                  GETUTCDATE(), GETUTCDATE())
               END;

/* Update entity timestamp for MJ_BizApps_Orders: Event Products after IS-A field sync */
UPDATE [${mjSchema}].[Entity] SET [__mj_UpdatedAt]=GETUTCDATE() WHERE ID='B090A662-A97A-4748-B109-2FA716C14651';

/* SQL text to update display name for field EditionNumber */
UPDATE [${mjSchema}].[EntityField] SET [__mj_UpdatedAt]=GETUTCDATE(), DisplayName = 'Edition Number' WHERE ID = '2D4EE534-B32F-4408-8298-7EF2B83931F5';

/* SQL text to update display name for field GiftMessage */
UPDATE [${mjSchema}].[EntityField] SET [__mj_UpdatedAt]=GETUTCDATE(), DisplayName = 'Gift Message' WHERE ID = '1D1050A6-7D8A-4E80-B6D6-6815C610D885';

/* SQL text to update display name for field GiftCardSignature */
UPDATE [${mjSchema}].[EntityField] SET [__mj_UpdatedAt]=GETUTCDATE(), DisplayName = 'Gift Card Signature' WHERE ID = 'C7E88586-EA97-4B74-A2C0-AFF920344C23';

/* SQL text to sync 3 entity field value row(s) for entity field ID 7EC370E1-8129-4EC5-8660-FC2C161A7C6F */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='9F770C89-5D81-44ED-8D51-ACB27FBD5B43';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=2, [Source]='Check' WHERE ID='53979257-9181-4EB0-8D4B-117D28728F24';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='6D8AA73C-5B48-4B2A-8FE7-FAB90A9046AA';

/* SQL text to sync 4 entity field value row(s) for entity field ID FD097C01-299D-42D3-8574-316A04A297DD */
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=1, [Source]='Check' WHERE ID='50575759-722B-492C-8CC2-B5CD2409F4BD';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=2, [Source]='Check' WHERE ID='4A79D589-1229-46C6-8841-66A355A6F46A';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='B3DB6DA1-1401-418C-8C8C-CB303DBA9A37';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=4, [Source]='Check' WHERE ID='435C6672-6654-4C88-8E61-326E90602444';

/* SQL text to sync 3 entity field value row(s) for entity field ID F08CB325-97E8-4C7D-8E15-901135BEDC6B */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='5322CAE3-E7AE-4F16-8195-0AF0657FB514';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=2, [Source]='Check' WHERE ID='84369E9C-89EF-4833-8EFB-511A5CF854A4';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='095CFBF2-496B-4A06-81A7-81820B62DCEE';

/* SQL text to sync 3 entity field value row(s) for entity field ID FF564E77-8608-4D61-8965-EE37E1368D24 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='277044C0-1876-46F8-828A-302AEA8828AB';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='6AD4046C-CA5E-4941-8726-7E8046ABE6FF';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='3C3E3F4B-68E4-4A78-8EDE-912428125924';

/* SQL text to sync 3 entity field value row(s) for entity field ID 5A4CE57B-E97C-4FA0-8237-F8B0F44F836D */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='6514AC59-AFE2-40DF-828E-457B7A952C70';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=2, [Source]='Check' WHERE ID='B9F5C666-9972-4794-8E00-2599564B4510';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='7ABAEBF2-5BC5-4984-8B64-1CB696372804';

/* SQL text to sync 4 entity field value row(s) for entity field ID 3828C901-A4C9-419B-871D-ACFB9ABB1EB0 */
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=1, [Source]='Check' WHERE ID='0646C769-90B5-4398-80AA-049D78EAFB15';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=2, [Source]='Check' WHERE ID='FDF14BA7-EA45-4CE6-8536-9A9003F40B49';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='E7205336-BFBE-4325-8693-9F8EE70DDA89';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=4, [Source]='Check' WHERE ID='0A28B3E0-05B9-4B49-8886-D4137312057E';

/* SQL text to sync 4 entity field value row(s) for entity field ID 0F2A1572-06BD-412B-8E7C-C3D655027AC7 */
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=1, [Source]='Check' WHERE ID='EDA8DB41-C358-4B82-8AE7-4F939C46C5E9';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='C50F1F51-C00D-4CE6-8DCE-BC36198D4DE2';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='82DA3A91-DE8C-4DDA-867E-FD1C9E79B5F3';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=4, [Source]='Check' WHERE ID='E3DB0603-7D34-4E69-8D97-0B5B9ACC21DE';

/* SQL text to sync 11 entity field value row(s) for entity field ID 99D33A32-40D7-44A5-8D70-073483B0F0B2 */
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=1, [Source]='Check' WHERE ID='9E0F8320-09B8-47FB-8C4D-630EA0316B30';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=2, [Source]='Check' WHERE ID='2C0D3121-9242-4D80-8872-5BAD6CB8DD5D';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='9021C115-DB9B-4120-853B-A0A3E0E64074';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=4, [Source]='Check' WHERE ID='C99DDB96-69D2-484E-8698-82FBDB4AE19B';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='55C0779B-312F-46C1-861C-57A8ECC25364';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=6, [Source]='Check' WHERE ID='FB75D33D-D6C9-43AC-873E-81A644BA7E70';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=7, [Source]='Check' WHERE ID='BC96E0B1-ABE9-4542-8A2E-E1EBB9D85BDC';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=8, [Source]='Check' WHERE ID='6C307023-BA21-4CB9-87CF-F5BF285E6006';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=9, [Source]='Check' WHERE ID='A1EA55B3-FC49-449D-862C-368F6BDBFA51';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=10, [Source]='Check' WHERE ID='70666DD6-5DB8-4285-8E8E-E80F73DF7C64';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='52F6F483-103A-432A-87FD-8AD3FA383F25';

/* SQL text to sync 3 entity field value row(s) for entity field ID DB2CCB5E-5DFE-41B3-80C0-9BF8027EA2B2 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='E391DD30-403A-4FA2-85A4-EEB9263D7865';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='238CB0CC-A7C3-40D6-8431-F1CBEBB0FFEF';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='D484CF75-B0D2-4513-807E-C61D9872D28C';

/* SQL text to sync 2 entity field value row(s) for entity field ID 368110A2-3847-4589-81C7-C69E39C03B03 */
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=1, [Source]='Check' WHERE ID='0103CD7F-BE1F-4185-8E11-DF5C2E608C65';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=2, [Source]='Check' WHERE ID='5AFDAC68-2BB0-4F5F-8F07-C1B134D46E35';

/* SQL text to sync 3 entity field value row(s) for entity field ID 5214C1CF-7583-469C-AA86-D1699063A784 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='AA963DF3-6519-41F0-8ED2-8A922E29170B';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='B4695A3D-36E3-4F7F-9832-85A31C3B8327';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='868C353E-0ED6-45F2-9978-EC196BE0A12E';

/* SQL text to sync 7 entity field value row(s) for entity field ID 5F675CC0-A55E-481B-8A2B-BA8D2729C43E */
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=1, [Source]='Check' WHERE ID='BCE4F1D7-D6E6-4FC6-8EED-BBFD3439194B';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=2, [Source]='Check' WHERE ID='0961A149-D3FC-49B1-8720-B003E35A91A5';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='6837402A-BFF9-45A9-8606-87C179AF3DCE';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=4, [Source]='Check' WHERE ID='055B5B30-AA3A-4637-8547-F93222176BFE';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=5, [Source]='Check' WHERE ID='CAE5C7B6-78CC-46F8-8FAA-409D3B5409B1';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=6, [Source]='Check' WHERE ID='E88675AE-6FD3-4C5F-872C-032713DE956B';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='5E1CF689-E3BE-45D4-8977-B7738ABE2872';

/* SQL text to sync 4 entity field value row(s) for entity field ID 7D5AF92A-7775-4671-8119-F953777E4080 */
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=1, [Source]='Check' WHERE ID='B8B31D0A-1F42-48CF-8AD6-DF912EE97669';
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='47CF2FB5-3D4A-4F05-8E73-070F83BD08D3';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=3, [Source]='Check' WHERE ID='21500835-548E-4509-8507-77352ADCFCFB';
UPDATE [${mjSchema}].[EntityFieldValue] SET Sequence=4, [Source]='Check' WHERE ID='AB75C2B1-C57F-4998-8F23-295AC69C8AD2';

/* SQL text to sync 1 entity field value row(s) for entity field ID 65BC9DF4-88EC-46F9-BE8C-E66740B7EAD1 */
UPDATE [${mjSchema}].[EntityFieldValue] SET [Source]='Check' WHERE ID='296D0888-AC0F-4AA4-87E1-9B6E47CEEF91';

/* Deterministic search-flag hygiene — clear AllowUserSearchAPI */

         UPDATE [${mjSchema}].[Entity]
         SET [AllowUserSearchAPI] = 0
         WHERE [ID] IN (
            SELECT e.[ID]
            FROM [${mjSchema}].[Entity] e
            WHERE e.[AllowUserSearchAPI] = 1
              AND e.[AutoUpdateAllowUserSearchAPI] = 1
              AND e.[VirtualEntity] = 0
              AND ISNULL(e.[FullTextSearchEnabled], 0) = 0
              AND e.[SchemaName] IN ('${flyway:defaultSchema}')
              AND NOT EXISTS (
               SELECT 1 FROM [${mjSchema}].[EntityField] f2
               WHERE f2.[EntityID] = e.[ID]
                 AND f2.[IncludeInUserSearchAPI] = 1
            )
         );


/* Create Entity Relationship: MJ_BizApps_Orders: Standing Order Lines -> MJ_BizApps_Orders: Standing Order Fulfillments (One To Many via StandingOrderLineID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '16f38b2d-b73f-44fd-9770-32d3bec28e8a' OR ([EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [RelatedEntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [RelatedEntityJoinField] = 'StandingOrderLineID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('16f38b2d-b73f-44fd-9770-32d3bec28e8a', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'StandingOrderLineID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Credential Types -> MJ_BizApps_Orders: Shipping Providers (One To Many via CredentialTypeID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '0413ae30-476d-462b-b700-a7f366014483' OR ([EntityID] = 'D512FF2E-A140-45A2-979A-20657AB77137' AND [RelatedEntityID] = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND [RelatedEntityJoinField] = 'CredentialTypeID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('0413ae30-476d-462b-b700-a7f366014483', 'D512FF2E-A140-45A2-979A-20657AB77137', 'A27B912A-865A-4A94-8659-47A0A4FAC2DB', 'CredentialTypeID', 'One To Many', 1, 1, 8, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Order Headers -> MJ_BizApps_Orders: Standing Order Fulfillments (One To Many via OrderHeaderID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '33711aad-f3dc-471e-bdfd-9a9a7c6d6fa6' OR ([EntityID] = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND [RelatedEntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [RelatedEntityJoinField] = 'OrderHeaderID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('33711aad-f3dc-471e-bdfd-9a9a7c6d6fa6', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'OrderHeaderID', 'One To Many', 1, 1, 17, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Order Headers -> MJ_BizApps_Orders: Order Shipments (One To Many via OrderHeaderID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'b3906781-d502-4d3a-b0ff-2fcabfa7fc00' OR ([EntityID] = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND [RelatedEntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityJoinField] = 'OrderHeaderID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('b3906781-d502-4d3a-b0ff-2fcabfa7fc00', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'OrderHeaderID', 'One To Many', 1, 1, 18, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Orders: Products -> MJ_BizApps_Orders: Standing Order Lines (One To Many via TrackedProductID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '45c6804b-9fe6-42db-ab07-efdede75c8e2' OR ([EntityID] = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5' AND [RelatedEntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [RelatedEntityJoinField] = 'TrackedProductID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('45c6804b-9fe6-42db-ab07-efdede75c8e2', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'TrackedProductID', 'One To Many', 1, 1, 12, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Products -> MJ_BizApps_Orders: Standing Order Fulfillments (One To Many via FulfilledProductID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '478f1f72-0811-433a-ae0f-c2d0bcdc280a' OR ([EntityID] = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5' AND [RelatedEntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [RelatedEntityJoinField] = 'FulfilledProductID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('478f1f72-0811-433a-ae0f-c2d0bcdc280a', 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'FulfilledProductID', 'One To Many', 1, 1, 13, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Shipping Providers -> MJ_BizApps_Orders: Shipping Provider Accounts (One To Many via ShippingProviderID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '05952e86-abc2-474d-a9b9-eaddc4899e92' OR ([EntityID] = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND [RelatedEntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [RelatedEntityJoinField] = 'ShippingProviderID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('05952e86-abc2-474d-a9b9-eaddc4899e92', 'A27B912A-865A-4A94-8659-47A0A4FAC2DB', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'ShippingProviderID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Orders: Customer Payment Methods -> MJ_BizApps_Orders: Standing Orders (One To Many via CustomerPaymentMethodID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '03622d0b-0700-4c86-95cd-5e1ffdff11c1' OR ([EntityID] = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'CustomerPaymentMethodID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('03622d0b-0700-4c86-95cd-5e1ffdff11c1', 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'CustomerPaymentMethodID', 'One To Many', 1, 1, 3, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Shipment Event Types -> MJ_BizApps_Orders: Order Shipment Events (One To Many via ShipmentEventTypeID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '0ff2f45c-ac81-4189-bfd4-5921e7de0f91' OR ([EntityID] = '76C86153-0719-47BF-8257-5030F0A599C4' AND [RelatedEntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND [RelatedEntityJoinField] = 'ShipmentEventTypeID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('0ff2f45c-ac81-4189-bfd4-5921e7de0f91', '76C86153-0719-47BF-8257-5030F0A599C4', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'ShipmentEventTypeID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Orders: Order Lines -> MJ_BizApps_Orders: Order Shipment Lines (One To Many via OrderLineID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '14fea7cb-042a-4875-ae0e-5ce518c09c9a' OR ([EntityID] = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND [RelatedEntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND [RelatedEntityJoinField] = 'OrderLineID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('14fea7cb-042a-4875-ae0e-5ce518c09c9a', '66D82C24-9C9F-4CD6-B019-53C20274AB00', '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB', 'OrderLineID', 'One To Many', 1, 1, 19, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Order Lines -> MJ_BizApps_Orders: Standing Order Fulfillments (One To Many via OrderLineID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '6471ac1c-0170-4223-ab1d-5a8fe3bb175e' OR ([EntityID] = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND [RelatedEntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [RelatedEntityJoinField] = 'OrderLineID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('6471ac1c-0170-4223-ab1d-5a8fe3bb175e', '66D82C24-9C9F-4CD6-B019-53C20274AB00', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'OrderLineID', 'One To Many', 1, 1, 20, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Companies -> MJ_BizApps_Orders: Standing Orders (One To Many via CompanyID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '30512b08-7a94-434c-93e7-60991436360b' OR ([EntityID] = 'D4238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'CompanyID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('30512b08-7a94-434c-93e7-60991436360b', 'D4238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'CompanyID', 'One To Many', 1, 1, 42, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Companies -> MJ_BizApps_Orders: Shipping Provider Accounts (One To Many via CompanyID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '635d45a7-9594-4f6d-af62-da0546437377' OR ([EntityID] = 'D4238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [RelatedEntityJoinField] = 'CompanyID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('635d45a7-9594-4f6d-af62-da0546437377', 'D4238F34-2837-EF11-86D4-6045BDEE16E6', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'CompanyID', 'One To Many', 1, 1, 43, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Orders: Standing Order Lines (One To Many via PausedByUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '229a2d7c-896b-40a6-bf4a-906675a32ad5' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [RelatedEntityJoinField] = 'PausedByUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('229a2d7c-896b-40a6-bf4a-906675a32ad5', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'PausedByUserID', 'One To Many', 1, 1, 207, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Orders: Standing Order Fulfillments (One To Many via ResolvedByUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'e94922a6-bcc9-4745-96f5-e576ea51d2fa' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [RelatedEntityJoinField] = 'ResolvedByUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('e94922a6-bcc9-4745-96f5-e576ea51d2fa', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'ResolvedByUserID', 'One To Many', 1, 1, 208, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Orders: Standing Orders (One To Many via PausedByUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '84d39462-e74e-41e5-bcee-da368c7014ba' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'PausedByUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('84d39462-e74e-41e5-bcee-da368c7014ba', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'PausedByUserID', 'One To Many', 1, 1, 209, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Orders: Standing Orders (One To Many via OwnerUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '9179698f-e032-4c93-9100-3327a9430cbb' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'OwnerUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('9179698f-e032-4c93-9100-3327a9430cbb', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'OwnerUserID', 'One To Many', 1, 1, 210, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Orders: Standing Orders (One To Many via SalesRepUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '237aae0b-0dec-47e9-aaeb-e168753d16a9' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'SalesRepUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('237aae0b-0dec-47e9-aaeb-e168753d16a9', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'SalesRepUserID', 'One To Many', 1, 1, 211, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Users -> MJ_BizApps_Orders: Order Shipment Events (One To Many via RecordedByUserID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '6087d178-85d2-4d0c-9c7e-d1e687f59b30' OR ([EntityID] = 'E1238F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND [RelatedEntityJoinField] = 'RecordedByUserID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('6087d178-85d2-4d0c-9c7e-d1e687f59b30', 'E1238F34-2837-EF11-86D4-6045BDEE16E6', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'RecordedByUserID', 'One To Many', 1, 1, 212, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Files -> MJ_BizApps_Orders: Order Shipments (One To Many via LabelFileID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '14ee0f94-b4b1-4dd3-a97a-45a76c9931a2' OR ([EntityID] = '29248F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityJoinField] = 'LabelFileID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('14ee0f94-b4b1-4dd3-a97a-45a76c9931a2', '29248F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'LabelFileID', 'One To Many', 1, 1, 18, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ: Files -> MJ_BizApps_Orders: Order Shipments (One To Many via PackingSlipFileID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'be716c9b-35c2-40fc-9758-52e474f9c8d2' OR ([EntityID] = '29248F34-2837-EF11-86D4-6045BDEE16E6' AND [RelatedEntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityJoinField] = 'PackingSlipFileID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('be716c9b-35c2-40fc-9758-52e474f9c8d2', '29248F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'PackingSlipFileID', 'One To Many', 1, 1, 19, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Payment Terms Types -> MJ_BizApps_Orders: Standing Orders (One To Many via PaymentTermsTypeID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '9c616069-5200-49ec-b9da-542f39bd51fa' OR ([EntityID] = 'F6B29704-686E-47BF-B01C-61F7B99BDFFD' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'PaymentTermsTypeID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('9c616069-5200-49ec-b9da-542f39bd51fa', 'F6B29704-686E-47BF-B01C-61F7B99BDFFD', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'PaymentTermsTypeID', 'One To Many', 1, 1, 5, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Common: Organizations -> MJ_BizApps_Orders: Standing Orders (One To Many via BillToOrganizationID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'ad58150d-b352-44ea-b541-936024d8fca8' OR ([EntityID] = 'C70448F9-9792-41D7-A82C-784B66429D54' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'BillToOrganizationID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('ad58150d-b352-44ea-b541-936024d8fca8', 'C70448F9-9792-41D7-A82C-784B66429D54', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'BillToOrganizationID', 'One To Many', 1, 1, 22, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Common: Organizations -> MJ_BizApps_Orders: Standing Orders (One To Many via ShipToOrganizationID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '91f8b196-3435-49fd-a5f6-266c494b56cd' OR ([EntityID] = 'C70448F9-9792-41D7-A82C-784B66429D54' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'ShipToOrganizationID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('91f8b196-3435-49fd-a5f6-266c494b56cd', 'C70448F9-9792-41D7-A82C-784B66429D54', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'ShipToOrganizationID', 'One To Many', 1, 1, 23, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Common: Organizations -> MJ_BizApps_Orders: Order Shipments (One To Many via ShipToOrganizationID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'f31d64f7-1c0f-44f0-b9f4-5e817ca407d6' OR ([EntityID] = 'C70448F9-9792-41D7-A82C-784B66429D54' AND [RelatedEntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityJoinField] = 'ShipToOrganizationID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('f31d64f7-1c0f-44f0-b9f4-5e817ca407d6', 'C70448F9-9792-41D7-A82C-784B66429D54', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'ShipToOrganizationID', 'One To Many', 1, 1, 24, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Standing Orders -> MJ_BizApps_Orders: Standing Order Lines (One To Many via StandingOrderID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'd679090a-991e-4d11-a64d-f14256d97ca0' OR ([EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [RelatedEntityJoinField] = 'StandingOrderID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('d679090a-991e-4d11-a64d-f14256d97ca0', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'StandingOrderID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ: Credentials -> MJ_BizApps_Orders: Shipping Provider Accounts (One To Many via CredentialID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '073eaa45-e042-40e1-a2f6-6c0dfc8240d7' OR ([EntityID] = '7E023DDF-82C6-4B0C-9650-8D35699B9FD0' AND [RelatedEntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [RelatedEntityJoinField] = 'CredentialID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('073eaa45-e042-40e1-a2f6-6c0dfc8240d7', '7E023DDF-82C6-4B0C-9650-8D35699B9FD0', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'CredentialID', 'One To Many', 1, 1, 21, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Shipping Provider Accounts -> MJ_BizApps_Orders: Order Shipments (One To Many via ShippingProviderAccountID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '2eb18f19-dc38-4c82-b2a1-1b3bcfac1b20' OR ([EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [RelatedEntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityJoinField] = 'ShippingProviderAccountID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('2eb18f19-dc38-4c82-b2a1-1b3bcfac1b20', 'C77B0926-26A9-4452-8ED4-D72F96A66729', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'ShippingProviderAccountID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Common: People -> MJ_BizApps_Orders: Standing Orders (One To Many via BillToPersonID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '55409061-ce3a-4d78-ba22-8cee47e544a8' OR ([EntityID] = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'BillToPersonID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('55409061-ce3a-4d78-ba22-8cee47e544a8', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'BillToPersonID', 'One To Many', 1, 1, 46, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Common: People -> MJ_BizApps_Orders: Standing Orders (One To Many via ShipToPersonID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'acfde37c-5607-4e50-97ef-1b025ee804e2' OR ([EntityID] = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'ShipToPersonID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('acfde37c-5607-4e50-97ef-1b025ee804e2', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'ShipToPersonID', 'One To Many', 1, 1, 47, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Common: People -> MJ_BizApps_Orders: Order Shipments (One To Many via ShipToPersonID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '3ff63a12-0e7e-4013-869e-5a539cc09b62' OR ([EntityID] = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F' AND [RelatedEntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityJoinField] = 'ShipToPersonID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('3ff63a12-0e7e-4013-869e-5a539cc09b62', '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'ShipToPersonID', 'One To Many', 1, 1, 48, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Orders: Order Shipments -> MJ_BizApps_Orders: Outbound Events (One To Many via OrderShipmentID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'e799fc68-5f4c-461b-81e0-7d446ce68b38' OR ([EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityID] = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND [RelatedEntityJoinField] = 'OrderShipmentID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('e799fc68-5f4c-461b-81e0-7d446ce68b38', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', '154DCE03-C019-43B0-B293-1E6D93E303A2', 'OrderShipmentID', 'One To Many', 1, 1, 1, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Orders: Order Shipments -> MJ_BizApps_Orders: Order Shipment Lines (One To Many via OrderShipmentID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'ab351763-5234-4d46-9183-e455d9b4a358' OR ([EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityID] = '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB' AND [RelatedEntityJoinField] = 'OrderShipmentID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('ab351763-5234-4d46-9183-e455d9b4a358', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', '02DC91AC-F8FF-4C02-8CC9-4F782837ACCB', 'OrderShipmentID', 'One To Many', 1, 1, 2, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Orders: Order Shipments -> MJ_BizApps_Orders: Order Shipment Events (One To Many via OrderShipmentID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '4196fe9e-cc2d-4411-b0ae-72be9388e21c' OR ([EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND [RelatedEntityJoinField] = 'OrderShipmentID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('4196fe9e-cc2d-4411-b0ae-72be9388e21c', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'OrderShipmentID', 'One To Many', 1, 1, 3, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Common: Addresses -> MJ_BizApps_Orders: Standing Orders (One To Many via ShipToAddressID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '2f8a358c-40fe-4ae1-846e-7ac550e3d948' OR ([EntityID] = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'ShipToAddressID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('2f8a358c-40fe-4ae1-846e-7ac550e3d948', '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'ShipToAddressID', 'One To Many', 1, 1, 7, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Common: Addresses -> MJ_BizApps_Orders: Standing Orders (One To Many via BillToAddressID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '0b237df2-dfd2-45c6-8c77-d2bc586ac1ea' OR ([EntityID] = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E' AND [RelatedEntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [RelatedEntityJoinField] = 'BillToAddressID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('0b237df2-dfd2-45c6-8c77-d2bc586ac1ea', '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'BillToAddressID', 'One To Many', 1, 1, 8, GETUTCDATE(), GETUTCDATE())
   END;
                    
/* Create Entity Relationship: MJ_BizApps_Common: Addresses -> MJ_BizApps_Orders: Shipping Provider Accounts (One To Many via ShipFromAddressID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'cea57f17-f524-4b87-8808-0200a4e2c935' OR ([EntityID] = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E' AND [RelatedEntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [RelatedEntityJoinField] = 'ShipFromAddressID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('cea57f17-f524-4b87-8808-0200a4e2c935', '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'ShipFromAddressID', 'One To Many', 1, 1, 9, GETUTCDATE(), GETUTCDATE())
   END;


/* Create Entity Relationship: MJ_BizApps_Common: Addresses -> MJ_BizApps_Orders: Order Shipments (One To Many via ShipToAddressID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = '6a2b973b-9819-4c73-9e53-7a5a3457acf2' OR ([EntityID] = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E' AND [RelatedEntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [RelatedEntityJoinField] = 'ShipToAddressID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('6a2b973b-9819-4c73-9e53-7a5a3457acf2', '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'ShipToAddressID', 'One To Many', 1, 1, 10, GETUTCDATE(), GETUTCDATE())
   END;

/* Index for Foreign Keys for EventOrderLine */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key PersonID in table EventOrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_EventOrderLine_PersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[EventOrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[EventOrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_EventOrderLine_PersonID ON [${flyway:defaultSchema}].[EventOrderLine] ([PersonID]);

/* Base View SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: vwEventOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Event Order Lines
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  EventOrderLine
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwEventOrderLines]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwEventOrderLines];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwEventOrderLines]
AS
SELECT
    e.*,
    __mj_isa_p1.[OrderHeaderID],
    __mj_isa_p1.[ProductID],
    __mj_isa_p1.[CompanyID],
    __mj_isa_p1.[LineNumber],
    __mj_isa_p1.[Quantity],
    __mj_isa_p1.[UnitPrice],
    __mj_isa_p1.[ProductPriceID],
    __mj_isa_p1.[DiscountPct],
    __mj_isa_p1.[DiscountAmount],
    __mj_isa_p1.[LineTotalNet],
    __mj_isa_p1.[ChargeAmount],
    __mj_isa_p1.[LineTax],
    __mj_isa_p1.[LineTotalGross],
    __mj_isa_p1.[ShipToAddressID],
    __mj_isa_p1.[ShipToOrganizationID],
    __mj_isa_p1.[ShipToPersonID],
    __mj_isa_p1.[RenewsSubscriptionID],
    __mj_isa_p1.[ServicePeriodStart],
    __mj_isa_p1.[ServicePeriodEnd],
    __mj_isa_p1.[FulfillmentStatus],
    __mj_isa_p1.[ReversesOrderLineID],
    __mj_isa_p1.[SourceBundleProductID],
    __mj_isa_p1.[ParentOrderLineID],
    __mj_isa_p1.[IsRollupParent],
    __mj_isa_p1.[IsQuantityOverridden],
    __mj_isa_p1.[SubscriptionID],
    __mj_isa_p1.[Description],
    __mj_isa_p1.[JournalEntryID],
    __mj_isa_p1.[PriceOverridden],
    __mj_isa_p1.[PriceOverrideReason],
    __mj_isa_p1.[DimensionID],
    __mj_isa_p1.[DimensionValueID],
    __mj_isa_p1.[BilledToDate],
    __mj_isa_p1.[RecognizedToDate],
    __mj_isa_p1.[ShipToAddressSnapshot],
    __mj_isa_p1.[SubscriptionAction],
    __mj_isa_p1.[AcknowledgesCoverageOverlap],
    __mj_isa_p1.[ExtendedAmount],
    __mj_isa_p1.[CoverageOverlapReason],
    __mj_isa_p1.[ScheduleReduction],
    __mj_isa_p1.[CreditMemoAmount],
    __mj_isa_p1.[InvoiceText],
    __mj_isa_p1.[GiftMessage],
    __mj_isa_p1.[GiftCardSignature],
    mjBizAppsCommonPerson_PersonID.[DisplayName] AS [Person]
FROM
    [${flyway:defaultSchema}].[EventOrderLine] AS e
INNER JOIN
    [${flyway:defaultSchema}].[OrderLine] AS __mj_isa_p1
  ON
    [e].[ID] = __mj_isa_p1.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PersonID
  ON
    [e].[PersonID] = mjBizAppsCommonPerson_PersonID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: Permissions for vwEventOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spCreateEventOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR EventOrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateEventOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateEventOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateEventOrderLine]
    @ID uniqueidentifier = NULL,
    @CheckInAt_Clear bit = 0,
    @CheckInAt datetimeoffset = NULL,
    @PersonID uniqueidentifier,
    @DietaryPreferences_Clear bit = 0,
    @DietaryPreferences nvarchar(500) = NULL,
    @Allergies_Clear bit = 0,
    @Allergies nvarchar(500) = NULL,
    @Comments_Clear bit = 0,
    @Comments nvarchar(2000) = NULL,
    @AttendanceStatus nvarchar(20) = NULL,
    @BadgePrintedAt_Clear bit = 0,
    @BadgePrintedAt datetimeoffset = NULL,
    @BadgeName_Clear bit = 0,
    @BadgeName nvarchar(200) = NULL,
    @BadgeCompany_Clear bit = 0,
    @BadgeCompany nvarchar(200) = NULL,
    @BadgeTitle_Clear bit = 0,
    @BadgeTitle nvarchar(200) = NULL,
    @TicketTier_Clear bit = 0,
    @TicketTier nvarchar(50) = NULL,
    @TableAssignment_Clear bit = 0,
    @TableAssignment nvarchar(100) = NULL,
    @SpecialRequests_Clear bit = 0,
    @SpecialRequests nvarchar(2000) = NULL,
    @CheckInNotes_Clear bit = 0,
    @CheckInNotes nvarchar(2000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ActualID UNIQUEIDENTIFIER = ISNULL(@ID, NEWID())
    INSERT INTO
    [${flyway:defaultSchema}].[EventOrderLine]
        (
            [CheckInAt],
                [PersonID],
                [DietaryPreferences],
                [Allergies],
                [Comments],
                [AttendanceStatus],
                [BadgePrintedAt],
                [BadgeName],
                [BadgeCompany],
                [BadgeTitle],
                [TicketTier],
                [TableAssignment],
                [SpecialRequests],
                [CheckInNotes],
                [ID]
        )
    VALUES
        (
            CASE WHEN @CheckInAt_Clear = 1 THEN NULL ELSE ISNULL(@CheckInAt, NULL) END,
                @PersonID,
                CASE WHEN @DietaryPreferences_Clear = 1 THEN NULL ELSE ISNULL(@DietaryPreferences, NULL) END,
                CASE WHEN @Allergies_Clear = 1 THEN NULL ELSE ISNULL(@Allergies, NULL) END,
                CASE WHEN @Comments_Clear = 1 THEN NULL ELSE ISNULL(@Comments, NULL) END,
                ISNULL(@AttendanceStatus, 'Registered'),
                CASE WHEN @BadgePrintedAt_Clear = 1 THEN NULL ELSE ISNULL(@BadgePrintedAt, NULL) END,
                CASE WHEN @BadgeName_Clear = 1 THEN NULL ELSE ISNULL(@BadgeName, NULL) END,
                CASE WHEN @BadgeCompany_Clear = 1 THEN NULL ELSE ISNULL(@BadgeCompany, NULL) END,
                CASE WHEN @BadgeTitle_Clear = 1 THEN NULL ELSE ISNULL(@BadgeTitle, NULL) END,
                CASE WHEN @TicketTier_Clear = 1 THEN NULL ELSE ISNULL(@TicketTier, NULL) END,
                CASE WHEN @TableAssignment_Clear = 1 THEN NULL ELSE ISNULL(@TableAssignment, NULL) END,
                CASE WHEN @SpecialRequests_Clear = 1 THEN NULL ELSE ISNULL(@SpecialRequests, NULL) END,
                CASE WHEN @CheckInNotes_Clear = 1 THEN NULL ELSE ISNULL(@CheckInNotes, NULL) END,
                @ActualID
        )
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwEventOrderLines] WHERE [ID] = @ActualID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateEventOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateEventOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateEventOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Event Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateEventOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateEventOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateEventOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spUpdateEventOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR EventOrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateEventOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateEventOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateEventOrderLine]
    @ID uniqueidentifier,
    @CheckInAt_Clear bit = 0,
    @CheckInAt datetimeoffset = NULL,
    @PersonID uniqueidentifier = NULL,
    @DietaryPreferences_Clear bit = 0,
    @DietaryPreferences nvarchar(500) = NULL,
    @Allergies_Clear bit = 0,
    @Allergies nvarchar(500) = NULL,
    @Comments_Clear bit = 0,
    @Comments nvarchar(2000) = NULL,
    @AttendanceStatus nvarchar(20) = NULL,
    @BadgePrintedAt_Clear bit = 0,
    @BadgePrintedAt datetimeoffset = NULL,
    @BadgeName_Clear bit = 0,
    @BadgeName nvarchar(200) = NULL,
    @BadgeCompany_Clear bit = 0,
    @BadgeCompany nvarchar(200) = NULL,
    @BadgeTitle_Clear bit = 0,
    @BadgeTitle nvarchar(200) = NULL,
    @TicketTier_Clear bit = 0,
    @TicketTier nvarchar(50) = NULL,
    @TableAssignment_Clear bit = 0,
    @TableAssignment nvarchar(100) = NULL,
    @SpecialRequests_Clear bit = 0,
    @SpecialRequests nvarchar(2000) = NULL,
    @CheckInNotes_Clear bit = 0,
    @CheckInNotes nvarchar(2000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[EventOrderLine]
    SET
        [CheckInAt] = CASE WHEN @CheckInAt_Clear = 1 THEN NULL ELSE ISNULL(@CheckInAt, [CheckInAt]) END,
        [PersonID] = ISNULL(@PersonID, [PersonID]),
        [DietaryPreferences] = CASE WHEN @DietaryPreferences_Clear = 1 THEN NULL ELSE ISNULL(@DietaryPreferences, [DietaryPreferences]) END,
        [Allergies] = CASE WHEN @Allergies_Clear = 1 THEN NULL ELSE ISNULL(@Allergies, [Allergies]) END,
        [Comments] = CASE WHEN @Comments_Clear = 1 THEN NULL ELSE ISNULL(@Comments, [Comments]) END,
        [AttendanceStatus] = ISNULL(@AttendanceStatus, [AttendanceStatus]),
        [BadgePrintedAt] = CASE WHEN @BadgePrintedAt_Clear = 1 THEN NULL ELSE ISNULL(@BadgePrintedAt, [BadgePrintedAt]) END,
        [BadgeName] = CASE WHEN @BadgeName_Clear = 1 THEN NULL ELSE ISNULL(@BadgeName, [BadgeName]) END,
        [BadgeCompany] = CASE WHEN @BadgeCompany_Clear = 1 THEN NULL ELSE ISNULL(@BadgeCompany, [BadgeCompany]) END,
        [BadgeTitle] = CASE WHEN @BadgeTitle_Clear = 1 THEN NULL ELSE ISNULL(@BadgeTitle, [BadgeTitle]) END,
        [TicketTier] = CASE WHEN @TicketTier_Clear = 1 THEN NULL ELSE ISNULL(@TicketTier, [TicketTier]) END,
        [TableAssignment] = CASE WHEN @TableAssignment_Clear = 1 THEN NULL ELSE ISNULL(@TableAssignment, [TableAssignment]) END,
        [SpecialRequests] = CASE WHEN @SpecialRequests_Clear = 1 THEN NULL ELSE ISNULL(@SpecialRequests, [SpecialRequests]) END,
        [CheckInNotes] = CASE WHEN @CheckInNotes_Clear = 1 THEN NULL ELSE ISNULL(@CheckInNotes, [CheckInNotes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwEventOrderLines] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwEventOrderLines]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the EventOrderLine table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateEventOrderLine]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateEventOrderLine];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateEventOrderLine
ON [${flyway:defaultSchema}].[EventOrderLine]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[EventOrderLine]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[EventOrderLine] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Event Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Event Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Order Lines
-- Item: spDeleteEventOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR EventOrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteEventOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteEventOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteEventOrderLine]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[EventOrderLine]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Event Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventOrderLine] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for EventProduct */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Products
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key VenueAddressID in table EventProduct
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_EventProduct_VenueAddressID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[EventProduct]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[EventProduct]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'VenueAddressID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_EventProduct_VenueAddressID ON [${flyway:defaultSchema}].[EventProduct] ([VenueAddressID]);

/* Base View SQL for MJ_BizApps_Orders: Event Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Products
-- Item: vwEventProducts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Event Products
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  EventProduct
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwEventProducts]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwEventProducts];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwEventProducts]
AS
SELECT
    e.*,
    __mj_isa_p1.[Name],
    __mj_isa_p1.[SKU],
    __mj_isa_p1.[ProductTypeID],
    __mj_isa_p1.[ProductCategoryID],
    __mj_isa_p1.[CompanyID],
    __mj_isa_p1.[Status],
    __mj_isa_p1.[SuccessorProductID],
    __mj_isa_p1.[AvailableFrom],
    __mj_isa_p1.[AvailableTo],
    __mj_isa_p1.[RevenueRecognitionTypeID],
    __mj_isa_p1.[StandaloneSellingPrice],
    __mj_isa_p1.[SubscriptionTypeID],
    __mj_isa_p1.[IsTaxable],
    __mj_isa_p1.[Description],
    __mj_isa_p1.[TaxCategory],
    __mj_isa_p1.[EntitlementGrantTiming],
    __mj_isa_p1.[EntitlementQuantityMode],
    __mj_isa_p1.[EntitlementValidityMode],
    __mj_isa_p1.[PricingDriverClass],
    __mj_isa_p1.[MaxQuantityPerLine],
    __mj_isa_p1.[SubscriptionFamilyID],
    __mj_isa_p1.[RenewalIncreasePercent],
    __mj_isa_p1.[RequiresSaleApproval],
    __mj_isa_p1.[IsSellableNew],
    __mj_isa_p1.[EditionNumber],
    mjBizAppsCommonAddress_VenueAddressID.[DisplayName] AS [VenueAddress]
FROM
    [${flyway:defaultSchema}].[EventProduct] AS e
INNER JOIN
    [${flyway:defaultSchema}].[Product] AS __mj_isa_p1
  ON
    [e].[ID] = __mj_isa_p1.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_VenueAddressID
  ON
    [e].[VenueAddressID] = mjBizAppsCommonAddress_VenueAddressID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventProducts] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventProducts] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventProducts] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwEventProducts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Event Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Products
-- Item: Permissions for vwEventProducts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventProducts] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventProducts] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventProducts] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwEventProducts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Event Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Products
-- Item: spCreateEventProduct
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR EventProduct
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateEventProduct]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateEventProduct];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateEventProduct]
    @ID uniqueidentifier = NULL,
    @EventStartsAt datetimeoffset,
    @EventEndsAt_Clear bit = 0,
    @EventEndsAt datetimeoffset = NULL,
    @VenueName_Clear bit = 0,
    @VenueName nvarchar(300) = NULL,
    @VenueAddressID_Clear bit = 0,
    @VenueAddressID uniqueidentifier = NULL,
    @Capacity_Clear bit = 0,
    @Capacity int = NULL,
    @RequiresAttendeeInfo bit = NULL,
    @EventFormat nvarchar(20) = NULL,
    @VirtualMeetingUrl_Clear bit = 0,
    @VirtualMeetingUrl nvarchar(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @ActualID UNIQUEIDENTIFIER = ISNULL(@ID, NEWID())
    INSERT INTO
    [${flyway:defaultSchema}].[EventProduct]
        (
            [EventStartsAt],
                [EventEndsAt],
                [VenueName],
                [VenueAddressID],
                [Capacity],
                [RequiresAttendeeInfo],
                [EventFormat],
                [VirtualMeetingUrl],
                [ID]
        )
    VALUES
        (
            @EventStartsAt,
                CASE WHEN @EventEndsAt_Clear = 1 THEN NULL ELSE ISNULL(@EventEndsAt, NULL) END,
                CASE WHEN @VenueName_Clear = 1 THEN NULL ELSE ISNULL(@VenueName, NULL) END,
                CASE WHEN @VenueAddressID_Clear = 1 THEN NULL ELSE ISNULL(@VenueAddressID, NULL) END,
                CASE WHEN @Capacity_Clear = 1 THEN NULL ELSE ISNULL(@Capacity, NULL) END,
                ISNULL(@RequiresAttendeeInfo, 1),
                ISNULL(@EventFormat, 'In-Person'),
                CASE WHEN @VirtualMeetingUrl_Clear = 1 THEN NULL ELSE ISNULL(@VirtualMeetingUrl, NULL) END,
                @ActualID
        )
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwEventProducts] WHERE [ID] = @ActualID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateEventProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateEventProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateEventProduct] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Event Products */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateEventProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateEventProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateEventProduct] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Event Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Products
-- Item: spUpdateEventProduct
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR EventProduct
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateEventProduct]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateEventProduct];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateEventProduct]
    @ID uniqueidentifier,
    @EventStartsAt datetimeoffset = NULL,
    @EventEndsAt_Clear bit = 0,
    @EventEndsAt datetimeoffset = NULL,
    @VenueName_Clear bit = 0,
    @VenueName nvarchar(300) = NULL,
    @VenueAddressID_Clear bit = 0,
    @VenueAddressID uniqueidentifier = NULL,
    @Capacity_Clear bit = 0,
    @Capacity int = NULL,
    @RequiresAttendeeInfo bit = NULL,
    @EventFormat nvarchar(20) = NULL,
    @VirtualMeetingUrl_Clear bit = 0,
    @VirtualMeetingUrl nvarchar(1000) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[EventProduct]
    SET
        [EventStartsAt] = ISNULL(@EventStartsAt, [EventStartsAt]),
        [EventEndsAt] = CASE WHEN @EventEndsAt_Clear = 1 THEN NULL ELSE ISNULL(@EventEndsAt, [EventEndsAt]) END,
        [VenueName] = CASE WHEN @VenueName_Clear = 1 THEN NULL ELSE ISNULL(@VenueName, [VenueName]) END,
        [VenueAddressID] = CASE WHEN @VenueAddressID_Clear = 1 THEN NULL ELSE ISNULL(@VenueAddressID, [VenueAddressID]) END,
        [Capacity] = CASE WHEN @Capacity_Clear = 1 THEN NULL ELSE ISNULL(@Capacity, [Capacity]) END,
        [RequiresAttendeeInfo] = ISNULL(@RequiresAttendeeInfo, [RequiresAttendeeInfo]),
        [EventFormat] = ISNULL(@EventFormat, [EventFormat]),
        [VirtualMeetingUrl] = CASE WHEN @VirtualMeetingUrl_Clear = 1 THEN NULL ELSE ISNULL(@VirtualMeetingUrl, [VirtualMeetingUrl]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwEventProducts] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwEventProducts]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventProduct] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the EventProduct table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateEventProduct]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateEventProduct];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateEventProduct
ON [${flyway:defaultSchema}].[EventProduct]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[EventProduct]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[EventProduct] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Event Products */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventProduct] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Event Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Event Products
-- Item: spDeleteEventProduct
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR EventProduct
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteEventProduct]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteEventProduct];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteEventProduct]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[EventProduct]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventProduct] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Event Products */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteEventProduct] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for OrderHeader */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key CompanyID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_CompanyID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CompanyID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_CompanyID ON [${flyway:defaultSchema}].[OrderHeader] ([CompanyID]);

-- Index for foreign key BillToPersonID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'BillToPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_BillToPersonID ON [${flyway:defaultSchema}].[OrderHeader] ([BillToPersonID]);

-- Index for foreign key BillToOrganizationID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToOrganizationID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'BillToOrganizationID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_BillToOrganizationID ON [${flyway:defaultSchema}].[OrderHeader] ([BillToOrganizationID]);

-- Index for foreign key SalesRepUserID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_SalesRepUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'SalesRepUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_SalesRepUserID ON [${flyway:defaultSchema}].[OrderHeader] ([SalesRepUserID]);

-- Index for foreign key BillToAddressID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToAddressID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'BillToAddressID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_BillToAddressID ON [${flyway:defaultSchema}].[OrderHeader] ([BillToAddressID]);

-- Index for foreign key ShipToAddressID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToAddressID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToAddressID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_ShipToAddressID ON [${flyway:defaultSchema}].[OrderHeader] ([ShipToAddressID]);

-- Index for foreign key ShipToOrganizationID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToOrganizationID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToOrganizationID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_ShipToOrganizationID ON [${flyway:defaultSchema}].[OrderHeader] ([ShipToOrganizationID]);

-- Index for foreign key ShipToPersonID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_ShipToPersonID ON [${flyway:defaultSchema}].[OrderHeader] ([ShipToPersonID]);

-- Index for foreign key PaymentTermsTypeID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_PaymentTermsTypeID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PaymentTermsTypeID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_PaymentTermsTypeID ON [${flyway:defaultSchema}].[OrderHeader] ([PaymentTermsTypeID]);

-- Index for foreign key InitialPaymentTypeID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentTypeID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'InitialPaymentTypeID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentTypeID ON [${flyway:defaultSchema}].[OrderHeader] ([InitialPaymentTypeID]);

-- Index for foreign key InitialPaymentDetailID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentDetailID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'InitialPaymentDetailID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentDetailID ON [${flyway:defaultSchema}].[OrderHeader] ([InitialPaymentDetailID]);

-- Index for foreign key PostedByUserID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_PostedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PostedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_PostedByUserID ON [${flyway:defaultSchema}].[OrderHeader] ([PostedByUserID]);

-- Index for foreign key ReversesOrderHeaderID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_ReversesOrderHeaderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ReversesOrderHeaderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_ReversesOrderHeaderID ON [${flyway:defaultSchema}].[OrderHeader] ([ReversesOrderHeaderID]);

-- Index for foreign key ApprovalTaskID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_ApprovalTaskID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ApprovalTaskID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_ApprovalTaskID ON [${flyway:defaultSchema}].[OrderHeader] ([ApprovalTaskID]);

-- Index for foreign key SourceCheckoutWidgetID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_SourceCheckoutWidgetID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'SourceCheckoutWidgetID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_SourceCheckoutWidgetID ON [${flyway:defaultSchema}].[OrderHeader] ([SourceCheckoutWidgetID]);

-- Index for foreign key ConfirmedByUserID in table OrderHeader
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderHeader_ConfirmedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderHeader]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ConfirmedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderHeader_ConfirmedByUserID ON [${flyway:defaultSchema}].[OrderHeader] ([ConfirmedByUserID]);

/* Base View SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: vwOrderHeadersGenerated
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Headers
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  OrderHeader
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderHeadersGenerated]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwOrderHeadersGenerated];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwOrderHeadersGenerated]
AS
SELECT
    o.*,
    MJCompany_CompanyID.[Name] AS [Company],
    mjBizAppsCommonPerson_BillToPersonID.[DisplayName] AS [BillToPerson],
    mjBizAppsCommonOrganization_BillToOrganizationID.[Name] AS [BillToOrganization],
    MJUser_SalesRepUserID.[Name] AS [SalesRepUser],
    mjBizAppsCommonAddress_BillToAddressID.[DisplayName] AS [BillToAddress],
    mjBizAppsCommonAddress_ShipToAddressID.[DisplayName] AS [ShipToAddress],
    mjBizAppsCommonOrganization_ShipToOrganizationID.[Name] AS [ShipToOrganization],
    mjBizAppsCommonPerson_ShipToPersonID.[DisplayName] AS [ShipToPerson],
    mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID.[Name] AS [PaymentTermsType],
    mjBizAppsOrdersPaymentType_InitialPaymentTypeID.[Name] AS [InitialPaymentType],
    mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID.[Last4] AS [InitialPaymentDetail],
    MJUser_PostedByUserID.[Name] AS [PostedByUser],
    mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID.[OrderNumber] AS [ReversesOrderHeader],
    mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID.[Name] AS [SourceCheckoutWidget],
    MJUser_ConfirmedByUserID.[Name] AS [ConfirmedByUser],
    __mj_emb_BillToAddressID.[Latitude] AS [__mj_Latitude_BillToAddressID],
    __mj_emb_BillToAddressID.[Longitude] AS [__mj_Longitude_BillToAddressID],
    __mj_emb_ShipToAddressID.[Latitude] AS [__mj_Latitude_ShipToAddressID],
    __mj_emb_ShipToAddressID.[Longitude] AS [__mj_Longitude_ShipToAddressID]
FROM
    [${flyway:defaultSchema}].[OrderHeader] AS o
LEFT OUTER JOIN
    [${mjSchema}].[Company] AS MJCompany_CompanyID
  ON
    [o].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_BillToPersonID
  ON
    [o].[BillToPersonID] = mjBizAppsCommonPerson_BillToPersonID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_BillToOrganizationID
  ON
    [o].[BillToOrganizationID] = mjBizAppsCommonOrganization_BillToOrganizationID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_SalesRepUserID
  ON
    [o].[SalesRepUserID] = MJUser_SalesRepUserID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_BillToAddressID
  ON
    [o].[BillToAddressID] = mjBizAppsCommonAddress_BillToAddressID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_ShipToAddressID
  ON
    [o].[ShipToAddressID] = mjBizAppsCommonAddress_ShipToAddressID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_ShipToOrganizationID
  ON
    [o].[ShipToOrganizationID] = mjBizAppsCommonOrganization_ShipToOrganizationID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_ShipToPersonID
  ON
    [o].[ShipToPersonID] = mjBizAppsCommonPerson_ShipToPersonID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[PaymentTermsType] AS mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID
  ON
    [o].[PaymentTermsTypeID] = mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[PaymentType] AS mjBizAppsOrdersPaymentType_InitialPaymentTypeID
  ON
    [o].[InitialPaymentTypeID] = mjBizAppsOrdersPaymentType_InitialPaymentTypeID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[PaymentDetail] AS mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID
  ON
    [o].[InitialPaymentDetailID] = mjBizAppsOrdersPaymentDetail_InitialPaymentDetailID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_PostedByUserID
  ON
    [o].[PostedByUserID] = MJUser_PostedByUserID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID
  ON
    [o].[ReversesOrderHeaderID] = mjBizAppsOrdersOrderHeader_ReversesOrderHeaderID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[CheckoutWidget] AS mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID
  ON
    [o].[SourceCheckoutWidgetID] = mjBizAppsOrdersCheckoutWidget_SourceCheckoutWidgetID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_ConfirmedByUserID
  ON
    [o].[ConfirmedByUserID] = MJUser_ConfirmedByUserID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS __mj_emb_BillToAddressID
  ON
    [o].[BillToAddressID] = __mj_emb_BillToAddressID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS __mj_emb_ShipToAddressID
  ON
    [o].[ShipToAddressID] = __mj_emb_ShipToAddressID.[ID]
GO
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderHeaders]', 'V') IS NOT NULL
BEGIN
    EXEC sp_executesql N'REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaders] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaders] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaders] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderHeaders] TO [cdp_UI], [cdp_Developer], [cdp_Integration]';
END;

/* Refresh layered base view for MJ_BizApps_Orders: Order Headers after its inner view changed */
EXEC sp_refreshview '${flyway:defaultSchema}.vwOrderHeadersGenerated';
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderHeaders]', 'V') IS NOT NULL
BEGIN
    EXEC sp_executesql N'EXEC sp_refreshview ''${flyway:defaultSchema}.vwOrderHeaders'';';
END

GO

/* Base View Permissions SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: Permissions for vwOrderHeaders
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderHeaders]', 'V') IS NOT NULL
BEGIN
    EXEC sp_executesql N'REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaders] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaders] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaders] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderHeaders] TO [cdp_UI], [cdp_Developer], [cdp_Integration]';
END;

/* spCreate SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: spCreateOrderHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderHeader
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateOrderHeader]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateOrderHeader];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateOrderHeader]
    @ID uniqueidentifier = NULL,
    @OrderNumber nvarchar(40),
    @OrderType nvarchar(20) = NULL,
    @OrderDate date,
    @Status nvarchar(20) = NULL,
    @CompanyID uniqueidentifier,
    @BillToPersonID_Clear bit = 0,
    @BillToPersonID uniqueidentifier = NULL,
    @BillToOrganizationID_Clear bit = 0,
    @BillToOrganizationID uniqueidentifier = NULL,
    @SalesRepUserID_Clear bit = 0,
    @SalesRepUserID uniqueidentifier = NULL,
    @BillToAddressID_Clear bit = 0,
    @BillToAddressID uniqueidentifier = NULL,
    @ShipToAddressID_Clear bit = 0,
    @ShipToAddressID uniqueidentifier = NULL,
    @ShipToOrganizationID_Clear bit = 0,
    @ShipToOrganizationID uniqueidentifier = NULL,
    @ShipToPersonID_Clear bit = 0,
    @ShipToPersonID uniqueidentifier = NULL,
    @PaymentTermsTypeID_Clear bit = 0,
    @PaymentTermsTypeID uniqueidentifier = NULL,
    @TotalGross_Clear bit = 0,
    @TotalGross decimal(18, 2) = NULL,
    @AmountPaid decimal(18, 2) = NULL,
    @Balance_Clear bit = 0,
    @Balance decimal(18, 2) = NULL,
    @DueDate_Clear bit = 0,
    @DueDate date = NULL,
    @ExternalDocumentNumber_Clear bit = 0,
    @ExternalDocumentNumber nvarchar(80) = NULL,
    @InitialPaymentTypeID_Clear bit = 0,
    @InitialPaymentTypeID uniqueidentifier = NULL,
    @InitialPaymentAmount decimal(18, 2) = NULL,
    @InitialPaymentDetailID_Clear bit = 0,
    @InitialPaymentDetailID uniqueidentifier = NULL,
    @PostedAt_Clear bit = 0,
    @PostedAt datetimeoffset = NULL,
    @PostedByUserID_Clear bit = 0,
    @PostedByUserID uniqueidentifier = NULL,
    @ReversesOrderHeaderID_Clear bit = 0,
    @ReversesOrderHeaderID uniqueidentifier = NULL,
    @ReversalReason_Clear bit = 0,
    @ReversalReason nvarchar(MAX) = NULL,
    @RequestedDeliveryDate_Clear bit = 0,
    @RequestedDeliveryDate date = NULL,
    @ApprovalTaskID_Clear bit = 0,
    @ApprovalTaskID uniqueidentifier = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @ConfirmedAt_Clear bit = 0,
    @ConfirmedAt datetimeoffset = NULL,
    @Origin nvarchar(50) = NULL,
    @SourceCheckoutWidgetID_Clear bit = 0,
    @SourceCheckoutWidgetID uniqueidentifier = NULL,
    @FulfillmentStatus nvarchar(20) = NULL,
    @BillToAddressSnapshot_Clear bit = 0,
    @BillToAddressSnapshot nvarchar(MAX) = NULL,
    @ShipToAddressSnapshot_Clear bit = 0,
    @ShipToAddressSnapshot nvarchar(MAX) = NULL,
    @ConfirmedByUserID_Clear bit = 0,
    @ConfirmedByUserID uniqueidentifier = NULL,
    @IPCountry_Clear bit = 0,
    @IPCountry char(2) = NULL,
    @CardIssuingCountry_Clear bit = 0,
    @CardIssuingCountry char(2) = NULL,
    @InitialPaymentReceivedDate_Clear bit = 0,
    @InitialPaymentReceivedDate date = NULL,
    @ExpectedPaymentDate_Clear bit = 0,
    @ExpectedPaymentDate date = NULL,
    @ExpectedPaymentSource_Clear bit = 0,
    @ExpectedPaymentSource nvarchar(30) = NULL,
    @ExpectedPaymentNote_Clear bit = 0,
    @ExpectedPaymentNote nvarchar(500) = NULL,
    @IsFreeOrder bit = NULL,
    @FreeOrderReason_Clear bit = 0,
    @FreeOrderReason nvarchar(500) = NULL,
    @GiftMessage_Clear bit = 0,
    @GiftMessage nvarchar(1000) = NULL,
    @GiftCardSignature_Clear bit = 0,
    @GiftCardSignature nvarchar(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[OrderHeader]
            (
                [ID],
                [OrderNumber],
                [OrderType],
                [OrderDate],
                [Status],
                [CompanyID],
                [BillToPersonID],
                [BillToOrganizationID],
                [SalesRepUserID],
                [BillToAddressID],
                [ShipToAddressID],
                [ShipToOrganizationID],
                [ShipToPersonID],
                [PaymentTermsTypeID],
                [TotalGross],
                [AmountPaid],
                [Balance],
                [DueDate],
                [ExternalDocumentNumber],
                [InitialPaymentTypeID],
                [InitialPaymentAmount],
                [InitialPaymentDetailID],
                [PostedAt],
                [PostedByUserID],
                [ReversesOrderHeaderID],
                [ReversalReason],
                [RequestedDeliveryDate],
                [ApprovalTaskID],
                [Description],
                [Notes],
                [ConfirmedAt],
                [Origin],
                [SourceCheckoutWidgetID],
                [FulfillmentStatus],
                [BillToAddressSnapshot],
                [ShipToAddressSnapshot],
                [ConfirmedByUserID],
                [IPCountry],
                [CardIssuingCountry],
                [InitialPaymentReceivedDate],
                [ExpectedPaymentDate],
                [ExpectedPaymentSource],
                [ExpectedPaymentNote],
                [IsFreeOrder],
                [FreeOrderReason],
                [GiftMessage],
                [GiftCardSignature]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @OrderNumber,
                ISNULL(@OrderType, 'Sale'),
                @OrderDate,
                ISNULL(@Status, 'Draft'),
                @CompanyID,
                CASE WHEN @BillToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@BillToPersonID, NULL) END,
                CASE WHEN @BillToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@BillToOrganizationID, NULL) END,
                CASE WHEN @SalesRepUserID_Clear = 1 THEN NULL ELSE ISNULL(@SalesRepUserID, NULL) END,
                CASE WHEN @BillToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressID, NULL) END,
                CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, NULL) END,
                CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, NULL) END,
                CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, NULL) END,
                CASE WHEN @PaymentTermsTypeID_Clear = 1 THEN NULL ELSE ISNULL(@PaymentTermsTypeID, NULL) END,
                CASE WHEN @TotalGross_Clear = 1 THEN NULL ELSE ISNULL(@TotalGross, NULL) END,
                ISNULL(@AmountPaid, 0),
                CASE WHEN @Balance_Clear = 1 THEN NULL ELSE ISNULL(@Balance, NULL) END,
                CASE WHEN @DueDate_Clear = 1 THEN NULL ELSE ISNULL(@DueDate, NULL) END,
                CASE WHEN @ExternalDocumentNumber_Clear = 1 THEN NULL ELSE ISNULL(@ExternalDocumentNumber, NULL) END,
                CASE WHEN @InitialPaymentTypeID_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentTypeID, NULL) END,
                ISNULL(@InitialPaymentAmount, 0),
                CASE WHEN @InitialPaymentDetailID_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentDetailID, NULL) END,
                CASE WHEN @PostedAt_Clear = 1 THEN NULL ELSE ISNULL(@PostedAt, NULL) END,
                CASE WHEN @PostedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PostedByUserID, NULL) END,
                CASE WHEN @ReversesOrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@ReversesOrderHeaderID, NULL) END,
                CASE WHEN @ReversalReason_Clear = 1 THEN NULL ELSE ISNULL(@ReversalReason, NULL) END,
                CASE WHEN @RequestedDeliveryDate_Clear = 1 THEN NULL ELSE ISNULL(@RequestedDeliveryDate, NULL) END,
                CASE WHEN @ApprovalTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ApprovalTaskID, NULL) END,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                CASE WHEN @ConfirmedAt_Clear = 1 THEN NULL ELSE ISNULL(@ConfirmedAt, NULL) END,
                ISNULL(@Origin, 'Direct'),
                CASE WHEN @SourceCheckoutWidgetID_Clear = 1 THEN NULL ELSE ISNULL(@SourceCheckoutWidgetID, NULL) END,
                ISNULL(@FulfillmentStatus, 'Pending'),
                CASE WHEN @BillToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressSnapshot, NULL) END,
                CASE WHEN @ShipToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressSnapshot, NULL) END,
                CASE WHEN @ConfirmedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@ConfirmedByUserID, NULL) END,
                CASE WHEN @IPCountry_Clear = 1 THEN NULL ELSE ISNULL(@IPCountry, NULL) END,
                CASE WHEN @CardIssuingCountry_Clear = 1 THEN NULL ELSE ISNULL(@CardIssuingCountry, NULL) END,
                CASE WHEN @InitialPaymentReceivedDate_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentReceivedDate, NULL) END,
                CASE WHEN @ExpectedPaymentDate_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentDate, NULL) END,
                CASE WHEN @ExpectedPaymentSource_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentSource, NULL) END,
                CASE WHEN @ExpectedPaymentNote_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentNote, NULL) END,
                ISNULL(@IsFreeOrder, 0),
                CASE WHEN @FreeOrderReason_Clear = 1 THEN NULL ELSE ISNULL(@FreeOrderReason, NULL) END,
                CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, NULL) END,
                CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[OrderHeader]
            (
                [OrderNumber],
                [OrderType],
                [OrderDate],
                [Status],
                [CompanyID],
                [BillToPersonID],
                [BillToOrganizationID],
                [SalesRepUserID],
                [BillToAddressID],
                [ShipToAddressID],
                [ShipToOrganizationID],
                [ShipToPersonID],
                [PaymentTermsTypeID],
                [TotalGross],
                [AmountPaid],
                [Balance],
                [DueDate],
                [ExternalDocumentNumber],
                [InitialPaymentTypeID],
                [InitialPaymentAmount],
                [InitialPaymentDetailID],
                [PostedAt],
                [PostedByUserID],
                [ReversesOrderHeaderID],
                [ReversalReason],
                [RequestedDeliveryDate],
                [ApprovalTaskID],
                [Description],
                [Notes],
                [ConfirmedAt],
                [Origin],
                [SourceCheckoutWidgetID],
                [FulfillmentStatus],
                [BillToAddressSnapshot],
                [ShipToAddressSnapshot],
                [ConfirmedByUserID],
                [IPCountry],
                [CardIssuingCountry],
                [InitialPaymentReceivedDate],
                [ExpectedPaymentDate],
                [ExpectedPaymentSource],
                [ExpectedPaymentNote],
                [IsFreeOrder],
                [FreeOrderReason],
                [GiftMessage],
                [GiftCardSignature]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @OrderNumber,
                ISNULL(@OrderType, 'Sale'),
                @OrderDate,
                ISNULL(@Status, 'Draft'),
                @CompanyID,
                CASE WHEN @BillToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@BillToPersonID, NULL) END,
                CASE WHEN @BillToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@BillToOrganizationID, NULL) END,
                CASE WHEN @SalesRepUserID_Clear = 1 THEN NULL ELSE ISNULL(@SalesRepUserID, NULL) END,
                CASE WHEN @BillToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressID, NULL) END,
                CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, NULL) END,
                CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, NULL) END,
                CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, NULL) END,
                CASE WHEN @PaymentTermsTypeID_Clear = 1 THEN NULL ELSE ISNULL(@PaymentTermsTypeID, NULL) END,
                CASE WHEN @TotalGross_Clear = 1 THEN NULL ELSE ISNULL(@TotalGross, NULL) END,
                ISNULL(@AmountPaid, 0),
                CASE WHEN @Balance_Clear = 1 THEN NULL ELSE ISNULL(@Balance, NULL) END,
                CASE WHEN @DueDate_Clear = 1 THEN NULL ELSE ISNULL(@DueDate, NULL) END,
                CASE WHEN @ExternalDocumentNumber_Clear = 1 THEN NULL ELSE ISNULL(@ExternalDocumentNumber, NULL) END,
                CASE WHEN @InitialPaymentTypeID_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentTypeID, NULL) END,
                ISNULL(@InitialPaymentAmount, 0),
                CASE WHEN @InitialPaymentDetailID_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentDetailID, NULL) END,
                CASE WHEN @PostedAt_Clear = 1 THEN NULL ELSE ISNULL(@PostedAt, NULL) END,
                CASE WHEN @PostedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PostedByUserID, NULL) END,
                CASE WHEN @ReversesOrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@ReversesOrderHeaderID, NULL) END,
                CASE WHEN @ReversalReason_Clear = 1 THEN NULL ELSE ISNULL(@ReversalReason, NULL) END,
                CASE WHEN @RequestedDeliveryDate_Clear = 1 THEN NULL ELSE ISNULL(@RequestedDeliveryDate, NULL) END,
                CASE WHEN @ApprovalTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ApprovalTaskID, NULL) END,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                CASE WHEN @ConfirmedAt_Clear = 1 THEN NULL ELSE ISNULL(@ConfirmedAt, NULL) END,
                ISNULL(@Origin, 'Direct'),
                CASE WHEN @SourceCheckoutWidgetID_Clear = 1 THEN NULL ELSE ISNULL(@SourceCheckoutWidgetID, NULL) END,
                ISNULL(@FulfillmentStatus, 'Pending'),
                CASE WHEN @BillToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressSnapshot, NULL) END,
                CASE WHEN @ShipToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressSnapshot, NULL) END,
                CASE WHEN @ConfirmedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@ConfirmedByUserID, NULL) END,
                CASE WHEN @IPCountry_Clear = 1 THEN NULL ELSE ISNULL(@IPCountry, NULL) END,
                CASE WHEN @CardIssuingCountry_Clear = 1 THEN NULL ELSE ISNULL(@CardIssuingCountry, NULL) END,
                CASE WHEN @InitialPaymentReceivedDate_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentReceivedDate, NULL) END,
                CASE WHEN @ExpectedPaymentDate_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentDate, NULL) END,
                CASE WHEN @ExpectedPaymentSource_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentSource, NULL) END,
                CASE WHEN @ExpectedPaymentNote_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentNote, NULL) END,
                ISNULL(@IsFreeOrder, 0),
                CASE WHEN @FreeOrderReason_Clear = 1 THEN NULL ELSE ISNULL(@FreeOrderReason, NULL) END,
                CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, NULL) END,
                CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderHeaders] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeader] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeader] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeader] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Order Headers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeader] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeader] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeader] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: spUpdateOrderHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderHeader
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateOrderHeader]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderHeader];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderHeader]
    @ID uniqueidentifier,
    @OrderNumber nvarchar(40) = NULL,
    @OrderType nvarchar(20) = NULL,
    @OrderDate date = NULL,
    @Status nvarchar(20) = NULL,
    @CompanyID uniqueidentifier = NULL,
    @BillToPersonID_Clear bit = 0,
    @BillToPersonID uniqueidentifier = NULL,
    @BillToOrganizationID_Clear bit = 0,
    @BillToOrganizationID uniqueidentifier = NULL,
    @SalesRepUserID_Clear bit = 0,
    @SalesRepUserID uniqueidentifier = NULL,
    @BillToAddressID_Clear bit = 0,
    @BillToAddressID uniqueidentifier = NULL,
    @ShipToAddressID_Clear bit = 0,
    @ShipToAddressID uniqueidentifier = NULL,
    @ShipToOrganizationID_Clear bit = 0,
    @ShipToOrganizationID uniqueidentifier = NULL,
    @ShipToPersonID_Clear bit = 0,
    @ShipToPersonID uniqueidentifier = NULL,
    @PaymentTermsTypeID_Clear bit = 0,
    @PaymentTermsTypeID uniqueidentifier = NULL,
    @TotalGross_Clear bit = 0,
    @TotalGross decimal(18, 2) = NULL,
    @AmountPaid decimal(18, 2) = NULL,
    @Balance_Clear bit = 0,
    @Balance decimal(18, 2) = NULL,
    @DueDate_Clear bit = 0,
    @DueDate date = NULL,
    @ExternalDocumentNumber_Clear bit = 0,
    @ExternalDocumentNumber nvarchar(80) = NULL,
    @InitialPaymentTypeID_Clear bit = 0,
    @InitialPaymentTypeID uniqueidentifier = NULL,
    @InitialPaymentAmount decimal(18, 2) = NULL,
    @InitialPaymentDetailID_Clear bit = 0,
    @InitialPaymentDetailID uniqueidentifier = NULL,
    @PostedAt_Clear bit = 0,
    @PostedAt datetimeoffset = NULL,
    @PostedByUserID_Clear bit = 0,
    @PostedByUserID uniqueidentifier = NULL,
    @ReversesOrderHeaderID_Clear bit = 0,
    @ReversesOrderHeaderID uniqueidentifier = NULL,
    @ReversalReason_Clear bit = 0,
    @ReversalReason nvarchar(MAX) = NULL,
    @RequestedDeliveryDate_Clear bit = 0,
    @RequestedDeliveryDate date = NULL,
    @ApprovalTaskID_Clear bit = 0,
    @ApprovalTaskID uniqueidentifier = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @ConfirmedAt_Clear bit = 0,
    @ConfirmedAt datetimeoffset = NULL,
    @Origin nvarchar(50) = NULL,
    @SourceCheckoutWidgetID_Clear bit = 0,
    @SourceCheckoutWidgetID uniqueidentifier = NULL,
    @FulfillmentStatus nvarchar(20) = NULL,
    @BillToAddressSnapshot_Clear bit = 0,
    @BillToAddressSnapshot nvarchar(MAX) = NULL,
    @ShipToAddressSnapshot_Clear bit = 0,
    @ShipToAddressSnapshot nvarchar(MAX) = NULL,
    @ConfirmedByUserID_Clear bit = 0,
    @ConfirmedByUserID uniqueidentifier = NULL,
    @IPCountry_Clear bit = 0,
    @IPCountry char(2) = NULL,
    @CardIssuingCountry_Clear bit = 0,
    @CardIssuingCountry char(2) = NULL,
    @InitialPaymentReceivedDate_Clear bit = 0,
    @InitialPaymentReceivedDate date = NULL,
    @ExpectedPaymentDate_Clear bit = 0,
    @ExpectedPaymentDate date = NULL,
    @ExpectedPaymentSource_Clear bit = 0,
    @ExpectedPaymentSource nvarchar(30) = NULL,
    @ExpectedPaymentNote_Clear bit = 0,
    @ExpectedPaymentNote nvarchar(500) = NULL,
    @IsFreeOrder bit = NULL,
    @FreeOrderReason_Clear bit = 0,
    @FreeOrderReason nvarchar(500) = NULL,
    @GiftMessage_Clear bit = 0,
    @GiftMessage nvarchar(1000) = NULL,
    @GiftCardSignature_Clear bit = 0,
    @GiftCardSignature nvarchar(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[OrderHeader]
    SET
        [OrderNumber] = ISNULL(@OrderNumber, [OrderNumber]),
        [OrderType] = ISNULL(@OrderType, [OrderType]),
        [OrderDate] = ISNULL(@OrderDate, [OrderDate]),
        [Status] = ISNULL(@Status, [Status]),
        [CompanyID] = ISNULL(@CompanyID, [CompanyID]),
        [BillToPersonID] = CASE WHEN @BillToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@BillToPersonID, [BillToPersonID]) END,
        [BillToOrganizationID] = CASE WHEN @BillToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@BillToOrganizationID, [BillToOrganizationID]) END,
        [SalesRepUserID] = CASE WHEN @SalesRepUserID_Clear = 1 THEN NULL ELSE ISNULL(@SalesRepUserID, [SalesRepUserID]) END,
        [BillToAddressID] = CASE WHEN @BillToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressID, [BillToAddressID]) END,
        [ShipToAddressID] = CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, [ShipToAddressID]) END,
        [ShipToOrganizationID] = CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, [ShipToOrganizationID]) END,
        [ShipToPersonID] = CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, [ShipToPersonID]) END,
        [PaymentTermsTypeID] = CASE WHEN @PaymentTermsTypeID_Clear = 1 THEN NULL ELSE ISNULL(@PaymentTermsTypeID, [PaymentTermsTypeID]) END,
        [TotalGross] = CASE WHEN @TotalGross_Clear = 1 THEN NULL ELSE ISNULL(@TotalGross, [TotalGross]) END,
        [AmountPaid] = ISNULL(@AmountPaid, [AmountPaid]),
        [Balance] = CASE WHEN @Balance_Clear = 1 THEN NULL ELSE ISNULL(@Balance, [Balance]) END,
        [DueDate] = CASE WHEN @DueDate_Clear = 1 THEN NULL ELSE ISNULL(@DueDate, [DueDate]) END,
        [ExternalDocumentNumber] = CASE WHEN @ExternalDocumentNumber_Clear = 1 THEN NULL ELSE ISNULL(@ExternalDocumentNumber, [ExternalDocumentNumber]) END,
        [InitialPaymentTypeID] = CASE WHEN @InitialPaymentTypeID_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentTypeID, [InitialPaymentTypeID]) END,
        [InitialPaymentAmount] = ISNULL(@InitialPaymentAmount, [InitialPaymentAmount]),
        [InitialPaymentDetailID] = CASE WHEN @InitialPaymentDetailID_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentDetailID, [InitialPaymentDetailID]) END,
        [PostedAt] = CASE WHEN @PostedAt_Clear = 1 THEN NULL ELSE ISNULL(@PostedAt, [PostedAt]) END,
        [PostedByUserID] = CASE WHEN @PostedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PostedByUserID, [PostedByUserID]) END,
        [ReversesOrderHeaderID] = CASE WHEN @ReversesOrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@ReversesOrderHeaderID, [ReversesOrderHeaderID]) END,
        [ReversalReason] = CASE WHEN @ReversalReason_Clear = 1 THEN NULL ELSE ISNULL(@ReversalReason, [ReversalReason]) END,
        [RequestedDeliveryDate] = CASE WHEN @RequestedDeliveryDate_Clear = 1 THEN NULL ELSE ISNULL(@RequestedDeliveryDate, [RequestedDeliveryDate]) END,
        [ApprovalTaskID] = CASE WHEN @ApprovalTaskID_Clear = 1 THEN NULL ELSE ISNULL(@ApprovalTaskID, [ApprovalTaskID]) END,
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [ConfirmedAt] = CASE WHEN @ConfirmedAt_Clear = 1 THEN NULL ELSE ISNULL(@ConfirmedAt, [ConfirmedAt]) END,
        [Origin] = ISNULL(@Origin, [Origin]),
        [SourceCheckoutWidgetID] = CASE WHEN @SourceCheckoutWidgetID_Clear = 1 THEN NULL ELSE ISNULL(@SourceCheckoutWidgetID, [SourceCheckoutWidgetID]) END,
        [FulfillmentStatus] = ISNULL(@FulfillmentStatus, [FulfillmentStatus]),
        [BillToAddressSnapshot] = CASE WHEN @BillToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressSnapshot, [BillToAddressSnapshot]) END,
        [ShipToAddressSnapshot] = CASE WHEN @ShipToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressSnapshot, [ShipToAddressSnapshot]) END,
        [ConfirmedByUserID] = CASE WHEN @ConfirmedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@ConfirmedByUserID, [ConfirmedByUserID]) END,
        [IPCountry] = CASE WHEN @IPCountry_Clear = 1 THEN NULL ELSE ISNULL(@IPCountry, [IPCountry]) END,
        [CardIssuingCountry] = CASE WHEN @CardIssuingCountry_Clear = 1 THEN NULL ELSE ISNULL(@CardIssuingCountry, [CardIssuingCountry]) END,
        [InitialPaymentReceivedDate] = CASE WHEN @InitialPaymentReceivedDate_Clear = 1 THEN NULL ELSE ISNULL(@InitialPaymentReceivedDate, [InitialPaymentReceivedDate]) END,
        [ExpectedPaymentDate] = CASE WHEN @ExpectedPaymentDate_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentDate, [ExpectedPaymentDate]) END,
        [ExpectedPaymentSource] = CASE WHEN @ExpectedPaymentSource_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentSource, [ExpectedPaymentSource]) END,
        [ExpectedPaymentNote] = CASE WHEN @ExpectedPaymentNote_Clear = 1 THEN NULL ELSE ISNULL(@ExpectedPaymentNote, [ExpectedPaymentNote]) END,
        [IsFreeOrder] = ISNULL(@IsFreeOrder, [IsFreeOrder]),
        [FreeOrderReason] = CASE WHEN @FreeOrderReason_Clear = 1 THEN NULL ELSE ISNULL(@FreeOrderReason, [FreeOrderReason]) END,
        [GiftMessage] = CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, [GiftMessage]) END,
        [GiftCardSignature] = CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, [GiftCardSignature]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwOrderHeaders] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwOrderHeaders]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeader] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeader] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeader] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderHeader table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateOrderHeader]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateOrderHeader];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateOrderHeader
ON [${flyway:defaultSchema}].[OrderHeader]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[OrderHeader]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[OrderHeader] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Order Headers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeader] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeader] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeader] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Order Headers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Headers
-- Item: spDeleteOrderHeader
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderHeader
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteOrderHeader]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderHeader];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderHeader]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[OrderHeader]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderHeader] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderHeader] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderHeader] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Order Headers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderHeader] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderHeader] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderHeader] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for OrderLine */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key OrderHeaderID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_OrderHeaderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrderHeaderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_OrderHeaderID ON [${flyway:defaultSchema}].[OrderLine] ([OrderHeaderID]);

-- Index for foreign key ProductID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_ProductID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ProductID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_ProductID ON [${flyway:defaultSchema}].[OrderLine] ([ProductID]);

-- Index for foreign key CompanyID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_CompanyID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CompanyID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_CompanyID ON [${flyway:defaultSchema}].[OrderLine] ([CompanyID]);

-- Index for foreign key ProductPriceID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_ProductPriceID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ProductPriceID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_ProductPriceID ON [${flyway:defaultSchema}].[OrderLine] ([ProductPriceID]);

-- Index for foreign key ShipToAddressID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToAddressID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToAddressID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_ShipToAddressID ON [${flyway:defaultSchema}].[OrderLine] ([ShipToAddressID]);

-- Index for foreign key ShipToOrganizationID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToOrganizationID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToOrganizationID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_ShipToOrganizationID ON [${flyway:defaultSchema}].[OrderLine] ([ShipToOrganizationID]);

-- Index for foreign key ShipToPersonID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_ShipToPersonID ON [${flyway:defaultSchema}].[OrderLine] ([ShipToPersonID]);

-- Index for foreign key ReversesOrderLineID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_ReversesOrderLineID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ReversesOrderLineID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_ReversesOrderLineID ON [${flyway:defaultSchema}].[OrderLine] ([ReversesOrderLineID]);

-- Index for foreign key SourceBundleProductID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_SourceBundleProductID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'SourceBundleProductID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_SourceBundleProductID ON [${flyway:defaultSchema}].[OrderLine] ([SourceBundleProductID]);

-- Index for foreign key ParentOrderLineID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_ParentOrderLineID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ParentOrderLineID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_ParentOrderLineID ON [${flyway:defaultSchema}].[OrderLine] ([ParentOrderLineID]);

-- Index for foreign key SubscriptionID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_SubscriptionID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'SubscriptionID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_SubscriptionID ON [${flyway:defaultSchema}].[OrderLine] ([SubscriptionID]);

-- Index for foreign key JournalEntryID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_JournalEntryID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'JournalEntryID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_JournalEntryID ON [${flyway:defaultSchema}].[OrderLine] ([JournalEntryID]);

-- Index for foreign key DimensionID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_DimensionID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'DimensionID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_DimensionID ON [${flyway:defaultSchema}].[OrderLine] ([DimensionID]);

-- Index for foreign key DimensionValueID in table OrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderLine_DimensionValueID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'DimensionValueID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderLine_DimensionValueID ON [${flyway:defaultSchema}].[OrderLine] ([DimensionValueID]);

/* Hierarchy Metadata Function SQL for MJ_BizApps_Orders: Order Lines.ParentOrderLineID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: fnOrderLineParentOrderLineID_GetHierarchyMeta
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- HIERARCHY METADATA FUNCTION FOR: [OrderLine].[ParentOrderLineID]
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetHierarchyMeta]', 'IF') IS NOT NULL
    DROP FUNCTION [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetHierarchyMeta];
GO

CREATE FUNCTION [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetHierarchyMeta]
(
    @RecordID uniqueidentifier,
    @ParentID uniqueidentifier
)
RETURNS TABLE
AS
RETURN
(
    WITH CTE_Ancestors AS (
        SELECT
            [ID],
            [ParentOrderLineID],
            0 AS [Depth],
            CAST('/' + CAST([ID] AS NVARCHAR(36)) + '/' AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[OrderLine]
        WHERE
            [ID] = @RecordID

        UNION ALL

        SELECT
            p.[ID],
            p.[ParentOrderLineID],
            c.[Depth] + 1 AS [Depth],
            CAST('/' + CAST(p.[ID] AS NVARCHAR(36)) + c.[Path] AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[OrderLine] p
        INNER JOIN
            CTE_Ancestors c ON p.[ID] = c.[ParentOrderLineID]
        WHERE
            c.[Depth] < 100
    )
    SELECT TOP 1
        a.[ID] AS [RootID],
        a.[Depth] AS [Depth],
        a.[Path] AS [Path],
        CAST(CASE WHEN ch.[ChildCount] > 0 THEN 0 ELSE 1 END AS BIT) AS [IsLeaf],
        ch.[ChildCount] AS [ChildCount]
    FROM
        CTE_Ancestors a
    OUTER APPLY (
        SELECT COUNT(1) AS [ChildCount]
        FROM [${flyway:defaultSchema}].[OrderLine]
        WHERE [ParentOrderLineID] = @RecordID
    ) ch
    WHERE
        a.[ParentOrderLineID] IS NULL OR @ParentID IS NULL
    ORDER BY
        a.[Depth] DESC
);
GO

/* Descendants Traversal Function SQL for MJ_BizApps_Orders: Order Lines.ParentOrderLineID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: fnOrderLineParentOrderLineID_GetDescendants
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- DESCENDANTS FUNCTION FOR: [OrderLine].[ParentOrderLineID]
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetDescendants]', 'IF') IS NOT NULL
    DROP FUNCTION [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetDescendants];
GO

CREATE FUNCTION [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetDescendants]
(
    @RootID uniqueidentifier,
    @MaxDepth INT = NULL
)
RETURNS TABLE
AS
RETURN
(
    WITH CTE_Descendants AS (
        SELECT
            [ID],
            [ParentOrderLineID],
            0 AS [RelativeDepth],
            CAST('/' + CAST([ID] AS NVARCHAR(36)) + '/' AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[OrderLine]
        WHERE
            [ID] = @RootID

        UNION ALL

        SELECT
            c.[ID],
            c.[ParentOrderLineID],
            p.[RelativeDepth] + 1 AS [RelativeDepth],
            CAST(p.[Path] + CAST(c.[ID] AS NVARCHAR(36)) + '/' AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[OrderLine] c
        INNER JOIN
            CTE_Descendants p ON c.[ParentOrderLineID] = p.[ID]
        WHERE
            (@MaxDepth IS NULL OR p.[RelativeDepth] < @MaxDepth)
            AND p.[RelativeDepth] < 100
    )
    SELECT
        d.[ID] AS [ID],
        d.[RelativeDepth] AS [Depth],
        d.[Path],
        CAST(CASE WHEN EXISTS (SELECT 1 FROM [${flyway:defaultSchema}].[OrderLine] WHERE [ParentOrderLineID] = d.[ID]) THEN 0 ELSE 1 END AS BIT) AS [IsLeaf],
        (SELECT COUNT(1) FROM [${flyway:defaultSchema}].[OrderLine] WHERE [ParentOrderLineID] = d.[ID]) AS [ChildCount]
    FROM
        CTE_Descendants d
);
GO

/* Ancestors Traversal Function SQL for MJ_BizApps_Orders: Order Lines.ParentOrderLineID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: fnOrderLineParentOrderLineID_GetAncestors
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- ANCESTORS FUNCTION FOR: [OrderLine].[ParentOrderLineID]
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetAncestors]', 'IF') IS NOT NULL
    DROP FUNCTION [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetAncestors];
GO

CREATE FUNCTION [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetAncestors]
(
    @RecordID uniqueidentifier
)
RETURNS TABLE
AS
RETURN
(
    WITH CTE_Ancestors AS (
        SELECT
            [ID],
            [ParentOrderLineID],
            0 AS [LevelUp],
            CAST('/' + CAST([ID] AS NVARCHAR(36)) + '/' AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[OrderLine]
        WHERE
            [ID] = @RecordID

        UNION ALL

        SELECT
            p.[ID],
            p.[ParentOrderLineID],
            c.[LevelUp] + 1 AS [LevelUp],
            CAST('/' + CAST(p.[ID] AS NVARCHAR(36)) + c.[Path] AS NVARCHAR(MAX)) AS [Path]
        FROM
            [${flyway:defaultSchema}].[OrderLine] p
        INNER JOIN
            CTE_Ancestors c ON p.[ID] = c.[ParentOrderLineID]
        WHERE
            c.[LevelUp] < 100
    )
    SELECT
        a.[ID] AS [ID],
        a.[LevelUp],
        a.[Path]
    FROM
        CTE_Ancestors a
);
GO

/* Root ID Function SQL for MJ_BizApps_Orders: Order Lines.ParentOrderLineID */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: fnOrderLineParentOrderLineID_GetRootID
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
------------------------------------------------------------
----- ROOT ID FUNCTION FOR: [OrderLine].[ParentOrderLineID]
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetRootID]', 'IF') IS NOT NULL
    DROP FUNCTION [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetRootID];
GO

CREATE FUNCTION [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetRootID]
(
    @RecordID uniqueidentifier,
    @ParentID uniqueidentifier
)
RETURNS TABLE
AS
RETURN
(
    WITH CTE_RootParent AS (
        SELECT
            [ID],
            [ParentOrderLineID],
            [ID] AS [RootParentID],
            0 AS [Depth]
        FROM
            [${flyway:defaultSchema}].[OrderLine]
        WHERE
            [ID] = COALESCE(@ParentID, @RecordID)

        UNION ALL

        SELECT
            c.[ID],
            c.[ParentOrderLineID],
            c.[ID] AS [RootParentID],
            p.[Depth] + 1 AS [Depth]
        FROM
            [${flyway:defaultSchema}].[OrderLine] c
        INNER JOIN
            CTE_RootParent p ON c.[ID] = p.[ParentOrderLineID]
        WHERE
            p.[Depth] < 100
    )
    SELECT TOP 1
        [RootParentID] AS RootID
    FROM
        CTE_RootParent
    WHERE
        [ParentOrderLineID] IS NULL
    ORDER BY
        [RootParentID]
);
GO

/* Base View SQL for MJ_BizApps_Orders: Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: vwOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Lines
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  OrderLine
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderLines]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwOrderLines];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwOrderLines]
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID.[OrderNumber] AS [OrderHeader],
    mjBizAppsOrdersProduct_ProductID.[Name] AS [Product],
    MJCompany_CompanyID.[Name] AS [Company],
    mjBizAppsOrdersProductPrice_ProductPriceID.[Name] AS [ProductPrice],
    mjBizAppsCommonOrganization_ShipToOrganizationID.[Name] AS [ShipToOrganization],
    mjBizAppsCommonPerson_ShipToPersonID.[DisplayName] AS [ShipToPerson],
    mjBizAppsOrdersProduct_SourceBundleProductID.[Name] AS [SourceBundleProduct],
    mjBizAppsOrdersSubscription_SubscriptionID.[SubscriptionNumber] AS [Subscription],
    mjBizAppsAccountingJournalEntry_JournalEntryID.[EntryNumber] AS [JournalEntry],
    mjBizAppsAccountingDimension_DimensionID.[Name] AS [Dimension],
    mjBizAppsAccountingDimensionValue_DimensionValueID.[Name] AS [DimensionValue],
    hier_ParentOrderLineID.RootID AS [RootParentOrderLineID],
    hier_ParentOrderLineID.Depth AS [ParentOrderLineIDDepth],
    hier_ParentOrderLineID.Path AS [ParentOrderLineIDPath],
    hier_ParentOrderLineID.IsLeaf AS [ParentOrderLineIDIsLeaf],
    hier_ParentOrderLineID.ChildCount AS [ParentOrderLineIDChildCount]
FROM
    [${flyway:defaultSchema}].[OrderLine] AS o
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    [o].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_ProductID
  ON
    [o].[ProductID] = mjBizAppsOrdersProduct_ProductID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Company] AS MJCompany_CompanyID
  ON
    [o].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[ProductPrice] AS mjBizAppsOrdersProductPrice_ProductPriceID
  ON
    [o].[ProductPriceID] = mjBizAppsOrdersProductPrice_ProductPriceID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_ShipToOrganizationID
  ON
    [o].[ShipToOrganizationID] = mjBizAppsCommonOrganization_ShipToOrganizationID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_ShipToPersonID
  ON
    [o].[ShipToPersonID] = mjBizAppsCommonPerson_ShipToPersonID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_SourceBundleProductID
  ON
    [o].[SourceBundleProductID] = mjBizAppsOrdersProduct_SourceBundleProductID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Subscription] AS mjBizAppsOrdersSubscription_SubscriptionID
  ON
    [o].[SubscriptionID] = mjBizAppsOrdersSubscription_SubscriptionID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsAccounting].[JournalEntry] AS mjBizAppsAccountingJournalEntry_JournalEntryID
  ON
    [o].[JournalEntryID] = mjBizAppsAccountingJournalEntry_JournalEntryID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsAccounting].[Dimension] AS mjBizAppsAccountingDimension_DimensionID
  ON
    [o].[DimensionID] = mjBizAppsAccountingDimension_DimensionID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsAccounting].[DimensionValue] AS mjBizAppsAccountingDimensionValue_DimensionValueID
  ON
    [o].[DimensionValueID] = mjBizAppsAccountingDimensionValue_DimensionValueID.[ID]
OUTER APPLY
    [${flyway:defaultSchema}].[fnOrderLineParentOrderLineID_GetHierarchyMeta]([o].[ID], [o].[ParentOrderLineID]) AS hier_ParentOrderLineID
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: Permissions for vwOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: spCreateOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateOrderLine]
    @ID uniqueidentifier = NULL,
    @OrderHeaderID uniqueidentifier,
    @ProductID uniqueidentifier,
    @CompanyID uniqueidentifier,
    @LineNumber int,
    @Quantity decimal(18, 4),
    @UnitPrice decimal(19, 4),
    @ProductPriceID_Clear bit = 0,
    @ProductPriceID uniqueidentifier = NULL,
    @DiscountPct decimal(7, 4) = NULL,
    @DiscountAmount decimal(19, 4) = NULL,
    @LineTotalNet_Clear bit = 0,
    @LineTotalNet decimal(18, 2) = NULL,
    @ChargeAmount decimal(18, 2) = NULL,
    @LineTax decimal(18, 2) = NULL,
    @LineTotalGross_Clear bit = 0,
    @LineTotalGross decimal(18, 2) = NULL,
    @ShipToAddressID_Clear bit = 0,
    @ShipToAddressID uniqueidentifier = NULL,
    @ShipToOrganizationID_Clear bit = 0,
    @ShipToOrganizationID uniqueidentifier = NULL,
    @ShipToPersonID_Clear bit = 0,
    @ShipToPersonID uniqueidentifier = NULL,
    @RenewsSubscriptionID_Clear bit = 0,
    @RenewsSubscriptionID uniqueidentifier = NULL,
    @ServicePeriodStart_Clear bit = 0,
    @ServicePeriodStart date = NULL,
    @ServicePeriodEnd_Clear bit = 0,
    @ServicePeriodEnd date = NULL,
    @FulfillmentStatus_Clear bit = 0,
    @FulfillmentStatus nvarchar(20) = NULL,
    @ReversesOrderLineID_Clear bit = 0,
    @ReversesOrderLineID uniqueidentifier = NULL,
    @SourceBundleProductID_Clear bit = 0,
    @SourceBundleProductID uniqueidentifier = NULL,
    @ParentOrderLineID_Clear bit = 0,
    @ParentOrderLineID uniqueidentifier = NULL,
    @IsRollupParent bit = NULL,
    @IsQuantityOverridden bit = NULL,
    @SubscriptionID_Clear bit = 0,
    @SubscriptionID uniqueidentifier = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(500) = NULL,
    @JournalEntryID_Clear bit = 0,
    @JournalEntryID uniqueidentifier = NULL,
    @PriceOverridden bit = NULL,
    @PriceOverrideReason_Clear bit = 0,
    @PriceOverrideReason nvarchar(MAX) = NULL,
    @DimensionID_Clear bit = 0,
    @DimensionID uniqueidentifier = NULL,
    @DimensionValueID_Clear bit = 0,
    @DimensionValueID uniqueidentifier = NULL,
    @BilledToDate decimal(18, 2) = NULL,
    @RecognizedToDate decimal(18, 2) = NULL,
    @ShipToAddressSnapshot_Clear bit = 0,
    @ShipToAddressSnapshot nvarchar(MAX) = NULL,
    @SubscriptionAction_Clear bit = 0,
    @SubscriptionAction nvarchar(20) = NULL,
    @AcknowledgesCoverageOverlap bit = NULL,
    @ExtendedAmount_Clear bit = 0,
    @ExtendedAmount decimal(18, 2) = NULL,
    @CoverageOverlapReason_Clear bit = 0,
    @CoverageOverlapReason nvarchar(1000) = NULL,
    @ScheduleReduction_Clear bit = 0,
    @ScheduleReduction decimal(18, 2) = NULL,
    @CreditMemoAmount_Clear bit = 0,
    @CreditMemoAmount decimal(18, 2) = NULL,
    @InvoiceText_Clear bit = 0,
    @InvoiceText nvarchar(500) = NULL,
    @GiftMessage_Clear bit = 0,
    @GiftMessage nvarchar(1000) = NULL,
    @GiftCardSignature_Clear bit = 0,
    @GiftCardSignature nvarchar(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[OrderLine]
            (
                [ID],
                [OrderHeaderID],
                [ProductID],
                [CompanyID],
                [LineNumber],
                [Quantity],
                [UnitPrice],
                [ProductPriceID],
                [DiscountPct],
                [DiscountAmount],
                [LineTotalNet],
                [ChargeAmount],
                [LineTax],
                [LineTotalGross],
                [ShipToAddressID],
                [ShipToOrganizationID],
                [ShipToPersonID],
                [RenewsSubscriptionID],
                [ServicePeriodStart],
                [ServicePeriodEnd],
                [FulfillmentStatus],
                [ReversesOrderLineID],
                [SourceBundleProductID],
                [ParentOrderLineID],
                [IsRollupParent],
                [IsQuantityOverridden],
                [SubscriptionID],
                [Description],
                [JournalEntryID],
                [PriceOverridden],
                [PriceOverrideReason],
                [DimensionID],
                [DimensionValueID],
                [BilledToDate],
                [RecognizedToDate],
                [ShipToAddressSnapshot],
                [SubscriptionAction],
                [AcknowledgesCoverageOverlap],
                [ExtendedAmount],
                [CoverageOverlapReason],
                [ScheduleReduction],
                [CreditMemoAmount],
                [InvoiceText],
                [GiftMessage],
                [GiftCardSignature]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @OrderHeaderID,
                @ProductID,
                @CompanyID,
                @LineNumber,
                @Quantity,
                @UnitPrice,
                CASE WHEN @ProductPriceID_Clear = 1 THEN NULL ELSE ISNULL(@ProductPriceID, NULL) END,
                ISNULL(@DiscountPct, 0),
                ISNULL(@DiscountAmount, 0),
                CASE WHEN @LineTotalNet_Clear = 1 THEN NULL ELSE ISNULL(@LineTotalNet, NULL) END,
                ISNULL(@ChargeAmount, 0),
                ISNULL(@LineTax, 0),
                CASE WHEN @LineTotalGross_Clear = 1 THEN NULL ELSE ISNULL(@LineTotalGross, NULL) END,
                CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, NULL) END,
                CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, NULL) END,
                CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, NULL) END,
                CASE WHEN @RenewsSubscriptionID_Clear = 1 THEN NULL ELSE ISNULL(@RenewsSubscriptionID, NULL) END,
                CASE WHEN @ServicePeriodStart_Clear = 1 THEN NULL ELSE ISNULL(@ServicePeriodStart, NULL) END,
                CASE WHEN @ServicePeriodEnd_Clear = 1 THEN NULL ELSE ISNULL(@ServicePeriodEnd, NULL) END,
                CASE WHEN @FulfillmentStatus_Clear = 1 THEN NULL ELSE ISNULL(@FulfillmentStatus, NULL) END,
                CASE WHEN @ReversesOrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@ReversesOrderLineID, NULL) END,
                CASE WHEN @SourceBundleProductID_Clear = 1 THEN NULL ELSE ISNULL(@SourceBundleProductID, NULL) END,
                CASE WHEN @ParentOrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@ParentOrderLineID, NULL) END,
                ISNULL(@IsRollupParent, 0),
                ISNULL(@IsQuantityOverridden, 0),
                CASE WHEN @SubscriptionID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionID, NULL) END,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @JournalEntryID_Clear = 1 THEN NULL ELSE ISNULL(@JournalEntryID, NULL) END,
                ISNULL(@PriceOverridden, 0),
                CASE WHEN @PriceOverrideReason_Clear = 1 THEN NULL ELSE ISNULL(@PriceOverrideReason, NULL) END,
                CASE WHEN @DimensionID_Clear = 1 THEN NULL ELSE ISNULL(@DimensionID, NULL) END,
                CASE WHEN @DimensionValueID_Clear = 1 THEN NULL ELSE ISNULL(@DimensionValueID, NULL) END,
                ISNULL(@BilledToDate, 0),
                ISNULL(@RecognizedToDate, 0),
                CASE WHEN @ShipToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressSnapshot, NULL) END,
                CASE WHEN @SubscriptionAction_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionAction, NULL) END,
                ISNULL(@AcknowledgesCoverageOverlap, 0),
                CASE WHEN @ExtendedAmount_Clear = 1 THEN NULL ELSE ISNULL(@ExtendedAmount, NULL) END,
                CASE WHEN @CoverageOverlapReason_Clear = 1 THEN NULL ELSE ISNULL(@CoverageOverlapReason, NULL) END,
                CASE WHEN @ScheduleReduction_Clear = 1 THEN NULL ELSE ISNULL(@ScheduleReduction, NULL) END,
                CASE WHEN @CreditMemoAmount_Clear = 1 THEN NULL ELSE ISNULL(@CreditMemoAmount, NULL) END,
                CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, NULL) END,
                CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, NULL) END,
                CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[OrderLine]
            (
                [OrderHeaderID],
                [ProductID],
                [CompanyID],
                [LineNumber],
                [Quantity],
                [UnitPrice],
                [ProductPriceID],
                [DiscountPct],
                [DiscountAmount],
                [LineTotalNet],
                [ChargeAmount],
                [LineTax],
                [LineTotalGross],
                [ShipToAddressID],
                [ShipToOrganizationID],
                [ShipToPersonID],
                [RenewsSubscriptionID],
                [ServicePeriodStart],
                [ServicePeriodEnd],
                [FulfillmentStatus],
                [ReversesOrderLineID],
                [SourceBundleProductID],
                [ParentOrderLineID],
                [IsRollupParent],
                [IsQuantityOverridden],
                [SubscriptionID],
                [Description],
                [JournalEntryID],
                [PriceOverridden],
                [PriceOverrideReason],
                [DimensionID],
                [DimensionValueID],
                [BilledToDate],
                [RecognizedToDate],
                [ShipToAddressSnapshot],
                [SubscriptionAction],
                [AcknowledgesCoverageOverlap],
                [ExtendedAmount],
                [CoverageOverlapReason],
                [ScheduleReduction],
                [CreditMemoAmount],
                [InvoiceText],
                [GiftMessage],
                [GiftCardSignature]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @OrderHeaderID,
                @ProductID,
                @CompanyID,
                @LineNumber,
                @Quantity,
                @UnitPrice,
                CASE WHEN @ProductPriceID_Clear = 1 THEN NULL ELSE ISNULL(@ProductPriceID, NULL) END,
                ISNULL(@DiscountPct, 0),
                ISNULL(@DiscountAmount, 0),
                CASE WHEN @LineTotalNet_Clear = 1 THEN NULL ELSE ISNULL(@LineTotalNet, NULL) END,
                ISNULL(@ChargeAmount, 0),
                ISNULL(@LineTax, 0),
                CASE WHEN @LineTotalGross_Clear = 1 THEN NULL ELSE ISNULL(@LineTotalGross, NULL) END,
                CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, NULL) END,
                CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, NULL) END,
                CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, NULL) END,
                CASE WHEN @RenewsSubscriptionID_Clear = 1 THEN NULL ELSE ISNULL(@RenewsSubscriptionID, NULL) END,
                CASE WHEN @ServicePeriodStart_Clear = 1 THEN NULL ELSE ISNULL(@ServicePeriodStart, NULL) END,
                CASE WHEN @ServicePeriodEnd_Clear = 1 THEN NULL ELSE ISNULL(@ServicePeriodEnd, NULL) END,
                CASE WHEN @FulfillmentStatus_Clear = 1 THEN NULL ELSE ISNULL(@FulfillmentStatus, NULL) END,
                CASE WHEN @ReversesOrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@ReversesOrderLineID, NULL) END,
                CASE WHEN @SourceBundleProductID_Clear = 1 THEN NULL ELSE ISNULL(@SourceBundleProductID, NULL) END,
                CASE WHEN @ParentOrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@ParentOrderLineID, NULL) END,
                ISNULL(@IsRollupParent, 0),
                ISNULL(@IsQuantityOverridden, 0),
                CASE WHEN @SubscriptionID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionID, NULL) END,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @JournalEntryID_Clear = 1 THEN NULL ELSE ISNULL(@JournalEntryID, NULL) END,
                ISNULL(@PriceOverridden, 0),
                CASE WHEN @PriceOverrideReason_Clear = 1 THEN NULL ELSE ISNULL(@PriceOverrideReason, NULL) END,
                CASE WHEN @DimensionID_Clear = 1 THEN NULL ELSE ISNULL(@DimensionID, NULL) END,
                CASE WHEN @DimensionValueID_Clear = 1 THEN NULL ELSE ISNULL(@DimensionValueID, NULL) END,
                ISNULL(@BilledToDate, 0),
                ISNULL(@RecognizedToDate, 0),
                CASE WHEN @ShipToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressSnapshot, NULL) END,
                CASE WHEN @SubscriptionAction_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionAction, NULL) END,
                ISNULL(@AcknowledgesCoverageOverlap, 0),
                CASE WHEN @ExtendedAmount_Clear = 1 THEN NULL ELSE ISNULL(@ExtendedAmount, NULL) END,
                CASE WHEN @CoverageOverlapReason_Clear = 1 THEN NULL ELSE ISNULL(@CoverageOverlapReason, NULL) END,
                CASE WHEN @ScheduleReduction_Clear = 1 THEN NULL ELSE ISNULL(@ScheduleReduction, NULL) END,
                CASE WHEN @CreditMemoAmount_Clear = 1 THEN NULL ELSE ISNULL(@CreditMemoAmount, NULL) END,
                CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, NULL) END,
                CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, NULL) END,
                CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderLines] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: spUpdateOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderLine]
    @ID uniqueidentifier,
    @OrderHeaderID uniqueidentifier = NULL,
    @ProductID uniqueidentifier = NULL,
    @CompanyID uniqueidentifier = NULL,
    @LineNumber int = NULL,
    @Quantity decimal(18, 4) = NULL,
    @UnitPrice decimal(19, 4) = NULL,
    @ProductPriceID_Clear bit = 0,
    @ProductPriceID uniqueidentifier = NULL,
    @DiscountPct decimal(7, 4) = NULL,
    @DiscountAmount decimal(19, 4) = NULL,
    @LineTotalNet_Clear bit = 0,
    @LineTotalNet decimal(18, 2) = NULL,
    @ChargeAmount decimal(18, 2) = NULL,
    @LineTax decimal(18, 2) = NULL,
    @LineTotalGross_Clear bit = 0,
    @LineTotalGross decimal(18, 2) = NULL,
    @ShipToAddressID_Clear bit = 0,
    @ShipToAddressID uniqueidentifier = NULL,
    @ShipToOrganizationID_Clear bit = 0,
    @ShipToOrganizationID uniqueidentifier = NULL,
    @ShipToPersonID_Clear bit = 0,
    @ShipToPersonID uniqueidentifier = NULL,
    @RenewsSubscriptionID_Clear bit = 0,
    @RenewsSubscriptionID uniqueidentifier = NULL,
    @ServicePeriodStart_Clear bit = 0,
    @ServicePeriodStart date = NULL,
    @ServicePeriodEnd_Clear bit = 0,
    @ServicePeriodEnd date = NULL,
    @FulfillmentStatus_Clear bit = 0,
    @FulfillmentStatus nvarchar(20) = NULL,
    @ReversesOrderLineID_Clear bit = 0,
    @ReversesOrderLineID uniqueidentifier = NULL,
    @SourceBundleProductID_Clear bit = 0,
    @SourceBundleProductID uniqueidentifier = NULL,
    @ParentOrderLineID_Clear bit = 0,
    @ParentOrderLineID uniqueidentifier = NULL,
    @IsRollupParent bit = NULL,
    @IsQuantityOverridden bit = NULL,
    @SubscriptionID_Clear bit = 0,
    @SubscriptionID uniqueidentifier = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(500) = NULL,
    @JournalEntryID_Clear bit = 0,
    @JournalEntryID uniqueidentifier = NULL,
    @PriceOverridden bit = NULL,
    @PriceOverrideReason_Clear bit = 0,
    @PriceOverrideReason nvarchar(MAX) = NULL,
    @DimensionID_Clear bit = 0,
    @DimensionID uniqueidentifier = NULL,
    @DimensionValueID_Clear bit = 0,
    @DimensionValueID uniqueidentifier = NULL,
    @BilledToDate decimal(18, 2) = NULL,
    @RecognizedToDate decimal(18, 2) = NULL,
    @ShipToAddressSnapshot_Clear bit = 0,
    @ShipToAddressSnapshot nvarchar(MAX) = NULL,
    @SubscriptionAction_Clear bit = 0,
    @SubscriptionAction nvarchar(20) = NULL,
    @AcknowledgesCoverageOverlap bit = NULL,
    @ExtendedAmount_Clear bit = 0,
    @ExtendedAmount decimal(18, 2) = NULL,
    @CoverageOverlapReason_Clear bit = 0,
    @CoverageOverlapReason nvarchar(1000) = NULL,
    @ScheduleReduction_Clear bit = 0,
    @ScheduleReduction decimal(18, 2) = NULL,
    @CreditMemoAmount_Clear bit = 0,
    @CreditMemoAmount decimal(18, 2) = NULL,
    @InvoiceText_Clear bit = 0,
    @InvoiceText nvarchar(500) = NULL,
    @GiftMessage_Clear bit = 0,
    @GiftMessage nvarchar(1000) = NULL,
    @GiftCardSignature_Clear bit = 0,
    @GiftCardSignature nvarchar(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[OrderLine]
    SET
        [OrderHeaderID] = ISNULL(@OrderHeaderID, [OrderHeaderID]),
        [ProductID] = ISNULL(@ProductID, [ProductID]),
        [CompanyID] = ISNULL(@CompanyID, [CompanyID]),
        [LineNumber] = ISNULL(@LineNumber, [LineNumber]),
        [Quantity] = ISNULL(@Quantity, [Quantity]),
        [UnitPrice] = ISNULL(@UnitPrice, [UnitPrice]),
        [ProductPriceID] = CASE WHEN @ProductPriceID_Clear = 1 THEN NULL ELSE ISNULL(@ProductPriceID, [ProductPriceID]) END,
        [DiscountPct] = ISNULL(@DiscountPct, [DiscountPct]),
        [DiscountAmount] = ISNULL(@DiscountAmount, [DiscountAmount]),
        [LineTotalNet] = CASE WHEN @LineTotalNet_Clear = 1 THEN NULL ELSE ISNULL(@LineTotalNet, [LineTotalNet]) END,
        [ChargeAmount] = ISNULL(@ChargeAmount, [ChargeAmount]),
        [LineTax] = ISNULL(@LineTax, [LineTax]),
        [LineTotalGross] = CASE WHEN @LineTotalGross_Clear = 1 THEN NULL ELSE ISNULL(@LineTotalGross, [LineTotalGross]) END,
        [ShipToAddressID] = CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, [ShipToAddressID]) END,
        [ShipToOrganizationID] = CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, [ShipToOrganizationID]) END,
        [ShipToPersonID] = CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, [ShipToPersonID]) END,
        [RenewsSubscriptionID] = CASE WHEN @RenewsSubscriptionID_Clear = 1 THEN NULL ELSE ISNULL(@RenewsSubscriptionID, [RenewsSubscriptionID]) END,
        [ServicePeriodStart] = CASE WHEN @ServicePeriodStart_Clear = 1 THEN NULL ELSE ISNULL(@ServicePeriodStart, [ServicePeriodStart]) END,
        [ServicePeriodEnd] = CASE WHEN @ServicePeriodEnd_Clear = 1 THEN NULL ELSE ISNULL(@ServicePeriodEnd, [ServicePeriodEnd]) END,
        [FulfillmentStatus] = CASE WHEN @FulfillmentStatus_Clear = 1 THEN NULL ELSE ISNULL(@FulfillmentStatus, [FulfillmentStatus]) END,
        [ReversesOrderLineID] = CASE WHEN @ReversesOrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@ReversesOrderLineID, [ReversesOrderLineID]) END,
        [SourceBundleProductID] = CASE WHEN @SourceBundleProductID_Clear = 1 THEN NULL ELSE ISNULL(@SourceBundleProductID, [SourceBundleProductID]) END,
        [ParentOrderLineID] = CASE WHEN @ParentOrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@ParentOrderLineID, [ParentOrderLineID]) END,
        [IsRollupParent] = ISNULL(@IsRollupParent, [IsRollupParent]),
        [IsQuantityOverridden] = ISNULL(@IsQuantityOverridden, [IsQuantityOverridden]),
        [SubscriptionID] = CASE WHEN @SubscriptionID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionID, [SubscriptionID]) END,
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [JournalEntryID] = CASE WHEN @JournalEntryID_Clear = 1 THEN NULL ELSE ISNULL(@JournalEntryID, [JournalEntryID]) END,
        [PriceOverridden] = ISNULL(@PriceOverridden, [PriceOverridden]),
        [PriceOverrideReason] = CASE WHEN @PriceOverrideReason_Clear = 1 THEN NULL ELSE ISNULL(@PriceOverrideReason, [PriceOverrideReason]) END,
        [DimensionID] = CASE WHEN @DimensionID_Clear = 1 THEN NULL ELSE ISNULL(@DimensionID, [DimensionID]) END,
        [DimensionValueID] = CASE WHEN @DimensionValueID_Clear = 1 THEN NULL ELSE ISNULL(@DimensionValueID, [DimensionValueID]) END,
        [BilledToDate] = ISNULL(@BilledToDate, [BilledToDate]),
        [RecognizedToDate] = ISNULL(@RecognizedToDate, [RecognizedToDate]),
        [ShipToAddressSnapshot] = CASE WHEN @ShipToAddressSnapshot_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressSnapshot, [ShipToAddressSnapshot]) END,
        [SubscriptionAction] = CASE WHEN @SubscriptionAction_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionAction, [SubscriptionAction]) END,
        [AcknowledgesCoverageOverlap] = ISNULL(@AcknowledgesCoverageOverlap, [AcknowledgesCoverageOverlap]),
        [ExtendedAmount] = CASE WHEN @ExtendedAmount_Clear = 1 THEN NULL ELSE ISNULL(@ExtendedAmount, [ExtendedAmount]) END,
        [CoverageOverlapReason] = CASE WHEN @CoverageOverlapReason_Clear = 1 THEN NULL ELSE ISNULL(@CoverageOverlapReason, [CoverageOverlapReason]) END,
        [ScheduleReduction] = CASE WHEN @ScheduleReduction_Clear = 1 THEN NULL ELSE ISNULL(@ScheduleReduction, [ScheduleReduction]) END,
        [CreditMemoAmount] = CASE WHEN @CreditMemoAmount_Clear = 1 THEN NULL ELSE ISNULL(@CreditMemoAmount, [CreditMemoAmount]) END,
        [InvoiceText] = CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, [InvoiceText]) END,
        [GiftMessage] = CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, [GiftMessage]) END,
        [GiftCardSignature] = CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, [GiftCardSignature]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwOrderLines] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwOrderLines]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderLine table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateOrderLine]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateOrderLine];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateOrderLine
ON [${flyway:defaultSchema}].[OrderLine]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[OrderLine]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[OrderLine] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Lines
-- Item: spDeleteOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderLine]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[OrderLine]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderLine] TO [cdp_Developer], [cdp_Integration];

/* SQL text to update entity field related entity name field map for entity field ID 9E2D437F-F4F3-41D2-8866-E846B237CCF9 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='9E2D437F-F4F3-41D2-8866-E846B237CCF9', @RelatedEntityNameFieldMap='OrderShipment';

/* SQL text to update entity field related entity name field map for entity field ID 39EA6487-6CEC-4054-8CEC-799106983242 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='39EA6487-6CEC-4054-8CEC-799106983242', @RelatedEntityNameFieldMap='OrderShipment';

/* SQL text to update entity field related entity name field map for entity field ID 375A97D3-76AE-4C32-8966-F1B03469D576 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='375A97D3-76AE-4C32-8966-F1B03469D576', @RelatedEntityNameFieldMap='OrderHeader';

/* SQL text to update entity field related entity name field map for entity field ID 8EB64802-0045-4BF6-8C01-E5E35DB1D2B9 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='8EB64802-0045-4BF6-8C01-E5E35DB1D2B9', @RelatedEntityNameFieldMap='OrderShipment';

/* SQL text to update entity field related entity name field map for entity field ID 4D3AA77E-4096-493D-8473-4FD501DF75A1 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='4D3AA77E-4096-493D-8473-4FD501DF75A1', @RelatedEntityNameFieldMap='ShipmentEventType';

/* SQL text to update entity field related entity name field map for entity field ID A40E74D7-0EBE-4AED-889A-D2F76338BC37 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='A40E74D7-0EBE-4AED-889A-D2F76338BC37', @RelatedEntityNameFieldMap='ShippingProviderAccount';

/* SQL text to update entity field related entity name field map for entity field ID 1003B1C1-3675-49CB-8E93-50E07386D118 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='1003B1C1-3675-49CB-8E93-50E07386D118', @RelatedEntityNameFieldMap='RecordedByUser';

/* SQL text to update entity field related entity name field map for entity field ID F50EC604-5FC3-4000-849E-C5194CD7A53F */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='F50EC604-5FC3-4000-849E-C5194CD7A53F', @RelatedEntityNameFieldMap='LabelFile';

/* SQL text to update entity field related entity name field map for entity field ID 512153DA-023E-46A5-8EB7-C0AFB39EF7CE */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='512153DA-023E-46A5-8EB7-C0AFB39EF7CE', @RelatedEntityNameFieldMap='PackingSlipFile';

/* SQL text to update entity field related entity name field map for entity field ID 2CC2DA67-CCDD-41DA-8E02-91A4806EC71C */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='2CC2DA67-CCDD-41DA-8E02-91A4806EC71C', @RelatedEntityNameFieldMap='ShipToAddress';

/* SQL text to update entity field related entity name field map for entity field ID D2C528E0-A4C5-4295-8BDB-2E378F4A10B3 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='D2C528E0-A4C5-4295-8BDB-2E378F4A10B3', @RelatedEntityNameFieldMap='ShipToPerson';

/* SQL text to update entity field related entity name field map for entity field ID 3BC94464-84B8-4FA7-8A62-77AAD6BE43B2 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='3BC94464-84B8-4FA7-8A62-77AAD6BE43B2', @RelatedEntityNameFieldMap='ShipToOrganization';

/* Index for Foreign Keys for OrderShipmentEvent */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key OrderShipmentID in table OrderShipmentEvent
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_OrderShipmentID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipmentEvent]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipmentEvent]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrderShipmentID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipmentEvent_OrderShipmentID ON [${flyway:defaultSchema}].[OrderShipmentEvent] ([OrderShipmentID]);

-- Index for foreign key ShipmentEventTypeID in table OrderShipmentEvent
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_ShipmentEventTypeID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipmentEvent]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipmentEvent]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipmentEventTypeID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipmentEvent_ShipmentEventTypeID ON [${flyway:defaultSchema}].[OrderShipmentEvent] ([ShipmentEventTypeID]);

-- Index for foreign key RecordedByUserID in table OrderShipmentEvent
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_RecordedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipmentEvent]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipmentEvent]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'RecordedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipmentEvent_RecordedByUserID ON [${flyway:defaultSchema}].[OrderShipmentEvent] ([RecordedByUserID]);

/* Base View SQL for MJ_BizApps_Orders: Order Shipment Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: vwOrderShipmentEvents
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Shipment Events
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  OrderShipmentEvent
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderShipmentEvents]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwOrderShipmentEvents];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwOrderShipmentEvents]
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderShipment_OrderShipmentID.[TrackingNumber] AS [OrderShipment],
    mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID.[Name] AS [ShipmentEventType],
    MJUser_RecordedByUserID.[Name] AS [RecordedByUser]
FROM
    [${flyway:defaultSchema}].[OrderShipmentEvent] AS o
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[OrderShipment] AS mjBizAppsOrdersOrderShipment_OrderShipmentID
  ON
    [o].[OrderShipmentID] = mjBizAppsOrdersOrderShipment_OrderShipmentID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[ShipmentEventType] AS mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID
  ON
    [o].[ShipmentEventTypeID] = mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_RecordedByUserID
  ON
    [o].[RecordedByUserID] = MJUser_RecordedByUserID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Order Shipment Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: Permissions for vwOrderShipmentEvents
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Order Shipment Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: spCreateOrderShipmentEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderShipmentEvent
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateOrderShipmentEvent]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipmentEvent];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipmentEvent]
    @ID uniqueidentifier = NULL,
    @OrderShipmentID uniqueidentifier,
    @ShipmentEventTypeID uniqueidentifier,
    @EventAt datetimeoffset,
    @ReceivedAt datetimeoffset = NULL,
    @Source nvarchar(20),
    @CarrierEventKey nvarchar(200),
    @CarrierEventCode_Clear bit = 0,
    @CarrierEventCode nvarchar(60) = NULL,
    @CarrierDescription_Clear bit = 0,
    @CarrierDescription nvarchar(500) = NULL,
    @LocationCity_Clear bit = 0,
    @LocationCity nvarchar(100) = NULL,
    @LocationStateProvince_Clear bit = 0,
    @LocationStateProvince nvarchar(100) = NULL,
    @LocationPostalCode_Clear bit = 0,
    @LocationPostalCode nvarchar(20) = NULL,
    @LocationCountry_Clear bit = 0,
    @LocationCountry nvarchar(2) = NULL,
    @SignedBy_Clear bit = 0,
    @SignedBy nvarchar(200) = NULL,
    @RawPayloadJSON_Clear bit = 0,
    @RawPayloadJSON nvarchar(MAX) = NULL,
    @RecordedByUserID_Clear bit = 0,
    @RecordedByUserID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[OrderShipmentEvent]
            (
                [ID],
                [OrderShipmentID],
                [ShipmentEventTypeID],
                [EventAt],
                [ReceivedAt],
                [Source],
                [CarrierEventKey],
                [CarrierEventCode],
                [CarrierDescription],
                [LocationCity],
                [LocationStateProvince],
                [LocationPostalCode],
                [LocationCountry],
                [SignedBy],
                [RawPayloadJSON],
                [RecordedByUserID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @OrderShipmentID,
                @ShipmentEventTypeID,
                @EventAt,
                ISNULL(@ReceivedAt, sysdatetimeoffset()),
                @Source,
                @CarrierEventKey,
                CASE WHEN @CarrierEventCode_Clear = 1 THEN NULL ELSE ISNULL(@CarrierEventCode, NULL) END,
                CASE WHEN @CarrierDescription_Clear = 1 THEN NULL ELSE ISNULL(@CarrierDescription, NULL) END,
                CASE WHEN @LocationCity_Clear = 1 THEN NULL ELSE ISNULL(@LocationCity, NULL) END,
                CASE WHEN @LocationStateProvince_Clear = 1 THEN NULL ELSE ISNULL(@LocationStateProvince, NULL) END,
                CASE WHEN @LocationPostalCode_Clear = 1 THEN NULL ELSE ISNULL(@LocationPostalCode, NULL) END,
                CASE WHEN @LocationCountry_Clear = 1 THEN NULL ELSE ISNULL(@LocationCountry, NULL) END,
                CASE WHEN @SignedBy_Clear = 1 THEN NULL ELSE ISNULL(@SignedBy, NULL) END,
                CASE WHEN @RawPayloadJSON_Clear = 1 THEN NULL ELSE ISNULL(@RawPayloadJSON, NULL) END,
                CASE WHEN @RecordedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@RecordedByUserID, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[OrderShipmentEvent]
            (
                [OrderShipmentID],
                [ShipmentEventTypeID],
                [EventAt],
                [ReceivedAt],
                [Source],
                [CarrierEventKey],
                [CarrierEventCode],
                [CarrierDescription],
                [LocationCity],
                [LocationStateProvince],
                [LocationPostalCode],
                [LocationCountry],
                [SignedBy],
                [RawPayloadJSON],
                [RecordedByUserID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @OrderShipmentID,
                @ShipmentEventTypeID,
                @EventAt,
                ISNULL(@ReceivedAt, sysdatetimeoffset()),
                @Source,
                @CarrierEventKey,
                CASE WHEN @CarrierEventCode_Clear = 1 THEN NULL ELSE ISNULL(@CarrierEventCode, NULL) END,
                CASE WHEN @CarrierDescription_Clear = 1 THEN NULL ELSE ISNULL(@CarrierDescription, NULL) END,
                CASE WHEN @LocationCity_Clear = 1 THEN NULL ELSE ISNULL(@LocationCity, NULL) END,
                CASE WHEN @LocationStateProvince_Clear = 1 THEN NULL ELSE ISNULL(@LocationStateProvince, NULL) END,
                CASE WHEN @LocationPostalCode_Clear = 1 THEN NULL ELSE ISNULL(@LocationPostalCode, NULL) END,
                CASE WHEN @LocationCountry_Clear = 1 THEN NULL ELSE ISNULL(@LocationCountry, NULL) END,
                CASE WHEN @SignedBy_Clear = 1 THEN NULL ELSE ISNULL(@SignedBy, NULL) END,
                CASE WHEN @RawPayloadJSON_Clear = 1 THEN NULL ELSE ISNULL(@RawPayloadJSON, NULL) END,
                CASE WHEN @RecordedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@RecordedByUserID, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipmentEvents] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Order Shipment Events */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Order Shipment Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: spUpdateOrderShipmentEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderShipmentEvent
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateOrderShipmentEvent]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent]
    @ID uniqueidentifier,
    @OrderShipmentID uniqueidentifier = NULL,
    @ShipmentEventTypeID uniqueidentifier = NULL,
    @EventAt datetimeoffset = NULL,
    @ReceivedAt datetimeoffset = NULL,
    @Source nvarchar(20) = NULL,
    @CarrierEventKey nvarchar(200) = NULL,
    @CarrierEventCode_Clear bit = 0,
    @CarrierEventCode nvarchar(60) = NULL,
    @CarrierDescription_Clear bit = 0,
    @CarrierDescription nvarchar(500) = NULL,
    @LocationCity_Clear bit = 0,
    @LocationCity nvarchar(100) = NULL,
    @LocationStateProvince_Clear bit = 0,
    @LocationStateProvince nvarchar(100) = NULL,
    @LocationPostalCode_Clear bit = 0,
    @LocationPostalCode nvarchar(20) = NULL,
    @LocationCountry_Clear bit = 0,
    @LocationCountry nvarchar(2) = NULL,
    @SignedBy_Clear bit = 0,
    @SignedBy nvarchar(200) = NULL,
    @RawPayloadJSON_Clear bit = 0,
    @RawPayloadJSON nvarchar(MAX) = NULL,
    @RecordedByUserID_Clear bit = 0,
    @RecordedByUserID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[OrderShipmentEvent]
    SET
        [OrderShipmentID] = ISNULL(@OrderShipmentID, [OrderShipmentID]),
        [ShipmentEventTypeID] = ISNULL(@ShipmentEventTypeID, [ShipmentEventTypeID]),
        [EventAt] = ISNULL(@EventAt, [EventAt]),
        [ReceivedAt] = ISNULL(@ReceivedAt, [ReceivedAt]),
        [Source] = ISNULL(@Source, [Source]),
        [CarrierEventKey] = ISNULL(@CarrierEventKey, [CarrierEventKey]),
        [CarrierEventCode] = CASE WHEN @CarrierEventCode_Clear = 1 THEN NULL ELSE ISNULL(@CarrierEventCode, [CarrierEventCode]) END,
        [CarrierDescription] = CASE WHEN @CarrierDescription_Clear = 1 THEN NULL ELSE ISNULL(@CarrierDescription, [CarrierDescription]) END,
        [LocationCity] = CASE WHEN @LocationCity_Clear = 1 THEN NULL ELSE ISNULL(@LocationCity, [LocationCity]) END,
        [LocationStateProvince] = CASE WHEN @LocationStateProvince_Clear = 1 THEN NULL ELSE ISNULL(@LocationStateProvince, [LocationStateProvince]) END,
        [LocationPostalCode] = CASE WHEN @LocationPostalCode_Clear = 1 THEN NULL ELSE ISNULL(@LocationPostalCode, [LocationPostalCode]) END,
        [LocationCountry] = CASE WHEN @LocationCountry_Clear = 1 THEN NULL ELSE ISNULL(@LocationCountry, [LocationCountry]) END,
        [SignedBy] = CASE WHEN @SignedBy_Clear = 1 THEN NULL ELSE ISNULL(@SignedBy, [SignedBy]) END,
        [RawPayloadJSON] = CASE WHEN @RawPayloadJSON_Clear = 1 THEN NULL ELSE ISNULL(@RawPayloadJSON, [RawPayloadJSON]) END,
        [RecordedByUserID] = CASE WHEN @RecordedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@RecordedByUserID, [RecordedByUserID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwOrderShipmentEvents] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwOrderShipmentEvents]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderShipmentEvent table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateOrderShipmentEvent]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateOrderShipmentEvent];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateOrderShipmentEvent
ON [${flyway:defaultSchema}].[OrderShipmentEvent]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[OrderShipmentEvent]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[OrderShipmentEvent] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Order Shipment Events */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Order Shipment Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Events
-- Item: spDeleteOrderShipmentEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderShipmentEvent
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteOrderShipmentEvent]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[OrderShipmentEvent]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Order Shipment Events */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration];

/* Base View SQL for MJ_BizApps_Orders: Order Shipment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: vwOrderShipmentLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Shipment Lines
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  OrderShipmentLine
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderShipmentLines]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwOrderShipmentLines];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwOrderShipmentLines]
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderShipment_OrderShipmentID.[TrackingNumber] AS [OrderShipment]
FROM
    [${flyway:defaultSchema}].[OrderShipmentLine] AS o
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[OrderShipment] AS mjBizAppsOrdersOrderShipment_OrderShipmentID
  ON
    [o].[OrderShipmentID] = mjBizAppsOrdersOrderShipment_OrderShipmentID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Order Shipment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: Permissions for vwOrderShipmentLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Order Shipment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: spCreateOrderShipmentLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderShipmentLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateOrderShipmentLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipmentLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipmentLine]
    @ID uniqueidentifier = NULL,
    @OrderShipmentID uniqueidentifier,
    @OrderLineID uniqueidentifier,
    @Quantity decimal(18, 4)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[OrderShipmentLine]
            (
                [ID],
                [OrderShipmentID],
                [OrderLineID],
                [Quantity]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @OrderShipmentID,
                @OrderLineID,
                @Quantity
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[OrderShipmentLine]
            (
                [OrderShipmentID],
                [OrderLineID],
                [Quantity]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @OrderShipmentID,
                @OrderLineID,
                @Quantity
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipmentLines] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentLine] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Order Shipment Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentLine] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Order Shipment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: spUpdateOrderShipmentLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderShipmentLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateOrderShipmentLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipmentLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipmentLine]
    @ID uniqueidentifier,
    @OrderShipmentID uniqueidentifier = NULL,
    @OrderLineID uniqueidentifier = NULL,
    @Quantity decimal(18, 4) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[OrderShipmentLine]
    SET
        [OrderShipmentID] = ISNULL(@OrderShipmentID, [OrderShipmentID]),
        [OrderLineID] = ISNULL(@OrderLineID, [OrderLineID]),
        [Quantity] = ISNULL(@Quantity, [Quantity]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwOrderShipmentLines] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwOrderShipmentLines]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentLine] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderShipmentLine table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateOrderShipmentLine]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateOrderShipmentLine];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateOrderShipmentLine
ON [${flyway:defaultSchema}].[OrderShipmentLine]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[OrderShipmentLine]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[OrderShipmentLine] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Order Shipment Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentLine] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Order Shipment Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipment Lines
-- Item: spDeleteOrderShipmentLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderShipmentLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteOrderShipmentLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipmentLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipmentLine]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[OrderShipmentLine]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentLine] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Order Shipment Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentLine] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for OrderShipment */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipments
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key OrderHeaderID in table OrderShipment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipment_OrderHeaderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrderHeaderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipment_OrderHeaderID ON [${flyway:defaultSchema}].[OrderShipment] ([OrderHeaderID]);

-- Index for foreign key ShippingProviderAccountID in table OrderShipment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShippingProviderAccountID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShippingProviderAccountID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipment_ShippingProviderAccountID ON [${flyway:defaultSchema}].[OrderShipment] ([ShippingProviderAccountID]);

-- Index for foreign key LabelFileID in table OrderShipment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipment_LabelFileID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'LabelFileID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipment_LabelFileID ON [${flyway:defaultSchema}].[OrderShipment] ([LabelFileID]);

-- Index for foreign key PackingSlipFileID in table OrderShipment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipment_PackingSlipFileID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PackingSlipFileID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipment_PackingSlipFileID ON [${flyway:defaultSchema}].[OrderShipment] ([PackingSlipFileID]);

-- Index for foreign key ShipToAddressID in table OrderShipment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToAddressID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToAddressID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipment_ShipToAddressID ON [${flyway:defaultSchema}].[OrderShipment] ([ShipToAddressID]);

-- Index for foreign key ShipToPersonID in table OrderShipment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipment_ShipToPersonID ON [${flyway:defaultSchema}].[OrderShipment] ([ShipToPersonID]);

-- Index for foreign key ShipToOrganizationID in table OrderShipment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToOrganizationID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OrderShipment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToOrganizationID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OrderShipment_ShipToOrganizationID ON [${flyway:defaultSchema}].[OrderShipment] ([ShipToOrganizationID]);

/* Base View SQL for MJ_BizApps_Orders: Order Shipments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipments
-- Item: vwOrderShipments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Shipments
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  OrderShipment
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderShipments]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwOrderShipments];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwOrderShipments]
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID.[OrderNumber] AS [OrderHeader],
    mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID.[Name] AS [ShippingProviderAccount],
    MJFile_LabelFileID.[Name] AS [LabelFile],
    MJFile_PackingSlipFileID.[Name] AS [PackingSlipFile],
    mjBizAppsCommonAddress_ShipToAddressID.[DisplayName] AS [ShipToAddress],
    mjBizAppsCommonPerson_ShipToPersonID.[DisplayName] AS [ShipToPerson],
    mjBizAppsCommonOrganization_ShipToOrganizationID.[Name] AS [ShipToOrganization]
FROM
    [${flyway:defaultSchema}].[OrderShipment] AS o
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    [o].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[ShippingProviderAccount] AS mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID
  ON
    [o].[ShippingProviderAccountID] = mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[File] AS MJFile_LabelFileID
  ON
    [o].[LabelFileID] = MJFile_LabelFileID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[File] AS MJFile_PackingSlipFileID
  ON
    [o].[PackingSlipFileID] = MJFile_PackingSlipFileID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_ShipToAddressID
  ON
    [o].[ShipToAddressID] = mjBizAppsCommonAddress_ShipToAddressID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_ShipToPersonID
  ON
    [o].[ShipToPersonID] = mjBizAppsCommonPerson_ShipToPersonID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_ShipToOrganizationID
  ON
    [o].[ShipToOrganizationID] = mjBizAppsCommonOrganization_ShipToOrganizationID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Order Shipments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipments
-- Item: Permissions for vwOrderShipments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Order Shipments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipments
-- Item: spCreateOrderShipment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderShipment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateOrderShipment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipment]
    @ID uniqueidentifier = NULL,
    @OrderHeaderID uniqueidentifier,
    @ShippingProviderAccountID uniqueidentifier,
    @CarrierCode_Clear bit = 0,
    @CarrierCode nvarchar(40) = NULL,
    @PackageSequence int,
    @ServiceLevel_Clear bit = 0,
    @ServiceLevel nvarchar(60) = NULL,
    @Status nvarchar(20) = NULL,
    @IdempotencyKey nvarchar(100),
    @LabelAttempt int = NULL,
    @TrackingNumber_Clear bit = 0,
    @TrackingNumber nvarchar(60) = NULL,
    @MasterTrackingNumber_Clear bit = 0,
    @MasterTrackingNumber nvarchar(60) = NULL,
    @CarrierShipmentRef_Clear bit = 0,
    @CarrierShipmentRef nvarchar(100) = NULL,
    @LabelFormat_Clear bit = 0,
    @LabelFormat nvarchar(10) = NULL,
    @LabelURL_Clear bit = 0,
    @LabelURL nvarchar(1000) = NULL,
    @LabelFileID_Clear bit = 0,
    @LabelFileID uniqueidentifier = NULL,
    @PackingSlipFileID_Clear bit = 0,
    @PackingSlipFileID uniqueidentifier = NULL,
    @WeightValue_Clear bit = 0,
    @WeightValue decimal(10, 3) = NULL,
    @WeightUnit_Clear bit = 0,
    @WeightUnit nvarchar(4) = NULL,
    @DimensionsJSON_Clear bit = 0,
    @DimensionsJSON nvarchar(MAX) = NULL,
    @CarrierChargeAmount_Clear bit = 0,
    @CarrierChargeAmount decimal(18, 2) = NULL,
    @ShipToAddressID_Clear bit = 0,
    @ShipToAddressID uniqueidentifier = NULL,
    @ShipToAddressSnapshot nvarchar(MAX),
    @ShipToPersonID_Clear bit = 0,
    @ShipToPersonID uniqueidentifier = NULL,
    @ShipToOrganizationID_Clear bit = 0,
    @ShipToOrganizationID uniqueidentifier = NULL,
    @LabelCreatedAt_Clear bit = 0,
    @LabelCreatedAt datetimeoffset = NULL,
    @CarrierAcceptedAt_Clear bit = 0,
    @CarrierAcceptedAt datetimeoffset = NULL,
    @ShippedAt_Clear bit = 0,
    @ShippedAt datetimeoffset = NULL,
    @EstimatedDeliveryAt_Clear bit = 0,
    @EstimatedDeliveryAt datetimeoffset = NULL,
    @DeliveredAt_Clear bit = 0,
    @DeliveredAt datetimeoffset = NULL,
    @SignedBy_Clear bit = 0,
    @SignedBy nvarchar(200) = NULL,
    @CancelledAt_Clear bit = 0,
    @CancelledAt datetimeoffset = NULL,
    @CancelReason_Clear bit = 0,
    @CancelReason nvarchar(500) = NULL,
    @Attempts int = NULL,
    @NextAttemptAt_Clear bit = 0,
    @NextAttemptAt datetimeoffset = NULL,
    @LeaseUntil_Clear bit = 0,
    @LeaseUntil datetimeoffset = NULL,
    @LastAttemptAt_Clear bit = 0,
    @LastAttemptAt datetimeoffset = NULL,
    @LastErrorCode_Clear bit = 0,
    @LastErrorCode nvarchar(60) = NULL,
    @LastError_Clear bit = 0,
    @LastError nvarchar(2000) = NULL,
    @LastTrackedAt_Clear bit = 0,
    @LastTrackedAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[OrderShipment]
            (
                [ID],
                [OrderHeaderID],
                [ShippingProviderAccountID],
                [CarrierCode],
                [PackageSequence],
                [ServiceLevel],
                [Status],
                [IdempotencyKey],
                [LabelAttempt],
                [TrackingNumber],
                [MasterTrackingNumber],
                [CarrierShipmentRef],
                [LabelFormat],
                [LabelURL],
                [LabelFileID],
                [PackingSlipFileID],
                [WeightValue],
                [WeightUnit],
                [DimensionsJSON],
                [CarrierChargeAmount],
                [ShipToAddressID],
                [ShipToAddressSnapshot],
                [ShipToPersonID],
                [ShipToOrganizationID],
                [LabelCreatedAt],
                [CarrierAcceptedAt],
                [ShippedAt],
                [EstimatedDeliveryAt],
                [DeliveredAt],
                [SignedBy],
                [CancelledAt],
                [CancelReason],
                [Attempts],
                [NextAttemptAt],
                [LeaseUntil],
                [LastAttemptAt],
                [LastErrorCode],
                [LastError],
                [LastTrackedAt],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @OrderHeaderID,
                @ShippingProviderAccountID,
                CASE WHEN @CarrierCode_Clear = 1 THEN NULL ELSE ISNULL(@CarrierCode, NULL) END,
                @PackageSequence,
                CASE WHEN @ServiceLevel_Clear = 1 THEN NULL ELSE ISNULL(@ServiceLevel, NULL) END,
                ISNULL(@Status, 'Pending'),
                @IdempotencyKey,
                ISNULL(@LabelAttempt, 0),
                CASE WHEN @TrackingNumber_Clear = 1 THEN NULL ELSE ISNULL(@TrackingNumber, NULL) END,
                CASE WHEN @MasterTrackingNumber_Clear = 1 THEN NULL ELSE ISNULL(@MasterTrackingNumber, NULL) END,
                CASE WHEN @CarrierShipmentRef_Clear = 1 THEN NULL ELSE ISNULL(@CarrierShipmentRef, NULL) END,
                CASE WHEN @LabelFormat_Clear = 1 THEN NULL ELSE ISNULL(@LabelFormat, NULL) END,
                CASE WHEN @LabelURL_Clear = 1 THEN NULL ELSE ISNULL(@LabelURL, NULL) END,
                CASE WHEN @LabelFileID_Clear = 1 THEN NULL ELSE ISNULL(@LabelFileID, NULL) END,
                CASE WHEN @PackingSlipFileID_Clear = 1 THEN NULL ELSE ISNULL(@PackingSlipFileID, NULL) END,
                CASE WHEN @WeightValue_Clear = 1 THEN NULL ELSE ISNULL(@WeightValue, NULL) END,
                CASE WHEN @WeightUnit_Clear = 1 THEN NULL ELSE ISNULL(@WeightUnit, NULL) END,
                CASE WHEN @DimensionsJSON_Clear = 1 THEN NULL ELSE ISNULL(@DimensionsJSON, NULL) END,
                CASE WHEN @CarrierChargeAmount_Clear = 1 THEN NULL ELSE ISNULL(@CarrierChargeAmount, NULL) END,
                CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, NULL) END,
                @ShipToAddressSnapshot,
                CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, NULL) END,
                CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, NULL) END,
                CASE WHEN @LabelCreatedAt_Clear = 1 THEN NULL ELSE ISNULL(@LabelCreatedAt, NULL) END,
                CASE WHEN @CarrierAcceptedAt_Clear = 1 THEN NULL ELSE ISNULL(@CarrierAcceptedAt, NULL) END,
                CASE WHEN @ShippedAt_Clear = 1 THEN NULL ELSE ISNULL(@ShippedAt, NULL) END,
                CASE WHEN @EstimatedDeliveryAt_Clear = 1 THEN NULL ELSE ISNULL(@EstimatedDeliveryAt, NULL) END,
                CASE WHEN @DeliveredAt_Clear = 1 THEN NULL ELSE ISNULL(@DeliveredAt, NULL) END,
                CASE WHEN @SignedBy_Clear = 1 THEN NULL ELSE ISNULL(@SignedBy, NULL) END,
                CASE WHEN @CancelledAt_Clear = 1 THEN NULL ELSE ISNULL(@CancelledAt, NULL) END,
                CASE WHEN @CancelReason_Clear = 1 THEN NULL ELSE ISNULL(@CancelReason, NULL) END,
                ISNULL(@Attempts, 0),
                CASE WHEN @NextAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@NextAttemptAt, NULL) END,
                CASE WHEN @LeaseUntil_Clear = 1 THEN NULL ELSE ISNULL(@LeaseUntil, NULL) END,
                CASE WHEN @LastAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@LastAttemptAt, NULL) END,
                CASE WHEN @LastErrorCode_Clear = 1 THEN NULL ELSE ISNULL(@LastErrorCode, NULL) END,
                CASE WHEN @LastError_Clear = 1 THEN NULL ELSE ISNULL(@LastError, NULL) END,
                CASE WHEN @LastTrackedAt_Clear = 1 THEN NULL ELSE ISNULL(@LastTrackedAt, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[OrderShipment]
            (
                [OrderHeaderID],
                [ShippingProviderAccountID],
                [CarrierCode],
                [PackageSequence],
                [ServiceLevel],
                [Status],
                [IdempotencyKey],
                [LabelAttempt],
                [TrackingNumber],
                [MasterTrackingNumber],
                [CarrierShipmentRef],
                [LabelFormat],
                [LabelURL],
                [LabelFileID],
                [PackingSlipFileID],
                [WeightValue],
                [WeightUnit],
                [DimensionsJSON],
                [CarrierChargeAmount],
                [ShipToAddressID],
                [ShipToAddressSnapshot],
                [ShipToPersonID],
                [ShipToOrganizationID],
                [LabelCreatedAt],
                [CarrierAcceptedAt],
                [ShippedAt],
                [EstimatedDeliveryAt],
                [DeliveredAt],
                [SignedBy],
                [CancelledAt],
                [CancelReason],
                [Attempts],
                [NextAttemptAt],
                [LeaseUntil],
                [LastAttemptAt],
                [LastErrorCode],
                [LastError],
                [LastTrackedAt],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @OrderHeaderID,
                @ShippingProviderAccountID,
                CASE WHEN @CarrierCode_Clear = 1 THEN NULL ELSE ISNULL(@CarrierCode, NULL) END,
                @PackageSequence,
                CASE WHEN @ServiceLevel_Clear = 1 THEN NULL ELSE ISNULL(@ServiceLevel, NULL) END,
                ISNULL(@Status, 'Pending'),
                @IdempotencyKey,
                ISNULL(@LabelAttempt, 0),
                CASE WHEN @TrackingNumber_Clear = 1 THEN NULL ELSE ISNULL(@TrackingNumber, NULL) END,
                CASE WHEN @MasterTrackingNumber_Clear = 1 THEN NULL ELSE ISNULL(@MasterTrackingNumber, NULL) END,
                CASE WHEN @CarrierShipmentRef_Clear = 1 THEN NULL ELSE ISNULL(@CarrierShipmentRef, NULL) END,
                CASE WHEN @LabelFormat_Clear = 1 THEN NULL ELSE ISNULL(@LabelFormat, NULL) END,
                CASE WHEN @LabelURL_Clear = 1 THEN NULL ELSE ISNULL(@LabelURL, NULL) END,
                CASE WHEN @LabelFileID_Clear = 1 THEN NULL ELSE ISNULL(@LabelFileID, NULL) END,
                CASE WHEN @PackingSlipFileID_Clear = 1 THEN NULL ELSE ISNULL(@PackingSlipFileID, NULL) END,
                CASE WHEN @WeightValue_Clear = 1 THEN NULL ELSE ISNULL(@WeightValue, NULL) END,
                CASE WHEN @WeightUnit_Clear = 1 THEN NULL ELSE ISNULL(@WeightUnit, NULL) END,
                CASE WHEN @DimensionsJSON_Clear = 1 THEN NULL ELSE ISNULL(@DimensionsJSON, NULL) END,
                CASE WHEN @CarrierChargeAmount_Clear = 1 THEN NULL ELSE ISNULL(@CarrierChargeAmount, NULL) END,
                CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, NULL) END,
                @ShipToAddressSnapshot,
                CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, NULL) END,
                CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, NULL) END,
                CASE WHEN @LabelCreatedAt_Clear = 1 THEN NULL ELSE ISNULL(@LabelCreatedAt, NULL) END,
                CASE WHEN @CarrierAcceptedAt_Clear = 1 THEN NULL ELSE ISNULL(@CarrierAcceptedAt, NULL) END,
                CASE WHEN @ShippedAt_Clear = 1 THEN NULL ELSE ISNULL(@ShippedAt, NULL) END,
                CASE WHEN @EstimatedDeliveryAt_Clear = 1 THEN NULL ELSE ISNULL(@EstimatedDeliveryAt, NULL) END,
                CASE WHEN @DeliveredAt_Clear = 1 THEN NULL ELSE ISNULL(@DeliveredAt, NULL) END,
                CASE WHEN @SignedBy_Clear = 1 THEN NULL ELSE ISNULL(@SignedBy, NULL) END,
                CASE WHEN @CancelledAt_Clear = 1 THEN NULL ELSE ISNULL(@CancelledAt, NULL) END,
                CASE WHEN @CancelReason_Clear = 1 THEN NULL ELSE ISNULL(@CancelReason, NULL) END,
                ISNULL(@Attempts, 0),
                CASE WHEN @NextAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@NextAttemptAt, NULL) END,
                CASE WHEN @LeaseUntil_Clear = 1 THEN NULL ELSE ISNULL(@LeaseUntil, NULL) END,
                CASE WHEN @LastAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@LastAttemptAt, NULL) END,
                CASE WHEN @LastErrorCode_Clear = 1 THEN NULL ELSE ISNULL(@LastErrorCode, NULL) END,
                CASE WHEN @LastError_Clear = 1 THEN NULL ELSE ISNULL(@LastError, NULL) END,
                CASE WHEN @LastTrackedAt_Clear = 1 THEN NULL ELSE ISNULL(@LastTrackedAt, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipments] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipment] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Order Shipments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipment] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Order Shipments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipments
-- Item: spUpdateOrderShipment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderShipment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateOrderShipment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipment]
    @ID uniqueidentifier,
    @OrderHeaderID uniqueidentifier = NULL,
    @ShippingProviderAccountID uniqueidentifier = NULL,
    @CarrierCode_Clear bit = 0,
    @CarrierCode nvarchar(40) = NULL,
    @PackageSequence int = NULL,
    @ServiceLevel_Clear bit = 0,
    @ServiceLevel nvarchar(60) = NULL,
    @Status nvarchar(20) = NULL,
    @IdempotencyKey nvarchar(100) = NULL,
    @LabelAttempt int = NULL,
    @TrackingNumber_Clear bit = 0,
    @TrackingNumber nvarchar(60) = NULL,
    @MasterTrackingNumber_Clear bit = 0,
    @MasterTrackingNumber nvarchar(60) = NULL,
    @CarrierShipmentRef_Clear bit = 0,
    @CarrierShipmentRef nvarchar(100) = NULL,
    @LabelFormat_Clear bit = 0,
    @LabelFormat nvarchar(10) = NULL,
    @LabelURL_Clear bit = 0,
    @LabelURL nvarchar(1000) = NULL,
    @LabelFileID_Clear bit = 0,
    @LabelFileID uniqueidentifier = NULL,
    @PackingSlipFileID_Clear bit = 0,
    @PackingSlipFileID uniqueidentifier = NULL,
    @WeightValue_Clear bit = 0,
    @WeightValue decimal(10, 3) = NULL,
    @WeightUnit_Clear bit = 0,
    @WeightUnit nvarchar(4) = NULL,
    @DimensionsJSON_Clear bit = 0,
    @DimensionsJSON nvarchar(MAX) = NULL,
    @CarrierChargeAmount_Clear bit = 0,
    @CarrierChargeAmount decimal(18, 2) = NULL,
    @ShipToAddressID_Clear bit = 0,
    @ShipToAddressID uniqueidentifier = NULL,
    @ShipToAddressSnapshot nvarchar(MAX) = NULL,
    @ShipToPersonID_Clear bit = 0,
    @ShipToPersonID uniqueidentifier = NULL,
    @ShipToOrganizationID_Clear bit = 0,
    @ShipToOrganizationID uniqueidentifier = NULL,
    @LabelCreatedAt_Clear bit = 0,
    @LabelCreatedAt datetimeoffset = NULL,
    @CarrierAcceptedAt_Clear bit = 0,
    @CarrierAcceptedAt datetimeoffset = NULL,
    @ShippedAt_Clear bit = 0,
    @ShippedAt datetimeoffset = NULL,
    @EstimatedDeliveryAt_Clear bit = 0,
    @EstimatedDeliveryAt datetimeoffset = NULL,
    @DeliveredAt_Clear bit = 0,
    @DeliveredAt datetimeoffset = NULL,
    @SignedBy_Clear bit = 0,
    @SignedBy nvarchar(200) = NULL,
    @CancelledAt_Clear bit = 0,
    @CancelledAt datetimeoffset = NULL,
    @CancelReason_Clear bit = 0,
    @CancelReason nvarchar(500) = NULL,
    @Attempts int = NULL,
    @NextAttemptAt_Clear bit = 0,
    @NextAttemptAt datetimeoffset = NULL,
    @LeaseUntil_Clear bit = 0,
    @LeaseUntil datetimeoffset = NULL,
    @LastAttemptAt_Clear bit = 0,
    @LastAttemptAt datetimeoffset = NULL,
    @LastErrorCode_Clear bit = 0,
    @LastErrorCode nvarchar(60) = NULL,
    @LastError_Clear bit = 0,
    @LastError nvarchar(2000) = NULL,
    @LastTrackedAt_Clear bit = 0,
    @LastTrackedAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[OrderShipment]
    SET
        [OrderHeaderID] = ISNULL(@OrderHeaderID, [OrderHeaderID]),
        [ShippingProviderAccountID] = ISNULL(@ShippingProviderAccountID, [ShippingProviderAccountID]),
        [CarrierCode] = CASE WHEN @CarrierCode_Clear = 1 THEN NULL ELSE ISNULL(@CarrierCode, [CarrierCode]) END,
        [PackageSequence] = ISNULL(@PackageSequence, [PackageSequence]),
        [ServiceLevel] = CASE WHEN @ServiceLevel_Clear = 1 THEN NULL ELSE ISNULL(@ServiceLevel, [ServiceLevel]) END,
        [Status] = ISNULL(@Status, [Status]),
        [IdempotencyKey] = ISNULL(@IdempotencyKey, [IdempotencyKey]),
        [LabelAttempt] = ISNULL(@LabelAttempt, [LabelAttempt]),
        [TrackingNumber] = CASE WHEN @TrackingNumber_Clear = 1 THEN NULL ELSE ISNULL(@TrackingNumber, [TrackingNumber]) END,
        [MasterTrackingNumber] = CASE WHEN @MasterTrackingNumber_Clear = 1 THEN NULL ELSE ISNULL(@MasterTrackingNumber, [MasterTrackingNumber]) END,
        [CarrierShipmentRef] = CASE WHEN @CarrierShipmentRef_Clear = 1 THEN NULL ELSE ISNULL(@CarrierShipmentRef, [CarrierShipmentRef]) END,
        [LabelFormat] = CASE WHEN @LabelFormat_Clear = 1 THEN NULL ELSE ISNULL(@LabelFormat, [LabelFormat]) END,
        [LabelURL] = CASE WHEN @LabelURL_Clear = 1 THEN NULL ELSE ISNULL(@LabelURL, [LabelURL]) END,
        [LabelFileID] = CASE WHEN @LabelFileID_Clear = 1 THEN NULL ELSE ISNULL(@LabelFileID, [LabelFileID]) END,
        [PackingSlipFileID] = CASE WHEN @PackingSlipFileID_Clear = 1 THEN NULL ELSE ISNULL(@PackingSlipFileID, [PackingSlipFileID]) END,
        [WeightValue] = CASE WHEN @WeightValue_Clear = 1 THEN NULL ELSE ISNULL(@WeightValue, [WeightValue]) END,
        [WeightUnit] = CASE WHEN @WeightUnit_Clear = 1 THEN NULL ELSE ISNULL(@WeightUnit, [WeightUnit]) END,
        [DimensionsJSON] = CASE WHEN @DimensionsJSON_Clear = 1 THEN NULL ELSE ISNULL(@DimensionsJSON, [DimensionsJSON]) END,
        [CarrierChargeAmount] = CASE WHEN @CarrierChargeAmount_Clear = 1 THEN NULL ELSE ISNULL(@CarrierChargeAmount, [CarrierChargeAmount]) END,
        [ShipToAddressID] = CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, [ShipToAddressID]) END,
        [ShipToAddressSnapshot] = ISNULL(@ShipToAddressSnapshot, [ShipToAddressSnapshot]),
        [ShipToPersonID] = CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, [ShipToPersonID]) END,
        [ShipToOrganizationID] = CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, [ShipToOrganizationID]) END,
        [LabelCreatedAt] = CASE WHEN @LabelCreatedAt_Clear = 1 THEN NULL ELSE ISNULL(@LabelCreatedAt, [LabelCreatedAt]) END,
        [CarrierAcceptedAt] = CASE WHEN @CarrierAcceptedAt_Clear = 1 THEN NULL ELSE ISNULL(@CarrierAcceptedAt, [CarrierAcceptedAt]) END,
        [ShippedAt] = CASE WHEN @ShippedAt_Clear = 1 THEN NULL ELSE ISNULL(@ShippedAt, [ShippedAt]) END,
        [EstimatedDeliveryAt] = CASE WHEN @EstimatedDeliveryAt_Clear = 1 THEN NULL ELSE ISNULL(@EstimatedDeliveryAt, [EstimatedDeliveryAt]) END,
        [DeliveredAt] = CASE WHEN @DeliveredAt_Clear = 1 THEN NULL ELSE ISNULL(@DeliveredAt, [DeliveredAt]) END,
        [SignedBy] = CASE WHEN @SignedBy_Clear = 1 THEN NULL ELSE ISNULL(@SignedBy, [SignedBy]) END,
        [CancelledAt] = CASE WHEN @CancelledAt_Clear = 1 THEN NULL ELSE ISNULL(@CancelledAt, [CancelledAt]) END,
        [CancelReason] = CASE WHEN @CancelReason_Clear = 1 THEN NULL ELSE ISNULL(@CancelReason, [CancelReason]) END,
        [Attempts] = ISNULL(@Attempts, [Attempts]),
        [NextAttemptAt] = CASE WHEN @NextAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@NextAttemptAt, [NextAttemptAt]) END,
        [LeaseUntil] = CASE WHEN @LeaseUntil_Clear = 1 THEN NULL ELSE ISNULL(@LeaseUntil, [LeaseUntil]) END,
        [LastAttemptAt] = CASE WHEN @LastAttemptAt_Clear = 1 THEN NULL ELSE ISNULL(@LastAttemptAt, [LastAttemptAt]) END,
        [LastErrorCode] = CASE WHEN @LastErrorCode_Clear = 1 THEN NULL ELSE ISNULL(@LastErrorCode, [LastErrorCode]) END,
        [LastError] = CASE WHEN @LastError_Clear = 1 THEN NULL ELSE ISNULL(@LastError, [LastError]) END,
        [LastTrackedAt] = CASE WHEN @LastTrackedAt_Clear = 1 THEN NULL ELSE ISNULL(@LastTrackedAt, [LastTrackedAt]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwOrderShipments] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwOrderShipments]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipment] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OrderShipment table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateOrderShipment]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateOrderShipment];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateOrderShipment
ON [${flyway:defaultSchema}].[OrderShipment]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[OrderShipment]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[OrderShipment] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Order Shipments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipment] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Order Shipments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Order Shipments
-- Item: spDeleteOrderShipment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OrderShipment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteOrderShipment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipment]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[OrderShipment]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipment] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Order Shipments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipment] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for OutboundEvent */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key OrderHeaderID in table OutboundEvent
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OutboundEvent_OrderHeaderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OutboundEvent]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OutboundEvent]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrderHeaderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OutboundEvent_OrderHeaderID ON [${flyway:defaultSchema}].[OutboundEvent] ([OrderHeaderID]);

-- Index for foreign key EntitlementGrantID in table OutboundEvent
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OutboundEvent_EntitlementGrantID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OutboundEvent]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OutboundEvent]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'EntitlementGrantID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OutboundEvent_EntitlementGrantID ON [${flyway:defaultSchema}].[OutboundEvent] ([EntitlementGrantID]);

-- Index for foreign key OrderShipmentID in table OutboundEvent
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_OutboundEvent_OrderShipmentID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[OutboundEvent]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[OutboundEvent]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrderShipmentID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_OutboundEvent_OrderShipmentID ON [${flyway:defaultSchema}].[OutboundEvent] ([OrderShipmentID]);

/* Base View SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: vwOutboundEvents
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Outbound Events
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  OutboundEvent
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOutboundEvents]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwOutboundEvents];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwOutboundEvents]
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID.[OrderNumber] AS [OrderHeader],
    mjBizAppsOrdersOrderShipment_OrderShipmentID.[TrackingNumber] AS [OrderShipment]
FROM
    [${flyway:defaultSchema}].[OutboundEvent] AS o
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    [o].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[OrderShipment] AS mjBizAppsOrdersOrderShipment_OrderShipmentID
  ON
    [o].[OrderShipmentID] = mjBizAppsOrdersOrderShipment_OrderShipmentID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: Permissions for vwOutboundEvents
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spCreateOutboundEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OutboundEvent
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateOutboundEvent]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateOutboundEvent];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateOutboundEvent]
    @ID uniqueidentifier = NULL,
    @EventType nvarchar(40),
    @OrderHeaderID_Clear bit = 0,
    @OrderHeaderID uniqueidentifier = NULL,
    @EntitlementGrantID_Clear bit = 0,
    @EntitlementGrantID uniqueidentifier = NULL,
    @PayloadJSON nvarchar(MAX),
    @OccurredAt datetimeoffset = NULL,
    @OrderShipmentID_Clear bit = 0,
    @OrderShipmentID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[OutboundEvent]
            (
                [ID],
                [EventType],
                [OrderHeaderID],
                [EntitlementGrantID],
                [PayloadJSON],
                [OccurredAt],
                [OrderShipmentID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @EventType,
                CASE WHEN @OrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@OrderHeaderID, NULL) END,
                CASE WHEN @EntitlementGrantID_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementGrantID, NULL) END,
                @PayloadJSON,
                ISNULL(@OccurredAt, sysdatetimeoffset()),
                CASE WHEN @OrderShipmentID_Clear = 1 THEN NULL ELSE ISNULL(@OrderShipmentID, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[OutboundEvent]
            (
                [EventType],
                [OrderHeaderID],
                [EntitlementGrantID],
                [PayloadJSON],
                [OccurredAt],
                [OrderShipmentID]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @EventType,
                CASE WHEN @OrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@OrderHeaderID, NULL) END,
                CASE WHEN @EntitlementGrantID_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementGrantID, NULL) END,
                @PayloadJSON,
                ISNULL(@OccurredAt, sysdatetimeoffset()),
                CASE WHEN @OrderShipmentID_Clear = 1 THEN NULL ELSE ISNULL(@OrderShipmentID, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT [ID], [__mj_CreatedAt], [__mj_UpdatedAt] FROM [${flyway:defaultSchema}].[OutboundEvent] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOutboundEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOutboundEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOutboundEvent] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Outbound Events */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOutboundEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOutboundEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOutboundEvent] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spUpdateOutboundEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OutboundEvent
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateOutboundEvent]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateOutboundEvent];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateOutboundEvent]
    @ID uniqueidentifier,
    @EventType nvarchar(40) = NULL,
    @OrderHeaderID_Clear bit = 0,
    @OrderHeaderID uniqueidentifier = NULL,
    @EntitlementGrantID_Clear bit = 0,
    @EntitlementGrantID uniqueidentifier = NULL,
    @PayloadJSON nvarchar(MAX) = NULL,
    @OccurredAt datetimeoffset = NULL,
    @OrderShipmentID_Clear bit = 0,
    @OrderShipmentID uniqueidentifier = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[OutboundEvent]
    SET
        [EventType] = ISNULL(@EventType, [EventType]),
        [OrderHeaderID] = CASE WHEN @OrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@OrderHeaderID, [OrderHeaderID]) END,
        [EntitlementGrantID] = CASE WHEN @EntitlementGrantID_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementGrantID, [EntitlementGrantID]) END,
        [PayloadJSON] = ISNULL(@PayloadJSON, [PayloadJSON]),
        [OccurredAt] = ISNULL(@OccurredAt, [OccurredAt]),
        [OrderShipmentID] = CASE WHEN @OrderShipmentID_Clear = 1 THEN NULL ELSE ISNULL(@OrderShipmentID, [OrderShipmentID]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 [ID], [__mj_CreatedAt], [__mj_UpdatedAt] FROM [${flyway:defaultSchema}].[OutboundEvent] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT [ID], [__mj_CreatedAt], [__mj_UpdatedAt] FROM [${flyway:defaultSchema}].[OutboundEvent] WHERE [ID] = @ID
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOutboundEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOutboundEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOutboundEvent] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the OutboundEvent table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateOutboundEvent]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateOutboundEvent];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateOutboundEvent
ON [${flyway:defaultSchema}].[OutboundEvent]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[OutboundEvent]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[OutboundEvent] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Outbound Events */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOutboundEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOutboundEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOutboundEvent] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Outbound Events */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Outbound Events
-- Item: spDeleteOutboundEvent
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR OutboundEvent
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteOutboundEvent]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteOutboundEvent];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteOutboundEvent]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[OutboundEvent]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOutboundEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOutboundEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOutboundEvent] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Outbound Events */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOutboundEvent] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteOutboundEvent] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOutboundEvent] TO [cdp_Developer], [cdp_Integration];

/* Base View SQL for MJ_BizApps_Orders: Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Products
-- Item: vwProducts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Products
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  Product
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwProducts]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwProducts];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwProducts]
AS
SELECT
    p.*,
    mjBizAppsOrdersProductType_ProductTypeID.[Name] AS [ProductType],
    mjBizAppsOrdersProductCategory_ProductCategoryID.[Name] AS [ProductCategory],
    MJCompany_CompanyID.[Name] AS [Company],
    mjBizAppsOrdersProduct_SuccessorProductID.[Name] AS [SuccessorProduct],
    mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID.[Name] AS [RevenueRecognitionType],
    mjBizAppsOrdersSubscriptionType_SubscriptionTypeID.[Name] AS [SubscriptionType],
    mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID.[Name] AS [SubscriptionFamily]
FROM
    [${flyway:defaultSchema}].[Product] AS p
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[ProductType] AS mjBizAppsOrdersProductType_ProductTypeID
  ON
    [p].[ProductTypeID] = mjBizAppsOrdersProductType_ProductTypeID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[ProductCategory] AS mjBizAppsOrdersProductCategory_ProductCategoryID
  ON
    [p].[ProductCategoryID] = mjBizAppsOrdersProductCategory_ProductCategoryID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Company] AS MJCompany_CompanyID
  ON
    [p].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_SuccessorProductID
  ON
    [p].[SuccessorProductID] = mjBizAppsOrdersProduct_SuccessorProductID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[RevenueRecognitionType] AS mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID
  ON
    [p].[RevenueRecognitionTypeID] = mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[SubscriptionType] AS mjBizAppsOrdersSubscriptionType_SubscriptionTypeID
  ON
    [p].[SubscriptionTypeID] = mjBizAppsOrdersSubscriptionType_SubscriptionTypeID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[SubscriptionFamily] AS mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID
  ON
    [p].[SubscriptionFamilyID] = mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwProducts] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwProducts] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwProducts] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwProducts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Products
-- Item: Permissions for vwProducts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwProducts] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwProducts] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwProducts] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwProducts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Products
-- Item: spCreateProduct
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR Product
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateProduct]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateProduct];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateProduct]
    @ID uniqueidentifier = NULL,
    @Name nvarchar(200),
    @SKU_Clear bit = 0,
    @SKU nvarchar(80) = NULL,
    @ProductTypeID uniqueidentifier,
    @ProductCategoryID uniqueidentifier,
    @CompanyID uniqueidentifier,
    @Status nvarchar(20) = NULL,
    @SuccessorProductID_Clear bit = 0,
    @SuccessorProductID uniqueidentifier = NULL,
    @AvailableFrom_Clear bit = 0,
    @AvailableFrom date = NULL,
    @AvailableTo_Clear bit = 0,
    @AvailableTo date = NULL,
    @RevenueRecognitionTypeID uniqueidentifier,
    @StandaloneSellingPrice_Clear bit = 0,
    @StandaloneSellingPrice decimal(19, 4) = NULL,
    @SubscriptionTypeID_Clear bit = 0,
    @SubscriptionTypeID uniqueidentifier = NULL,
    @IsTaxable_Clear bit = 0,
    @IsTaxable bit = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TaxCategory_Clear bit = 0,
    @TaxCategory nvarchar(50) = NULL,
    @EntitlementGrantTiming_Clear bit = 0,
    @EntitlementGrantTiming nvarchar(20) = NULL,
    @EntitlementQuantityMode_Clear bit = 0,
    @EntitlementQuantityMode nvarchar(20) = NULL,
    @EntitlementValidityMode_Clear bit = 0,
    @EntitlementValidityMode nvarchar(20) = NULL,
    @PricingDriverClass_Clear bit = 0,
    @PricingDriverClass nvarchar(255) = NULL,
    @MaxQuantityPerLine_Clear bit = 0,
    @MaxQuantityPerLine decimal(18, 4) = NULL,
    @SubscriptionFamilyID_Clear bit = 0,
    @SubscriptionFamilyID uniqueidentifier = NULL,
    @RenewalIncreasePercent_Clear bit = 0,
    @RenewalIncreasePercent decimal(7, 4) = NULL,
    @RequiresSaleApproval_Clear bit = 0,
    @RequiresSaleApproval bit = NULL,
    @IsSellableNew bit = NULL,
    @EditionNumber_Clear bit = 0,
    @EditionNumber int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[Product]
            (
                [ID],
                [Name],
                [SKU],
                [ProductTypeID],
                [ProductCategoryID],
                [CompanyID],
                [Status],
                [SuccessorProductID],
                [AvailableFrom],
                [AvailableTo],
                [RevenueRecognitionTypeID],
                [StandaloneSellingPrice],
                [SubscriptionTypeID],
                [IsTaxable],
                [Description],
                [TaxCategory],
                [EntitlementGrantTiming],
                [EntitlementQuantityMode],
                [EntitlementValidityMode],
                [PricingDriverClass],
                [MaxQuantityPerLine],
                [SubscriptionFamilyID],
                [RenewalIncreasePercent],
                [RequiresSaleApproval],
                [IsSellableNew],
                [EditionNumber]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @Name,
                CASE WHEN @SKU_Clear = 1 THEN NULL ELSE ISNULL(@SKU, NULL) END,
                @ProductTypeID,
                @ProductCategoryID,
                @CompanyID,
                ISNULL(@Status, 'Draft'),
                CASE WHEN @SuccessorProductID_Clear = 1 THEN NULL ELSE ISNULL(@SuccessorProductID, NULL) END,
                CASE WHEN @AvailableFrom_Clear = 1 THEN NULL ELSE ISNULL(@AvailableFrom, NULL) END,
                CASE WHEN @AvailableTo_Clear = 1 THEN NULL ELSE ISNULL(@AvailableTo, NULL) END,
                @RevenueRecognitionTypeID,
                CASE WHEN @StandaloneSellingPrice_Clear = 1 THEN NULL ELSE ISNULL(@StandaloneSellingPrice, NULL) END,
                CASE WHEN @SubscriptionTypeID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionTypeID, NULL) END,
                CASE WHEN @IsTaxable_Clear = 1 THEN NULL ELSE ISNULL(@IsTaxable, NULL) END,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TaxCategory_Clear = 1 THEN NULL ELSE ISNULL(@TaxCategory, NULL) END,
                CASE WHEN @EntitlementGrantTiming_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementGrantTiming, NULL) END,
                CASE WHEN @EntitlementQuantityMode_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementQuantityMode, NULL) END,
                CASE WHEN @EntitlementValidityMode_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementValidityMode, NULL) END,
                CASE WHEN @PricingDriverClass_Clear = 1 THEN NULL ELSE ISNULL(@PricingDriverClass, NULL) END,
                CASE WHEN @MaxQuantityPerLine_Clear = 1 THEN NULL ELSE ISNULL(@MaxQuantityPerLine, NULL) END,
                CASE WHEN @SubscriptionFamilyID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionFamilyID, NULL) END,
                CASE WHEN @RenewalIncreasePercent_Clear = 1 THEN NULL ELSE ISNULL(@RenewalIncreasePercent, NULL) END,
                CASE WHEN @RequiresSaleApproval_Clear = 1 THEN NULL ELSE ISNULL(@RequiresSaleApproval, NULL) END,
                ISNULL(@IsSellableNew, 1),
                CASE WHEN @EditionNumber_Clear = 1 THEN NULL ELSE ISNULL(@EditionNumber, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[Product]
            (
                [Name],
                [SKU],
                [ProductTypeID],
                [ProductCategoryID],
                [CompanyID],
                [Status],
                [SuccessorProductID],
                [AvailableFrom],
                [AvailableTo],
                [RevenueRecognitionTypeID],
                [StandaloneSellingPrice],
                [SubscriptionTypeID],
                [IsTaxable],
                [Description],
                [TaxCategory],
                [EntitlementGrantTiming],
                [EntitlementQuantityMode],
                [EntitlementValidityMode],
                [PricingDriverClass],
                [MaxQuantityPerLine],
                [SubscriptionFamilyID],
                [RenewalIncreasePercent],
                [RequiresSaleApproval],
                [IsSellableNew],
                [EditionNumber]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @Name,
                CASE WHEN @SKU_Clear = 1 THEN NULL ELSE ISNULL(@SKU, NULL) END,
                @ProductTypeID,
                @ProductCategoryID,
                @CompanyID,
                ISNULL(@Status, 'Draft'),
                CASE WHEN @SuccessorProductID_Clear = 1 THEN NULL ELSE ISNULL(@SuccessorProductID, NULL) END,
                CASE WHEN @AvailableFrom_Clear = 1 THEN NULL ELSE ISNULL(@AvailableFrom, NULL) END,
                CASE WHEN @AvailableTo_Clear = 1 THEN NULL ELSE ISNULL(@AvailableTo, NULL) END,
                @RevenueRecognitionTypeID,
                CASE WHEN @StandaloneSellingPrice_Clear = 1 THEN NULL ELSE ISNULL(@StandaloneSellingPrice, NULL) END,
                CASE WHEN @SubscriptionTypeID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionTypeID, NULL) END,
                CASE WHEN @IsTaxable_Clear = 1 THEN NULL ELSE ISNULL(@IsTaxable, NULL) END,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @TaxCategory_Clear = 1 THEN NULL ELSE ISNULL(@TaxCategory, NULL) END,
                CASE WHEN @EntitlementGrantTiming_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementGrantTiming, NULL) END,
                CASE WHEN @EntitlementQuantityMode_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementQuantityMode, NULL) END,
                CASE WHEN @EntitlementValidityMode_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementValidityMode, NULL) END,
                CASE WHEN @PricingDriverClass_Clear = 1 THEN NULL ELSE ISNULL(@PricingDriverClass, NULL) END,
                CASE WHEN @MaxQuantityPerLine_Clear = 1 THEN NULL ELSE ISNULL(@MaxQuantityPerLine, NULL) END,
                CASE WHEN @SubscriptionFamilyID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionFamilyID, NULL) END,
                CASE WHEN @RenewalIncreasePercent_Clear = 1 THEN NULL ELSE ISNULL(@RenewalIncreasePercent, NULL) END,
                CASE WHEN @RequiresSaleApproval_Clear = 1 THEN NULL ELSE ISNULL(@RequiresSaleApproval, NULL) END,
                ISNULL(@IsSellableNew, 1),
                CASE WHEN @EditionNumber_Clear = 1 THEN NULL ELSE ISNULL(@EditionNumber, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwProducts] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateProduct] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Products */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateProduct] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Products
-- Item: spUpdateProduct
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR Product
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateProduct]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateProduct];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateProduct]
    @ID uniqueidentifier,
    @Name nvarchar(200) = NULL,
    @SKU_Clear bit = 0,
    @SKU nvarchar(80) = NULL,
    @ProductTypeID uniqueidentifier = NULL,
    @ProductCategoryID uniqueidentifier = NULL,
    @CompanyID uniqueidentifier = NULL,
    @Status nvarchar(20) = NULL,
    @SuccessorProductID_Clear bit = 0,
    @SuccessorProductID uniqueidentifier = NULL,
    @AvailableFrom_Clear bit = 0,
    @AvailableFrom date = NULL,
    @AvailableTo_Clear bit = 0,
    @AvailableTo date = NULL,
    @RevenueRecognitionTypeID uniqueidentifier = NULL,
    @StandaloneSellingPrice_Clear bit = 0,
    @StandaloneSellingPrice decimal(19, 4) = NULL,
    @SubscriptionTypeID_Clear bit = 0,
    @SubscriptionTypeID uniqueidentifier = NULL,
    @IsTaxable_Clear bit = 0,
    @IsTaxable bit = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @TaxCategory_Clear bit = 0,
    @TaxCategory nvarchar(50) = NULL,
    @EntitlementGrantTiming_Clear bit = 0,
    @EntitlementGrantTiming nvarchar(20) = NULL,
    @EntitlementQuantityMode_Clear bit = 0,
    @EntitlementQuantityMode nvarchar(20) = NULL,
    @EntitlementValidityMode_Clear bit = 0,
    @EntitlementValidityMode nvarchar(20) = NULL,
    @PricingDriverClass_Clear bit = 0,
    @PricingDriverClass nvarchar(255) = NULL,
    @MaxQuantityPerLine_Clear bit = 0,
    @MaxQuantityPerLine decimal(18, 4) = NULL,
    @SubscriptionFamilyID_Clear bit = 0,
    @SubscriptionFamilyID uniqueidentifier = NULL,
    @RenewalIncreasePercent_Clear bit = 0,
    @RenewalIncreasePercent decimal(7, 4) = NULL,
    @RequiresSaleApproval_Clear bit = 0,
    @RequiresSaleApproval bit = NULL,
    @IsSellableNew bit = NULL,
    @EditionNumber_Clear bit = 0,
    @EditionNumber int = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[Product]
    SET
        [Name] = ISNULL(@Name, [Name]),
        [SKU] = CASE WHEN @SKU_Clear = 1 THEN NULL ELSE ISNULL(@SKU, [SKU]) END,
        [ProductTypeID] = ISNULL(@ProductTypeID, [ProductTypeID]),
        [ProductCategoryID] = ISNULL(@ProductCategoryID, [ProductCategoryID]),
        [CompanyID] = ISNULL(@CompanyID, [CompanyID]),
        [Status] = ISNULL(@Status, [Status]),
        [SuccessorProductID] = CASE WHEN @SuccessorProductID_Clear = 1 THEN NULL ELSE ISNULL(@SuccessorProductID, [SuccessorProductID]) END,
        [AvailableFrom] = CASE WHEN @AvailableFrom_Clear = 1 THEN NULL ELSE ISNULL(@AvailableFrom, [AvailableFrom]) END,
        [AvailableTo] = CASE WHEN @AvailableTo_Clear = 1 THEN NULL ELSE ISNULL(@AvailableTo, [AvailableTo]) END,
        [RevenueRecognitionTypeID] = ISNULL(@RevenueRecognitionTypeID, [RevenueRecognitionTypeID]),
        [StandaloneSellingPrice] = CASE WHEN @StandaloneSellingPrice_Clear = 1 THEN NULL ELSE ISNULL(@StandaloneSellingPrice, [StandaloneSellingPrice]) END,
        [SubscriptionTypeID] = CASE WHEN @SubscriptionTypeID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionTypeID, [SubscriptionTypeID]) END,
        [IsTaxable] = CASE WHEN @IsTaxable_Clear = 1 THEN NULL ELSE ISNULL(@IsTaxable, [IsTaxable]) END,
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [TaxCategory] = CASE WHEN @TaxCategory_Clear = 1 THEN NULL ELSE ISNULL(@TaxCategory, [TaxCategory]) END,
        [EntitlementGrantTiming] = CASE WHEN @EntitlementGrantTiming_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementGrantTiming, [EntitlementGrantTiming]) END,
        [EntitlementQuantityMode] = CASE WHEN @EntitlementQuantityMode_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementQuantityMode, [EntitlementQuantityMode]) END,
        [EntitlementValidityMode] = CASE WHEN @EntitlementValidityMode_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementValidityMode, [EntitlementValidityMode]) END,
        [PricingDriverClass] = CASE WHEN @PricingDriverClass_Clear = 1 THEN NULL ELSE ISNULL(@PricingDriverClass, [PricingDriverClass]) END,
        [MaxQuantityPerLine] = CASE WHEN @MaxQuantityPerLine_Clear = 1 THEN NULL ELSE ISNULL(@MaxQuantityPerLine, [MaxQuantityPerLine]) END,
        [SubscriptionFamilyID] = CASE WHEN @SubscriptionFamilyID_Clear = 1 THEN NULL ELSE ISNULL(@SubscriptionFamilyID, [SubscriptionFamilyID]) END,
        [RenewalIncreasePercent] = CASE WHEN @RenewalIncreasePercent_Clear = 1 THEN NULL ELSE ISNULL(@RenewalIncreasePercent, [RenewalIncreasePercent]) END,
        [RequiresSaleApproval] = CASE WHEN @RequiresSaleApproval_Clear = 1 THEN NULL ELSE ISNULL(@RequiresSaleApproval, [RequiresSaleApproval]) END,
        [IsSellableNew] = ISNULL(@IsSellableNew, [IsSellableNew]),
        [EditionNumber] = CASE WHEN @EditionNumber_Clear = 1 THEN NULL ELSE ISNULL(@EditionNumber, [EditionNumber]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwProducts] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwProducts]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateProduct] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the Product table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateProduct]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateProduct];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateProduct
ON [${flyway:defaultSchema}].[Product]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[Product]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[Product] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Products */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateProduct] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Products */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Products
-- Item: spDeleteProduct
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR Product
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteProduct]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteProduct];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteProduct]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[Product]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteProduct] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Products */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteProduct] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteProduct] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteProduct] TO [cdp_Developer], [cdp_Integration];

/* SQL text to update entity field related entity name field map for entity field ID 62C09E0B-3207-4F89-85A3-CA62D9EC3DFF */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='62C09E0B-3207-4F89-85A3-CA62D9EC3DFF', @RelatedEntityNameFieldMap='ShippingProvider';

/* SQL text to update entity field related entity name field map for entity field ID 398AAB3F-AD73-4D8B-8DBD-AF49E5D8EBF0 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='398AAB3F-AD73-4D8B-8DBD-AF49E5D8EBF0', @RelatedEntityNameFieldMap='CredentialType';

/* SQL text to update entity field related entity name field map for entity field ID B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC', @RelatedEntityNameFieldMap='Company';

/* SQL text to update entity field related entity name field map for entity field ID C43DA495-D2F1-4FD3-8CB6-FE85888E4E52 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='C43DA495-D2F1-4FD3-8CB6-FE85888E4E52', @RelatedEntityNameFieldMap='Credential';

/* SQL text to update entity field related entity name field map for entity field ID FD811A00-35BD-4675-863B-D0C98FD957AE */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='FD811A00-35BD-4675-863B-D0C98FD957AE', @RelatedEntityNameFieldMap='ShipFromAddress';

/* Index for Foreign Keys for ShipmentEventType */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------;

/* Base View SQL for MJ_BizApps_Orders: Shipment Event Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: vwShipmentEventTypes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Shipment Event Types
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  ShipmentEventType
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwShipmentEventTypes]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwShipmentEventTypes];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwShipmentEventTypes]
AS
SELECT
    s.*
FROM
    [${flyway:defaultSchema}].[ShipmentEventType] AS s
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Shipment Event Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: Permissions for vwShipmentEventTypes
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Shipment Event Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: spCreateShipmentEventType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR ShipmentEventType
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateShipmentEventType]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateShipmentEventType];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateShipmentEventType]
    @ID uniqueidentifier = NULL,
    @Code nvarchar(40),
    @Name nvarchar(100),
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @Sequence int,
    @ResultingStatus nvarchar(20),
    @IsCarrierPossession bit = NULL,
    @IsTerminal bit = NULL,
    @IsException bit = NULL,
    @RaisesOutboundEvent bit = NULL,
    @IsActive bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[ShipmentEventType]
            (
                [ID],
                [Code],
                [Name],
                [Description],
                [Sequence],
                [ResultingStatus],
                [IsCarrierPossession],
                [IsTerminal],
                [IsException],
                [RaisesOutboundEvent],
                [IsActive]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @Code,
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                @Sequence,
                @ResultingStatus,
                ISNULL(@IsCarrierPossession, 0),
                ISNULL(@IsTerminal, 0),
                ISNULL(@IsException, 0),
                ISNULL(@RaisesOutboundEvent, 1),
                ISNULL(@IsActive, 1)
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[ShipmentEventType]
            (
                [Code],
                [Name],
                [Description],
                [Sequence],
                [ResultingStatus],
                [IsCarrierPossession],
                [IsTerminal],
                [IsException],
                [RaisesOutboundEvent],
                [IsActive]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @Code,
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                @Sequence,
                @ResultingStatus,
                ISNULL(@IsCarrierPossession, 0),
                ISNULL(@IsTerminal, 0),
                ISNULL(@IsException, 0),
                ISNULL(@RaisesOutboundEvent, 1),
                ISNULL(@IsActive, 1)
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwShipmentEventTypes] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShipmentEventType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShipmentEventType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShipmentEventType] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Shipment Event Types */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShipmentEventType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShipmentEventType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShipmentEventType] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Shipment Event Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: spUpdateShipmentEventType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR ShipmentEventType
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateShipmentEventType]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateShipmentEventType];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateShipmentEventType]
    @ID uniqueidentifier,
    @Code nvarchar(40) = NULL,
    @Name nvarchar(100) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @Sequence int = NULL,
    @ResultingStatus nvarchar(20) = NULL,
    @IsCarrierPossession bit = NULL,
    @IsTerminal bit = NULL,
    @IsException bit = NULL,
    @RaisesOutboundEvent bit = NULL,
    @IsActive bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[ShipmentEventType]
    SET
        [Code] = ISNULL(@Code, [Code]),
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [ResultingStatus] = ISNULL(@ResultingStatus, [ResultingStatus]),
        [IsCarrierPossession] = ISNULL(@IsCarrierPossession, [IsCarrierPossession]),
        [IsTerminal] = ISNULL(@IsTerminal, [IsTerminal]),
        [IsException] = ISNULL(@IsException, [IsException]),
        [RaisesOutboundEvent] = ISNULL(@RaisesOutboundEvent, [RaisesOutboundEvent]),
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwShipmentEventTypes] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwShipmentEventTypes]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShipmentEventType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShipmentEventType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShipmentEventType] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the ShipmentEventType table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateShipmentEventType]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateShipmentEventType];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateShipmentEventType
ON [${flyway:defaultSchema}].[ShipmentEventType]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[ShipmentEventType]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[ShipmentEventType] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Shipment Event Types */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShipmentEventType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShipmentEventType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShipmentEventType] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Shipment Event Types */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipment Event Types
-- Item: spDeleteShipmentEventType
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR ShipmentEventType
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteShipmentEventType]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteShipmentEventType];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteShipmentEventType]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[ShipmentEventType]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShipmentEventType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShipmentEventType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShipmentEventType] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Shipment Event Types */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShipmentEventType] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShipmentEventType] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShipmentEventType] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for ShippingProviderAccount */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key ShippingProviderID in table ShippingProviderAccount
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShippingProviderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProviderAccount]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProviderAccount]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShippingProviderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShippingProviderID ON [${flyway:defaultSchema}].[ShippingProviderAccount] ([ShippingProviderID]);

-- Index for foreign key CompanyID in table ShippingProviderAccount
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_CompanyID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProviderAccount]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProviderAccount]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CompanyID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_ShippingProviderAccount_CompanyID ON [${flyway:defaultSchema}].[ShippingProviderAccount] ([CompanyID]);

-- Index for foreign key CredentialID in table ShippingProviderAccount
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_CredentialID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProviderAccount]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProviderAccount]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CredentialID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_ShippingProviderAccount_CredentialID ON [${flyway:defaultSchema}].[ShippingProviderAccount] ([CredentialID]);

-- Index for foreign key ShipFromAddressID in table ShippingProviderAccount
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShipFromAddressID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProviderAccount]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProviderAccount]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipFromAddressID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShipFromAddressID ON [${flyway:defaultSchema}].[ShippingProviderAccount] ([ShipFromAddressID]);

/* Base View SQL for MJ_BizApps_Orders: Shipping Provider Accounts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: vwShippingProviderAccounts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Shipping Provider Accounts
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  ShippingProviderAccount
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwShippingProviderAccounts]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwShippingProviderAccounts];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwShippingProviderAccounts]
AS
SELECT
    s.*,
    mjBizAppsOrdersShippingProvider_ShippingProviderID.[Name] AS [ShippingProvider],
    MJCompany_CompanyID.[Name] AS [Company],
    MJCredential_CredentialID.[Name] AS [Credential],
    mjBizAppsCommonAddress_ShipFromAddressID.[DisplayName] AS [ShipFromAddress]
FROM
    [${flyway:defaultSchema}].[ShippingProviderAccount] AS s
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[ShippingProvider] AS mjBizAppsOrdersShippingProvider_ShippingProviderID
  ON
    [s].[ShippingProviderID] = mjBizAppsOrdersShippingProvider_ShippingProviderID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Company] AS MJCompany_CompanyID
  ON
    [s].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[Credential] AS MJCredential_CredentialID
  ON
    [s].[CredentialID] = MJCredential_CredentialID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_ShipFromAddressID
  ON
    [s].[ShipFromAddressID] = mjBizAppsCommonAddress_ShipFromAddressID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Shipping Provider Accounts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: Permissions for vwShippingProviderAccounts
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Shipping Provider Accounts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: spCreateShippingProviderAccount
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR ShippingProviderAccount
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateShippingProviderAccount]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateShippingProviderAccount];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateShippingProviderAccount]
    @ID uniqueidentifier = NULL,
    @ShippingProviderID uniqueidentifier,
    @CompanyID uniqueidentifier,
    @Name nvarchar(200),
    @CredentialID_Clear bit = 0,
    @CredentialID uniqueidentifier = NULL,
    @CarrierAccountNumber_Clear bit = 0,
    @CarrierAccountNumber nvarchar(50) = NULL,
    @IsLiveMode bit = NULL,
    @Status nvarchar(20) = NULL,
    @Priority int = NULL,
    @StartsAt_Clear bit = 0,
    @StartsAt datetimeoffset = NULL,
    @EndsAt_Clear bit = 0,
    @EndsAt datetimeoffset = NULL,
    @IsDefault bit = NULL,
    @WeeklyLabelLimit_Clear bit = 0,
    @WeeklyLabelLimit int = NULL,
    @ShipFromAddressID_Clear bit = 0,
    @ShipFromAddressID uniqueidentifier = NULL,
    @DefaultServiceLevel_Clear bit = 0,
    @DefaultServiceLevel nvarchar(60) = NULL,
    @LabelFormat nvarchar(10) = NULL,
    @ConfigJSON_Clear bit = 0,
    @ConfigJSON nvarchar(MAX) = NULL,
    @Comments_Clear bit = 0,
    @Comments nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[ShippingProviderAccount]
            (
                [ID],
                [ShippingProviderID],
                [CompanyID],
                [Name],
                [CredentialID],
                [CarrierAccountNumber],
                [IsLiveMode],
                [Status],
                [Priority],
                [StartsAt],
                [EndsAt],
                [IsDefault],
                [WeeklyLabelLimit],
                [ShipFromAddressID],
                [DefaultServiceLevel],
                [LabelFormat],
                [ConfigJSON],
                [Comments]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @ShippingProviderID,
                @CompanyID,
                @Name,
                CASE WHEN @CredentialID_Clear = 1 THEN NULL ELSE ISNULL(@CredentialID, NULL) END,
                CASE WHEN @CarrierAccountNumber_Clear = 1 THEN NULL ELSE ISNULL(@CarrierAccountNumber, NULL) END,
                ISNULL(@IsLiveMode, 0),
                ISNULL(@Status, 'Pending'),
                ISNULL(@Priority, 100),
                CASE WHEN @StartsAt_Clear = 1 THEN NULL ELSE ISNULL(@StartsAt, NULL) END,
                CASE WHEN @EndsAt_Clear = 1 THEN NULL ELSE ISNULL(@EndsAt, NULL) END,
                ISNULL(@IsDefault, 0),
                CASE WHEN @WeeklyLabelLimit_Clear = 1 THEN NULL ELSE ISNULL(@WeeklyLabelLimit, NULL) END,
                CASE WHEN @ShipFromAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipFromAddressID, NULL) END,
                CASE WHEN @DefaultServiceLevel_Clear = 1 THEN NULL ELSE ISNULL(@DefaultServiceLevel, NULL) END,
                ISNULL(@LabelFormat, 'PDF'),
                CASE WHEN @ConfigJSON_Clear = 1 THEN NULL ELSE ISNULL(@ConfigJSON, NULL) END,
                CASE WHEN @Comments_Clear = 1 THEN NULL ELSE ISNULL(@Comments, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[ShippingProviderAccount]
            (
                [ShippingProviderID],
                [CompanyID],
                [Name],
                [CredentialID],
                [CarrierAccountNumber],
                [IsLiveMode],
                [Status],
                [Priority],
                [StartsAt],
                [EndsAt],
                [IsDefault],
                [WeeklyLabelLimit],
                [ShipFromAddressID],
                [DefaultServiceLevel],
                [LabelFormat],
                [ConfigJSON],
                [Comments]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ShippingProviderID,
                @CompanyID,
                @Name,
                CASE WHEN @CredentialID_Clear = 1 THEN NULL ELSE ISNULL(@CredentialID, NULL) END,
                CASE WHEN @CarrierAccountNumber_Clear = 1 THEN NULL ELSE ISNULL(@CarrierAccountNumber, NULL) END,
                ISNULL(@IsLiveMode, 0),
                ISNULL(@Status, 'Pending'),
                ISNULL(@Priority, 100),
                CASE WHEN @StartsAt_Clear = 1 THEN NULL ELSE ISNULL(@StartsAt, NULL) END,
                CASE WHEN @EndsAt_Clear = 1 THEN NULL ELSE ISNULL(@EndsAt, NULL) END,
                ISNULL(@IsDefault, 0),
                CASE WHEN @WeeklyLabelLimit_Clear = 1 THEN NULL ELSE ISNULL(@WeeklyLabelLimit, NULL) END,
                CASE WHEN @ShipFromAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipFromAddressID, NULL) END,
                CASE WHEN @DefaultServiceLevel_Clear = 1 THEN NULL ELSE ISNULL(@DefaultServiceLevel, NULL) END,
                ISNULL(@LabelFormat, 'PDF'),
                CASE WHEN @ConfigJSON_Clear = 1 THEN NULL ELSE ISNULL(@ConfigJSON, NULL) END,
                CASE WHEN @Comments_Clear = 1 THEN NULL ELSE ISNULL(@Comments, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwShippingProviderAccounts] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProviderAccount] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProviderAccount] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProviderAccount] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Shipping Provider Accounts */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProviderAccount] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProviderAccount] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProviderAccount] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Shipping Provider Accounts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: spUpdateShippingProviderAccount
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR ShippingProviderAccount
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateShippingProviderAccount]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateShippingProviderAccount];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateShippingProviderAccount]
    @ID uniqueidentifier,
    @ShippingProviderID uniqueidentifier = NULL,
    @CompanyID uniqueidentifier = NULL,
    @Name nvarchar(200) = NULL,
    @CredentialID_Clear bit = 0,
    @CredentialID uniqueidentifier = NULL,
    @CarrierAccountNumber_Clear bit = 0,
    @CarrierAccountNumber nvarchar(50) = NULL,
    @IsLiveMode bit = NULL,
    @Status nvarchar(20) = NULL,
    @Priority int = NULL,
    @StartsAt_Clear bit = 0,
    @StartsAt datetimeoffset = NULL,
    @EndsAt_Clear bit = 0,
    @EndsAt datetimeoffset = NULL,
    @IsDefault bit = NULL,
    @WeeklyLabelLimit_Clear bit = 0,
    @WeeklyLabelLimit int = NULL,
    @ShipFromAddressID_Clear bit = 0,
    @ShipFromAddressID uniqueidentifier = NULL,
    @DefaultServiceLevel_Clear bit = 0,
    @DefaultServiceLevel nvarchar(60) = NULL,
    @LabelFormat nvarchar(10) = NULL,
    @ConfigJSON_Clear bit = 0,
    @ConfigJSON nvarchar(MAX) = NULL,
    @Comments_Clear bit = 0,
    @Comments nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[ShippingProviderAccount]
    SET
        [ShippingProviderID] = ISNULL(@ShippingProviderID, [ShippingProviderID]),
        [CompanyID] = ISNULL(@CompanyID, [CompanyID]),
        [Name] = ISNULL(@Name, [Name]),
        [CredentialID] = CASE WHEN @CredentialID_Clear = 1 THEN NULL ELSE ISNULL(@CredentialID, [CredentialID]) END,
        [CarrierAccountNumber] = CASE WHEN @CarrierAccountNumber_Clear = 1 THEN NULL ELSE ISNULL(@CarrierAccountNumber, [CarrierAccountNumber]) END,
        [IsLiveMode] = ISNULL(@IsLiveMode, [IsLiveMode]),
        [Status] = ISNULL(@Status, [Status]),
        [Priority] = ISNULL(@Priority, [Priority]),
        [StartsAt] = CASE WHEN @StartsAt_Clear = 1 THEN NULL ELSE ISNULL(@StartsAt, [StartsAt]) END,
        [EndsAt] = CASE WHEN @EndsAt_Clear = 1 THEN NULL ELSE ISNULL(@EndsAt, [EndsAt]) END,
        [IsDefault] = ISNULL(@IsDefault, [IsDefault]),
        [WeeklyLabelLimit] = CASE WHEN @WeeklyLabelLimit_Clear = 1 THEN NULL ELSE ISNULL(@WeeklyLabelLimit, [WeeklyLabelLimit]) END,
        [ShipFromAddressID] = CASE WHEN @ShipFromAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipFromAddressID, [ShipFromAddressID]) END,
        [DefaultServiceLevel] = CASE WHEN @DefaultServiceLevel_Clear = 1 THEN NULL ELSE ISNULL(@DefaultServiceLevel, [DefaultServiceLevel]) END,
        [LabelFormat] = ISNULL(@LabelFormat, [LabelFormat]),
        [ConfigJSON] = CASE WHEN @ConfigJSON_Clear = 1 THEN NULL ELSE ISNULL(@ConfigJSON, [ConfigJSON]) END,
        [Comments] = CASE WHEN @Comments_Clear = 1 THEN NULL ELSE ISNULL(@Comments, [Comments]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwShippingProviderAccounts] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwShippingProviderAccounts]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProviderAccount] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProviderAccount] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProviderAccount] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the ShippingProviderAccount table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateShippingProviderAccount]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateShippingProviderAccount];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateShippingProviderAccount
ON [${flyway:defaultSchema}].[ShippingProviderAccount]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[ShippingProviderAccount]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[ShippingProviderAccount] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Shipping Provider Accounts */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProviderAccount] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProviderAccount] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProviderAccount] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Shipping Provider Accounts */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Provider Accounts
-- Item: spDeleteShippingProviderAccount
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR ShippingProviderAccount
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteShippingProviderAccount]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteShippingProviderAccount];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteShippingProviderAccount]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[ShippingProviderAccount]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProviderAccount] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProviderAccount] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProviderAccount] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Shipping Provider Accounts */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProviderAccount] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProviderAccount] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProviderAccount] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for ShippingProvider */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key CredentialTypeID in table ShippingProvider
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_ShippingProvider_CredentialTypeID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProvider]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[ShippingProvider]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CredentialTypeID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_ShippingProvider_CredentialTypeID ON [${flyway:defaultSchema}].[ShippingProvider] ([CredentialTypeID]);

/* spCreate SQL for MJ_BizApps_Orders: Shipping Providers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: spCreateShippingProvider
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR ShippingProvider
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateShippingProvider]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateShippingProvider];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateShippingProvider]
    @ID uniqueidentifier = NULL,
    @Code nvarchar(40),
    @Name nvarchar(100),
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @CredentialTypeID_Clear bit = 0,
    @CredentialTypeID uniqueidentifier = NULL,
    @IsAggregator bit = NULL,
    @SupportsLabels bit = NULL,
    @SupportsVoid bit = NULL,
    @SupportsWebhooks bit = NULL,
    @SupportsAddressValidation bit = NULL,
    @TrackingUrlTemplate_Clear bit = 0,
    @TrackingUrlTemplate nvarchar(500) = NULL,
    @Sequence int = NULL,
    @IsActive bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[ShippingProvider]
            (
                [ID],
                [Code],
                [Name],
                [Description],
                [CredentialTypeID],
                [IsAggregator],
                [SupportsLabels],
                [SupportsVoid],
                [SupportsWebhooks],
                [SupportsAddressValidation],
                [TrackingUrlTemplate],
                [Sequence],
                [IsActive]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @Code,
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @CredentialTypeID_Clear = 1 THEN NULL ELSE ISNULL(@CredentialTypeID, NULL) END,
                ISNULL(@IsAggregator, 0),
                ISNULL(@SupportsLabels, 1),
                ISNULL(@SupportsVoid, 1),
                ISNULL(@SupportsWebhooks, 0),
                ISNULL(@SupportsAddressValidation, 0),
                CASE WHEN @TrackingUrlTemplate_Clear = 1 THEN NULL ELSE ISNULL(@TrackingUrlTemplate, NULL) END,
                ISNULL(@Sequence, 0),
                ISNULL(@IsActive, 1)
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[ShippingProvider]
            (
                [Code],
                [Name],
                [Description],
                [CredentialTypeID],
                [IsAggregator],
                [SupportsLabels],
                [SupportsVoid],
                [SupportsWebhooks],
                [SupportsAddressValidation],
                [TrackingUrlTemplate],
                [Sequence],
                [IsActive]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @Code,
                @Name,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @CredentialTypeID_Clear = 1 THEN NULL ELSE ISNULL(@CredentialTypeID, NULL) END,
                ISNULL(@IsAggregator, 0),
                ISNULL(@SupportsLabels, 1),
                ISNULL(@SupportsVoid, 1),
                ISNULL(@SupportsWebhooks, 0),
                ISNULL(@SupportsAddressValidation, 0),
                CASE WHEN @TrackingUrlTemplate_Clear = 1 THEN NULL ELSE ISNULL(@TrackingUrlTemplate, NULL) END,
                ISNULL(@Sequence, 0),
                ISNULL(@IsActive, 1)
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwShippingProviders] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProvider] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProvider] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProvider] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Shipping Providers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProvider] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProvider] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProvider] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Shipping Providers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: spUpdateShippingProvider
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR ShippingProvider
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateShippingProvider]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateShippingProvider];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateShippingProvider]
    @ID uniqueidentifier,
    @Code nvarchar(40) = NULL,
    @Name nvarchar(100) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(MAX) = NULL,
    @CredentialTypeID_Clear bit = 0,
    @CredentialTypeID uniqueidentifier = NULL,
    @IsAggregator bit = NULL,
    @SupportsLabels bit = NULL,
    @SupportsVoid bit = NULL,
    @SupportsWebhooks bit = NULL,
    @SupportsAddressValidation bit = NULL,
    @TrackingUrlTemplate_Clear bit = 0,
    @TrackingUrlTemplate nvarchar(500) = NULL,
    @Sequence int = NULL,
    @IsActive bit = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[ShippingProvider]
    SET
        [Code] = ISNULL(@Code, [Code]),
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [CredentialTypeID] = CASE WHEN @CredentialTypeID_Clear = 1 THEN NULL ELSE ISNULL(@CredentialTypeID, [CredentialTypeID]) END,
        [IsAggregator] = ISNULL(@IsAggregator, [IsAggregator]),
        [SupportsLabels] = ISNULL(@SupportsLabels, [SupportsLabels]),
        [SupportsVoid] = ISNULL(@SupportsVoid, [SupportsVoid]),
        [SupportsWebhooks] = ISNULL(@SupportsWebhooks, [SupportsWebhooks]),
        [SupportsAddressValidation] = ISNULL(@SupportsAddressValidation, [SupportsAddressValidation]),
        [TrackingUrlTemplate] = CASE WHEN @TrackingUrlTemplate_Clear = 1 THEN NULL ELSE ISNULL(@TrackingUrlTemplate, [TrackingUrlTemplate]) END,
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [IsActive] = ISNULL(@IsActive, [IsActive]),
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwShippingProviders] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwShippingProviders]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProvider] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProvider] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProvider] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the ShippingProvider table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateShippingProvider]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateShippingProvider];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateShippingProvider
ON [${flyway:defaultSchema}].[ShippingProvider]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[ShippingProvider]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[ShippingProvider] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Shipping Providers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProvider] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProvider] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProvider] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Shipping Providers */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Shipping Providers
-- Item: spDeleteShippingProvider
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR ShippingProvider
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteShippingProvider]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteShippingProvider];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteShippingProvider]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[ShippingProvider]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProvider] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProvider] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProvider] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Shipping Providers */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProvider] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProvider] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProvider] TO [cdp_Developer], [cdp_Integration];

/* SQL text to update entity field related entity name field map for entity field ID 016CA8FF-5971-46F3-84C4-3EE691BE025B */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='016CA8FF-5971-46F3-84C4-3EE691BE025B', @RelatedEntityNameFieldMap='FulfilledProduct';

/* SQL text to update entity field related entity name field map for entity field ID A759852D-AC76-4557-8B68-EAAF7613F98B */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='A759852D-AC76-4557-8B68-EAAF7613F98B', @RelatedEntityNameFieldMap='StandingOrder';

/* SQL text to update entity field related entity name field map for entity field ID D63964CC-0586-4025-8EF1-A47DFEFAE9A8 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='D63964CC-0586-4025-8EF1-A47DFEFAE9A8', @RelatedEntityNameFieldMap='Company';

/* SQL text to update entity field related entity name field map for entity field ID F9AF7CB4-3D82-4EE4-8396-33450FC68C73 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='F9AF7CB4-3D82-4EE4-8396-33450FC68C73', @RelatedEntityNameFieldMap='OrderHeader';

/* SQL text to update entity field related entity name field map for entity field ID 6EB4695B-666A-4929-8848-78768B1E5DC7 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='6EB4695B-666A-4929-8848-78768B1E5DC7', @RelatedEntityNameFieldMap='BillToPerson';

/* SQL text to update entity field related entity name field map for entity field ID 6296E937-12FD-4138-87DA-9051268F61B3 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='6296E937-12FD-4138-87DA-9051268F61B3', @RelatedEntityNameFieldMap='TrackedProduct';

/* SQL text to update entity field related entity name field map for entity field ID 704E4E8C-C89A-4A24-802B-98F916DAF29D */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='704E4E8C-C89A-4A24-802B-98F916DAF29D', @RelatedEntityNameFieldMap='BillToOrganization';

/* SQL text to update entity field related entity name field map for entity field ID 08B48E97-6020-4762-8FFB-C54918C76AA6 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='08B48E97-6020-4762-8FFB-C54918C76AA6', @RelatedEntityNameFieldMap='ResolvedByUser';

/* SQL text to update entity field related entity name field map for entity field ID C042B320-CEE8-43E2-8C67-1E0F4706098B */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='C042B320-CEE8-43E2-8C67-1E0F4706098B', @RelatedEntityNameFieldMap='PausedByUser';

/* SQL text to update entity field related entity name field map for entity field ID 8ABAF68D-A46D-4896-8FBA-4E2BBF307052 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='8ABAF68D-A46D-4896-8FBA-4E2BBF307052', @RelatedEntityNameFieldMap='ShipToPerson';

/* SQL text to update entity field related entity name field map for entity field ID E466137C-89D5-45FF-8CF5-91AD2F34AED3 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='E466137C-89D5-45FF-8CF5-91AD2F34AED3', @RelatedEntityNameFieldMap='ShipToOrganization';

/* SQL text to update entity field related entity name field map for entity field ID 95F550ED-09DF-4F89-856E-E566CD313CC1 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='95F550ED-09DF-4F89-856E-E566CD313CC1', @RelatedEntityNameFieldMap='ShipToAddress';

/* SQL text to update entity field related entity name field map for entity field ID 0B4D7EBF-EA65-4A04-82A2-375C31CAA555 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='0B4D7EBF-EA65-4A04-82A2-375C31CAA555', @RelatedEntityNameFieldMap='BillToAddress';

/* SQL text to update entity field related entity name field map for entity field ID DA28A7EE-C1C1-4B7D-86AB-F358B889E31D */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='DA28A7EE-C1C1-4B7D-86AB-F358B889E31D', @RelatedEntityNameFieldMap='CustomerPaymentMethod';

/* SQL text to update entity field related entity name field map for entity field ID 6100A671-7DA0-47BF-8E7F-920BAC8CCFF4 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='6100A671-7DA0-47BF-8E7F-920BAC8CCFF4', @RelatedEntityNameFieldMap='PaymentTermsType';

/* SQL text to update entity field related entity name field map for entity field ID AA51B1AE-DD2F-4DC1-8C2D-9DEFD4E9B33E */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='AA51B1AE-DD2F-4DC1-8C2D-9DEFD4E9B33E', @RelatedEntityNameFieldMap='PausedByUser';

/* SQL text to update entity field related entity name field map for entity field ID 82102E27-D35F-4DB7-85C0-64537D5FD9B4 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='82102E27-D35F-4DB7-85C0-64537D5FD9B4', @RelatedEntityNameFieldMap='OwnerUser';

/* SQL text to update entity field related entity name field map for entity field ID 36A8D667-9703-4AA8-8224-23C34433437B */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='36A8D667-9703-4AA8-8224-23C34433437B', @RelatedEntityNameFieldMap='SalesRepUser';

/* Index for Foreign Keys for StandingOrderFulfillment */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key StandingOrderLineID in table StandingOrderFulfillment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_StandingOrderLineID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'StandingOrderLineID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_StandingOrderLineID ON [${flyway:defaultSchema}].[StandingOrderFulfillment] ([StandingOrderLineID]);

-- Index for foreign key FulfilledProductID in table StandingOrderFulfillment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_FulfilledProductID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'FulfilledProductID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_FulfilledProductID ON [${flyway:defaultSchema}].[StandingOrderFulfillment] ([FulfilledProductID]);

-- Index for foreign key OrderHeaderID in table StandingOrderFulfillment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_OrderHeaderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrderHeaderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_OrderHeaderID ON [${flyway:defaultSchema}].[StandingOrderFulfillment] ([OrderHeaderID]);

-- Index for foreign key OrderLineID in table StandingOrderFulfillment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_OrderLineID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OrderLineID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_OrderLineID ON [${flyway:defaultSchema}].[StandingOrderFulfillment] ([OrderLineID]);

-- Index for foreign key ResolvedByUserID in table StandingOrderFulfillment
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_ResolvedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderFulfillment]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ResolvedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_ResolvedByUserID ON [${flyway:defaultSchema}].[StandingOrderFulfillment] ([ResolvedByUserID]);

/* Base View SQL for MJ_BizApps_Orders: Standing Order Fulfillments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: vwStandingOrderFulfillments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Standing Order Fulfillments
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  StandingOrderFulfillment
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwStandingOrderFulfillments]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwStandingOrderFulfillments];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwStandingOrderFulfillments]
AS
SELECT
    s.*,
    mjBizAppsOrdersProduct_FulfilledProductID.[Name] AS [FulfilledProduct],
    mjBizAppsOrdersOrderHeader_OrderHeaderID.[OrderNumber] AS [OrderHeader],
    MJUser_ResolvedByUserID.[Name] AS [ResolvedByUser]
FROM
    [${flyway:defaultSchema}].[StandingOrderFulfillment] AS s
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_FulfilledProductID
  ON
    [s].[FulfilledProductID] = mjBizAppsOrdersProduct_FulfilledProductID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    [s].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_ResolvedByUserID
  ON
    [s].[ResolvedByUserID] = MJUser_ResolvedByUserID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Standing Order Fulfillments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: Permissions for vwStandingOrderFulfillments
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Standing Order Fulfillments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: spCreateStandingOrderFulfillment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR StandingOrderFulfillment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateStandingOrderFulfillment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment]
    @ID uniqueidentifier = NULL,
    @StandingOrderLineID uniqueidentifier,
    @FulfilledProductID uniqueidentifier,
    @EditionNumber_Clear bit = 0,
    @EditionNumber int = NULL,
    @Status nvarchar(20),
    @HoldReason_Clear bit = 0,
    @HoldReason nvarchar(30) = NULL,
    @SkipReason_Clear bit = 0,
    @SkipReason nvarchar(30) = NULL,
    @OrderHeaderID_Clear bit = 0,
    @OrderHeaderID uniqueidentifier = NULL,
    @OrderLineID_Clear bit = 0,
    @OrderLineID uniqueidentifier = NULL,
    @Quantity decimal(18, 4),
    @UnitPrice_Clear bit = 0,
    @UnitPrice decimal(19, 4) = NULL,
    @RunAsOfDate date,
    @ProcessedAt datetimeoffset = NULL,
    @ResolvedAt_Clear bit = 0,
    @ResolvedAt datetimeoffset = NULL,
    @ResolvedByUserID_Clear bit = 0,
    @ResolvedByUserID uniqueidentifier = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[StandingOrderFulfillment]
            (
                [ID],
                [StandingOrderLineID],
                [FulfilledProductID],
                [EditionNumber],
                [Status],
                [HoldReason],
                [SkipReason],
                [OrderHeaderID],
                [OrderLineID],
                [Quantity],
                [UnitPrice],
                [RunAsOfDate],
                [ProcessedAt],
                [ResolvedAt],
                [ResolvedByUserID],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @StandingOrderLineID,
                @FulfilledProductID,
                CASE WHEN @EditionNumber_Clear = 1 THEN NULL ELSE ISNULL(@EditionNumber, NULL) END,
                @Status,
                CASE WHEN @HoldReason_Clear = 1 THEN NULL ELSE ISNULL(@HoldReason, NULL) END,
                CASE WHEN @SkipReason_Clear = 1 THEN NULL ELSE ISNULL(@SkipReason, NULL) END,
                CASE WHEN @OrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@OrderHeaderID, NULL) END,
                CASE WHEN @OrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@OrderLineID, NULL) END,
                @Quantity,
                CASE WHEN @UnitPrice_Clear = 1 THEN NULL ELSE ISNULL(@UnitPrice, NULL) END,
                @RunAsOfDate,
                ISNULL(@ProcessedAt, sysdatetimeoffset()),
                CASE WHEN @ResolvedAt_Clear = 1 THEN NULL ELSE ISNULL(@ResolvedAt, NULL) END,
                CASE WHEN @ResolvedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@ResolvedByUserID, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[StandingOrderFulfillment]
            (
                [StandingOrderLineID],
                [FulfilledProductID],
                [EditionNumber],
                [Status],
                [HoldReason],
                [SkipReason],
                [OrderHeaderID],
                [OrderLineID],
                [Quantity],
                [UnitPrice],
                [RunAsOfDate],
                [ProcessedAt],
                [ResolvedAt],
                [ResolvedByUserID],
                [Notes]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @StandingOrderLineID,
                @FulfilledProductID,
                CASE WHEN @EditionNumber_Clear = 1 THEN NULL ELSE ISNULL(@EditionNumber, NULL) END,
                @Status,
                CASE WHEN @HoldReason_Clear = 1 THEN NULL ELSE ISNULL(@HoldReason, NULL) END,
                CASE WHEN @SkipReason_Clear = 1 THEN NULL ELSE ISNULL(@SkipReason, NULL) END,
                CASE WHEN @OrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@OrderHeaderID, NULL) END,
                CASE WHEN @OrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@OrderLineID, NULL) END,
                @Quantity,
                CASE WHEN @UnitPrice_Clear = 1 THEN NULL ELSE ISNULL(@UnitPrice, NULL) END,
                @RunAsOfDate,
                ISNULL(@ProcessedAt, sysdatetimeoffset()),
                CASE WHEN @ResolvedAt_Clear = 1 THEN NULL ELSE ISNULL(@ResolvedAt, NULL) END,
                CASE WHEN @ResolvedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@ResolvedByUserID, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrderFulfillments] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Standing Order Fulfillments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Standing Order Fulfillments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: spUpdateStandingOrderFulfillment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR StandingOrderFulfillment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment]
    @ID uniqueidentifier,
    @StandingOrderLineID uniqueidentifier = NULL,
    @FulfilledProductID uniqueidentifier = NULL,
    @EditionNumber_Clear bit = 0,
    @EditionNumber int = NULL,
    @Status nvarchar(20) = NULL,
    @HoldReason_Clear bit = 0,
    @HoldReason nvarchar(30) = NULL,
    @SkipReason_Clear bit = 0,
    @SkipReason nvarchar(30) = NULL,
    @OrderHeaderID_Clear bit = 0,
    @OrderHeaderID uniqueidentifier = NULL,
    @OrderLineID_Clear bit = 0,
    @OrderLineID uniqueidentifier = NULL,
    @Quantity decimal(18, 4) = NULL,
    @UnitPrice_Clear bit = 0,
    @UnitPrice decimal(19, 4) = NULL,
    @RunAsOfDate date = NULL,
    @ProcessedAt datetimeoffset = NULL,
    @ResolvedAt_Clear bit = 0,
    @ResolvedAt datetimeoffset = NULL,
    @ResolvedByUserID_Clear bit = 0,
    @ResolvedByUserID uniqueidentifier = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[StandingOrderFulfillment]
    SET
        [StandingOrderLineID] = ISNULL(@StandingOrderLineID, [StandingOrderLineID]),
        [FulfilledProductID] = ISNULL(@FulfilledProductID, [FulfilledProductID]),
        [EditionNumber] = CASE WHEN @EditionNumber_Clear = 1 THEN NULL ELSE ISNULL(@EditionNumber, [EditionNumber]) END,
        [Status] = ISNULL(@Status, [Status]),
        [HoldReason] = CASE WHEN @HoldReason_Clear = 1 THEN NULL ELSE ISNULL(@HoldReason, [HoldReason]) END,
        [SkipReason] = CASE WHEN @SkipReason_Clear = 1 THEN NULL ELSE ISNULL(@SkipReason, [SkipReason]) END,
        [OrderHeaderID] = CASE WHEN @OrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@OrderHeaderID, [OrderHeaderID]) END,
        [OrderLineID] = CASE WHEN @OrderLineID_Clear = 1 THEN NULL ELSE ISNULL(@OrderLineID, [OrderLineID]) END,
        [Quantity] = ISNULL(@Quantity, [Quantity]),
        [UnitPrice] = CASE WHEN @UnitPrice_Clear = 1 THEN NULL ELSE ISNULL(@UnitPrice, [UnitPrice]) END,
        [RunAsOfDate] = ISNULL(@RunAsOfDate, [RunAsOfDate]),
        [ProcessedAt] = ISNULL(@ProcessedAt, [ProcessedAt]),
        [ResolvedAt] = CASE WHEN @ResolvedAt_Clear = 1 THEN NULL ELSE ISNULL(@ResolvedAt, [ResolvedAt]) END,
        [ResolvedByUserID] = CASE WHEN @ResolvedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@ResolvedByUserID, [ResolvedByUserID]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwStandingOrderFulfillments] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwStandingOrderFulfillments]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the StandingOrderFulfillment table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateStandingOrderFulfillment]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateStandingOrderFulfillment];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateStandingOrderFulfillment
ON [${flyway:defaultSchema}].[StandingOrderFulfillment]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[StandingOrderFulfillment]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[StandingOrderFulfillment] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Standing Order Fulfillments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Standing Order Fulfillments */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Fulfillments
-- Item: spDeleteStandingOrderFulfillment
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR StandingOrderFulfillment
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[StandingOrderFulfillment]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Standing Order Fulfillments */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for StandingOrderLine */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key StandingOrderID in table StandingOrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrderLine_StandingOrderID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'StandingOrderID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrderLine_StandingOrderID ON [${flyway:defaultSchema}].[StandingOrderLine] ([StandingOrderID]);

-- Index for foreign key TrackedProductID in table StandingOrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrderLine_TrackedProductID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'TrackedProductID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrderLine_TrackedProductID ON [${flyway:defaultSchema}].[StandingOrderLine] ([TrackedProductID]);

-- Index for foreign key PausedByUserID in table StandingOrderLine
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrderLine_PausedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderLine]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrderLine]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PausedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrderLine_PausedByUserID ON [${flyway:defaultSchema}].[StandingOrderLine] ([PausedByUserID]);

/* Base View SQL for MJ_BizApps_Orders: Standing Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: vwStandingOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Standing Order Lines
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  StandingOrderLine
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwStandingOrderLines]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwStandingOrderLines];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwStandingOrderLines]
AS
SELECT
    s.*,
    mjBizAppsOrdersStandingOrder_StandingOrderID.[StandingOrderNumber] AS [StandingOrder],
    mjBizAppsOrdersProduct_TrackedProductID.[Name] AS [TrackedProduct],
    MJUser_PausedByUserID.[Name] AS [PausedByUser]
FROM
    [${flyway:defaultSchema}].[StandingOrderLine] AS s
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[StandingOrder] AS mjBizAppsOrdersStandingOrder_StandingOrderID
  ON
    [s].[StandingOrderID] = mjBizAppsOrdersStandingOrder_StandingOrderID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_TrackedProductID
  ON
    [s].[TrackedProductID] = mjBizAppsOrdersProduct_TrackedProductID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_PausedByUserID
  ON
    [s].[PausedByUserID] = MJUser_PausedByUserID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Standing Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: Permissions for vwStandingOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Standing Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: spCreateStandingOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR StandingOrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateStandingOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrderLine]
    @ID uniqueidentifier = NULL,
    @StandingOrderID uniqueidentifier,
    @LineNumber int,
    @TrackedProductID uniqueidentifier,
    @IncludeCurrentEdition bit = NULL,
    @Quantity decimal(18, 4),
    @MinQuantity_Clear bit = 0,
    @MinQuantity decimal(18, 4) = NULL,
    @MaxQuantity_Clear bit = 0,
    @MaxQuantity decimal(18, 4) = NULL,
    @MaxUnitPrice_Clear bit = 0,
    @MaxUnitPrice decimal(19, 4) = NULL,
    @Status_Clear bit = 0,
    @Status nvarchar(20) = NULL,
    @PauseReason_Clear bit = 0,
    @PauseReason nvarchar(500) = NULL,
    @PauseSource_Clear bit = 0,
    @PauseSource nvarchar(20) = NULL,
    @PausedAt_Clear bit = 0,
    @PausedAt datetimeoffset = NULL,
    @PausedByUserID_Clear bit = 0,
    @PausedByUserID uniqueidentifier = NULL,
    @StartDate_Clear bit = 0,
    @StartDate date = NULL,
    @EndDate_Clear bit = 0,
    @EndDate date = NULL,
    @MaxEditions_Clear bit = 0,
    @MaxEditions int = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @GiftMessage_Clear bit = 0,
    @GiftMessage nvarchar(1000) = NULL,
    @GiftCardSignature_Clear bit = 0,
    @GiftCardSignature nvarchar(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[StandingOrderLine]
            (
                [ID],
                [StandingOrderID],
                [LineNumber],
                [TrackedProductID],
                [IncludeCurrentEdition],
                [Quantity],
                [MinQuantity],
                [MaxQuantity],
                [MaxUnitPrice],
                [Status],
                [PauseReason],
                [PauseSource],
                [PausedAt],
                [PausedByUserID],
                [StartDate],
                [EndDate],
                [MaxEditions],
                [Notes],
                [GiftMessage],
                [GiftCardSignature]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @StandingOrderID,
                @LineNumber,
                @TrackedProductID,
                ISNULL(@IncludeCurrentEdition, 0),
                @Quantity,
                CASE WHEN @MinQuantity_Clear = 1 THEN NULL ELSE ISNULL(@MinQuantity, NULL) END,
                CASE WHEN @MaxQuantity_Clear = 1 THEN NULL ELSE ISNULL(@MaxQuantity, NULL) END,
                CASE WHEN @MaxUnitPrice_Clear = 1 THEN NULL ELSE ISNULL(@MaxUnitPrice, NULL) END,
                CASE WHEN @Status_Clear = 1 THEN NULL ELSE ISNULL(@Status, NULL) END,
                CASE WHEN @PauseReason_Clear = 1 THEN NULL ELSE ISNULL(@PauseReason, NULL) END,
                CASE WHEN @PauseSource_Clear = 1 THEN NULL ELSE ISNULL(@PauseSource, NULL) END,
                CASE WHEN @PausedAt_Clear = 1 THEN NULL ELSE ISNULL(@PausedAt, NULL) END,
                CASE WHEN @PausedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PausedByUserID, NULL) END,
                CASE WHEN @StartDate_Clear = 1 THEN NULL ELSE ISNULL(@StartDate, NULL) END,
                CASE WHEN @EndDate_Clear = 1 THEN NULL ELSE ISNULL(@EndDate, NULL) END,
                CASE WHEN @MaxEditions_Clear = 1 THEN NULL ELSE ISNULL(@MaxEditions, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, NULL) END,
                CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[StandingOrderLine]
            (
                [StandingOrderID],
                [LineNumber],
                [TrackedProductID],
                [IncludeCurrentEdition],
                [Quantity],
                [MinQuantity],
                [MaxQuantity],
                [MaxUnitPrice],
                [Status],
                [PauseReason],
                [PauseSource],
                [PausedAt],
                [PausedByUserID],
                [StartDate],
                [EndDate],
                [MaxEditions],
                [Notes],
                [GiftMessage],
                [GiftCardSignature]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @StandingOrderID,
                @LineNumber,
                @TrackedProductID,
                ISNULL(@IncludeCurrentEdition, 0),
                @Quantity,
                CASE WHEN @MinQuantity_Clear = 1 THEN NULL ELSE ISNULL(@MinQuantity, NULL) END,
                CASE WHEN @MaxQuantity_Clear = 1 THEN NULL ELSE ISNULL(@MaxQuantity, NULL) END,
                CASE WHEN @MaxUnitPrice_Clear = 1 THEN NULL ELSE ISNULL(@MaxUnitPrice, NULL) END,
                CASE WHEN @Status_Clear = 1 THEN NULL ELSE ISNULL(@Status, NULL) END,
                CASE WHEN @PauseReason_Clear = 1 THEN NULL ELSE ISNULL(@PauseReason, NULL) END,
                CASE WHEN @PauseSource_Clear = 1 THEN NULL ELSE ISNULL(@PauseSource, NULL) END,
                CASE WHEN @PausedAt_Clear = 1 THEN NULL ELSE ISNULL(@PausedAt, NULL) END,
                CASE WHEN @PausedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PausedByUserID, NULL) END,
                CASE WHEN @StartDate_Clear = 1 THEN NULL ELSE ISNULL(@StartDate, NULL) END,
                CASE WHEN @EndDate_Clear = 1 THEN NULL ELSE ISNULL(@EndDate, NULL) END,
                CASE WHEN @MaxEditions_Clear = 1 THEN NULL ELSE ISNULL(@MaxEditions, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, NULL) END,
                CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrderLines] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Standing Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Standing Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: spUpdateStandingOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR StandingOrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateStandingOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrderLine]
    @ID uniqueidentifier,
    @StandingOrderID uniqueidentifier = NULL,
    @LineNumber int = NULL,
    @TrackedProductID uniqueidentifier = NULL,
    @IncludeCurrentEdition bit = NULL,
    @Quantity decimal(18, 4) = NULL,
    @MinQuantity_Clear bit = 0,
    @MinQuantity decimal(18, 4) = NULL,
    @MaxQuantity_Clear bit = 0,
    @MaxQuantity decimal(18, 4) = NULL,
    @MaxUnitPrice_Clear bit = 0,
    @MaxUnitPrice decimal(19, 4) = NULL,
    @Status_Clear bit = 0,
    @Status nvarchar(20) = NULL,
    @PauseReason_Clear bit = 0,
    @PauseReason nvarchar(500) = NULL,
    @PauseSource_Clear bit = 0,
    @PauseSource nvarchar(20) = NULL,
    @PausedAt_Clear bit = 0,
    @PausedAt datetimeoffset = NULL,
    @PausedByUserID_Clear bit = 0,
    @PausedByUserID uniqueidentifier = NULL,
    @StartDate_Clear bit = 0,
    @StartDate date = NULL,
    @EndDate_Clear bit = 0,
    @EndDate date = NULL,
    @MaxEditions_Clear bit = 0,
    @MaxEditions int = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @GiftMessage_Clear bit = 0,
    @GiftMessage nvarchar(1000) = NULL,
    @GiftCardSignature_Clear bit = 0,
    @GiftCardSignature nvarchar(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[StandingOrderLine]
    SET
        [StandingOrderID] = ISNULL(@StandingOrderID, [StandingOrderID]),
        [LineNumber] = ISNULL(@LineNumber, [LineNumber]),
        [TrackedProductID] = ISNULL(@TrackedProductID, [TrackedProductID]),
        [IncludeCurrentEdition] = ISNULL(@IncludeCurrentEdition, [IncludeCurrentEdition]),
        [Quantity] = ISNULL(@Quantity, [Quantity]),
        [MinQuantity] = CASE WHEN @MinQuantity_Clear = 1 THEN NULL ELSE ISNULL(@MinQuantity, [MinQuantity]) END,
        [MaxQuantity] = CASE WHEN @MaxQuantity_Clear = 1 THEN NULL ELSE ISNULL(@MaxQuantity, [MaxQuantity]) END,
        [MaxUnitPrice] = CASE WHEN @MaxUnitPrice_Clear = 1 THEN NULL ELSE ISNULL(@MaxUnitPrice, [MaxUnitPrice]) END,
        [Status] = CASE WHEN @Status_Clear = 1 THEN NULL ELSE ISNULL(@Status, [Status]) END,
        [PauseReason] = CASE WHEN @PauseReason_Clear = 1 THEN NULL ELSE ISNULL(@PauseReason, [PauseReason]) END,
        [PauseSource] = CASE WHEN @PauseSource_Clear = 1 THEN NULL ELSE ISNULL(@PauseSource, [PauseSource]) END,
        [PausedAt] = CASE WHEN @PausedAt_Clear = 1 THEN NULL ELSE ISNULL(@PausedAt, [PausedAt]) END,
        [PausedByUserID] = CASE WHEN @PausedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PausedByUserID, [PausedByUserID]) END,
        [StartDate] = CASE WHEN @StartDate_Clear = 1 THEN NULL ELSE ISNULL(@StartDate, [StartDate]) END,
        [EndDate] = CASE WHEN @EndDate_Clear = 1 THEN NULL ELSE ISNULL(@EndDate, [EndDate]) END,
        [MaxEditions] = CASE WHEN @MaxEditions_Clear = 1 THEN NULL ELSE ISNULL(@MaxEditions, [MaxEditions]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [GiftMessage] = CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, [GiftMessage]) END,
        [GiftCardSignature] = CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, [GiftCardSignature]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwStandingOrderLines] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwStandingOrderLines]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderLine] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the StandingOrderLine table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateStandingOrderLine]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateStandingOrderLine];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateStandingOrderLine
ON [${flyway:defaultSchema}].[StandingOrderLine]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[StandingOrderLine]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[StandingOrderLine] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Standing Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Standing Order Lines */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Order Lines
-- Item: spDeleteStandingOrderLine
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR StandingOrderLine
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteStandingOrderLine]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrderLine];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrderLine]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[StandingOrderLine]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Standing Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderLine] TO [cdp_Developer], [cdp_Integration];

/* Index for Foreign Keys for StandingOrder */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Orders
-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key CompanyID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_CompanyID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CompanyID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_CompanyID ON [${flyway:defaultSchema}].[StandingOrder] ([CompanyID]);

-- Index for foreign key BillToPersonID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_BillToPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'BillToPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_BillToPersonID ON [${flyway:defaultSchema}].[StandingOrder] ([BillToPersonID]);

-- Index for foreign key BillToOrganizationID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_BillToOrganizationID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'BillToOrganizationID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_BillToOrganizationID ON [${flyway:defaultSchema}].[StandingOrder] ([BillToOrganizationID]);

-- Index for foreign key ShipToPersonID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToPersonID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToPersonID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_ShipToPersonID ON [${flyway:defaultSchema}].[StandingOrder] ([ShipToPersonID]);

-- Index for foreign key ShipToOrganizationID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToOrganizationID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToOrganizationID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_ShipToOrganizationID ON [${flyway:defaultSchema}].[StandingOrder] ([ShipToOrganizationID]);

-- Index for foreign key ShipToAddressID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToAddressID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'ShipToAddressID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_ShipToAddressID ON [${flyway:defaultSchema}].[StandingOrder] ([ShipToAddressID]);

-- Index for foreign key BillToAddressID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_BillToAddressID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'BillToAddressID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_BillToAddressID ON [${flyway:defaultSchema}].[StandingOrder] ([BillToAddressID]);

-- Index for foreign key CustomerPaymentMethodID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_CustomerPaymentMethodID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'CustomerPaymentMethodID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_CustomerPaymentMethodID ON [${flyway:defaultSchema}].[StandingOrder] ([CustomerPaymentMethodID]);

-- Index for foreign key PaymentTermsTypeID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_PaymentTermsTypeID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PaymentTermsTypeID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_PaymentTermsTypeID ON [${flyway:defaultSchema}].[StandingOrder] ([PaymentTermsTypeID]);

-- Index for foreign key PausedByUserID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_PausedByUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'PausedByUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_PausedByUserID ON [${flyway:defaultSchema}].[StandingOrder] ([PausedByUserID]);

-- Index for foreign key OwnerUserID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_OwnerUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'OwnerUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_OwnerUserID ON [${flyway:defaultSchema}].[StandingOrder] ([OwnerUserID]);

-- Index for foreign key SalesRepUserID in table StandingOrder
-- Skipped when the index exists or another unfiltered index already leads with the column.
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_StandingOrder_SalesRepUserID'
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    UNION ALL
    SELECT 1
    FROM sys.indexes i
    WHERE i.object_id = OBJECT_ID('[${flyway:defaultSchema}].[StandingOrder]')
    AND i.has_filter = 0
    AND i.is_disabled = 0
    AND i.is_hypothetical = 0
    AND (
        SELECT COUNT(*)
        FROM sys.index_columns ic
        WHERE ic.object_id = i.object_id
        AND ic.index_id = i.index_id
        AND ic.is_included_column = 0
        AND ((ic.key_ordinal = 1 AND COL_NAME(ic.object_id, ic.column_id) = 'SalesRepUserID'))
    ) = 1
)
CREATE INDEX IDX_AUTO_MJ_FKEY_StandingOrder_SalesRepUserID ON [${flyway:defaultSchema}].[StandingOrder] ([SalesRepUserID]);

/* Base View SQL for MJ_BizApps_Orders: Standing Orders */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Orders
-- Item: vwStandingOrders
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Standing Orders
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  StandingOrder
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwStandingOrders]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwStandingOrders];
GO

CREATE VIEW [${flyway:defaultSchema}].[vwStandingOrders]
AS
SELECT
    s.*,
    MJCompany_CompanyID.[Name] AS [Company],
    mjBizAppsCommonPerson_BillToPersonID.[DisplayName] AS [BillToPerson],
    mjBizAppsCommonOrganization_BillToOrganizationID.[Name] AS [BillToOrganization],
    mjBizAppsCommonPerson_ShipToPersonID.[DisplayName] AS [ShipToPerson],
    mjBizAppsCommonOrganization_ShipToOrganizationID.[Name] AS [ShipToOrganization],
    mjBizAppsCommonAddress_ShipToAddressID.[DisplayName] AS [ShipToAddress],
    mjBizAppsCommonAddress_BillToAddressID.[DisplayName] AS [BillToAddress],
    mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID.[Nickname] AS [CustomerPaymentMethod],
    mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID.[Name] AS [PaymentTermsType],
    MJUser_PausedByUserID.[Name] AS [PausedByUser],
    MJUser_OwnerUserID.[Name] AS [OwnerUser],
    MJUser_SalesRepUserID.[Name] AS [SalesRepUser]
FROM
    [${flyway:defaultSchema}].[StandingOrder] AS s
LEFT OUTER JOIN
    [${mjSchema}].[Company] AS MJCompany_CompanyID
  ON
    [s].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_BillToPersonID
  ON
    [s].[BillToPersonID] = mjBizAppsCommonPerson_BillToPersonID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_BillToOrganizationID
  ON
    [s].[BillToOrganizationID] = mjBizAppsCommonOrganization_BillToOrganizationID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_ShipToPersonID
  ON
    [s].[ShipToPersonID] = mjBizAppsCommonPerson_ShipToPersonID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_ShipToOrganizationID
  ON
    [s].[ShipToOrganizationID] = mjBizAppsCommonOrganization_ShipToOrganizationID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_ShipToAddressID
  ON
    [s].[ShipToAddressID] = mjBizAppsCommonAddress_ShipToAddressID.[ID]
LEFT OUTER JOIN
    [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_BillToAddressID
  ON
    [s].[BillToAddressID] = mjBizAppsCommonAddress_BillToAddressID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[CustomerPaymentMethod] AS mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID
  ON
    [s].[CustomerPaymentMethodID] = mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID.[ID]
LEFT OUTER JOIN
    [${flyway:defaultSchema}].[PaymentTermsType] AS mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID
  ON
    [s].[PaymentTermsTypeID] = mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_PausedByUserID
  ON
    [s].[PausedByUserID] = MJUser_PausedByUserID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_OwnerUserID
  ON
    [s].[OwnerUserID] = MJUser_OwnerUserID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_SalesRepUserID
  ON
    [s].[SalesRepUserID] = MJUser_SalesRepUserID.[ID]
GO
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Standing Orders */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Orders
-- Item: Permissions for vwStandingOrders
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Standing Orders */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Orders
-- Item: spCreateStandingOrder
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR StandingOrder
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateStandingOrder]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrder];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrder]
    @ID uniqueidentifier = NULL,
    @StandingOrderNumber nvarchar(40),
    @CompanyID uniqueidentifier,
    @BillToPersonID_Clear bit = 0,
    @BillToPersonID uniqueidentifier = NULL,
    @BillToOrganizationID_Clear bit = 0,
    @BillToOrganizationID uniqueidentifier = NULL,
    @ShipToPersonID_Clear bit = 0,
    @ShipToPersonID uniqueidentifier = NULL,
    @ShipToOrganizationID_Clear bit = 0,
    @ShipToOrganizationID uniqueidentifier = NULL,
    @ShipToAddressID_Clear bit = 0,
    @ShipToAddressID uniqueidentifier = NULL,
    @BillToAddressID_Clear bit = 0,
    @BillToAddressID uniqueidentifier = NULL,
    @IsFreeOrder bit = NULL,
    @FreeOrderReason_Clear bit = 0,
    @FreeOrderReason nvarchar(500) = NULL,
    @CustomerPaymentMethodID_Clear bit = 0,
    @CustomerPaymentMethodID uniqueidentifier = NULL,
    @PaymentTermsTypeID_Clear bit = 0,
    @PaymentTermsTypeID uniqueidentifier = NULL,
    @MaxEditions_Clear bit = 0,
    @MaxEditions int = NULL,
    @StartDate date,
    @EndDate_Clear bit = 0,
    @EndDate date = NULL,
    @Status nvarchar(20) = NULL,
    @PauseReason_Clear bit = 0,
    @PauseReason nvarchar(500) = NULL,
    @PauseSource_Clear bit = 0,
    @PauseSource nvarchar(20) = NULL,
    @PausedAt_Clear bit = 0,
    @PausedAt datetimeoffset = NULL,
    @PausedByUserID_Clear bit = 0,
    @PausedByUserID uniqueidentifier = NULL,
    @EndedAt_Clear bit = 0,
    @EndedAt datetimeoffset = NULL,
    @EndReason_Clear bit = 0,
    @EndReason nvarchar(500) = NULL,
    @OwnerUserID_Clear bit = 0,
    @OwnerUserID uniqueidentifier = NULL,
    @SalesRepUserID_Clear bit = 0,
    @SalesRepUserID uniqueidentifier = NULL,
    @LastRunAt_Clear bit = 0,
    @LastRunAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @GiftMessage_Clear bit = 0,
    @GiftMessage nvarchar(1000) = NULL,
    @GiftCardSignature_Clear bit = 0,
    @GiftCardSignature nvarchar(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[StandingOrder]
            (
                [ID],
                [StandingOrderNumber],
                [CompanyID],
                [BillToPersonID],
                [BillToOrganizationID],
                [ShipToPersonID],
                [ShipToOrganizationID],
                [ShipToAddressID],
                [BillToAddressID],
                [IsFreeOrder],
                [FreeOrderReason],
                [CustomerPaymentMethodID],
                [PaymentTermsTypeID],
                [MaxEditions],
                [StartDate],
                [EndDate],
                [Status],
                [PauseReason],
                [PauseSource],
                [PausedAt],
                [PausedByUserID],
                [EndedAt],
                [EndReason],
                [OwnerUserID],
                [SalesRepUserID],
                [LastRunAt],
                [Notes],
                [GiftMessage],
                [GiftCardSignature]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @StandingOrderNumber,
                @CompanyID,
                CASE WHEN @BillToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@BillToPersonID, NULL) END,
                CASE WHEN @BillToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@BillToOrganizationID, NULL) END,
                CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, NULL) END,
                CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, NULL) END,
                CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, NULL) END,
                CASE WHEN @BillToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressID, NULL) END,
                ISNULL(@IsFreeOrder, 0),
                CASE WHEN @FreeOrderReason_Clear = 1 THEN NULL ELSE ISNULL(@FreeOrderReason, NULL) END,
                CASE WHEN @CustomerPaymentMethodID_Clear = 1 THEN NULL ELSE ISNULL(@CustomerPaymentMethodID, NULL) END,
                CASE WHEN @PaymentTermsTypeID_Clear = 1 THEN NULL ELSE ISNULL(@PaymentTermsTypeID, NULL) END,
                CASE WHEN @MaxEditions_Clear = 1 THEN NULL ELSE ISNULL(@MaxEditions, NULL) END,
                @StartDate,
                CASE WHEN @EndDate_Clear = 1 THEN NULL ELSE ISNULL(@EndDate, NULL) END,
                ISNULL(@Status, 'Active'),
                CASE WHEN @PauseReason_Clear = 1 THEN NULL ELSE ISNULL(@PauseReason, NULL) END,
                CASE WHEN @PauseSource_Clear = 1 THEN NULL ELSE ISNULL(@PauseSource, NULL) END,
                CASE WHEN @PausedAt_Clear = 1 THEN NULL ELSE ISNULL(@PausedAt, NULL) END,
                CASE WHEN @PausedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PausedByUserID, NULL) END,
                CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, NULL) END,
                CASE WHEN @EndReason_Clear = 1 THEN NULL ELSE ISNULL(@EndReason, NULL) END,
                CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, NULL) END,
                CASE WHEN @SalesRepUserID_Clear = 1 THEN NULL ELSE ISNULL(@SalesRepUserID, NULL) END,
                CASE WHEN @LastRunAt_Clear = 1 THEN NULL ELSE ISNULL(@LastRunAt, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, NULL) END,
                CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[StandingOrder]
            (
                [StandingOrderNumber],
                [CompanyID],
                [BillToPersonID],
                [BillToOrganizationID],
                [ShipToPersonID],
                [ShipToOrganizationID],
                [ShipToAddressID],
                [BillToAddressID],
                [IsFreeOrder],
                [FreeOrderReason],
                [CustomerPaymentMethodID],
                [PaymentTermsTypeID],
                [MaxEditions],
                [StartDate],
                [EndDate],
                [Status],
                [PauseReason],
                [PauseSource],
                [PausedAt],
                [PausedByUserID],
                [EndedAt],
                [EndReason],
                [OwnerUserID],
                [SalesRepUserID],
                [LastRunAt],
                [Notes],
                [GiftMessage],
                [GiftCardSignature]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @StandingOrderNumber,
                @CompanyID,
                CASE WHEN @BillToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@BillToPersonID, NULL) END,
                CASE WHEN @BillToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@BillToOrganizationID, NULL) END,
                CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, NULL) END,
                CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, NULL) END,
                CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, NULL) END,
                CASE WHEN @BillToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressID, NULL) END,
                ISNULL(@IsFreeOrder, 0),
                CASE WHEN @FreeOrderReason_Clear = 1 THEN NULL ELSE ISNULL(@FreeOrderReason, NULL) END,
                CASE WHEN @CustomerPaymentMethodID_Clear = 1 THEN NULL ELSE ISNULL(@CustomerPaymentMethodID, NULL) END,
                CASE WHEN @PaymentTermsTypeID_Clear = 1 THEN NULL ELSE ISNULL(@PaymentTermsTypeID, NULL) END,
                CASE WHEN @MaxEditions_Clear = 1 THEN NULL ELSE ISNULL(@MaxEditions, NULL) END,
                @StartDate,
                CASE WHEN @EndDate_Clear = 1 THEN NULL ELSE ISNULL(@EndDate, NULL) END,
                ISNULL(@Status, 'Active'),
                CASE WHEN @PauseReason_Clear = 1 THEN NULL ELSE ISNULL(@PauseReason, NULL) END,
                CASE WHEN @PauseSource_Clear = 1 THEN NULL ELSE ISNULL(@PauseSource, NULL) END,
                CASE WHEN @PausedAt_Clear = 1 THEN NULL ELSE ISNULL(@PausedAt, NULL) END,
                CASE WHEN @PausedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PausedByUserID, NULL) END,
                CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, NULL) END,
                CASE WHEN @EndReason_Clear = 1 THEN NULL ELSE ISNULL(@EndReason, NULL) END,
                CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, NULL) END,
                CASE WHEN @SalesRepUserID_Clear = 1 THEN NULL ELSE ISNULL(@SalesRepUserID, NULL) END,
                CASE WHEN @LastRunAt_Clear = 1 THEN NULL ELSE ISNULL(@LastRunAt, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, NULL) END,
                CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    DECLARE @__mj_InsertedID UNIQUEIDENTIFIER = (SELECT TOP (1) [ID] FROM @InsertedRow);
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrders] WHERE [ID] = @__mj_InsertedID
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrder] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrder] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrder] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Standing Orders */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrder] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrder] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrder] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Standing Orders */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Orders
-- Item: spUpdateStandingOrder
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR StandingOrder
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateStandingOrder]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrder];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrder]
    @ID uniqueidentifier,
    @StandingOrderNumber nvarchar(40) = NULL,
    @CompanyID uniqueidentifier = NULL,
    @BillToPersonID_Clear bit = 0,
    @BillToPersonID uniqueidentifier = NULL,
    @BillToOrganizationID_Clear bit = 0,
    @BillToOrganizationID uniqueidentifier = NULL,
    @ShipToPersonID_Clear bit = 0,
    @ShipToPersonID uniqueidentifier = NULL,
    @ShipToOrganizationID_Clear bit = 0,
    @ShipToOrganizationID uniqueidentifier = NULL,
    @ShipToAddressID_Clear bit = 0,
    @ShipToAddressID uniqueidentifier = NULL,
    @BillToAddressID_Clear bit = 0,
    @BillToAddressID uniqueidentifier = NULL,
    @IsFreeOrder bit = NULL,
    @FreeOrderReason_Clear bit = 0,
    @FreeOrderReason nvarchar(500) = NULL,
    @CustomerPaymentMethodID_Clear bit = 0,
    @CustomerPaymentMethodID uniqueidentifier = NULL,
    @PaymentTermsTypeID_Clear bit = 0,
    @PaymentTermsTypeID uniqueidentifier = NULL,
    @MaxEditions_Clear bit = 0,
    @MaxEditions int = NULL,
    @StartDate date = NULL,
    @EndDate_Clear bit = 0,
    @EndDate date = NULL,
    @Status nvarchar(20) = NULL,
    @PauseReason_Clear bit = 0,
    @PauseReason nvarchar(500) = NULL,
    @PauseSource_Clear bit = 0,
    @PauseSource nvarchar(20) = NULL,
    @PausedAt_Clear bit = 0,
    @PausedAt datetimeoffset = NULL,
    @PausedByUserID_Clear bit = 0,
    @PausedByUserID uniqueidentifier = NULL,
    @EndedAt_Clear bit = 0,
    @EndedAt datetimeoffset = NULL,
    @EndReason_Clear bit = 0,
    @EndReason nvarchar(500) = NULL,
    @OwnerUserID_Clear bit = 0,
    @OwnerUserID uniqueidentifier = NULL,
    @SalesRepUserID_Clear bit = 0,
    @SalesRepUserID uniqueidentifier = NULL,
    @LastRunAt_Clear bit = 0,
    @LastRunAt datetimeoffset = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @GiftMessage_Clear bit = 0,
    @GiftMessage nvarchar(1000) = NULL,
    @GiftCardSignature_Clear bit = 0,
    @GiftCardSignature nvarchar(250) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[StandingOrder]
    SET
        [StandingOrderNumber] = ISNULL(@StandingOrderNumber, [StandingOrderNumber]),
        [CompanyID] = ISNULL(@CompanyID, [CompanyID]),
        [BillToPersonID] = CASE WHEN @BillToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@BillToPersonID, [BillToPersonID]) END,
        [BillToOrganizationID] = CASE WHEN @BillToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@BillToOrganizationID, [BillToOrganizationID]) END,
        [ShipToPersonID] = CASE WHEN @ShipToPersonID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToPersonID, [ShipToPersonID]) END,
        [ShipToOrganizationID] = CASE WHEN @ShipToOrganizationID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToOrganizationID, [ShipToOrganizationID]) END,
        [ShipToAddressID] = CASE WHEN @ShipToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@ShipToAddressID, [ShipToAddressID]) END,
        [BillToAddressID] = CASE WHEN @BillToAddressID_Clear = 1 THEN NULL ELSE ISNULL(@BillToAddressID, [BillToAddressID]) END,
        [IsFreeOrder] = ISNULL(@IsFreeOrder, [IsFreeOrder]),
        [FreeOrderReason] = CASE WHEN @FreeOrderReason_Clear = 1 THEN NULL ELSE ISNULL(@FreeOrderReason, [FreeOrderReason]) END,
        [CustomerPaymentMethodID] = CASE WHEN @CustomerPaymentMethodID_Clear = 1 THEN NULL ELSE ISNULL(@CustomerPaymentMethodID, [CustomerPaymentMethodID]) END,
        [PaymentTermsTypeID] = CASE WHEN @PaymentTermsTypeID_Clear = 1 THEN NULL ELSE ISNULL(@PaymentTermsTypeID, [PaymentTermsTypeID]) END,
        [MaxEditions] = CASE WHEN @MaxEditions_Clear = 1 THEN NULL ELSE ISNULL(@MaxEditions, [MaxEditions]) END,
        [StartDate] = ISNULL(@StartDate, [StartDate]),
        [EndDate] = CASE WHEN @EndDate_Clear = 1 THEN NULL ELSE ISNULL(@EndDate, [EndDate]) END,
        [Status] = ISNULL(@Status, [Status]),
        [PauseReason] = CASE WHEN @PauseReason_Clear = 1 THEN NULL ELSE ISNULL(@PauseReason, [PauseReason]) END,
        [PauseSource] = CASE WHEN @PauseSource_Clear = 1 THEN NULL ELSE ISNULL(@PauseSource, [PauseSource]) END,
        [PausedAt] = CASE WHEN @PausedAt_Clear = 1 THEN NULL ELSE ISNULL(@PausedAt, [PausedAt]) END,
        [PausedByUserID] = CASE WHEN @PausedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@PausedByUserID, [PausedByUserID]) END,
        [EndedAt] = CASE WHEN @EndedAt_Clear = 1 THEN NULL ELSE ISNULL(@EndedAt, [EndedAt]) END,
        [EndReason] = CASE WHEN @EndReason_Clear = 1 THEN NULL ELSE ISNULL(@EndReason, [EndReason]) END,
        [OwnerUserID] = CASE WHEN @OwnerUserID_Clear = 1 THEN NULL ELSE ISNULL(@OwnerUserID, [OwnerUserID]) END,
        [SalesRepUserID] = CASE WHEN @SalesRepUserID_Clear = 1 THEN NULL ELSE ISNULL(@SalesRepUserID, [SalesRepUserID]) END,
        [LastRunAt] = CASE WHEN @LastRunAt_Clear = 1 THEN NULL ELSE ISNULL(@LastRunAt, [LastRunAt]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [GiftMessage] = CASE WHEN @GiftMessage_Clear = 1 THEN NULL ELSE ISNULL(@GiftMessage, [GiftMessage]) END,
        [GiftCardSignature] = CASE WHEN @GiftCardSignature_Clear = 1 THEN NULL ELSE ISNULL(@GiftCardSignature, [GiftCardSignature]) END,
        [__mj_UpdatedAt] = GETUTCDATE()
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwStandingOrders] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwStandingOrders]
                                    WHERE
                                        [ID] = @ID
                                    
END
GO

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrder] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrder] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrder] TO [cdp_Developer], [cdp_Integration]
GO

------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the StandingOrder table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateStandingOrder]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateStandingOrder];
GO
CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateStandingOrder
ON [${flyway:defaultSchema}].[StandingOrder]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT UPDATE([__mj_UpdatedAt])
    BEGIN
        UPDATE
            [${flyway:defaultSchema}].[StandingOrder]
        SET
            __mj_UpdatedAt = GETUTCDATE()
        FROM
            [${flyway:defaultSchema}].[StandingOrder] AS _organicTable
        INNER JOIN
            INSERTED AS I ON
            _organicTable.[ID] = I.[ID];
    END
END;
GO

/* spUpdate Permissions for MJ_BizApps_Orders: Standing Orders */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrder] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrder] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrder] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Standing Orders */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Standing Orders
-- Item: spDeleteStandingOrder
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR StandingOrder
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteStandingOrder]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrder];
GO

CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrder]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[StandingOrder]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END
GO
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrder] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrder] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrder] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Standing Orders */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrder] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrder] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrder] TO [cdp_Developer], [cdp_Integration];

/* SQL text to sync entity indexes (25 added, 0 updated, 0 removed) */
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'fea68fad-797f-44d8-b67b-874c1f257337', '154DCE03-C019-43B0-B293-1E6D93E303A2', 'IDX_AUTO_MJ_FKEY_OutboundEvent_OrderShipmentID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_OutboundEvent_OrderShipmentID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '169453f3-ccc2-4532-bb2b-5076a8f40961', ei.[ID], '8EB64802-0045-4BF6-8C01-E5E35DB1D2B9', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_OutboundEvent_OrderShipmentID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '08091972-8795-4496-b011-aea66dfb3561', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IDX_AUTO_MJ_FKEY_OrderShipment_LabelFileID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_LabelFileID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '09502044-5715-4155-a846-5d558296bd5c', ei.[ID], 'F50EC604-5FC3-4000-849E-C5194CD7A53F', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_LabelFileID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '2307383a-6bff-450e-b441-8c2dc89bea11', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IDX_AUTO_MJ_FKEY_OrderShipment_PackingSlipFileID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_PackingSlipFileID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5a517069-0852-4c38-9abd-c7583fd13018', ei.[ID], '512153DA-023E-46A5-8EB7-C0AFB39EF7CE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_PackingSlipFileID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '68921623-8cea-4bd4-b3d3-e51edd09cb29', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToAddressID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToAddressID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '74161322-f879-4b8f-9a06-e2ffe03b6b81', ei.[ID], '2CC2DA67-CCDD-41DA-8E02-91A4806EC71C', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToAddressID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '96474a1b-c8df-4cf4-802d-156452f2c331', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToOrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToOrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '5994f509-26f4-4334-99db-556ef6bfa750', ei.[ID], '3BC94464-84B8-4FA7-8A62-77AAD6BE43B2', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToOrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c52fcb95-ea26-4e27-8562-528656700d02', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '56f70693-6e27-4424-8940-dc049c2487da', ei.[ID], 'D2C528E0-A4C5-4295-8BDB-2E378F4A10B3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipment_ShipToPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '04f6d0b6-2a2b-44f2-a86f-976bc99fd1c4', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_FulfilledProductID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_FulfilledProductID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'a9495a48-9a5f-4cc3-83be-4cd7704821a7', ei.[ID], '016CA8FF-5971-46F3-84C4-3EE691BE025B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_FulfilledProductID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'f7d1a465-9292-4858-953a-f166b6fafc54', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_OrderLineID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_OrderLineID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'c3787956-d938-4627-a6aa-c324390db620', ei.[ID], 'AAFBC1DD-3C7A-43B1-8A18-2CBEA2B0C8B4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_OrderLineID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0f047f02-caf2-4983-bf4f-2f2f7045ccbb', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_ResolvedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_ResolvedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7cf480ef-b4ce-4516-9b37-b2475fccbded', ei.[ID], '08B48E97-6020-4762-8FFB-C54918C76AA6', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrderFulfillment_ResolvedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '107c92dc-8d01-4e4b-a4b0-80af638ad7b8', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_BillToAddressID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_BillToAddressID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b8e604ef-67e4-4876-834f-a77d09ce13c8', ei.[ID], '0B4D7EBF-EA65-4A04-82A2-375C31CAA555', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_BillToAddressID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd994829b-44bf-457e-ab76-e9f2e6ed1aed', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_CompanyID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_CompanyID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '7ac0544d-1575-447c-ad58-d5f799e92d90', ei.[ID], 'D63964CC-0586-4025-8EF1-A47DFEFAE9A8', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_CompanyID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'd0a0a41c-2bf8-40ef-9395-4f1eddca796f', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_OwnerUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_OwnerUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '0fab0802-1330-47f1-be25-5bbe91b1d161', ei.[ID], '82102E27-D35F-4DB7-85C0-64537D5FD9B4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_OwnerUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '52029b78-8b8b-454a-b715-1c911f5245cb', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_PausedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_PausedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'e8b2b346-7e68-4483-a9f9-3c88f69df882', ei.[ID], 'AA51B1AE-DD2F-4DC1-8C2D-9DEFD4E9B33E', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_PausedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '44a8ba63-7f1f-4709-9397-5d16c4027537', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_PaymentTermsTypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_PaymentTermsTypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '55657167-55d8-439d-8477-294c654be95d', ei.[ID], '6100A671-7DA0-47BF-8E7F-920BAC8CCFF4', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_PaymentTermsTypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'ac13b5f4-1a10-469d-9673-841900ddd322', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_SalesRepUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_SalesRepUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '8cbcc133-c3b5-4264-8716-038be138b62c', ei.[ID], '36A8D667-9703-4AA8-8224-23C34433437B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_SalesRepUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '8fdc0ca9-0945-497b-ac76-2883c0d343d3', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToAddressID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToAddressID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b6f3a67d-66a9-44c6-9a20-be8071f1c7b3', ei.[ID], '95F550ED-09DF-4F89-856E-E566CD313CC1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToAddressID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5a162f88-85bf-4746-8bff-14c07e102508', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToOrganizationID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToOrganizationID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '802a944d-1033-4329-90f7-3f4ca088d581', ei.[ID], 'E466137C-89D5-45FF-8CF5-91AD2F34AED3', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToOrganizationID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'a135d83a-782e-4048-b700-113914d9cc5a', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToPersonID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToPersonID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '435689c7-f548-4747-b2c5-e292a864c9d0', ei.[ID], '8ABAF68D-A46D-4896-8FBA-4E2BBF307052', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrder_ShipToPersonID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '5b3fb168-52f0-4c1a-ba09-59a8a818179f', 'A27B912A-865A-4A94-8659-47A0A4FAC2DB', 'IDX_AUTO_MJ_FKEY_ShippingProvider_CredentialTypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_ShippingProvider_CredentialTypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '191c2daf-6eaf-4ac4-91d7-ea5d3a733441', ei.[ID], '398AAB3F-AD73-4D8B-8DBD-AF49E5D8EBF0', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A27B912A-865A-4A94-8659-47A0A4FAC2DB' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_ShippingProvider_CredentialTypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '0feb87df-7cd9-4305-8b21-c450c7882eed', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'IDX_AUTO_MJ_FKEY_StandingOrderLine_PausedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrderLine_PausedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'f0fc6cc6-7cc0-4269-b19d-d46719e0d078', ei.[ID], 'C042B320-CEE8-43E2-8C67-1E0F4706098B', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_StandingOrderLine_PausedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'c34ff52f-ee09-4af3-af85-81d3b3cdbc6f', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_CredentialID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_CredentialID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '75af184a-dfa9-4c22-a3f5-b8a76c3eaa82', ei.[ID], 'C43DA495-D2F1-4FD3-8CB6-FE85888E4E52', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_CredentialID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '51b8597e-58ca-4e1c-9242-a56171914bca', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShipFromAddressID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShipFromAddressID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'b8bbaf91-20c3-4c09-9b99-7b0b48e39160', ei.[ID], 'FD811A00-35BD-4675-863B-D0C98FD957AE', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShipFromAddressID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT '89f7efd0-e490-4850-9aa9-30a57382875e', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShippingProviderID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShippingProviderID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '39b8e27e-dd05-4ae8-b6ca-02f52f3e1a14', ei.[ID], '62C09E0B-3207-4F89-85A3-CA62D9EC3DFF', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_ShippingProviderAccount_ShippingProviderID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'db39c667-1581-4b50-85e7-5b0100be4ba2', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_RecordedByUserID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_RecordedByUserID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT 'ecd5dfee-8bf0-41ac-9d46-e8518dbaad3c', ei.[ID], '1003B1C1-3675-49CB-8E93-50E07386D118', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_RecordedByUserID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);
INSERT INTO [${mjSchema}].[EntityIndex] ([ID], [EntityID], [Name], [IndexType], [NativeType], [IsUnique], [IsPrimaryKey], [IsClustered], [FilterDefinition], [HasExpressions], [Source], [Status], [Description]) SELECT 'cf0c2a37-6aaf-4e34-8957-78c8362d6022', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_ShipmentEventTypeID', 'BTree', 'NONCLUSTERED', 0, 0, 0, NULL, 0, 'CodeGen', 'Active', NULL WHERE NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndex] existing WHERE existing.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND existing.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_ShipmentEventTypeID');
INSERT INTO [${mjSchema}].[EntityIndexField] ([ID], [EntityIndexID], [EntityFieldID], [Expression], [Sequence], [Role], [SortDirection]) SELECT '3986c634-08a5-466e-9b37-475eff29b2a6', ei.[ID], '4D3AA77E-4096-493D-8473-4FD501DF75A1', NULL, 1, 'Key', 'ASC' FROM [${mjSchema}].[EntityIndex] ei WHERE ei.[EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND ei.[Name] = 'IDX_AUTO_MJ_FKEY_OrderShipmentEvent_ShipmentEventTypeID' AND ei.[Status] = 'Active' AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityIndexField] existingField WHERE existingField.[EntityIndexID] = ei.[ID] AND existingField.[Sequence] = 1);

/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET IsNameField = 1
               WHERE ID = '5FB43DE9-CF79-4EE7-B748-F6E9B4C955D6'
               AND AutoUpdateIsNameField = 1;

/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET IsNameField = 1
               WHERE ID = 'FDD786DB-4B3F-40E0-9D1E-6408F030A5A9'
               AND AutoUpdateIsNameField = 1;

/* Set categories for 2 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Lines.GiftMessage 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Line Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '45C9A425-AA59-4CF5-9FC1-E37FD2BA30EA';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Lines.GiftCardSignature 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Line Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '41359604-106D-4C14-AF7C-466E74715BEE';

/* Set categories for 2 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Order Lines.GiftMessage 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order Lines',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '1D1050A6-7D8A-4E80-B6D6-6815C610D885';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Order Lines.GiftCardSignature 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order Lines',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C7E88586-EA97-4B74-A2C0-AFF920344C23';

/* Set categories for 4 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.IsFreeOrder 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order Identification',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '437A93B6-B286-4508-A1CD-F3E2D4B4AFED';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.FreeOrderReason 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order Identification',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '47667501-0710-49CB-82B3-3B849E3CE8F1';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.GiftMessage 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order Identification',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '5C4D0595-ED4F-4A89-B958-7CD394113CE7';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Headers.GiftCardSignature 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order Identification',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'CFD05068-768B-4CDF-B9D8-BCAABEA75F49';

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Products.EditionNumber 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Product Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2D4EE534-B32F-4408-8298-7EF2B83931F5';

/* Set categories for 21 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.ID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F60D702E-28C2-492B-83FA-46AA5E95704F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.OrderShipmentID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Event & Shipment Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '9E2D437F-F4F3-41D2-8866-E846B237CCF9';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.ShipmentEventTypeID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Event & Shipment Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '4D3AA77E-4096-493D-8473-4FD501DF75A1';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.EventAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Event & Shipment Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F22BFFD3-3F60-4FFD-85AA-1B6615CED15F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.ReceivedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Event & Shipment Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '62D9D17F-EF27-4974-8401-C76A2C6425F4';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.Source 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Event & Shipment Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '7D5AF92A-7775-4671-8119-F953777E4080';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.CarrierEventKey 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Carrier Tracking Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2A46A94B-D30B-4C60-802E-9C3EEE96F3C9';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.CarrierEventCode 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Carrier Tracking Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2EB16CA8-1B11-463C-87FB-809C60457456';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.CarrierDescription 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Carrier Tracking Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'CAC6DEEF-D0E5-4CC7-898F-23E68ED4C2A5';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.LocationCity 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Scan Location',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '089D8F1C-EEBD-49D0-8FE2-00ED00067B21';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.LocationStateProvince 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Scan Location',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '05E12A22-D664-49C7-8EEC-A9B65DEC6CC0';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.LocationPostalCode 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Scan Location',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '60440E7C-D229-405C-843E-487089F278E4';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.LocationCountry 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Scan Location',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '210D6B95-BE20-4137-87AA-2419610F76D1';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.SignedBy 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Delivery Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '3576A8F0-7502-44EF-8C77-E6A0D0B563EF';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.RawPayloadJSON 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Technical Data',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '8F1041FB-66E2-4859-834E-72AA1A86F4E5';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.RecordedByUserID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Delivery Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '1003B1C1-3675-49CB-8E93-50E07386D118';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.__mj_CreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '50C0B37C-9EC9-4AD0-89C5-097D9D661C1C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.__mj_UpdatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FB882EFC-E699-42F2-8BE9-226BE9C7FEAA';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.OrderShipment 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Event & Shipment Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '8C317815-3DA0-4C41-8465-E50DE9DCC58B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.ShipmentEventType 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Event & Shipment Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C0DD0EDE-F34D-418E-8CE7-A140C6265727';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipment Events.RecordedByUser 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Delivery Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '434598BB-6FD3-4C3B-8148-C68E8696B4B1';

/* Set entity icon to fa fa-shipping-fast */

               UPDATE [${mjSchema}].[Entity]
               SET [Icon] = 'fa fa-shipping-fast', [__mj_UpdatedAt] = GETUTCDATE()
               WHERE [ID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F';

/* Insert FieldCategoryInfo setting for entity */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND [Name] = 'FieldCategoryInfo'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('97b74e8a-9b20-5645-a334-668e56ec0e3d', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'FieldCategoryInfo', '{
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
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Insert FieldCategoryIcons setting (legacy) */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F' AND [Name] = 'FieldCategoryIcons'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('6a06db40-3a02-5991-bd0e-bf3e30461c5a', 'E1D837AF-1AF3-4DB6-8FB4-A150D98DC72F', 'FieldCategoryIcons', '{
  "Carrier Tracking Information": "fa fa-truck",
  "Delivery Details": "fa fa-user-check",
  "Event & Shipment Details": "fa fa-shipping-fast",
  "Scan Location": "fa fa-map-marker-alt",
  "System Metadata": "fa fa-cog",
  "Technical Data": "fa fa-code"
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = 'F7A75E3E-A639-40B6-8079-778D86D9BF0D'
               AND AutoUpdateDefaultInView = 1;

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = '17B5B810-9668-4DF5-8A3F-5A8F45684F09'
               AND AutoUpdateDefaultInView = 1;

/* Set categories for 24 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '5C427828-1E53-4896-832A-48A0F717F6E5';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ShippingProviderID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Account Configuration',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '62C09E0B-3207-4F89-85A3-CA62D9EC3DFF';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.CompanyID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Account Configuration',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'B61B8E10-CB1E-4ECB-84C2-609B5C1A78BC';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Name 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Account Configuration',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'ED847347-30DF-4068-89E3-E3B649EC69CD';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.CredentialID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Security and Credentials',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C43DA495-D2F1-4FD3-8CB6-FE85888E4E52';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.CarrierAccountNumber 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Account Configuration',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'CE5A961B-9E0B-49DF-8B6C-0E8E4555E5D7';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.IsLiveMode 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Account Configuration',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '64E7DE3E-2E6D-4CAA-8191-5E1AD3D55407';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Status 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Account Configuration',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F08CB325-97E8-4C7D-8E15-901135BEDC6B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Priority 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Routing and Throttling',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '881BD189-D661-40E9-893D-9E80EA26F11B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.StartsAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Routing and Throttling',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '769F5E5A-8F71-4D37-8968-AE6A88D9E41D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.EndsAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Routing and Throttling',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '45BD5336-C94A-4AA9-8E13-DFF1BB03FCA8';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.IsDefault 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Routing and Throttling',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '49FB5B7C-CC2A-4C30-80FB-6596FA30E216';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.WeeklyLabelLimit 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Routing and Throttling',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'DB992EBB-9DD1-44CD-8804-EC55C48A4359';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ShipFromAddressID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Preferences',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FD811A00-35BD-4675-863B-D0C98FD957AE';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.DefaultServiceLevel 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Preferences',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '662D665A-4F94-4C20-882C-CDABC38531B7';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.LabelFormat 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Preferences',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FF564E77-8608-4D61-8965-EE37E1368D24';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ConfigJSON 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Preferences',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '0EC4E764-9E17-4853-8CA9-F659BB9DD961';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Comments 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Preferences',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '92E3542E-8AB8-4D73-8107-379268676228';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.__mj_CreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F5651DFC-DC03-4DA2-8552-872DEA2E0D66';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.__mj_UpdatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '9B2CBD7A-B131-4FD8-8BA9-9BDC796577CF';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ShippingProvider 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Account Configuration',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F7A75E3E-A639-40B6-8079-778D86D9BF0D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Company 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Account Configuration',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '17B5B810-9668-4DF5-8A3F-5A8F45684F09';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.Credential 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Security and Credentials',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'AB34AD27-3CF2-4AB1-838D-B4E6D122DFA3';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Shipping Provider Accounts.ShipFromAddress 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Preferences',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A52E53BE-2405-4A35-8E07-86417F309BEB';

/* Set entity icon to fa fa-truck */

               UPDATE [${mjSchema}].[Entity]
               SET [Icon] = 'fa fa-truck', [__mj_UpdatedAt] = GETUTCDATE()
               WHERE [ID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729';

/* Set categories for 49 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FCEC901A-B430-49A0-8904-4A658D8A101A';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.OrderHeaderID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order and Provider Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '375A97D3-76AE-4C32-8966-F1B03469D576';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShippingProviderAccountID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order and Provider Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A40E74D7-0EBE-4AED-889A-D2F76338BC37';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CarrierCode 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order and Provider Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '392310A3-1BD2-456A-8F61-2C761E33F062';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.PackageSequence 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order and Provider Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FBB47AFB-A7E3-4FA2-8171-C9EE1F7CA9ED';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ServiceLevel 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order and Provider Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FB797D2D-198E-4BE7-8B5B-BF680D2EFF0D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.Status 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '99D33A32-40D7-44A5-8D70-073483B0F0B2';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.IdempotencyKey 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '705E46AB-D0F6-4362-83B9-6735D5DBB63F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelAttempt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '71353FCD-0249-4609-8144-57101A667D69';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.TrackingNumber 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '10B984B1-D3C8-43FC-856C-5352369EE555';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.MasterTrackingNumber 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'D55A4DF7-80BC-47FE-8B58-EBFA5AFB253B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CarrierShipmentRef 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'D4ACEF1F-8521-406A-81F0-DD5DF851712B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelFormat 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Documents and Labels',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'DB2CCB5E-5DFE-41B3-80C0-9BF8027EA2B2';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelURL 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Documents and Labels',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '88DC9083-F1AD-4A48-89B5-66AEBB622DB5';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelFileID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Documents and Labels',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F50EC604-5FC3-4000-849E-C5194CD7A53F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.PackingSlipFileID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Documents and Labels',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '512153DA-023E-46A5-8EB7-C0AFB39EF7CE';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.WeightValue 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Package and Pricing',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FF260E3D-BEA5-40FC-894F-9083CE9F5D79';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.WeightUnit 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Package and Pricing',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '368110A2-3847-4589-81C7-C69E39C03B03';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.DimensionsJSON 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Package and Pricing',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FC573A4E-CA04-442C-8EF6-6FC38577BC3B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CarrierChargeAmount 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Package and Pricing',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '436514EA-56C8-4C68-8000-78C044C0D212';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToAddressID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Destination Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2CC2DA67-CCDD-41DA-8E02-91A4806EC71C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToAddressSnapshot 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Destination Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'B060F3FF-8678-4C7D-8C46-5A6941A5DA24';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToPersonID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Destination Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'D2C528E0-A4C5-4295-8BDB-2E378F4A10B3';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToOrganizationID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Destination Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '3BC94464-84B8-4FA7-8A62-77AAD6BE43B2';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelCreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '7E5DA9F4-2E27-4AEE-8B0E-1E2C74B45239';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CarrierAcceptedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2A79087A-0F21-4856-82DC-08B791E2ED68';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShippedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'AE9659C7-EE24-4C22-846D-9862F28F1028';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.EstimatedDeliveryAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '43F5320E-3D9D-428A-83AB-A8DD3DAC3430';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.DeliveredAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '246CFCBE-1EF9-4C62-8608-91E63665571A';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.SignedBy 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '453B8076-60F7-413D-8381-BA04F31886E9';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CancelledAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '8E17EC0B-4D4A-4AAD-8F00-BD90FCCE9751';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.CancelReason 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Diagnostics',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '5A16DAE5-5270-4402-8CD0-6B682DC6F641';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.Attempts 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Diagnostics',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '16CBF78C-672D-48DE-8EA9-4D1EDDEBF774';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.NextAttemptAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '1052BBDC-DA40-44A7-8411-748CEDFCE74B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LeaseUntil 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Diagnostics',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2B53F77B-9900-4A43-85D1-28C16EFF776C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LastAttemptAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '47593615-988F-4F6C-8FBE-12AD14C5FA79';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LastErrorCode 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Diagnostics',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'B931D047-5038-4128-8B2C-8FB053AB218F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LastError 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Diagnostics',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '528022A4-7AF0-447D-83B8-05F8ACE745C3';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LastTrackedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Dates and Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '446FD0E0-BED5-4766-8648-AF2E7F63504C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.Notes 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Tracking and Diagnostics',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '43D1326E-19BA-4FDC-83EE-AD6A9FE88531';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.__mj_CreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '9662621A-1357-456B-8657-408BA0F1FFA2';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.__mj_UpdatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '40BBB63D-6670-48F5-8835-D10FAF19DCB0';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.OrderHeader 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order and Provider Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FB834B07-D302-4CD1-8996-D573DCE62AEE';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShippingProviderAccount 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order and Provider Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2DAF0542-722A-4320-84B6-C5061119902D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.LabelFile 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Documents and Labels',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '35DA1F83-FA50-4D33-879C-7BC8AE3025B5';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.PackingSlipFile 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Documents and Labels',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '7B4FD031-A40D-44C7-8E36-4E6EBBC501D6';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToAddress 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Destination Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '15D72A4F-2D3C-49ED-8A95-C1DF6B400DEE';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToPerson 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Destination Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '70753EA7-4CA6-4DE6-886B-1C8D8E0A6111';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Shipments.ShipToOrganization 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Destination Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2D541031-AE76-4426-876E-72DB58ED2680';

/* Insert FieldCategoryInfo setting for entity */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [Name] = 'FieldCategoryInfo'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('56ae71a8-6362-579e-a281-7f3b3aa8157e', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'FieldCategoryInfo', '{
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
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Insert FieldCategoryIcons setting (legacy) */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [Name] = 'FieldCategoryIcons'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('396db358-6dac-5436-b3f8-797ed2094241', 'C77B0926-26A9-4452-8ED4-D72F96A66729', 'FieldCategoryIcons', '{
  "Account Configuration": "fa fa-sliders-h",
  "Routing and Throttling": "fa fa-tachometer-alt",
  "Security and Credentials": "fa fa-shield-alt",
  "Shipping Preferences": "fa fa-box",
  "System Metadata": "fa fa-cog"
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Set entity icon to fa fa-shipping-fast */

               UPDATE [${mjSchema}].[Entity]
               SET [Icon] = 'fa fa-shipping-fast', [__mj_UpdatedAt] = GETUTCDATE()
               WHERE [ID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3';

/* Insert FieldCategoryInfo setting for entity */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [Name] = 'FieldCategoryInfo'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('8db2eccc-4d63-577c-b756-f539dc6fefe9', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'FieldCategoryInfo', '{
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
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Insert FieldCategoryIcons setting (legacy) */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [Name] = 'FieldCategoryIcons'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('79671ae1-7a08-58f5-bc4b-d7d0d6237630', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3', 'FieldCategoryIcons', '{
  "Dates and Timeline": "fa fa-calendar-alt",
  "Destination Information": "fa fa-map-marker-alt",
  "Documents and Labels": "fa fa-file-invoice",
  "Order and Provider Details": "fa fa-box",
  "Package and Pricing": "fa fa-weight-hanging",
  "Tracking and Diagnostics": "fa fa-exclamation-triangle",
  "Tracking and Lifecycle": "fa fa-shipping-fast"
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = 'F1D31EB9-E1B2-4EC2-86E0-C590DF57C3CF'
               AND AutoUpdateDefaultInView = 1;

/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = '1F3EDC99-8B94-4B77-832B-804D8D8CDA2A'
               AND AutoUpdateDefaultInView = 1;

/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = 'F9A595EF-C57E-4BE4-8793-1964AFAA7612'
               AND AutoUpdateDefaultInView = 1;

/* Set categories for 43 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '940A8F53-FF25-4DB1-8A8E-85DFCCA24E7D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.StandingOrderNumber 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Standing Order Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'D7C380FE-746F-4B30-84A2-D4102191F067';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.CompanyID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Relationships',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'D63964CC-0586-4025-8EF1-A47DFEFAE9A8';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.Company 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Relationships',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F1D31EB9-E1B2-4EC2-86E0-C590DF57C3CF';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToPersonID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Billing Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '6EB4695B-666A-4929-8848-78768B1E5DC7';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToPerson 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Billing Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '49A7A1FF-E30E-49B3-8111-063C2507111D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToOrganizationID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Billing Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '704E4E8C-C89A-4A24-802B-98F916DAF29D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToOrganization 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Billing Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C32BDAA5-5FAB-4706-8BCB-20C97A4F2050';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToAddressID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Billing Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '0B4D7EBF-EA65-4A04-82A2-375C31CAA555';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.BillToAddress 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Billing Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C0B76B87-E603-47EB-8DEE-CA272135748C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToPersonID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '8ABAF68D-A46D-4896-8FBA-4E2BBF307052';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToPerson 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '3B99E96E-F01B-4973-82F6-BDA8AC028F8C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToOrganizationID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'E466137C-89D5-45FF-8CF5-91AD2F34AED3';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToOrganization 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '728D84E8-AA85-42A0-8252-4E4F571348B8';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToAddressID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '95F550ED-09DF-4F89-856E-E566CD313CC1';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.ShipToAddress 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Shipping Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '5515C2E1-AA50-404F-8CA2-EBA603B90556';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.IsFreeOrder 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Payment and Terms',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '3DE15676-E07A-42BF-8152-DC1E5176A45E';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.FreeOrderReason 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Payment and Terms',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '3390A6A0-3C23-4FB3-882E-E5B01B0EC98F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.CustomerPaymentMethodID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Payment and Terms',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'DA28A7EE-C1C1-4B7D-86AB-F358B889E31D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.CustomerPaymentMethod 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Payment and Terms',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '6855CE46-C2CA-4032-8FE4-1C761CDFD271';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PaymentTermsTypeID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Payment and Terms',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '6100A671-7DA0-47BF-8E7F-920BAC8CCFF4';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PaymentTermsType 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Payment and Terms',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A82DEA39-BAD1-4D97-8041-867A92476307';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.MaxEditions 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Standing Order Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '67FBD89D-70A4-4613-8F18-26760A86759B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.StartDate 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '91E3A4C1-0B60-4075-81A1-33D43472B88B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.EndDate 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '8C73CF84-6527-4570-85B7-0B24914A1E11';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.Status 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '7EC370E1-8129-4EC5-8660-FC2C161A7C6F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PauseReason 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '7F69D380-166B-48A4-8643-C38E7F6D0D25';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PauseSource 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FD097C01-299D-42D3-8574-316A04A297DD';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PausedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'E1A14BC1-9984-4B76-8B70-6FB56DC91DE0';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PausedByUserID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'AA51B1AE-DD2F-4DC1-8C2D-9DEFD4E9B33E';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.PausedByUser 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '9B09EC00-2683-4958-86AE-81644780A7CA';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.EndedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '06F2E27A-2F8B-4C65-89F8-84750EAC00A4';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.EndReason 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '1194BBE0-3C79-442C-8821-D542DB3328D2';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.LastRunAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule and Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '07BAF2AA-71DF-4FA5-8B16-BEAC54FE3595';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.OwnerUserID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Ownership and Notes',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '82102E27-D35F-4DB7-85C0-64537D5FD9B4';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.OwnerUser 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Ownership and Notes',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '0CF7A76B-7473-4714-86F2-8F2959A2A277';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.SalesRepUserID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Ownership and Notes',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '36A8D667-9703-4AA8-8224-23C34433437B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.SalesRepUser 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Ownership and Notes',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '58B782CA-D8A9-4E07-8B31-7EFFA3628D04';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.Notes 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Ownership and Notes',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F4964859-31AB-4527-804A-AB30F0B7FCA5';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.GiftMessage 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Gifting Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '0A876EC6-AB31-4955-9222-23710DBB3833';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.GiftCardSignature 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Gifting Information',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '04ABDD10-80E3-4611-9661-8F9E5903D595';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.__mj_CreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'DB621F6A-E0F2-4C34-8263-30FF3D27BCEA';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Orders.__mj_UpdatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A958F10D-7E50-40EE-8961-3C4F19238885';

/* Set entity icon to fa fa-redo */

               UPDATE [${mjSchema}].[Entity]
               SET [Icon] = 'fa fa-redo', [__mj_UpdatedAt] = GETUTCDATE()
               WHERE [ID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658';

/* Insert FieldCategoryInfo setting for entity */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [Name] = 'FieldCategoryInfo'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('cf8b401b-1bb8-5ff9-9bb1-c79c44a299a8', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'FieldCategoryInfo', '{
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
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Insert FieldCategoryIcons setting (legacy) */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [Name] = 'FieldCategoryIcons'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('a80ad470-b135-5599-a4c6-d9339d9e4633', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658', 'FieldCategoryIcons', '{
  "Billing Information": "fa fa-file-invoice",
  "Gifting Information": "fa fa-gift",
  "Ownership and Notes": "fa fa-user-tie",
  "Payment and Terms": "fa fa-credit-card",
  "Relationships": "fa fa-building",
  "Schedule and Lifecycle": "fa fa-calendar-alt",
  "Shipping Information": "fa fa-truck",
  "Standing Order Details": "fa fa-redo"
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Set categories for 25 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.ID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '7F78C314-EC4D-4246-8A0A-D1F32C319448';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.StandingOrderID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Standing Order Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A759852D-AC76-4557-8B68-EAAF7613F98B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.LineNumber 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Standing Order Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '75CC7E57-BA15-4607-8C0A-BCF33398DAE8';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.StandingOrder 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Standing Order Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '199E6E81-3334-479B-8BF4-4676745EC186';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.TrackedProductID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Product & Edition Settings',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '6296E937-12FD-4138-87DA-9051268F61B3';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.IncludeCurrentEdition 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Product & Edition Settings',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'E950D258-3FAA-42EE-8CC5-1DF6A78F8DC9';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.TrackedProduct 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Product & Edition Settings',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '1F3EDC99-8B94-4B77-832B-804D8D8CDA2A';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.Quantity 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Quantity & Pricing Limits',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'E3F08D1A-0C13-4EB9-81FA-23168AAD795B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.MinQuantity 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Quantity & Pricing Limits',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '6062CB19-32F3-4C49-8A32-DE48D3667288';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.MaxQuantity 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Quantity & Pricing Limits',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F50B7E34-5107-46B0-87C8-0FE620D9812F';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.MaxUnitPrice 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Quantity & Pricing Limits',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '04416851-A4A2-4DCB-80FC-B76491E085B6';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.Status 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Status & Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '5A4CE57B-E97C-4FA0-8237-F8B0F44F836D';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PauseReason 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Status & Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FC0017A7-D893-46F4-817D-628E72C5F3DD';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PauseSource 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Status & Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '3828C901-A4C9-419B-871D-ACFB9ABB1EB0';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PausedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Status & Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '0C3DEF88-A6A8-4DC1-829C-0E159B92C3C9';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PausedByUserID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Status & Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C042B320-CEE8-43E2-8C67-1E0F4706098B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.PausedByUser 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Status & Lifecycle',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '695D1D91-5C81-467D-85C7-73B5B94826CC';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.StartDate 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule & Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '930668D2-9B62-4CF9-8D11-FEE519A2EDC0';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.EndDate 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule & Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '63BC7A9F-A601-49E6-8BAA-0FF287FE7036';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.MaxEditions 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Schedule & Timeline',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '735913D0-9EC2-4765-8CC6-915F8FA32A26';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.Notes 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Notes & Messaging',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '565E2E8F-23A3-4FD0-85A5-5A88B2993DEE';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.GiftMessage 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Notes & Messaging',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C0F0BF56-A511-4E9D-97A9-61EB14F315F7';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.GiftCardSignature 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Notes & Messaging',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'AFD35452-845E-42E8-BC5F-519FB30AB9EB';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.__mj_CreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A4DA9FF9-1E8B-4950-810C-DFCE679594F8';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Lines.__mj_UpdatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C504C93E-5269-413F-8319-06EA871D6DDD';

/* Set entity icon to fa fa-list-ol */

               UPDATE [${mjSchema}].[Entity]
               SET [Icon] = 'fa fa-list-ol', [__mj_UpdatedAt] = GETUTCDATE()
               WHERE [ID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52';

/* Insert FieldCategoryInfo setting for entity */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [Name] = 'FieldCategoryInfo'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('eee71ced-8023-5373-bb41-e369430a8b20', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'FieldCategoryInfo', '{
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
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Insert FieldCategoryIcons setting (legacy) */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [Name] = 'FieldCategoryIcons'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('79ac17a1-9e85-59ba-8a1d-789f891f165c', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52', 'FieldCategoryIcons', '{
  "Notes & Messaging": "fa fa-comment",
  "Product & Edition Settings": "fa fa-box",
  "Quantity & Pricing Limits": "fa fa-dollar-sign",
  "Schedule & Timeline": "fa fa-calendar",
  "Standing Order Details": "fa fa-file-invoice",
  "Status & Lifecycle": "fa fa-flag",
  "System Metadata": "fa fa-cog"
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Set categories for 21 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'DCE908E2-1254-4B7B-8A92-591EDFF0C152';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.StandingOrderLineID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'D6E4C70F-A0FF-443F-8A2D-F0408DF830E1';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.FulfilledProductID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '016CA8FF-5971-46F3-84C4-3EE691BE025B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.EditionNumber 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '866E78E6-82DD-4574-8E48-4DD848B28641';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.Status 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '0F2A1572-06BD-412B-8E7C-C3D655027AC7';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.HoldReason 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FBB23172-955A-4538-810E-EBB9BFB9AB00';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.SkipReason 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '53E8EA53-4038-46BE-8539-57465003B8A0';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.Quantity 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'CC5C8264-5BCC-493F-8AA3-04F5722DAC75';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.UnitPrice 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '2CCF4861-5D00-4FA8-80B9-FCE026ADD645';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.FulfilledProduct 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Fulfillment Decisions',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F9A595EF-C57E-4BE4-8793-1964AFAA7612';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.OrderHeaderID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order References',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F9AF7CB4-3D82-4EE4-8396-33450FC68C73';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.OrderLineID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order References',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'AAFBC1DD-3C7A-43B1-8A18-2CBEA2B0C8B4';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.OrderHeader 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order References',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '8F741F7A-C279-4838-898A-3F8FD4B3F86C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.RunAsOfDate 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Timeline and Resolution',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FBD62DFC-FD70-4DB5-8084-DC41E33E7146';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ProcessedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Timeline and Resolution',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '83973A47-8D8E-4526-83C3-25E61E32D75E';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ResolvedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Timeline and Resolution',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '406044FB-5BAF-4FDC-888A-13249476E222';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ResolvedByUserID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Timeline and Resolution',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '08B48E97-6020-4762-8FFB-C54918C76AA6';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.ResolvedByUser 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Timeline and Resolution',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'C2B3AE21-BBEF-48E1-85E1-FC562D394842';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.Notes 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Timeline and Resolution',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'FEE9ADB6-40C0-49EC-8DC5-27DBD21110D7';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.__mj_CreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'E8D92297-4924-48D7-8E09-9BEEB3063DB0';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Standing Order Fulfillments.__mj_UpdatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '85CA008B-F1AB-4800-8268-2FB1707675EE';

/* Set entity icon to fa fa-tasks */

               UPDATE [${mjSchema}].[Entity]
               SET [Icon] = 'fa fa-tasks', [__mj_UpdatedAt] = GETUTCDATE()
               WHERE [ID] = '7D063663-B23F-451F-8665-8B6C73E7DD56';

/* Insert FieldCategoryInfo setting for entity */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [Name] = 'FieldCategoryInfo'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('c4d57ede-0d11-50b2-9dc4-bcf582acd567', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'FieldCategoryInfo', '{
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
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Insert FieldCategoryIcons setting (legacy) */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [Name] = 'FieldCategoryIcons'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('0e46af69-456e-59ea-b2fa-4c119749dfc4', '7D063663-B23F-451F-8665-8B6C73E7DD56', 'FieldCategoryIcons', '{
  "Fulfillment Decisions": "fa fa-check-circle",
  "Order References": "fa fa-file-invoice",
  "System Metadata": "fa fa-cog",
  "Timeline and Resolution": "fa fa-clock"
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Refresh custom base views for modified entities so schema changes are picked up */
EXEC sp_refreshview '${flyway:defaultSchema}.vwOrderHeadersGenerated';
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderHeaders]', 'V') IS NOT NULL
BEGIN
    EXEC sp_executesql N'EXEC sp_refreshview ''${flyway:defaultSchema}.vwOrderHeaders'';';
END;

/* Generated Validation Functions for MJ_BizApps_Orders: Order Headers */
-- CHECK constraint for MJ_BizApps_Orders: Order Headers @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B' AND [Name] = 'ValidateFreeOrderReasonRequiredWhenIsFreeOrder'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('4b88303d-d518-4678-9fd4-ef9f41a97b4c', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([IsFreeOrder]=(0) OR [FreeOrderReason] IS NOT NULL AND len(ltrim(rtrim([FreeOrderReason])))>(0))', 'public ValidateFreeOrderReasonRequiredWhenIsFreeOrder(result: ValidationResult) {
	if (this.IsFreeOrder && (this.FreeOrderReason == null || this.FreeOrderReason.trim().length === 0)) {
		result.Errors.push(new ValidationErrorInfo(
			"FreeOrderReason",
			"A reason must be provided when the order is marked as a free order.",
			this.FreeOrderReason,
			ValidationErrorType.Failure
		));
	}
}', 'Free orders must include a non-empty reason explaining why the order is free', 'ValidateFreeOrderReasonRequiredWhenIsFreeOrder', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'FC529BC8-FF09-44A9-B454-26EAFDAC791B')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Order Shipment Events */
-- CHECK constraint for MJ_BizApps_Orders: Order Shipment Events: Field: RawPayloadJSON was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '8F1041FB-66E2-4859-834E-72AA1A86F4E5'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('c3d30751-2acd-4902-8bd5-6a6fbffe257a', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([RawPayloadJSON] IS NULL OR isjson([RawPayloadJSON])=(1))', 'public ValidateRawPayloadJSONFormat(result: ValidationResult) {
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
}', 'Raw payload data, when provided, must be valid JSON', 'ValidateRawPayloadJSONFormat', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '8F1041FB-66E2-4859-834E-72AA1A86F4E5')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Order Shipment Lines */
-- CHECK constraint for MJ_BizApps_Orders: Order Shipment Lines: Field: Quantity was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '283A2F33-28A9-4AA1-8DD5-5444FA3E488C'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('a2291552-1d21-4258-9f9b-abd7696d8989', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Quantity]>(0))', 'public ValidateQuantityGreaterThanZero(result: ValidationResult) {
	if (this.Quantity <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"Quantity",
			"Quantity must be greater than zero.",
			this.Quantity,
			ValidationErrorType.Failure
		));
	}
}', 'Quantity must be greater than zero', 'ValidateQuantityGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '283A2F33-28A9-4AA1-8DD5-5444FA3E488C')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Order Shipments */
-- CHECK constraint for MJ_BizApps_Orders: Order Shipments: Field: DimensionsJSON was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'FC573A4E-CA04-442C-8EF6-6FC38577BC3B'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('dea363ed-af0d-409e-a18b-571592c336d1', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([DimensionsJSON] IS NULL OR isjson([DimensionsJSON])=(1))', 'public ValidateDimensionsJSONIsValidJSON(result: ValidationResult) {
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
}', 'DimensionsJSON, when provided, must be valid JSON', 'ValidateDimensionsJSONIsValidJSON', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'FC573A4E-CA04-442C-8EF6-6FC38577BC3B')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Order Shipments: Field: ShipToAddressSnapshot was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'B060F3FF-8678-4C7D-8C46-5A6941A5DA24'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('4da8f6de-9a0a-49ec-a02c-0a5f10bcda16', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '(isjson([ShipToAddressSnapshot])=(1))', 'public ValidateShipToAddressSnapshotIsJson(result: ValidationResult) {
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
}', 'The shipping address snapshot must be formatted as valid JSON to ensure address data can be properly parsed.', 'ValidateShipToAddressSnapshotIsJson', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'B060F3FF-8678-4C7D-8C46-5A6941A5DA24')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Order Shipments @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [Name] = 'ValidateAttemptsAndLabelAttemptNonNegative'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('62538bc0-e2cb-42ca-993c-fc4799d999c0', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Attempts]>=(0) AND [LabelAttempt]>=(0))', 'public ValidateAttemptsAndLabelAttemptNonNegative(result: ValidationResult) {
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
}', 'Attempts and label attempt counts must be zero or greater', 'ValidateAttemptsAndLabelAttemptNonNegative', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Order Shipments @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [Name] = 'ValidateDeliveredAtWhenStatusIsDelivered'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('836fcf2a-aa7c-40b8-8bbc-d4ce806a631b', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Status]<>''Delivered'' OR [DeliveredAt] IS NOT NULL)', 'public ValidateDeliveredAtWhenStatusIsDelivered(result: ValidationResult) {
	if (this.Status === ''Delivered'' && this.DeliveredAt == null) {
		result.Errors.push(new ValidationErrorInfo(
			"DeliveredAt",
			"Delivery timestamp is required when status is Delivered.",
			this.DeliveredAt,
			ValidationErrorType.Failure
		));
	}
}', 'When a shipment''s status is Delivered, a delivery timestamp must be recorded.', 'ValidateDeliveredAtWhenStatusIsDelivered', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Order Shipments @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3' AND [Name] = 'ValidateTrackingNumberRequiredForStatus'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('218e7f36-c988-4f84-98a3-174b8bfff309', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Status]=''CancelRequested'' OR [Status]=''Cancelled'' OR [Status]=''LabelFailed'' OR [Status]=''LabelRequested'' OR [Status]=''Pending'' OR [TrackingNumber] IS NOT NULL)', 'public ValidateTrackingNumberRequiredForStatus(result: ValidationResult) {
	const allowedStatusesWithoutTracking = ["CancelRequested", "Cancelled", "LabelFailed", "LabelRequested", "Pending"];
	if (!allowedStatusesWithoutTracking.includes(this.Status) && this.TrackingNumber == null) {
		result.Errors.push(new ValidationErrorInfo(
			"TrackingNumber",
			"Tracking number is required unless the shipment status is Pending, LabelRequested, LabelFailed, CancelRequested, or Cancelled.",
			this.TrackingNumber,
			ValidationErrorType.Failure
		));
	}
}', 'A tracking number is required for all shipments unless the status is Pending, LabelRequested, LabelFailed, CancelRequested, or Cancelled.', 'ValidateTrackingNumberRequiredForStatus', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '40557C86-4CEF-4635-8DD1-ECE9B9DA36C3')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Outbound Events */
-- CHECK constraint for MJ_BizApps_Orders: Outbound Events @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND [Name] = 'ValidateEventTypeAndRequiredReferences'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('6781cb36-757c-4432-b09a-3563f9ab473d', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([EventType]=''OrderConfirmed'' AND [OrderHeaderID] IS NOT NULL OR [EventType]=''GrantStatusChanged'' AND [EntitlementGrantID] IS NOT NULL OR [EventType]=''ShipmentStatusChanged'' AND [OrderShipmentID] IS NOT NULL AND [OrderHeaderID] IS NOT NULL)', 'public ValidateEventTypeAndRequiredReferences(result: ValidationResult) {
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
}', 'Events must have a valid event type and the required associated records: OrderConfirmed events require an order header, GrantStatusChanged events require an entitlement grant, and ShipmentStatusChanged events require both an order shipment and an order header.', 'ValidateEventTypeAndRequiredReferences', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '154DCE03-C019-43B0-B293-1E6D93E303A2')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Products */
-- CHECK constraint for MJ_BizApps_Orders: Products: Field: EditionNumber was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '45872510-638D-4BD5-89AD-2EAE5BFF5905'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('077357a1-3770-4541-a8fe-27985668e85c', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([EditionNumber] IS NULL OR [EditionNumber]>(0))', 'public ValidateEditionNumberPositive(result: ValidationResult) {
	if (this.EditionNumber != null && this.EditionNumber <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"EditionNumber",
			"Edition number must be greater than 0.",
			this.EditionNumber,
			ValidationErrorType.Failure
		));
	}
}', 'Edition number must be greater than 0 when provided', 'ValidateEditionNumberPositive', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '45872510-638D-4BD5-89AD-2EAE5BFF5905')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Shipping Provider Accounts */
-- CHECK constraint for MJ_BizApps_Orders: Shipping Provider Accounts: Field: ConfigJSON was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '0EC4E764-9E17-4853-8CA9-F659BB9DD961'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('c14ecfc2-5887-4ec3-b406-21aa149b96fd', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([ConfigJSON] IS NULL OR isjson([ConfigJSON])=(1))', 'public ValidateConfigJSONIsValidJSON(result: ValidationResult) {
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
}', 'Configuration JSON must be valid JSON format when provided', 'ValidateConfigJSONIsValidJSON', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '0EC4E764-9E17-4853-8CA9-F659BB9DD961')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Shipping Provider Accounts: Field: WeeklyLabelLimit was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'DB992EBB-9DD1-44CD-8804-EC55C48A4359'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('41978099-9821-416b-bdc9-9c4692ad8c05', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([WeeklyLabelLimit] IS NULL OR [WeeklyLabelLimit]>=(0))', 'public ValidateWeeklyLabelLimitNonNegative(result: ValidationResult) {
	if (this.WeeklyLabelLimit != null && this.WeeklyLabelLimit < 0) {
		result.Errors.push(new ValidationErrorInfo(
			"WeeklyLabelLimit",
			"Weekly label limit must be 0 or greater.",
			this.WeeklyLabelLimit,
			ValidationErrorType.Failure
		));
	}
}', 'Weekly label limit must be zero or greater when specified', 'ValidateWeeklyLabelLimitNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'DB992EBB-9DD1-44CD-8804-EC55C48A4359')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Shipping Provider Accounts @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [Name] = 'ValidateDefaultStatusIsActive'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('1cd00a17-5997-40cb-af8e-ee4166de9303', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([IsDefault]=(0) OR [Status]=''Active'')', 'public ValidateDefaultStatusIsActive(result: ValidationResult) {
	if (this.IsDefault && this.Status !== "Active") {
		result.Errors.push(new ValidationErrorInfo(
			"Status",
			"A default shipping configuration must have an Active status.",
			this.Status,
			ValidationErrorType.Failure
		));
	}
}', 'A default shipping configuration must have an Active status.', 'ValidateDefaultStatusIsActive', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'C77B0926-26A9-4452-8ED4-D72F96A66729')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Shipping Provider Accounts @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'C77B0926-26A9-4452-8ED4-D72F96A66729' AND [Name] = 'ValidateEndsAtAfterStartsAt'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('21cf0601-f883-486d-9118-8146a474d815', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([EndsAt] IS NULL OR [StartsAt] IS NULL OR [EndsAt]>[StartsAt])', 'public ValidateEndsAtAfterStartsAt(result: ValidationResult) {
	if (this.EndsAt != null && this.StartsAt != null && this.EndsAt <= this.StartsAt) {
		result.Errors.push(new ValidationErrorInfo(
			"EndsAt",
			"End date must be after start date.",
			this.EndsAt,
			ValidationErrorType.Failure
		));
	}
}', 'End date must be after start date when both dates are specified', 'ValidateEndsAtAfterStartsAt', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'C77B0926-26A9-4452-8ED4-D72F96A66729')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Standing Order Fulfillments */
-- CHECK constraint for MJ_BizApps_Orders: Standing Order Fulfillments: Field: Quantity was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'CC5C8264-5BCC-493F-8AA3-04F5722DAC75'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('5972d4ec-8ef7-4f65-9001-56ae549b8a54', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Quantity]>(0))', 'public ValidateQuantityGreaterThanZero(result: ValidationResult) {
	if (this.Quantity <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"Quantity",
			"Quantity must be greater than zero.",
			this.Quantity,
			ValidationErrorType.Failure
		));
	}
}', 'Quantity must be greater than zero', 'ValidateQuantityGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'CC5C8264-5BCC-493F-8AA3-04F5722DAC75')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Order Fulfillments @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [Name] = 'ValidateHoldReasonRequiredWhenHeld'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('6543fc1d-2a17-4247-a79d-e8dc9499336c', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Status]<>''Held'' OR [HoldReason] IS NOT NULL)', 'public ValidateHoldReasonRequiredWhenHeld(result: ValidationResult) {
	if (this.Status === ''Held'' && this.HoldReason == null) {
		result.Errors.push(new ValidationErrorInfo(
			"HoldReason",
			"Hold reason is required when status is Held.",
			this.HoldReason,
			ValidationErrorType.Failure
		));
	}
}', 'A hold reason must be provided whenever the status is set to Held', 'ValidateHoldReasonRequiredWhenHeld', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '7D063663-B23F-451F-8665-8B6C73E7DD56')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Order Fulfillments @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [Name] = 'ValidateOrderFieldsWhenStatusIsOrdered'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('5801b51e-91a2-41ac-98c6-9962eb8983af', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Status]<>''Ordered'' OR [OrderHeaderID] IS NOT NULL AND [OrderLineID] IS NOT NULL)', 'public ValidateOrderFieldsWhenStatusIsOrdered(result: ValidationResult) {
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
}', 'When the status is Ordered, both an Order Header and an Order Line must be specified to ensure the order reference is complete', 'ValidateOrderFieldsWhenStatusIsOrdered', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '7D063663-B23F-451F-8665-8B6C73E7DD56')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Order Fulfillments @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '7D063663-B23F-451F-8665-8B6C73E7DD56' AND [Name] = 'ValidateSkipReasonRequiredWhenSkipped'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('27c5d752-1135-40e7-8dbb-0088c3dc6c0a', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Status]<>''Skipped'' OR [SkipReason] IS NOT NULL)', 'public ValidateSkipReasonRequiredWhenSkipped(result: ValidationResult) {
	if (this.Status === ''Skipped'' && this.SkipReason == null) {
		result.Errors.push(new ValidationErrorInfo(
			"SkipReason",
			"A skip reason is required when the status is Skipped.",
			this.SkipReason,
			ValidationErrorType.Failure
		));
	}
}', 'A skip reason must be provided whenever the status is set to Skipped.', 'ValidateSkipReasonRequiredWhenSkipped', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '7D063663-B23F-451F-8665-8B6C73E7DD56')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Standing Order Lines */
-- CHECK constraint for MJ_BizApps_Orders: Standing Order Lines: Field: MaxEditions was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '735913D0-9EC2-4765-8CC6-915F8FA32A26'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('1768e9b3-6c59-4331-8c43-8e803d4d0124', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([MaxEditions] IS NULL OR [MaxEditions]>(0))', 'public ValidateMaxEditionsGreaterThanZero(result: ValidationResult) {
	if (this.MaxEditions != null && this.MaxEditions <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"MaxEditions",
			"Max editions must be greater than 0.",
			this.MaxEditions,
			ValidationErrorType.Failure
		));
	}
}', 'Maximum editions, when specified, must be greater than zero', 'ValidateMaxEditionsGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '735913D0-9EC2-4765-8CC6-915F8FA32A26')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Order Lines: Field: MaxUnitPrice was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '04416851-A4A2-4DCB-80FC-B76491E085B6'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('df8a23a0-cb33-4479-963f-dce844311ad6', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([MaxUnitPrice] IS NULL OR [MaxUnitPrice]>=(0))', 'public ValidateMaxUnitPriceNonNegative(result: ValidationResult) {
	if (this.MaxUnitPrice != null && this.MaxUnitPrice < 0) {
		result.Errors.push(new ValidationErrorInfo(
			"MaxUnitPrice",
			"Max unit price must be zero or greater.",
			this.MaxUnitPrice,
			ValidationErrorType.Failure
		));
	}
}', 'Maximum unit price must be zero or greater when specified.', 'ValidateMaxUnitPriceNonNegative', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '04416851-A4A2-4DCB-80FC-B76491E085B6')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Order Lines: Field: Quantity was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'E3F08D1A-0C13-4EB9-81FA-23168AAD795B'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('e5d4ad45-3c02-47c6-8c36-2648a7015d4a', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Quantity]>(0))', 'public ValidateQuantityGreaterThanZero(result: ValidationResult) {
	if (this.Quantity <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"Quantity",
			"Quantity must be greater than 0.",
			this.Quantity,
			ValidationErrorType.Failure
		));
	}
}', 'Quantity must be greater than zero to ensure valid order quantities', 'ValidateQuantityGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'E3F08D1A-0C13-4EB9-81FA-23168AAD795B')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Order Lines @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [Name] = 'ValidateEndDateOnOrAfterStartDate'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('3964ebe4-9f45-414c-ab90-005baee99782', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([EndDate] IS NULL OR [StartDate] IS NULL OR [EndDate]>=[StartDate])', 'public ValidateEndDateOnOrAfterStartDate(result: ValidationResult) {
	if (this.EndDate != null && this.StartDate != null && this.EndDate < this.StartDate) {
		result.Errors.push(new ValidationErrorInfo(
			"EndDate",
			"End date must be on or after the start date.",
			this.EndDate,
			ValidationErrorType.Failure
		));
	}
}', 'When both a start date and an end date are provided, the end date must be on or after the start date.', 'ValidateEndDateOnOrAfterStartDate', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Order Lines @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [Name] = 'ValidatePausedStatusRequiresReasonAndTimestamp'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('890d0ef1-fb61-4877-ae59-b66664d3bd57', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Status] IS NULL OR [Status]<>''Paused'' OR [PauseReason] IS NOT NULL AND [PausedAt] IS NOT NULL)', 'public ValidatePausedStatusRequiresReasonAndTimestamp(result: ValidationResult) {
	if (this.Status === ''Paused'' && (this.PauseReason == null || this.PausedAt == null)) {
		result.Errors.push(new ValidationErrorInfo(
			"Status",
			"When Status is Paused, both PauseReason and PausedAt must be provided.",
			this.Status,
			ValidationErrorType.Failure
		));
	}
}', 'When a standing order item has a status of Paused, both a pause reason and a paused timestamp must be provided to document why and when it was paused.', 'ValidatePausedStatusRequiresReasonAndTimestamp', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Order Lines @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'A5BEE297-F932-4F69-8A03-1FFD72E57E52' AND [Name] = 'ValidateQuantityBounds'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('dd670e02-8585-4b57-8da0-f6aa2e390ada', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '(([MinQuantity] IS NULL OR [MinQuantity]>(0) AND [MinQuantity]<=[Quantity]) AND ([MaxQuantity] IS NULL OR [MaxQuantity]>=[Quantity]))', 'public ValidateQuantityBounds(result: ValidationResult) {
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
}', 'If specified, minimum quantity must be greater than zero and no more than the order quantity, and maximum quantity must be at least the order quantity', 'ValidateQuantityBounds', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A5BEE297-F932-4F69-8A03-1FFD72E57E52')
   END;

/* Generated Validation Functions for MJ_BizApps_Orders: Standing Orders */
-- CHECK constraint for MJ_BizApps_Orders: Standing Orders: Field: MaxEditions was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = '67FBD89D-70A4-4613-8F18-26760A86759B'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('163f3f8b-de95-43d1-a9ca-0bcf4cde7cdd', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([MaxEditions] IS NULL OR [MaxEditions]>(0))', 'public ValidateMaxEditionsGreaterThanZero(result: ValidationResult) {
	if (this.MaxEditions != null && this.MaxEditions <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"MaxEditions",
			"Maximum editions must be greater than zero.",
			this.MaxEditions,
			ValidationErrorType.Failure
		));
	}
}', 'Maximum editions must be greater than zero when specified', 'ValidateMaxEditionsGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', '67FBD89D-70A4-4613-8F18-26760A86759B')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Orders @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [Name] = 'ValidateBillToPersonOrOrganization'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('4b647d1f-cdf6-413c-a577-230504ad40b8', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([BillToPersonID] IS NOT NULL OR [BillToOrganizationID] IS NOT NULL)', 'public ValidateBillToPersonOrOrganization(result: ValidationResult) {
	if (this.BillToPersonID == null && this.BillToOrganizationID == null) {
		result.Errors.push(new ValidationErrorInfo(
			"BillToPersonID",
			"Either Bill-To Person or Bill-To Organization must be specified.",
			this.BillToPersonID,
			ValidationErrorType.Failure
		));
	}
}', 'A standing order must have either a Bill-To Person or a Bill-To Organization specified.', 'ValidateBillToPersonOrOrganization', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Orders @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [Name] = 'ValidateEndDateOnOrAfterStartDate'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('ee768f78-2a35-4035-a33a-502126d849ca', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([EndDate] IS NULL OR [EndDate]>=[StartDate])', 'public ValidateEndDateOnOrAfterStartDate(result: ValidationResult) {
	if (this.EndDate != null && this.StartDate != null && this.EndDate < this.StartDate) {
		result.Errors.push(new ValidationErrorInfo(
			"EndDate",
			"End date must be on or after the start date.",
			this.EndDate,
			ValidationErrorType.Failure
		));
	}
}', 'End date must be on or after the start date when an end date is provided', 'ValidateEndDateOnOrAfterStartDate', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Orders @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [Name] = 'ValidatePauseReasonAndPausedAtWhenPaused'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('66b68c55-19d5-4684-8c75-3650d13b85de', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([Status]<>''Paused'' OR [PauseReason] IS NOT NULL AND [PausedAt] IS NOT NULL)', 'public ValidatePauseReasonAndPausedAtWhenPaused(result: ValidationResult) {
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
}', 'When a standing order''s status is Paused, both the pause reason and the paused date/time must be provided', 'ValidatePauseReasonAndPausedAtWhenPaused', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Standing Orders @ Table Level was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658' AND [Name] = 'ValidatePaymentAndFreeOrderDetails'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('1e394e27-d368-4a6e-b7ab-ac743e47b6cc', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', GETUTCDATE(), 'TypeScript', 'Approved', '([IsFreeOrder]=(1) AND [FreeOrderReason] IS NOT NULL AND [CustomerPaymentMethodID] IS NULL AND [PaymentTermsTypeID] IS NULL OR [IsFreeOrder]=(0) AND [CustomerPaymentMethodID] IS NOT NULL AND [PaymentTermsTypeID] IS NULL OR [IsFreeOrder]=(0) AND [CustomerPaymentMethodID] IS NULL AND [PaymentTermsTypeID] IS NOT NULL)', 'public ValidatePaymentAndFreeOrderDetails(result: ValidationResult) {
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
}', 'Free orders must include a free order reason and cannot have a customer payment method or payment terms specified; paid orders must specify either a customer payment method or payment terms type, but not both', 'ValidatePaymentAndFreeOrderDetails', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'A1E3A058-B64D-416E-8C7B-8D0AAFF11658')
   END;


