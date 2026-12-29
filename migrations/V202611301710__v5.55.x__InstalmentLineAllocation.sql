-- =============================================================================
-- V202611301710 — Which order lines an instalment bills (golive #505)
-- =============================================================================
-- An instalment invoice splits its amount across every line of the order pro
-- rata, and on an order with lines from several companies it first splits the
-- instalment between those companies by their share of the order. A contract
-- that ties payments to products cannot be entered: "half of each licence fee
-- with the first quarter's service fee, the other half on a later date, the
-- service fee quarterly after that" bills every product on every instalment,
-- and puts part of each service invoice in the licence company's books.
--
-- What this file does:
--   1. InstalmentLineAllocation: for an instalment whose lines the contract
--      names, one row per order line holding the gross amount it bills of that
--      line. An instalment with no rows bills what is left of the lines pro
--      rata, as before.
--   2. trg_InstalmentLineAllocation_Frozen: once the instalment is invoiced its
--      allocation is history (InstalmentLineBilling records what it billed),
--      so rows of an invoiced, paid or written-off instalment cannot be added,
--      changed or deleted.
--   3. OrderHeaderPaymentSchedule.InvoiceText: what an instalment's invoice
--      prints in place of the standard wording. Description is restated as the
--      internal note it is used as.
--   4. OrderLine.InvoiceText: the same for the row a line prints on the invoice
--      of an order billed as a whole.
--
-- The rows of an instalment go with it: the schedule foreign key cascades, so
-- replacing or deleting a scheduled instalment needs no second delete. The
-- order-line foreign key does not cascade; the server deletes a removed line's
-- allocations with the line's other dependents.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. InstalmentLineAllocation
-- -----------------------------------------------------------------------------
CREATE TABLE [${flyway:defaultSchema}].[InstalmentLineAllocation] (
    [ID] UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    [OrderHeaderPaymentScheduleID] UNIQUEIDENTIFIER NOT NULL,
    [OrderLineID] UNIQUEIDENTIFIER NOT NULL,
    [Amount] DECIMAL(18,2) NOT NULL,
    [Percent] DECIMAL(9,4) NULL,
    CONSTRAINT [PK_InstalmentLineAllocation] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_InstalmentLineAllocation_OrderHeaderPaymentSchedule] FOREIGN KEY ([OrderHeaderPaymentScheduleID])
        REFERENCES [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule]([ID]) ON DELETE CASCADE,
    CONSTRAINT [FK_InstalmentLineAllocation_OrderLine] FOREIGN KEY ([OrderLineID])
        REFERENCES [${flyway:defaultSchema}].[OrderLine]([ID]),
    CONSTRAINT [UQ_InstalmentLineAllocation_Schedule_Line] UNIQUE ([OrderHeaderPaymentScheduleID], [OrderLineID]),
    CONSTRAINT [CK_InstalmentLineAllocation_Amount] CHECK ([Amount] > 0),
    CONSTRAINT [CK_InstalmentLineAllocation_Percent] CHECK ([Percent] IS NULL OR ([Percent] > 0 AND [Percent] <= 100))
);
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Which order lines an instalment bills, when the contract ties the payment to specific products. One row per instalment and line. An instalment with rows bills exactly those amounts, and they must add up to the instalment; an instalment with none bills what is left of the order''s lines pro rata. Written with the schedule through Orders.ReplacePaymentSchedule. Once the instalment is invoiced the rows are history: InstalmentLineBilling records what it billed.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'The instalment.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation',
    @level2type = N'COLUMN', @level2name = N'OrderHeaderPaymentScheduleID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'The line of the same order that the instalment bills.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation',
    @level2type = N'COLUMN', @level2name = N'OrderLineID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'How much of the line the instalment bills, tax and charges included. This is what is invoiced.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation',
    @level2type = N'COLUMN', @level2name = N'Amount';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'The percent of the line the user entered, when the allocation was entered as a percent. Shown beside the amount and never used to bill.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation',
    @level2type = N'COLUMN', @level2name = N'Percent';
GO


-- -----------------------------------------------------------------------------
-- 2. trg_InstalmentLineAllocation_Frozen
-- -----------------------------------------------------------------------------
-- Refuses with THROW alone (V202610091200 explains why a ROLLBACK in a trigger
-- breaks every save made through MemberJunction). CodeGen's __mj_UpdatedAt
-- trigger does not exist yet when this runs; the guard names it so its nested
-- UPDATE is skipped once it does, as trg_InstalmentLineBilling_Immutable does.
CREATE TRIGGER [${flyway:defaultSchema}].[trg_InstalmentLineAllocation_Frozen]
ON [${flyway:defaultSchema}].[InstalmentLineAllocation]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF TRIGGER_NESTLEVEL(OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateInstalmentLineAllocation]')) > 0 RETURN;

    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    IF EXISTS (
        SELECT 1
        FROM (SELECT [OrderHeaderPaymentScheduleID] FROM inserted
              UNION ALL
              SELECT [OrderHeaderPaymentScheduleID] FROM deleted) AS touched
        JOIN [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule] AS s
          ON s.[ID] = touched.[OrderHeaderPaymentScheduleID]
        WHERE s.[Status] IN (N'Invoiced', N'Paid', N'WrittenOff')
    )
        THROW 51034, 'This instalment has been invoiced, so the lines it is allocated to cannot be changed. What it billed each line is recorded with the invoice.', 1;
END;
GO


-- -----------------------------------------------------------------------------
-- 3. OrderHeaderPaymentSchedule.InvoiceText
-- -----------------------------------------------------------------------------
-- What the instalment's invoice prints in place of the standard "Installment 2
-- of 4" wording. Description stays an internal note and is never printed.
ALTER TABLE [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule]
    ADD [InvoiceText] NVARCHAR(500) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'What the invoice for this instalment prints in place of the standard "Installment 2 of 4" wording, exactly as written: the label in the totals of our document and the whole text of the line sent to the external invoicing rail. Empty means the standard wording. Not used when the order has a single instalment, which is invoiced line by line. Cannot change once the instalment is invoiced.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeaderPaymentSchedule',
    @level2type = N'COLUMN', @level2name = N'InvoiceText';
GO

-- Description was described as the text printed on the invoice, and never was:
-- nothing printed it. It is shown inside the app only, so its description says so.
EXEC sp_updateextendedproperty
    @name = N'MS_Description',
    @value = N'What this instalment is for (e.g. "Year 2 of 3"), shown on the order and the billing worklist. An internal note: the invoice does not print it. InvoiceText is what the invoice prints.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeaderPaymentSchedule',
    @level2type = N'COLUMN', @level2name = N'Description';
GO


-- -----------------------------------------------------------------------------
-- 4. OrderLine.InvoiceText
-- -----------------------------------------------------------------------------
-- The same idea for an order billed as a whole, where the invoice prints one
-- row per line. Description stays what it was: text printed after the product
-- name.
ALTER TABLE [${flyway:defaultSchema}].[OrderLine]
    ADD [InvoiceText] NVARCHAR(500) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'What the invoice prints for this line, exactly as written, in place of the product name, SKU, description and service period: on our document and as the text of the line sent to the external invoicing rail. Empty means the standard wording. The components of a bundle still print beneath their parent. Credit memos print the product name.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderLine',
    @level2type = N'COLUMN', @level2name = N'InvoiceText';
GO


-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- =============================================================================


/* SQL generated to create new entity MJ_BizApps_Orders: Instalment Line Allocations */

      INSERT INTO [${mjSchema}].[Entity] (
         [ID],
         [Name],
         [DisplayName],
         [Description],
         [NameSuffix],
         [BaseTable],
         [BaseView],
         [SchemaName],
         [IncludeInAPI],
         [AllowUserSearchAPI],
         [AllowCaching],
         [TrackRecordChanges],
         [AuditRecordAccess],
         [AuditViewRuns],
         [AllowAllRowsAPI],
         [AllowCreateAPI],
         [AllowUpdateAPI],
         [AllowDeleteAPI],
         [UserViewMaxRows]
         , [__mj_CreatedAt]
         , [__mj_UpdatedAt]
      )
      VALUES (
         'a43999b7-1427-4f1a-b366-df7f7a389aba',
         'MJ_BizApps_Orders: Instalment Line Allocations',
         'Instalment Line Allocations',
         'Which order lines an instalment bills, when the contract ties the payment to specific products. One row per instalment and line. An instalment with rows bills exactly those amounts, and they must add up to the instalment; an instalment with none bills what is left of the order''s lines pro rata. Written with the schedule through Orders.ReplacePaymentSchedule. Once the instalment is invoiced the rows are history: InstalmentLineBilling records what it billed.',
         NULL,
         'InstalmentLineAllocation',
         'vwInstalmentLineAllocations',
         '${flyway:defaultSchema}',
         1,
         1,
         0,
         1,
         0,
         0,
         0,
         1,
         1,
         1,
         1000
         , GETUTCDATE()
         , GETUTCDATE()
      );

/* SQL generated to add entity MJ_BizApps_Orders: Instalment Line Allocations to application ID: 'FB80FEB4-5505-49D1-93CE-2E7BD030B478' */
INSERT INTO [${mjSchema}].[ApplicationEntity]
                                    ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES
                                    ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'a43999b7-1427-4f1a-b366-df7f7a389aba', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Instalment Line Allocations for role UI */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS uniqueidentifier), CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS uniqueidentifier) AND [RoleID] = CAST('E0AFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Instalment Line Allocations for role Developer */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS uniqueidentifier), CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS uniqueidentifier) AND [RoleID] = CAST('DEAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL generated to add new permission for entity MJ_BizApps_Orders: Instalment Line Allocations for role Integration */
INSERT INTO [${mjSchema}].[EntityPermission]
                ([EntityID], [RoleID], [Type], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt])
              SELECT CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS uniqueidentifier), CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier), 'Allow', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE()
              WHERE NOT EXISTS (
                SELECT 1 FROM [${mjSchema}].[EntityPermission]
                WHERE [EntityID] = CAST('a43999b7-1427-4f1a-b366-df7f7a389aba' AS uniqueidentifier) AND [RoleID] = CAST('DFAFCCEC-6A37-EF11-86D4-000D3A4E707E' AS uniqueidentifier) AND [Type] = 'Allow'
              );

/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.InstalmentLineAllocation */
ALTER TABLE [${flyway:defaultSchema}].[InstalmentLineAllocation] ADD [__mj_CreatedAt] DATETIMEOFFSET NULL;

GO


/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.InstalmentLineAllocation */
UPDATE [${flyway:defaultSchema}].[InstalmentLineAllocation] SET [__mj_CreatedAt] = GETUTCDATE() WHERE [__mj_CreatedAt] IS NULL;

GO


/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.InstalmentLineAllocation */
ALTER TABLE [${flyway:defaultSchema}].[InstalmentLineAllocation] ALTER COLUMN [__mj_CreatedAt] DATETIMEOFFSET NOT NULL;

GO


/* SQL text to add special date field __mj_CreatedAt to entity ${flyway:defaultSchema}.InstalmentLineAllocation */
ALTER TABLE [${flyway:defaultSchema}].[InstalmentLineAllocation] ADD CONSTRAINT [DF___mj_BizAppsOrders_InstalmentLineAllocation___mj_CreatedAt] DEFAULT GETUTCDATE() FOR [__mj_CreatedAt];

GO


/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.InstalmentLineAllocation */
ALTER TABLE [${flyway:defaultSchema}].[InstalmentLineAllocation] ADD [__mj_UpdatedAt] DATETIMEOFFSET NULL;

GO


/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.InstalmentLineAllocation */
UPDATE [${flyway:defaultSchema}].[InstalmentLineAllocation] SET [__mj_UpdatedAt] = GETUTCDATE() WHERE [__mj_UpdatedAt] IS NULL;

GO


/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.InstalmentLineAllocation */
ALTER TABLE [${flyway:defaultSchema}].[InstalmentLineAllocation] ALTER COLUMN [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL;

GO


/* SQL text to add special date field __mj_UpdatedAt to entity ${flyway:defaultSchema}.InstalmentLineAllocation */
ALTER TABLE [${flyway:defaultSchema}].[InstalmentLineAllocation] ADD CONSTRAINT [DF___mj_BizAppsOrders_InstalmentLineAllocation___mj_UpdatedAt] DEFAULT GETUTCDATE() FOR [__mj_UpdatedAt];

GO


/* SQL text to insert 9 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '0df37a68-8acd-463f-9958-ab77e5a3aead' OR (EntityID = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND Name = 'InvoiceText')) BEGIN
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
            '0df37a68-8acd-463f-9958-ab77e5a3aead',
            '66D82C24-9C9F-4CD6-B019-53C20274AB00', -- Entity: MJ_BizApps_Orders: Order Lines
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '66D82C24-9C9F-4CD6-B019-53C20274AB00'),
            'InvoiceText',
            'Invoice Text',
            'What the invoice prints for this line, exactly as written, in place of the product name, SKU, description and service period: on our document and as the text of the line sent to the external invoicing rail. Empty means the standard wording. The components of a bundle still print beneath their parent. Credit memos print the product name.',
            'nvarchar',
            1000,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6c1c3fbf-6264-4fd8-8bf9-444b9e1dece2' OR (EntityID = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND Name = 'InvoiceText')) BEGIN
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
            '6c1c3fbf-6264-4fd8-8bf9-444b9e1dece2',
            'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', -- Entity: MJ_BizApps_Orders: Order Header Payment Schedules
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'),
            'InvoiceText',
            'Invoice Text',
            'What the invoice for this instalment prints in place of the standard "Installment 2 of 4" wording, exactly as written: the label in the totals of our document and the whole text of the line sent to the external invoicing rail. Empty means the standard wording. Not used when the order has a single instalment, which is invoiced line by line. Cannot change once the instalment is invoiced.',
            'nvarchar',
            1000,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '428b95a7-362c-43aa-8f14-61ebeca5593b' OR (EntityID = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND Name = 'ID')) BEGIN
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
            '428b95a7-362c-43aa-8f14-61ebeca5593b',
            'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- Entity: MJ_BizApps_Orders: Instalment Line Allocations
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
            'ID',
            'ID',
            NULL,
            'uniqueidentifier',
            16,
            0,
            0,
            0,
            'newsequentialid()',
            0,
            0,
            0,
            0,
            NULL,
            NULL,
            0,
            0,
            0,
            0,
            1,
            1,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9b1d4e2a-ee8e-4e63-8d07-a5b59ec77298' OR (EntityID = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND Name = 'OrderHeaderPaymentScheduleID')) BEGIN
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
            '9b1d4e2a-ee8e-4e63-8d07-a5b59ec77298',
            'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- Entity: MJ_BizApps_Orders: Instalment Line Allocations
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
            'OrderHeaderPaymentScheduleID',
            'Order Header Payment Schedule ID',
            'The instalment.',
            'uniqueidentifier',
            16,
            0,
            0,
            0,
            NULL,
            0,
            1,
            0,
            0,
            'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
            'ID',
            0,
            0,
            1,
            0,
            0,
            1,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '480cfb02-1461-4f6e-a3de-03e7e90d8eca' OR (EntityID = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND Name = 'OrderLineID')) BEGIN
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
            '480cfb02-1461-4f6e-a3de-03e7e90d8eca',
            'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- Entity: MJ_BizApps_Orders: Instalment Line Allocations
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
            'OrderLineID',
            'Order Line ID',
            'The line of the same order that the instalment bills.',
            'uniqueidentifier',
            16,
            0,
            0,
            0,
            NULL,
            0,
            1,
            0,
            0,
            '66D82C24-9C9F-4CD6-B019-53C20274AB00',
            'ID',
            0,
            0,
            1,
            0,
            0,
            1,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f4f80263-1555-4101-817f-1fd56e19510a' OR (EntityID = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND Name = 'Amount')) BEGIN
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
            'f4f80263-1555-4101-817f-1fd56e19510a',
            'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- Entity: MJ_BizApps_Orders: Instalment Line Allocations
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
            'Amount',
            'Amount',
            'How much of the line the instalment bills, tax and charges included. This is what is invoiced.',
            'decimal',
            9,
            18,
            2,
            0,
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
            1,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a207c171-d9dd-4825-9d33-b6c8e9efb745' OR (EntityID = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND Name = 'Percent')) BEGIN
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
            'a207c171-d9dd-4825-9d33-b6c8e9efb745',
            'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- Entity: MJ_BizApps_Orders: Instalment Line Allocations
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
            'Percent',
            'Percent',
            'The percent of the line the user entered, when the allocation was entered as a percent. Shown beside the amount and never used to bill.',
            'decimal',
            5,
            9,
            4,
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
            1,
            0,
            0,
            'Search',
            GETUTCDATE(),
            GETUTCDATE()
         )
      END;

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a0292a30-f8ec-46b4-8cd9-edb730a4957c' OR (EntityID = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND Name = '__mj_CreatedAt')) BEGIN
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
            'a0292a30-f8ec-46b4-8cd9-edb730a4957c',
            'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- Entity: MJ_BizApps_Orders: Instalment Line Allocations
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
            '__mj_CreatedAt',
            'Created At',
            NULL,
            'datetimeoffset',
            10,
            34,
            7,
            0,
            'getutcdate()',
            0,
            0,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '21d443a9-c223-43f1-9bd6-8bfcc1410689' OR (EntityID = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND Name = '__mj_UpdatedAt')) BEGIN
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
            '21d443a9-c223-43f1-9bd6-8bfcc1410689',
            'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- Entity: MJ_BizApps_Orders: Instalment Line Allocations
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
            '__mj_UpdatedAt',
            'Updated At',
            NULL,
            'datetimeoffset',
            10,
            34,
            7,
            0,
            'getutcdate()',
            0,
            0,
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

/* Create IS-A parent field InvoiceText on MJ_BizApps_Orders: Event Order Lines */
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE [ID] = '5a549e48-ef81-4a4d-b2e0-281e57c1eab4' OR ([EntityID] = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND [Name] = 'InvoiceText')) BEGIN
               INSERT INTO [${mjSchema}].[EntityField] (
                  [ID], [EntityID], [Name], [Type], [AllowsNull],
                  [Length], [Precision], [Scale],
                  [Sequence], [IsVirtual], [AllowUpdateAPI],
                  [IsPrimaryKey], [IsUnique],
                  [RelatedEntityID], [RelatedEntityFieldName], [RelatedEntityDisplayType],
                  [IncludeRelatedEntityNameFieldInBaseView],
                  [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES (
                  '5a549e48-ef81-4a4d-b2e0-281e57c1eab4', '90A1060F-35D6-44A7-9076-A9053BBF60E6', 'InvoiceText',
                  'nvarchar', 1,
                  1000, 0, 0,
                  (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '90A1060F-35D6-44A7-9076-A9053BBF60E6'), 1, 1, 0, 0,
                  NULL, NULL, 'Search',
                  0,
                  GETUTCDATE(), GETUTCDATE())
               END;

/* SQL text to update display name for field InvoiceText */
UPDATE [${mjSchema}].[EntityField] SET [__mj_UpdatedAt]=GETUTCDATE(), DisplayName = 'Invoice Text' WHERE ID = '5A549E48-EF81-4A4D-B2E0-281E57C1EAB4';

/* Create Entity Relationship: MJ_BizApps_Orders: Order Lines -> MJ_BizApps_Orders: Instalment Line Allocations (One To Many via OrderLineID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'fa94e8bc-857b-4d08-90d9-ba5ac6931c6a' OR ([EntityID] = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND [RelatedEntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND [RelatedEntityJoinField] = 'OrderLineID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('fa94e8bc-857b-4d08-90d9-ba5ac6931c6a', '66D82C24-9C9F-4CD6-B019-53C20274AB00', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA', 'OrderLineID', 'One To Many', 1, 1, 18, GETUTCDATE(), GETUTCDATE())
   END;

/* Create Entity Relationship: MJ_BizApps_Orders: Order Header Payment Schedules -> MJ_BizApps_Orders: Instalment Line Allocations (One To Many via OrderHeaderPaymentScheduleID) */
   IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntityRelationship] WHERE [ID] = 'd72e0303-0479-41af-9b93-bc44ef6afb92' OR ([EntityID] = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND [RelatedEntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND [RelatedEntityJoinField] = 'OrderHeaderPaymentScheduleID')
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntityRelationship] ([ID], [EntityID], [RelatedEntityID], [RelatedEntityJoinField], [Type], [BundleInAPI], [DisplayInForm], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt])
                    VALUES ('d72e0303-0479-41af-9b93-bc44ef6afb92', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA', 'OrderHeaderPaymentScheduleID', 'One To Many', 1, 1, 5, GETUTCDATE(), GETUTCDATE())
   END;

GO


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
    mjBizAppsCommonPerson_PersonID.[DisplayName] AS [Person]
FROM
    [${flyway:defaultSchema}].[EventOrderLine] AS e
INNER JOIN
    [${flyway:defaultSchema}].[OrderLine] AS __mj_isa_p1
  ON
    [e].[ID] = __mj_isa_p1.[ID]
INNER JOIN
    [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_PersonID
  ON
    [e].[PersonID] = mjBizAppsCommonPerson_PersonID.[ID]

GO


REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

-- Item: Permissions for vwEventOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwEventOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
        [CheckInNotes] = CASE WHEN @CheckInNotes_Clear = 1 THEN NULL ELSE ISNULL(@CheckInNotes, [CheckInNotes]) END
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


/* spUpdate Permissions for MJ_BizApps_Orders: Event Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateEventOrderLine] TO [cdp_Developer], [cdp_Integration];

GO


/* Index for Foreign Keys for InstalmentLineAllocation */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: Index for Foreign Keys
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------
-- Index for foreign key OrderHeaderPaymentScheduleID in table InstalmentLineAllocation
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderHeaderPaymentScheduleID' 
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[InstalmentLineAllocation]')
)
CREATE INDEX IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderHeaderPaymentScheduleID ON [${flyway:defaultSchema}].[InstalmentLineAllocation] ([OrderHeaderPaymentScheduleID]);

-- Index for foreign key OrderLineID in table InstalmentLineAllocation
IF NOT EXISTS (
    SELECT 1
    FROM sys.indexes
    WHERE name = 'IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderLineID' 
    AND object_id = OBJECT_ID('[${flyway:defaultSchema}].[InstalmentLineAllocation]')
)
CREATE INDEX IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderLineID ON [${flyway:defaultSchema}].[InstalmentLineAllocation] ([OrderLineID]);

/* Base View SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: vwInstalmentLineAllocations
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Instalment Line Allocations
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  InstalmentLineAllocation
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwInstalmentLineAllocations]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwInstalmentLineAllocations];

GO


CREATE VIEW [${flyway:defaultSchema}].[vwInstalmentLineAllocations]
AS
SELECT
    i.*
FROM
    [${flyway:defaultSchema}].[InstalmentLineAllocation] AS i

GO


GRANT SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: Permissions for vwInstalmentLineAllocations
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

GRANT SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: spCreateInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateInstalmentLineAllocation]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation];

GO


CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation]
    @ID uniqueidentifier = NULL,
    @OrderHeaderPaymentScheduleID uniqueidentifier,
    @OrderLineID uniqueidentifier,
    @Amount decimal(18, 2),
    @Percent_Clear bit = 0,
    @Percent decimal(9, 4) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[InstalmentLineAllocation]
            (
                [ID],
                [OrderHeaderPaymentScheduleID],
                [OrderLineID],
                [Amount],
                [Percent]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @OrderHeaderPaymentScheduleID,
                @OrderLineID,
                @Amount,
                CASE WHEN @Percent_Clear = 1 THEN NULL ELSE ISNULL(@Percent, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[InstalmentLineAllocation]
            (
                [OrderHeaderPaymentScheduleID],
                [OrderLineID],
                [Amount],
                [Percent]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @OrderHeaderPaymentScheduleID,
                @OrderLineID,
                @Amount,
                CASE WHEN @Percent_Clear = 1 THEN NULL ELSE ISNULL(@Percent, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwInstalmentLineAllocations] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END

GO


GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: spUpdateInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation];

GO


CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation]
    @ID uniqueidentifier,
    @OrderHeaderPaymentScheduleID uniqueidentifier = NULL,
    @OrderLineID uniqueidentifier = NULL,
    @Amount decimal(18, 2) = NULL,
    @Percent_Clear bit = 0,
    @Percent decimal(9, 4) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[InstalmentLineAllocation]
    SET
        [OrderHeaderPaymentScheduleID] = ISNULL(@OrderHeaderPaymentScheduleID, [OrderHeaderPaymentScheduleID]),
        [OrderLineID] = ISNULL(@OrderLineID, [OrderLineID]),
        [Amount] = ISNULL(@Amount, [Amount]),
        [Percent] = CASE WHEN @Percent_Clear = 1 THEN NULL ELSE ISNULL(@Percent, [Percent]) END
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwInstalmentLineAllocations] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwInstalmentLineAllocations]
                                    WHERE
                                        [ID] = @ID
                                    
END

GO


GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration]

GO


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the InstalmentLineAllocation table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateInstalmentLineAllocation]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateInstalmentLineAllocation];

GO


CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateInstalmentLineAllocation
ON [${flyway:defaultSchema}].[InstalmentLineAllocation]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[InstalmentLineAllocation]
    SET
        __mj_UpdatedAt = GETUTCDATE()
    FROM
        [${flyway:defaultSchema}].[InstalmentLineAllocation] AS _organicTable
    INNER JOIN
        INSERTED AS I ON
        _organicTable.[ID] = I.[ID];
END;

GO


/* spUpdate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: spDeleteInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation];

GO


CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[InstalmentLineAllocation]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END

GO


GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

GO


-- Item: vwOrderHeaderPaymentSchedules
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Order Header Payment Schedules
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  OrderHeaderPaymentSchedule
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules];

GO


CREATE VIEW [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules]
AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID.[OrderNumber] AS [OrderHeader],
    MJCompany_CompanyID.[Name] AS [Company],
    MJUser_InvoicedByUserID.[Name] AS [InvoicedByUser]
FROM
    [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule] AS o
INNER JOIN
    [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    [o].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
INNER JOIN
    [${mjSchema}].[Company] AS MJCompany_CompanyID
  ON
    [o].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN
    [${mjSchema}].[User] AS MJUser_InvoicedByUserID
  ON
    [o].[InvoicedByUserID] = MJUser_InvoicedByUserID.[ID]

GO


REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

-- Item: Permissions for vwOrderHeaderPaymentSchedules
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

-- Item: spCreateOrderHeaderPaymentSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR OrderHeaderPaymentSchedule
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule];

GO


CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule]
    @ID uniqueidentifier = NULL,
    @OrderHeaderID uniqueidentifier,
    @CompanyID uniqueidentifier,
    @InstallmentNumber int,
    @DueDate date,
    @Amount decimal(18, 2),
    @Status nvarchar(20) = NULL,
    @DocumentNumber_Clear bit = 0,
    @DocumentNumber nvarchar(40) = NULL,
    @InvoicedAt_Clear bit = 0,
    @InvoicedAt datetimeoffset = NULL,
    @InvoicedByUserID_Clear bit = 0,
    @InvoicedByUserID uniqueidentifier = NULL,
    @JournalEntryID_Clear bit = 0,
    @JournalEntryID uniqueidentifier = NULL,
    @ExternalSystem_Clear bit = 0,
    @ExternalSystem nvarchar(40) = NULL,
    @ExternalInvoiceRef_Clear bit = 0,
    @ExternalInvoiceRef nvarchar(100) = NULL,
    @SentAt_Clear bit = 0,
    @SentAt datetimeoffset = NULL,
    @AmountPaid decimal(18, 2) = NULL,
    @Balance_Clear bit = 0,
    @Balance decimal(18, 2) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(500) = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @AmountCredited decimal(18, 2) = NULL,
    @InvoiceText_Clear bit = 0,
    @InvoiceText nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule]
            (
                [ID],
                [OrderHeaderID],
                [CompanyID],
                [InstallmentNumber],
                [DueDate],
                [Amount],
                [Status],
                [DocumentNumber],
                [InvoicedAt],
                [InvoicedByUserID],
                [JournalEntryID],
                [ExternalSystem],
                [ExternalInvoiceRef],
                [SentAt],
                [AmountPaid],
                [Balance],
                [Description],
                [Notes],
                [AmountCredited],
                [InvoiceText]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @OrderHeaderID,
                @CompanyID,
                @InstallmentNumber,
                @DueDate,
                @Amount,
                ISNULL(@Status, 'Scheduled'),
                CASE WHEN @DocumentNumber_Clear = 1 THEN NULL ELSE ISNULL(@DocumentNumber, NULL) END,
                CASE WHEN @InvoicedAt_Clear = 1 THEN NULL ELSE ISNULL(@InvoicedAt, NULL) END,
                CASE WHEN @InvoicedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@InvoicedByUserID, NULL) END,
                CASE WHEN @JournalEntryID_Clear = 1 THEN NULL ELSE ISNULL(@JournalEntryID, NULL) END,
                CASE WHEN @ExternalSystem_Clear = 1 THEN NULL ELSE ISNULL(@ExternalSystem, NULL) END,
                CASE WHEN @ExternalInvoiceRef_Clear = 1 THEN NULL ELSE ISNULL(@ExternalInvoiceRef, NULL) END,
                CASE WHEN @SentAt_Clear = 1 THEN NULL ELSE ISNULL(@SentAt, NULL) END,
                ISNULL(@AmountPaid, 0),
                CASE WHEN @Balance_Clear = 1 THEN NULL ELSE ISNULL(@Balance, NULL) END,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                ISNULL(@AmountCredited, 0),
                CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule]
            (
                [OrderHeaderID],
                [CompanyID],
                [InstallmentNumber],
                [DueDate],
                [Amount],
                [Status],
                [DocumentNumber],
                [InvoicedAt],
                [InvoicedByUserID],
                [JournalEntryID],
                [ExternalSystem],
                [ExternalInvoiceRef],
                [SentAt],
                [AmountPaid],
                [Balance],
                [Description],
                [Notes],
                [AmountCredited],
                [InvoiceText]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @OrderHeaderID,
                @CompanyID,
                @InstallmentNumber,
                @DueDate,
                @Amount,
                ISNULL(@Status, 'Scheduled'),
                CASE WHEN @DocumentNumber_Clear = 1 THEN NULL ELSE ISNULL(@DocumentNumber, NULL) END,
                CASE WHEN @InvoicedAt_Clear = 1 THEN NULL ELSE ISNULL(@InvoicedAt, NULL) END,
                CASE WHEN @InvoicedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@InvoicedByUserID, NULL) END,
                CASE WHEN @JournalEntryID_Clear = 1 THEN NULL ELSE ISNULL(@JournalEntryID, NULL) END,
                CASE WHEN @ExternalSystem_Clear = 1 THEN NULL ELSE ISNULL(@ExternalSystem, NULL) END,
                CASE WHEN @ExternalInvoiceRef_Clear = 1 THEN NULL ELSE ISNULL(@ExternalInvoiceRef, NULL) END,
                CASE WHEN @SentAt_Clear = 1 THEN NULL ELSE ISNULL(@SentAt, NULL) END,
                ISNULL(@AmountPaid, 0),
                CASE WHEN @Balance_Clear = 1 THEN NULL ELSE ISNULL(@Balance, NULL) END,
                CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, NULL) END,
                CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, NULL) END,
                ISNULL(@AmountCredited, 0),
                CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END

GO


REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderHeaderPaymentSchedule] TO [cdp_Developer], [cdp_Integration];

-- Item: spUpdateOrderHeaderPaymentSchedule
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR OrderHeaderPaymentSchedule
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule];

GO


CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule]
    @ID uniqueidentifier,
    @OrderHeaderID uniqueidentifier = NULL,
    @CompanyID uniqueidentifier = NULL,
    @InstallmentNumber int = NULL,
    @DueDate date = NULL,
    @Amount decimal(18, 2) = NULL,
    @Status nvarchar(20) = NULL,
    @DocumentNumber_Clear bit = 0,
    @DocumentNumber nvarchar(40) = NULL,
    @InvoicedAt_Clear bit = 0,
    @InvoicedAt datetimeoffset = NULL,
    @InvoicedByUserID_Clear bit = 0,
    @InvoicedByUserID uniqueidentifier = NULL,
    @JournalEntryID_Clear bit = 0,
    @JournalEntryID uniqueidentifier = NULL,
    @ExternalSystem_Clear bit = 0,
    @ExternalSystem nvarchar(40) = NULL,
    @ExternalInvoiceRef_Clear bit = 0,
    @ExternalInvoiceRef nvarchar(100) = NULL,
    @SentAt_Clear bit = 0,
    @SentAt datetimeoffset = NULL,
    @AmountPaid decimal(18, 2) = NULL,
    @Balance_Clear bit = 0,
    @Balance decimal(18, 2) = NULL,
    @Description_Clear bit = 0,
    @Description nvarchar(500) = NULL,
    @Notes_Clear bit = 0,
    @Notes nvarchar(MAX) = NULL,
    @AmountCredited decimal(18, 2) = NULL,
    @InvoiceText_Clear bit = 0,
    @InvoiceText nvarchar(500) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule]
    SET
        [OrderHeaderID] = ISNULL(@OrderHeaderID, [OrderHeaderID]),
        [CompanyID] = ISNULL(@CompanyID, [CompanyID]),
        [InstallmentNumber] = ISNULL(@InstallmentNumber, [InstallmentNumber]),
        [DueDate] = ISNULL(@DueDate, [DueDate]),
        [Amount] = ISNULL(@Amount, [Amount]),
        [Status] = ISNULL(@Status, [Status]),
        [DocumentNumber] = CASE WHEN @DocumentNumber_Clear = 1 THEN NULL ELSE ISNULL(@DocumentNumber, [DocumentNumber]) END,
        [InvoicedAt] = CASE WHEN @InvoicedAt_Clear = 1 THEN NULL ELSE ISNULL(@InvoicedAt, [InvoicedAt]) END,
        [InvoicedByUserID] = CASE WHEN @InvoicedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@InvoicedByUserID, [InvoicedByUserID]) END,
        [JournalEntryID] = CASE WHEN @JournalEntryID_Clear = 1 THEN NULL ELSE ISNULL(@JournalEntryID, [JournalEntryID]) END,
        [ExternalSystem] = CASE WHEN @ExternalSystem_Clear = 1 THEN NULL ELSE ISNULL(@ExternalSystem, [ExternalSystem]) END,
        [ExternalInvoiceRef] = CASE WHEN @ExternalInvoiceRef_Clear = 1 THEN NULL ELSE ISNULL(@ExternalInvoiceRef, [ExternalInvoiceRef]) END,
        [SentAt] = CASE WHEN @SentAt_Clear = 1 THEN NULL ELSE ISNULL(@SentAt, [SentAt]) END,
        [AmountPaid] = ISNULL(@AmountPaid, [AmountPaid]),
        [Balance] = CASE WHEN @Balance_Clear = 1 THEN NULL ELSE ISNULL(@Balance, [Balance]) END,
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END,
        [AmountCredited] = ISNULL(@AmountCredited, [AmountCredited]),
        [InvoiceText] = CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, [InvoiceText]) END
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwOrderHeaderPaymentSchedules]
                                    WHERE
                                        [ID] = @ID
                                    
END

GO


REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule] TO [cdp_Developer], [cdp_Integration]

GO


/* spUpdate Permissions for MJ_BizApps_Orders: Order Header Payment Schedules */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderHeaderPaymentSchedule] TO [cdp_Developer], [cdp_Integration];

GO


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
INNER JOIN
    [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID
  ON
    [o].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
INNER JOIN
    [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_ProductID
  ON
    [o].[ProductID] = mjBizAppsOrdersProduct_ProductID.[ID]
INNER JOIN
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

-- Item: Permissions for vwOrderLines
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwOrderLines] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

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
    @InvoiceText nvarchar(500) = NULL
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
                [InvoiceText]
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
                CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, NULL) END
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
                [InvoiceText]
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
                CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderLines] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END

GO


REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderLine] TO [cdp_Developer], [cdp_Integration];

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
    @InvoiceText nvarchar(500) = NULL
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
        [InvoiceText] = CASE WHEN @InvoiceText_Clear = 1 THEN NULL ELSE ISNULL(@InvoiceText, [InvoiceText]) END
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


/* spUpdate Permissions for MJ_BizApps_Orders: Order Lines */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderLine] TO [cdp_Developer], [cdp_Integration];

GO


/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = '9B1D4E2A-EE8E-4E63-8D07-A5B59EC77298'
               AND AutoUpdateDefaultInView = 1;

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = '480CFB02-1461-4F6E-A3DE-03E7E90D8ECA'
               AND AutoUpdateDefaultInView = 1;

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Lines.InvoiceText 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Line Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '0DF37A68-8ACD-463F-9958-AB77E5A3AEAD';

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Order Lines.InvoiceText 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Order Lines',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '5A549E48-EF81-4A4D-B2E0-281E57C1EAB4';

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Header Payment Schedules.InvoiceText 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Invoicing',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '6C1C3FBF-6264-4FD8-8BF9-444B9E1DECE2';

/* Set categories for 7 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.ID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '428B95A7-362C-43AA-8F14-61EBECA5593B';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.OrderHeaderPaymentScheduleID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Allocation Details',
   GeneratedFormSection = 'Category',
   DisplayName = 'Payment Schedule'
WHERE 
   ID = '9B1D4E2A-EE8E-4E63-8D07-A5B59EC77298';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.OrderLineID 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Allocation Details',
   GeneratedFormSection = 'Category',
   DisplayName = 'Order Line'
WHERE 
   ID = '480CFB02-1461-4F6E-A3DE-03E7E90D8ECA';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.Amount 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Allocation Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'F4F80263-1555-4101-817F-1FD56E19510A';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.Percent 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Allocation Details',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A207C171-D9DD-4825-9D33-B6C8E9EFB745';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.__mj_CreatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = 'A0292A30-F8EC-46B4-8CD9-EDB730A4957C';

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.__mj_UpdatedAt 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'System Metadata',
   GeneratedFormSection = 'Category'
WHERE 
   ID = '21D443A9-C223-43F1-9BD6-8BFCC1410689';

/* Set entity icon to fa fa-file-invoice-dollar */

               UPDATE [${mjSchema}].[Entity]
               SET [Icon] = 'fa fa-file-invoice-dollar', [__mj_UpdatedAt] = GETUTCDATE()
               WHERE [ID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA';

/* Insert FieldCategoryInfo setting for entity */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND [Name] = 'FieldCategoryInfo'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('17d23ca1-2a7d-59a8-82fa-bb1efe125e97', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA', 'FieldCategoryInfo', '{
  "Allocation Details": {
    "description": "Details linking instalments to specific order lines along with billed amounts and percentages",
    "icon": "fa fa-tasks"
  },
  "System Metadata": {
    "description": "System-managed audit and tracking fields",
    "icon": "fa fa-cog"
  }
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Insert FieldCategoryIcons setting (legacy) */
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[EntitySetting] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND [Name] = 'FieldCategoryIcons'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[EntitySetting] ([ID], [EntityID], [Name], [Value], [__mj_CreatedAt], [__mj_UpdatedAt])
               VALUES ('7eb5a38c-453d-5398-bd5d-d476cafd05ec', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA', 'FieldCategoryIcons', '{
  "Allocation Details": "fa fa-tasks",
  "System Metadata": "fa fa-cog"
}', GETUTCDATE(), GETUTCDATE())
   END;

/* Set DefaultForNewUser=false for NEW entity (category: supporting, confidence: high) */

         UPDATE [${mjSchema}].[ApplicationEntity]
         SET [DefaultForNewUser] = 0, [__mj_UpdatedAt] = GETUTCDATE()
         WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA';

/* Generated Validation Functions for MJ_BizApps_Orders: Instalment Line Allocations */
-- CHECK constraint for MJ_BizApps_Orders: Instalment Line Allocations: Field: Amount was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'F4F80263-1555-4101-817F-1FD56E19510A'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('a16893a0-df7e-4937-a715-2bf15115d98f', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', GETUTCDATE(), 'TypeScript', 'Approved', '([Amount]>(0))', 'public ValidateAmountGreaterThanZero(result: ValidationResult) {
	if (this.Amount != null && this.Amount <= 0) {
		result.Errors.push(new ValidationErrorInfo(
			"Amount",
			"Amount must be greater than zero.",
			this.Amount,
			ValidationErrorType.Failure
		));
	}
}', 'Amount must be greater than zero.', 'ValidateAmountGreaterThanZero', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'F4F80263-1555-4101-817F-1FD56E19510A')
   END;

-- CHECK constraint for MJ_BizApps_Orders: Instalment Line Allocations: Field: Percent was newly set or modified since the last generation of the validation function, the code was regenerated and updating the GeneratedCode table with the new generated validation function
IF NOT EXISTS (
      SELECT 1 FROM [${mjSchema}].[GeneratedCode] WHERE [CategoryID] = (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators') AND [LinkedEntityID] = 'DF238F34-2837-EF11-86D4-6045BDEE16E6' AND [LinkedRecordPrimaryKey] = 'A207C171-D9DD-4825-9D33-B6C8E9EFB745'
   )
   BEGIN
      INSERT INTO [${mjSchema}].[GeneratedCode] ([ID], [CategoryID], [GeneratedByModelID], [GeneratedAt], [Language], [Status], [Source], [Code], [Description], [Name], [LinkedEntityID], [LinkedRecordPrimaryKey])
VALUES ('6c9cc5bf-5a35-4fa4-ad7b-5c52b37770dd', (SELECT [ID] FROM [${mjSchema}].[vwGeneratedCodeCategories] WHERE [Name]='CodeGen: Validators'), '4B500A24-0259-4EFF-9E34-24E9F5EC9DAB', GETUTCDATE(), 'TypeScript', 'Approved', '([Percent] IS NULL OR [Percent]>(0) AND [Percent]<=(100))', 'public ValidatePercentRange(result: ValidationResult) {
	if (this.Percent != null && (this.Percent <= 0 || this.Percent > 100)) {
		result.Errors.push(new ValidationErrorInfo(
			"Percent",
			"Percent must be greater than 0 and less than or equal to 100.",
			this.Percent,
			ValidationErrorType.Failure
		));
	}
}', 'Percent, if specified, must be greater than 0 and less than or equal to 100.', 'ValidatePercentRange', 'DF238F34-2837-EF11-86D4-6045BDEE16E6', 'A207C171-D9DD-4825-9D33-B6C8E9EFB745')
   END;

GO


/* SQL text to update entity field related entity name field map for entity field ID 9B1D4E2A-EE8E-4E63-8D07-A5B59EC77298 */
EXEC [${mjSchema}].[spUpdateEntityFieldRelatedEntityNameFieldMap] @EntityFieldID='9B1D4E2A-EE8E-4E63-8D07-A5B59EC77298', @RelatedEntityNameFieldMap='OrderHeaderPaymentSchedule';

/* Base View SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: vwInstalmentLineAllocations
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- BASE VIEW FOR ENTITY:      MJ_BizApps_Orders: Instalment Line Allocations
-----               SCHEMA:      ${flyway:defaultSchema}
-----               BASE TABLE:  InstalmentLineAllocation
-----               PRIMARY KEY: ID
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[vwInstalmentLineAllocations]', 'V') IS NOT NULL
    DROP VIEW [${flyway:defaultSchema}].[vwInstalmentLineAllocations];

GO


CREATE VIEW [${flyway:defaultSchema}].[vwInstalmentLineAllocations]
AS
SELECT
    i.*,
    mjBizAppsOrdersOrderHeaderPaymentSchedule_OrderHeaderPaymentScheduleID.[DocumentNumber] AS [OrderHeaderPaymentSchedule]
FROM
    [${flyway:defaultSchema}].[InstalmentLineAllocation] AS i
INNER JOIN
    [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule] AS mjBizAppsOrdersOrderHeaderPaymentSchedule_OrderHeaderPaymentScheduleID
  ON
    [i].[OrderHeaderPaymentScheduleID] = mjBizAppsOrdersOrderHeaderPaymentSchedule_OrderHeaderPaymentScheduleID.[ID]

GO


REVOKE SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* Base View Permissions SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: Permissions for vwInstalmentLineAllocations
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

REVOKE SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] FROM [cdp_Developer]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] FROM [cdp_Integration]
REVOKE SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] FROM [cdp_UI]
GRANT SELECT ON [${flyway:defaultSchema}].[vwInstalmentLineAllocations] TO [cdp_UI], [cdp_Developer], [cdp_Integration];

/* spCreate SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: spCreateInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- CREATE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spCreateInstalmentLineAllocation]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation];

GO


CREATE PROCEDURE [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation]
    @ID uniqueidentifier = NULL,
    @OrderHeaderPaymentScheduleID uniqueidentifier,
    @OrderLineID uniqueidentifier,
    @Amount decimal(18, 2),
    @Percent_Clear bit = 0,
    @Percent decimal(9, 4) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER)

    IF @ID IS NOT NULL
    BEGIN
        -- User provided a value, use it
        INSERT INTO [${flyway:defaultSchema}].[InstalmentLineAllocation]
            (
                [ID],
                [OrderHeaderPaymentScheduleID],
                [OrderLineID],
                [Amount],
                [Percent]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @ID,
                @OrderHeaderPaymentScheduleID,
                @OrderLineID,
                @Amount,
                CASE WHEN @Percent_Clear = 1 THEN NULL ELSE ISNULL(@Percent, NULL) END
            )
    END
    ELSE
    BEGIN
        -- No value provided, let database use its default (e.g., NEWSEQUENTIALID())
        INSERT INTO [${flyway:defaultSchema}].[InstalmentLineAllocation]
            (
                [OrderHeaderPaymentScheduleID],
                [OrderLineID],
                [Amount],
                [Percent]
            )
        OUTPUT INSERTED.[ID] INTO @InsertedRow
        VALUES
            (
                @OrderHeaderPaymentScheduleID,
                @OrderLineID,
                @Amount,
                CASE WHEN @Percent_Clear = 1 THEN NULL ELSE ISNULL(@Percent, NULL) END
            )
    END
    -- return the new record from the base view, which might have some calculated fields
    SELECT * FROM [${flyway:defaultSchema}].[vwInstalmentLineAllocations] WHERE [ID] = (SELECT [ID] FROM @InsertedRow)
END

GO


REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

/* spCreate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

/* spUpdate SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: spUpdateInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- UPDATE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation];

GO


CREATE PROCEDURE [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation]
    @ID uniqueidentifier,
    @OrderHeaderPaymentScheduleID uniqueidentifier = NULL,
    @OrderLineID uniqueidentifier = NULL,
    @Amount decimal(18, 2) = NULL,
    @Percent_Clear bit = 0,
    @Percent decimal(9, 4) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[InstalmentLineAllocation]
    SET
        [OrderHeaderPaymentScheduleID] = ISNULL(@OrderHeaderPaymentScheduleID, [OrderHeaderPaymentScheduleID]),
        [OrderLineID] = ISNULL(@OrderLineID, [OrderLineID]),
        [Amount] = ISNULL(@Amount, [Amount]),
        [Percent] = CASE WHEN @Percent_Clear = 1 THEN NULL ELSE ISNULL(@Percent, [Percent]) END
    WHERE
        [ID] = @ID

    -- Check if the update was successful
    IF @@ROWCOUNT = 0
        -- Nothing was updated, return no rows, but column structure from base view intact, semantically correct this way.
        SELECT TOP 0 * FROM [${flyway:defaultSchema}].[vwInstalmentLineAllocations] WHERE 1=0
    ELSE
        -- Return the updated record so the caller can see the updated values and any calculated fields
        SELECT
                                        *
                                    FROM
                                        [${flyway:defaultSchema}].[vwInstalmentLineAllocations]
                                    WHERE
                                        [ID] = @ID
                                    
END

GO


REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration]

GO


------------------------------------------------------------
----- TRIGGER FOR __mj_UpdatedAt field for the InstalmentLineAllocation table
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateInstalmentLineAllocation]', 'TR') IS NOT NULL
    DROP TRIGGER [${flyway:defaultSchema}].[trgUpdateInstalmentLineAllocation];

GO


CREATE TRIGGER [${flyway:defaultSchema}].trgUpdateInstalmentLineAllocation
ON [${flyway:defaultSchema}].[InstalmentLineAllocation]
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE
        [${flyway:defaultSchema}].[InstalmentLineAllocation]
    SET
        __mj_UpdatedAt = GETUTCDATE()
    FROM
        [${flyway:defaultSchema}].[InstalmentLineAllocation] AS _organicTable
    INNER JOIN
        INSERTED AS I ON
        _organicTable.[ID] = I.[ID];
END;

GO


/* spUpdate Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

/* spDelete SQL for MJ_BizApps_Orders: Instalment Line Allocations */
-----------------------------------------------------------------
-- SQL Code Generation
-- Entity: MJ_BizApps_Orders: Instalment Line Allocations

-- Item: spDeleteInstalmentLineAllocation
--
-- This was generated by the MemberJunction CodeGen tool.
-- This file should NOT be edited by hand.
-----------------------------------------------------------------

------------------------------------------------------------
----- DELETE PROCEDURE FOR InstalmentLineAllocation
------------------------------------------------------------
IF OBJECT_ID('[${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation]', 'P') IS NOT NULL
    DROP PROCEDURE [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation];

GO


CREATE PROCEDURE [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation]
    @ID uniqueidentifier
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM
        [${flyway:defaultSchema}].[InstalmentLineAllocation]
    WHERE
        [ID] = @ID


    -- Check if the delete was successful
    IF @@ROWCOUNT = 0
        SELECT NULL AS [ID] -- Return NULL for all primary key fields to indicate no record was deleted
    ELSE
        SELECT @ID AS [ID] -- Return the primary key values to indicate we successfully deleted the record
END

GO


REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

/* spDelete Permissions for MJ_BizApps_Orders: Instalment Line Allocations */

REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation] FROM [cdp_Developer]
REVOKE EXECUTE ON [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation] FROM [cdp_Integration]
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteInstalmentLineAllocation] TO [cdp_Developer], [cdp_Integration];

GO


/* SQL text to insert 5 new entity field(s) */

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '91e07bfb-32be-484b-8402-4dca91eefba9' OR (EntityID = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND Name = 'OrderHeaderPaymentSchedule')) BEGIN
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
            '91e07bfb-32be-484b-8402-4dca91eefba9',
            '9915A9E7-6BC6-4518-BAEA-206B18C86622', -- Entity: MJ_BizApps_Orders: External Invoices
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '9915A9E7-6BC6-4518-BAEA-206B18C86622'),
            'OrderHeaderPaymentSchedule',
            'Order Header Payment Schedule',
            NULL,
            'nvarchar',
            80,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c500eff2-8bc1-41bb-aed5-5f2a4df5543f' OR (EntityID = '83A06268-2C96-400F-9CC8-21EEEF6654D1' AND Name = 'OrderHeaderPaymentSchedule')) BEGIN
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
            'c500eff2-8bc1-41bb-aed5-5f2a4df5543f',
            '83A06268-2C96-400F-9CC8-21EEEF6654D1', -- Entity: MJ_BizApps_Orders: Payment Lines
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '83A06268-2C96-400F-9CC8-21EEEF6654D1'),
            'OrderHeaderPaymentSchedule',
            'Order Header Payment Schedule',
            NULL,
            'nvarchar',
            80,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd91e42b7-fbd3-4c79-b4f4-5cec9db3085a' OR (EntityID = '3CE400FF-48BE-43CD-87CB-610E180E24E3' AND Name = 'OrderHeaderPaymentSchedule')) BEGIN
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
            'd91e42b7-fbd3-4c79-b4f4-5cec9db3085a',
            '3CE400FF-48BE-43CD-87CB-610E180E24E3', -- Entity: MJ_BizApps_Orders: Instalment Line Billings
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '3CE400FF-48BE-43CD-87CB-610E180E24E3'),
            'OrderHeaderPaymentSchedule',
            'Order Header Payment Schedule',
            NULL,
            'nvarchar',
            80,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '414dad34-dd8f-44db-9da8-fea1defb9e74' OR (EntityID = '0E13E45B-0FF1-4B09-8919-CE576829E178' AND Name = 'AppliesToPaymentSchedule')) BEGIN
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
            '414dad34-dd8f-44db-9da8-fea1defb9e74',
            '0E13E45B-0FF1-4B09-8919-CE576829E178', -- Entity: MJ_BizApps_Orders: Order Concessions
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '0E13E45B-0FF1-4B09-8919-CE576829E178'),
            'AppliesToPaymentSchedule',
            'Applies To Payment Schedule',
            NULL,
            'nvarchar',
            80,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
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

      IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1e05dcf9-1329-4d02-9ea0-6af1c5cf7a0f' OR (EntityID = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND Name = 'OrderHeaderPaymentSchedule')) BEGIN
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
            '1e05dcf9-1329-4d02-9ea0-6af1c5cf7a0f',
            'A43999B7-1427-4F1A-B366-DF7F7A389ABA', -- Entity: MJ_BizApps_Orders: Instalment Line Allocations
            (SELECT COALESCE(MAX([Sequence]), 0) + 1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'),
            'OrderHeaderPaymentSchedule',
            'Order Header Payment Schedule',
            NULL,
            'nvarchar',
            80,
            0,
            0,
            1,
            NULL,
            0,
            0,
            1,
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

/* Set field properties for entity */

               UPDATE [${mjSchema}].[EntityField]
               SET DefaultInView = 1
               WHERE ID = '1E05DCF9-1329-4D02-9EA0-6AF1C5CF7A0F'
               AND AutoUpdateDefaultInView = 1;

/* Set categories for 1 fields */

-- UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.OrderHeaderPaymentSchedule 
UPDATE [${mjSchema}].[EntityField]
SET 
   Category = 'Instalment',
   GeneratedFormSection = 'Category',
   DisplayName = 'Payment Schedule'
WHERE 
   ID = '1E05DCF9-1329-4D02-9EA0-6AF1C5CF7A0F';

GO


