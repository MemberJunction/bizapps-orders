-- =============================================================================
-- V202612311400 — Standing Orders (Product.EditionNumber + 3 tables)
-- =============================================================================
-- Adds Standing Orders schema per the approved v2 design:
--   1. Product.EditionNumber (INT NULL > 0) + IX_Product_SuccessorProductID
--   2. StandingOrder (3 mutually exclusive payment modes: Free, Saved Card/ACH, Invoice Terms; MaxEditions; pause/end lifecycle)
--   3. StandingOrderLine (nullable line overrides: Status, Pause*, StartDate, EndDate, MaxEditions)
--   4. StandingOrderFulfillment (UQ_StandingOrderFulfillment_Line_Product guarantees no edition ever ships twice)
--
-- Plain DDL (no existence guards); CodeGen SQL folded below the banner.
-- =============================================================================

ALTER TABLE [${flyway:defaultSchema}].[Product]
    ADD [EditionNumber] INT NULL CONSTRAINT [CK_Product_EditionNumber] CHECK ([EditionNumber] IS NULL OR [EditionNumber] > 0);
GO
CREATE INDEX [IX_Product_SuccessorProductID] ON [${flyway:defaultSchema}].[Product]([SuccessorProductID]) WHERE [SuccessorProductID] IS NOT NULL;
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Ordinal edition number within a physical product SuccessorProductID series (strictly increasing along the chain).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'Product', @level2type = N'COLUMN', @level2name = N'EditionNumber';
GO

CREATE TABLE [${flyway:defaultSchema}].[StandingOrder] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_StandingOrder_ID] DEFAULT (newsequentialid()),
    [StandingOrderNumber] NVARCHAR(40) NOT NULL,
    [CompanyID] UNIQUEIDENTIFIER NOT NULL,
    [BillToPersonID] UNIQUEIDENTIFIER NULL,
    [BillToOrganizationID] UNIQUEIDENTIFIER NULL,
    [ShipToPersonID] UNIQUEIDENTIFIER NULL,
    [ShipToOrganizationID] UNIQUEIDENTIFIER NULL,
    [ShipToAddressID] UNIQUEIDENTIFIER NULL,
    [BillToAddressID] UNIQUEIDENTIFIER NULL,
    [IsFreeOrder] BIT NOT NULL CONSTRAINT [DF_StandingOrder_IsFreeOrder] DEFAULT (0),
    [FreeOrderReason] NVARCHAR(500) NULL,
    [CustomerPaymentMethodID] UNIQUEIDENTIFIER NULL,
    [PaymentTermsTypeID] UNIQUEIDENTIFIER NULL,
    [MaxEditions] INT NULL,
    [StartDate] DATE NOT NULL,
    [EndDate] DATE NULL,
    [Status] NVARCHAR(20) NOT NULL CONSTRAINT [DF_StandingOrder_Status] DEFAULT ('Active'),
    [PauseReason] NVARCHAR(500) NULL,
    [PauseSource] NVARCHAR(20) NULL,
    [PausedAt] DATETIMEOFFSET NULL,
    [PausedByUserID] UNIQUEIDENTIFIER NULL,
    [EndedAt] DATETIMEOFFSET NULL,
    [EndReason] NVARCHAR(500) NULL,
    [OwnerUserID] UNIQUEIDENTIFIER NULL,
    [SalesRepUserID] UNIQUEIDENTIFIER NULL,
    [LastRunAt] DATETIMEOFFSET NULL,
    [Notes] NVARCHAR(MAX) NULL,
    CONSTRAINT [PK_StandingOrder] PRIMARY KEY ([ID]),
    CONSTRAINT [UQ_StandingOrder_Number] UNIQUE ([StandingOrderNumber]),
    CONSTRAINT [FK_StandingOrder_Company] FOREIGN KEY ([CompanyID]) REFERENCES [${mjSchema}].[Company]([ID]),
    CONSTRAINT [FK_StandingOrder_BillToPerson] FOREIGN KEY ([BillToPersonID]) REFERENCES [__mj_BizAppsCommon].[Person]([ID]),
    CONSTRAINT [FK_StandingOrder_BillToOrg] FOREIGN KEY ([BillToOrganizationID]) REFERENCES [__mj_BizAppsCommon].[Organization]([ID]),
    CONSTRAINT [FK_StandingOrder_ShipToPerson] FOREIGN KEY ([ShipToPersonID]) REFERENCES [__mj_BizAppsCommon].[Person]([ID]),
    CONSTRAINT [FK_StandingOrder_ShipToOrg] FOREIGN KEY ([ShipToOrganizationID]) REFERENCES [__mj_BizAppsCommon].[Organization]([ID]),
    CONSTRAINT [FK_StandingOrder_ShipToAddress] FOREIGN KEY ([ShipToAddressID]) REFERENCES [__mj_BizAppsCommon].[Address]([ID]),
    CONSTRAINT [FK_StandingOrder_BillToAddress] FOREIGN KEY ([BillToAddressID]) REFERENCES [__mj_BizAppsCommon].[Address]([ID]),
    CONSTRAINT [FK_StandingOrder_CPM] FOREIGN KEY ([CustomerPaymentMethodID]) REFERENCES [${flyway:defaultSchema}].[CustomerPaymentMethod]([ID]),
    CONSTRAINT [FK_StandingOrder_PaymentTerms] FOREIGN KEY ([PaymentTermsTypeID]) REFERENCES [${flyway:defaultSchema}].[PaymentTermsType]([ID]),
    CONSTRAINT [FK_StandingOrder_PausedBy] FOREIGN KEY ([PausedByUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [FK_StandingOrder_Owner] FOREIGN KEY ([OwnerUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [FK_StandingOrder_SalesRep] FOREIGN KEY ([SalesRepUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [CK_StandingOrder_Status] CHECK ([Status] IN ('Active', 'Paused', 'Ended')),
    CONSTRAINT [CK_StandingOrder_BillTo] CHECK ([BillToPersonID] IS NOT NULL OR [BillToOrganizationID] IS NOT NULL),
    CONSTRAINT [CK_StandingOrder_Dates] CHECK ([EndDate] IS NULL OR [EndDate] >= [StartDate]),
    CONSTRAINT [CK_StandingOrder_MaxEditions] CHECK ([MaxEditions] IS NULL OR [MaxEditions] > 0),
    CONSTRAINT [CK_StandingOrder_PaymentMode] CHECK (([IsFreeOrder] = 1 AND [FreeOrderReason] IS NOT NULL AND [CustomerPaymentMethodID] IS NULL AND [PaymentTermsTypeID] IS NULL) OR ([IsFreeOrder] = 0 AND [CustomerPaymentMethodID] IS NOT NULL AND [PaymentTermsTypeID] IS NULL) OR ([IsFreeOrder] = 0 AND [CustomerPaymentMethodID] IS NULL AND [PaymentTermsTypeID] IS NOT NULL)),
    CONSTRAINT [CK_StandingOrder_Paused] CHECK ([Status] <> 'Paused' OR ([PauseReason] IS NOT NULL AND [PausedAt] IS NOT NULL)),
    CONSTRAINT [CK_StandingOrder_PauseSource] CHECK ([PauseSource] IS NULL OR [PauseSource] IN ('Manual', 'CRMSignal', 'PaymentFailure', 'Customer'))
);
GO
CREATE INDEX [IX_StandingOrder_Status] ON [${flyway:defaultSchema}].[StandingOrder]([Status]) INCLUDE ([StartDate], [EndDate]);
GO
CREATE INDEX [IX_StandingOrder_BillToOrg] ON [${flyway:defaultSchema}].[StandingOrder]([BillToOrganizationID]);
GO
CREATE INDEX [IX_StandingOrder_BillToPerson] ON [${flyway:defaultSchema}].[StandingOrder]([BillToPersonID]);
GO
CREATE INDEX [IX_StandingOrder_CPM] ON [${flyway:defaultSchema}].[StandingOrder]([CustomerPaymentMethodID]);
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Standing commitment to ship future editions of tracked physical product series automatically under one of three mutually exclusive payment modes (Free, Saved Card/ACH, or Invoice Terms).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the standing order.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Human-readable standing order number (e.g., SO-000123).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'StandingOrderNumber';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Selling company for generated orders.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'CompanyID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Individual billed for generated orders.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'BillToPersonID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Organization billed for generated orders.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'BillToOrganizationID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Recipient Person when different from Bill-To.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'ShipToPersonID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Recipient Organization when different from Bill-To.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'ShipToOrganizationID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional pinned shipping address; NULL resolves the recipient current default address at run time.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'ShipToAddressID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional pinned billing address; NULL resolves the bill-to current default address at run time.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'BillToAddressID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Payment Mode 1: generates complimentary free orders (100% giveaway discount, $0 AR).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'IsFreeOrder';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Required reason copied to generated free orders when IsFreeOrder = 1.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'FreeOrderReason';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Payment Mode 2: saved tokenized card or ACH method charged off-session before confirm.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'CustomerPaymentMethodID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Payment Mode 3: invoice terms (e.g., Net 30) booking AR and issuing an invoice at confirm.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'PaymentTermsTypeID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional default cap on ordered editions per line; overridden by StandingOrderLine.MaxEditions.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'MaxEditions';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Inclusive date when this standing order becomes eligible to run.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'StartDate';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional inclusive end date after which the standing order auto-ends.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'EndDate';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Header lifecycle state gating all lines: Active, Paused, or Ended.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'Status';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Required explanation when Status is Paused.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'PauseReason';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Origin of pause: Manual, CRMSignal, PaymentFailure, or Customer.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'PauseSource';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp when the standing order was paused.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'PausedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'User who paused the standing order.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'PausedByUserID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp when the standing order ended.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'EndedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Reason the standing order ended.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'EndReason';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Account director or owner assigned review Tasks; falls back to StandingOrderReviewRole.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'OwnerUserID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Sales rep copied to generated OrderHeader.SalesRepUserID.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'SalesRepUserID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Watermark timestamp of the last non-preview run.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'LastRunAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Internal notes.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrder', @level2type = N'COLUMN', @level2name = N'Notes';
GO

CREATE TABLE [${flyway:defaultSchema}].[StandingOrderLine] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_StandingOrderLine_ID] DEFAULT (newsequentialid()),
    [StandingOrderID] UNIQUEIDENTIFIER NOT NULL,
    [LineNumber] INT NOT NULL,
    [TrackedProductID] UNIQUEIDENTIFIER NOT NULL,
    [IncludeCurrentEdition] BIT NOT NULL CONSTRAINT [DF_StandingOrderLine_IncludeCurrentEdition] DEFAULT (0),
    [Quantity] DECIMAL(18,4) NOT NULL,
    [MinQuantity] DECIMAL(18,4) NULL,
    [MaxQuantity] DECIMAL(18,4) NULL,
    [MaxUnitPrice] DECIMAL(19,4) NULL,
    [Status] NVARCHAR(20) NULL,
    [PauseReason] NVARCHAR(500) NULL,
    [PauseSource] NVARCHAR(20) NULL,
    [PausedAt] DATETIMEOFFSET NULL,
    [PausedByUserID] UNIQUEIDENTIFIER NULL,
    [StartDate] DATE NULL,
    [EndDate] DATE NULL,
    [MaxEditions] INT NULL,
    [Notes] NVARCHAR(MAX) NULL,
    CONSTRAINT [PK_StandingOrderLine] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_StandingOrderLine_StandingOrder] FOREIGN KEY ([StandingOrderID]) REFERENCES [${flyway:defaultSchema}].[StandingOrder]([ID]),
    CONSTRAINT [FK_StandingOrderLine_Product] FOREIGN KEY ([TrackedProductID]) REFERENCES [${flyway:defaultSchema}].[Product]([ID]),
    CONSTRAINT [FK_SOL_PausedBy] FOREIGN KEY ([PausedByUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [UQ_StandingOrderLine_Order_LineNumber] UNIQUE ([StandingOrderID], [LineNumber]),
    CONSTRAINT [CK_StandingOrderLine_Quantity] CHECK ([Quantity] > 0),
    CONSTRAINT [CK_StandingOrderLine_Bounds] CHECK (([MinQuantity] IS NULL OR ([MinQuantity] > 0 AND [MinQuantity] <= [Quantity])) AND ([MaxQuantity] IS NULL OR [MaxQuantity] >= [Quantity])),
    CONSTRAINT [CK_StandingOrderLine_MaxPrice] CHECK ([MaxUnitPrice] IS NULL OR [MaxUnitPrice] >= 0),
    CONSTRAINT [CK_SOL_Status] CHECK ([Status] IS NULL OR [Status] IN ('Active', 'Paused', 'Ended')),
    CONSTRAINT [CK_SOL_Paused] CHECK ([Status] IS NULL OR [Status] <> 'Paused' OR ([PauseReason] IS NOT NULL AND [PausedAt] IS NOT NULL)),
    CONSTRAINT [CK_SOL_PauseSource] CHECK ([PauseSource] IS NULL OR [PauseSource] IN ('Manual', 'CRMSignal', 'PaymentFailure', 'Customer')),
    CONSTRAINT [CK_SOL_Dates] CHECK ([EndDate] IS NULL OR [StartDate] IS NULL OR [EndDate] >= [StartDate]),
    CONSTRAINT [CK_SOL_MaxEditions] CHECK ([MaxEditions] IS NULL OR [MaxEditions] > 0)
);
GO
CREATE INDEX [IX_StandingOrderLine_TrackedProductID] ON [${flyway:defaultSchema}].[StandingOrderLine]([TrackedProductID]);
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Tracks one product edition series on a standing order with optional nullable line-level overrides (Status, Pause*, StartDate, EndDate, MaxEditions).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the standing order line.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Parent standing order.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'StandingOrderID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Line position within the standing order.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'LineNumber';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Baseline product edition at signup; editions along its SuccessorProductID chain qualify.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'TrackedProductID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when TrackedProductID itself should also ship on the first eligible run.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'IncludeCurrentEdition';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Quantity to ship per qualifying edition.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'Quantity';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional lower bound for Quantity edits.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'MinQuantity';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional upper bound for Quantity edits.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'MaxQuantity';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional unit price cap; engine price above this holds the line with PriceCapExceeded.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'MaxUnitPrice';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional line-level status override; NULL inherits from header (header always gates).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'Status';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Required reason when line Status is Paused.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'PauseReason';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Origin of a line-level pause.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'PauseSource';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp when this line was paused.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'PausedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'User who paused this line.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'PausedByUserID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional line-level start date narrowing the header StartDate.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'StartDate';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional line-level end date narrowing the header EndDate.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'EndDate';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional line-level edition cap overriding StandingOrder.MaxEditions.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'MaxEditions';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Internal line notes.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderLine', @level2type = N'COLUMN', @level2name = N'Notes';
GO

CREATE TABLE [${flyway:defaultSchema}].[StandingOrderFulfillment] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_StandingOrderFulfillment_ID] DEFAULT (newsequentialid()),
    [StandingOrderLineID] UNIQUEIDENTIFIER NOT NULL,
    [FulfilledProductID] UNIQUEIDENTIFIER NOT NULL,
    [EditionNumber] INT NULL,
    [Status] NVARCHAR(20) NOT NULL,
    [HoldReason] NVARCHAR(30) NULL,
    [SkipReason] NVARCHAR(30) NULL,
    [OrderHeaderID] UNIQUEIDENTIFIER NULL,
    [OrderLineID] UNIQUEIDENTIFIER NULL,
    [Quantity] DECIMAL(18,4) NOT NULL,
    [UnitPrice] DECIMAL(19,4) NULL,
    [RunAsOfDate] DATE NOT NULL,
    [ProcessedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF_StandingOrderFulfillment_ProcessedAt] DEFAULT (sysdatetimeoffset()),
    [ResolvedAt] DATETIMEOFFSET NULL,
    [ResolvedByUserID] UNIQUEIDENTIFIER NULL,
    [Notes] NVARCHAR(MAX) NULL,
    CONSTRAINT [PK_StandingOrderFulfillment] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_SOF_StandingOrderLine] FOREIGN KEY ([StandingOrderLineID]) REFERENCES [${flyway:defaultSchema}].[StandingOrderLine]([ID]),
    CONSTRAINT [FK_SOF_Product] FOREIGN KEY ([FulfilledProductID]) REFERENCES [${flyway:defaultSchema}].[Product]([ID]),
    CONSTRAINT [FK_SOF_OrderHeader] FOREIGN KEY ([OrderHeaderID]) REFERENCES [${flyway:defaultSchema}].[OrderHeader]([ID]),
    CONSTRAINT [FK_SOF_OrderLine] FOREIGN KEY ([OrderLineID]) REFERENCES [${flyway:defaultSchema}].[OrderLine]([ID]),
    CONSTRAINT [FK_SOF_ResolvedBy] FOREIGN KEY ([ResolvedByUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [UQ_StandingOrderFulfillment_Line_Product] UNIQUE ([StandingOrderLineID], [FulfilledProductID]),
    CONSTRAINT [CK_SOF_Status] CHECK ([Status] IN ('Ordered', 'Held', 'Skipped', 'Cancelled')),
    CONSTRAINT [CK_SOF_Ordered] CHECK ([Status] <> 'Ordered' OR ([OrderHeaderID] IS NOT NULL AND [OrderLineID] IS NOT NULL)),
    CONSTRAINT [CK_SOF_Held] CHECK ([Status] <> 'Held' OR [HoldReason] IS NOT NULL),
    CONSTRAINT [CK_SOF_Skipped] CHECK ([Status] <> 'Skipped' OR [SkipReason] IS NOT NULL),
    CONSTRAINT [CK_SOF_Quantity] CHECK ([Quantity] > 0)
);
GO
CREATE INDEX [IX_SOF_OrderHeaderID] ON [${flyway:defaultSchema}].[StandingOrderFulfillment]([OrderHeaderID]);
GO
CREATE INDEX [IX_SOF_Held] ON [${flyway:defaultSchema}].[StandingOrderFulfillment]([Status]) WHERE [Status] = 'Held';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Records the single permanent decision (Ordered, Held, Skipped, Cancelled) per (StandingOrderLineID, FulfilledProductID) inside the order-creation transaction so no edition is ever shipped twice.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the standing order fulfillment.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Standing order line being decided.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'StandingOrderLineID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Specific product edition decided.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'FulfilledProductID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Product.EditionNumber stamped at write time.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'EditionNumber';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Decision state: Ordered, Held, Skipped, or Cancelled.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'Status';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Reason the edition is held for human action.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'HoldReason';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Reason the edition was permanently skipped.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'SkipReason';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Generated (possibly combined) OrderHeader for Ordered or Draft-Held rows.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'OrderHeaderID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Generated OrderLine.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'OrderLineID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Quantity ordered or held.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'Quantity';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Engine unit price observed at run time (evidence for PriceCapExceeded holds).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'UnitPrice';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Business as-of date of the run that created this row.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'RunAsOfDate';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp when this decision row was recorded.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'ProcessedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp when a Held row was resolved.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'ResolvedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'User who resolved a Held row.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'ResolvedByUserID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Internal resolution notes.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'StandingOrderFulfillment', @level2type = N'COLUMN', @level2name = N'Notes';
GO


-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Standing Orders */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('a1e3a058-b64d-416e-8c7b-8d0aaff11658', 'MJ_BizApps_Orders: Standing Orders', 'Standing Orders', 'Standing commitment to ship future editions of tracked physical product series automatically under one of three mutually exclusive payment modes (Free, Saved Card/ACH, or Invoice Terms).', NULL, 'StandingOrder', 'vwStandingOrders', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'a1e3a058-b64d-416e-8c7b-8d0aaff11658', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a1e3a058-b64d-416e-8c7b-8d0aaff11658', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a1e3a058-b64d-416e-8c7b-8d0aaff11658', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a1e3a058-b64d-416e-8c7b-8d0aaff11658', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[StandingOrder] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_StandingOrder___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[StandingOrder] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_StandingOrder___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '940a8f53-ff25-4db1-8a8e-85dfcca24e7d' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('940a8f53-ff25-4db1-8a8e-85dfcca24e7d','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ID','ID','Unique identifier for the standing order.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd7c380fe-746f-4b30-84a2-d4102191f067' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'StandingOrderNumber')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('d7c380fe-746f-4b30-84a2-d4102191f067','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'StandingOrderNumber','Standing Order Number','Human-readable standing order number (e.g., SO-000123).','nvarchar',80,0,0,0,NULL,0,1,0,0,NULL,NULL,1,1,0,1,0,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd63964cc-0586-4025-8ef1-a47dfefae9a8' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'CompanyID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('d63964cc-0586-4025-8ef1-a47dfefae9a8','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'CompanyID','Company ID','Selling company for generated orders.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'D4238F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6eb4695b-666a-4929-8848-78768b1e5dc7' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'BillToPersonID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('6eb4695b-666a-4929-8848-78768b1e5dc7','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToPersonID','Bill To Person ID','Individual billed for generated orders.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '704e4e8c-c89a-4a24-802b-98f916daf29d' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'BillToOrganizationID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('704e4e8c-c89a-4a24-802b-98f916daf29d','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToOrganizationID','Bill To Organization ID','Organization billed for generated orders.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'C70448F9-9792-41D7-A82C-784B66429D54','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8abaf68d-a46d-4896-8fba-4e2bbf307052' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'ShipToPersonID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('8abaf68d-a46d-4896-8fba-4e2bbf307052','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToPersonID','Ship To Person ID','Recipient Person when different from Bill-To.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e466137c-89d5-45ff-8cf5-91ad2f34aed3' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'ShipToOrganizationID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('e466137c-89d5-45ff-8cf5-91ad2f34aed3','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToOrganizationID','Ship To Organization ID','Recipient Organization when different from Bill-To.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'C70448F9-9792-41D7-A82C-784B66429D54','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '95f550ed-09df-4f89-856e-e566cd313cc1' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'ShipToAddressID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('95f550ed-09df-4f89-856e-e566cd313cc1','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToAddressID','Ship To Address ID','Optional pinned shipping address; NULL resolves the recipient current default address at run time.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'61B5C6FB-7317-46D1-8E05-F669B7BC6F3E','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '0b4d7ebf-ea65-4a04-82a2-375c31caa555' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'BillToAddressID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('0b4d7ebf-ea65-4a04-82a2-375c31caa555','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToAddressID','Bill To Address ID','Optional pinned billing address; NULL resolves the bill-to current default address at run time.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'61B5C6FB-7317-46D1-8E05-F669B7BC6F3E','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3de15676-e07a-42bf-8152-dc1e5176a45e' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'IsFreeOrder')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3de15676-e07a-42bf-8152-dc1e5176a45e','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'IsFreeOrder','Is Free Order','Payment Mode 1: generates complimentary free orders (100% giveaway discount, $0 AR).','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3390a6a0-3c23-4fb3-882e-e5b01b0ec98f' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'FreeOrderReason')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3390a6a0-3c23-4fb3-882e-e5b01b0ec98f','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'FreeOrderReason','Free Order Reason','Required reason copied to generated free orders when IsFreeOrder = 1.','nvarchar',1000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'da28a7ee-c1c1-4b7d-86ab-f358b889e31d' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'CustomerPaymentMethodID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('da28a7ee-c1c1-4b7d-86ab-f358b889e31d','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'CustomerPaymentMethodID','Customer Payment Method ID','Payment Mode 2: saved tokenized card or ACH method charged off-session before confirm.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'C96F379A-3E15-4DE5-BA94-4ECC90960C6D','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6100a671-7da0-47bf-8e7f-920bac8ccff4' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'PaymentTermsTypeID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('6100a671-7da0-47bf-8e7f-920bac8ccff4','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PaymentTermsTypeID','Payment Terms Type ID','Payment Mode 3: invoice terms (e.g., Net 30) booking AR and issuing an invoice at confirm.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'F6B29704-686E-47BF-B01C-61F7B99BDFFD','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '67fbd89d-70a4-4613-8f18-26760a86759b' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'MaxEditions')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('67fbd89d-70a4-4613-8f18-26760a86759b','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'MaxEditions','Max Editions','Optional default cap on ordered editions per line; overridden by StandingOrderLine.MaxEditions.','int',4,10,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '91e3a4c1-0b60-4075-81a1-33d43472b88b' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'StartDate')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('91e3a4c1-0b60-4075-81a1-33d43472b88b','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'StartDate','Start Date','Inclusive date when this standing order becomes eligible to run.','date',3,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8c73cf84-6527-4570-85b7-0b24914a1e11' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'EndDate')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('8c73cf84-6527-4570-85b7-0b24914a1e11','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'EndDate','End Date','Optional inclusive end date after which the standing order auto-ends.','date',3,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7ec370e1-8129-4ec5-8660-fc2c161a7c6f' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'Status')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7ec370e1-8129-4ec5-8660-fc2c161a7c6f','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'Status','Status','Header lifecycle state gating all lines: Active, Paused, or Ended.','nvarchar',40,0,0,0,'(''Active'')',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('9f770c89-5d81-44ed-8d51-acb27fbd5b43','7ec370e1-8129-4ec5-8660-fc2c161a7c6f',1,'Active','Active',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('6d8aa73c-5b48-4b2a-8fe7-fab90a9046aa','7ec370e1-8129-4ec5-8660-fc2c161a7c6f',2,'Paused','Paused',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('53979257-9181-4eb0-8d4b-117d28728f24','7ec370e1-8129-4ec5-8660-fc2c161a7c6f',3,'Ended','Ended',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7f69d380-166b-48a4-8643-c38e7f6d0d25' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'PauseReason')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7f69d380-166b-48a4-8643-c38e7f6d0d25','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PauseReason','Pause Reason','Required explanation when Status is Paused.','nvarchar',1000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fd097c01-299d-42d3-8574-316a04a297dd' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'PauseSource')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fd097c01-299d-42d3-8574-316a04a297dd','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PauseSource','Pause Source','Origin of pause: Manual, CRMSignal, PaymentFailure, or Customer.','nvarchar',40,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('b3db6da1-1401-418c-8c8c-cb303dba9a37','fd097c01-299d-42d3-8574-316a04a297dd',1,'Manual','Manual',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('50575759-722b-492c-8cc2-b5cd2409f4bd','fd097c01-299d-42d3-8574-316a04a297dd',2,'CRMSignal','CRMSignal',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('435c6672-6654-4c88-8e61-326e90602444','fd097c01-299d-42d3-8574-316a04a297dd',3,'PaymentFailure','PaymentFailure',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('4a79d589-1229-46c6-8841-66a355a6f46a','fd097c01-299d-42d3-8574-316a04a297dd',4,'Customer','Customer',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e1a14bc1-9984-4b76-8b70-6fb56dc91de0' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'PausedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('e1a14bc1-9984-4b76-8b70-6fb56dc91de0','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PausedAt','Paused At','Timestamp when the standing order was paused.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'aa51b1ae-dd2f-4dc1-8c2d-9defd4e9b33e' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'PausedByUserID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('aa51b1ae-dd2f-4dc1-8c2d-9defd4e9b33e','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PausedByUserID','Paused By User ID','User who paused the standing order.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '06f2e27a-2f8b-4c65-89f8-84750eac00a4' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'EndedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('06f2e27a-2f8b-4c65-89f8-84750eac00a4','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'EndedAt','Ended At','Timestamp when the standing order ended.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1194bbe0-3c79-442c-8821-d542db3328d2' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'EndReason')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('1194bbe0-3c79-442c-8821-d542db3328d2','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'EndReason','End Reason','Reason the standing order ended.','nvarchar',1000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '82102e27-d35f-4db7-85c0-64537d5fd9b4' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'OwnerUserID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('82102e27-d35f-4db7-85c0-64537d5fd9b4','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'OwnerUserID','Owner User ID','Account director or owner assigned review Tasks; falls back to StandingOrderReviewRole.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '36a8d667-9703-4aa8-8224-23c34433437b' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'SalesRepUserID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('36a8d667-9703-4aa8-8224-23c34433437b','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'SalesRepUserID','Sales Rep User ID','Sales rep copied to generated OrderHeader.SalesRepUserID.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '07baf2aa-71df-4fa5-8b16-beac54fe3595' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'LastRunAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('07baf2aa-71df-4fa5-8b16-beac54fe3595','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'LastRunAt','Last Run At','Watermark timestamp of the last non-preview run.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f4964859-31ab-4527-804a-ab30f0b7fca5' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'Notes')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f4964859-31ab-4527-804a-ab30f0b7fca5','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'Notes','Notes','Internal notes.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'db621f6a-e0f2-4c34-8263-30ff3d27bcea' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('db621f6a-e0f2-4c34-8263-30ff3d27bcea','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a958f10d-7e50-40ee-8961-3c4f19238885' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a958f10d-7e50-40ee-8961-3c4f19238885','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f1d31eb9-e1b2-4ec2-86e0-c590df57c3cf' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'Company')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f1d31eb9-e1b2-4ec2-86e0-c590df57c3cf','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'Company','Company',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '49a7a1ff-e30e-49b3-8111-063c2507111d' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'BillToPerson')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('49a7a1ff-e30e-49b3-8111-063c2507111d','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToPerson','Bill To Person',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c32bdaa5-5fab-4706-8bcb-20c97a4f2050' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'BillToOrganization')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('c32bdaa5-5fab-4706-8bcb-20c97a4f2050','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToOrganization','Bill To Organization',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3b99e96e-f01b-4973-82f6-bda8ac028f8c' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'ShipToPerson')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3b99e96e-f01b-4973-82f6-bda8ac028f8c','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToPerson','Ship To Person',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '728d84e8-aa85-42a0-8252-4e4f571348b8' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'ShipToOrganization')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('728d84e8-aa85-42a0-8252-4e4f571348b8','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToOrganization','Ship To Organization',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5515c2e1-aa50-404f-8ca2-eba603b90556' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'ShipToAddress')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('5515c2e1-aa50-404f-8ca2-eba603b90556','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToAddress','Ship To Address',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c0b76b87-e603-47eb-8dee-ca272135748c' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'BillToAddress')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('c0b76b87-e603-47eb-8dee-ca272135748c','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToAddress','Bill To Address',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6855ce46-c2ca-4032-8fe4-1c761cdfd271' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'CustomerPaymentMethod')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('6855ce46-c2ca-4032-8fe4-1c761cdfd271','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'CustomerPaymentMethod','Customer Payment Method',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a82dea39-bad1-4d97-8041-867a92476307' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'PaymentTermsType')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a82dea39-bad1-4d97-8041-867a92476307','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PaymentTermsType','Payment Terms Type',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9b09ec00-2683-4958-86ae-81644780a7ca' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'PausedByUser')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('9b09ec00-2683-4958-86ae-81644780a7ca','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PausedByUser','Paused By User',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '0cf7a76b-7473-4714-86f2-8f2959a2a277' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'OwnerUser')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('0cf7a76b-7473-4714-86f2-8f2959a2a277','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'OwnerUser','Owner User',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '58b782ca-d8a9-4e07-8b31-7effa3628d04' OR (EntityID = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658' AND Name = 'SalesRepUser')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('58b782ca-d8a9-4e07-8b31-7effa3628d04','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'SalesRepUser','Sales Rep User',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwStandingOrders] AS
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
FROM [${flyway:defaultSchema}].[StandingOrder] AS s
INNER JOIN [${mjSchema}].[Company] AS MJCompany_CompanyID ON [s].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_BillToPersonID ON [s].[BillToPersonID] = mjBizAppsCommonPerson_BillToPersonID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_BillToOrganizationID ON [s].[BillToOrganizationID] = mjBizAppsCommonOrganization_BillToOrganizationID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_ShipToPersonID ON [s].[ShipToPersonID] = mjBizAppsCommonPerson_ShipToPersonID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_ShipToOrganizationID ON [s].[ShipToOrganizationID] = mjBizAppsCommonOrganization_ShipToOrganizationID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_ShipToAddressID ON [s].[ShipToAddressID] = mjBizAppsCommonAddress_ShipToAddressID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_BillToAddressID ON [s].[BillToAddressID] = mjBizAppsCommonAddress_BillToAddressID.[ID]
LEFT OUTER JOIN [${flyway:defaultSchema}].[CustomerPaymentMethod] AS mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID ON [s].[CustomerPaymentMethodID] = mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID.[ID]
LEFT OUTER JOIN [${flyway:defaultSchema}].[PaymentTermsType] AS mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID ON [s].[PaymentTermsTypeID] = mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID.[ID]
LEFT OUTER JOIN [${mjSchema}].[User] AS MJUser_PausedByUserID ON [s].[PausedByUserID] = MJUser_PausedByUserID.[ID]
LEFT OUTER JOIN [${mjSchema}].[User] AS MJUser_OwnerUserID ON [s].[OwnerUserID] = MJUser_OwnerUserID.[ID]
LEFT OUTER JOIN [${mjSchema}].[User] AS MJUser_SalesRepUserID ON [s].[SalesRepUserID] = MJUser_SalesRepUserID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrders] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateStandingOrder] ON [${flyway:defaultSchema}].[StandingOrder] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[StandingOrder] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[StandingOrder] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrder]
    @ID UNIQUEIDENTIFIER = NULL,
    @StandingOrderNumber NVARCHAR(40),
    @CompanyID UNIQUEIDENTIFIER,
    @BillToPersonID_Clear BIT = 0,
    @BillToPersonID UNIQUEIDENTIFIER = NULL,
    @BillToOrganizationID_Clear BIT = 0,
    @BillToOrganizationID UNIQUEIDENTIFIER = NULL,
    @ShipToPersonID_Clear BIT = 0,
    @ShipToPersonID UNIQUEIDENTIFIER = NULL,
    @ShipToOrganizationID_Clear BIT = 0,
    @ShipToOrganizationID UNIQUEIDENTIFIER = NULL,
    @ShipToAddressID_Clear BIT = 0,
    @ShipToAddressID UNIQUEIDENTIFIER = NULL,
    @BillToAddressID_Clear BIT = 0,
    @BillToAddressID UNIQUEIDENTIFIER = NULL,
    @IsFreeOrder_Clear BIT = 0,
    @IsFreeOrder BIT = NULL,
    @FreeOrderReason_Clear BIT = 0,
    @FreeOrderReason NVARCHAR(500) = NULL,
    @CustomerPaymentMethodID_Clear BIT = 0,
    @CustomerPaymentMethodID UNIQUEIDENTIFIER = NULL,
    @PaymentTermsTypeID_Clear BIT = 0,
    @PaymentTermsTypeID UNIQUEIDENTIFIER = NULL,
    @MaxEditions_Clear BIT = 0,
    @MaxEditions INT = NULL,
    @StartDate DATE,
    @EndDate_Clear BIT = 0,
    @EndDate DATE = NULL,
    @Status_Clear BIT = 0,
    @Status NVARCHAR(20) = NULL,
    @PauseReason_Clear BIT = 0,
    @PauseReason NVARCHAR(500) = NULL,
    @PauseSource_Clear BIT = 0,
    @PauseSource NVARCHAR(20) = NULL,
    @PausedAt_Clear BIT = 0,
    @PausedAt DATETIMEOFFSET = NULL,
    @PausedByUserID_Clear BIT = 0,
    @PausedByUserID UNIQUEIDENTIFIER = NULL,
    @EndedAt_Clear BIT = 0,
    @EndedAt DATETIMEOFFSET = NULL,
    @EndReason_Clear BIT = 0,
    @EndReason NVARCHAR(500) = NULL,
    @OwnerUserID_Clear BIT = 0,
    @OwnerUserID UNIQUEIDENTIFIER = NULL,
    @SalesRepUserID_Clear BIT = 0,
    @SalesRepUserID UNIQUEIDENTIFIER = NULL,
    @LastRunAt_Clear BIT = 0,
    @LastRunAt DATETIMEOFFSET = NULL,
    @Notes_Clear BIT = 0,
    @Notes NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[StandingOrder] ([ID], [StandingOrderNumber], [CompanyID], [BillToPersonID], [BillToOrganizationID], [ShipToPersonID], [ShipToOrganizationID], [ShipToAddressID], [BillToAddressID], [IsFreeOrder], [FreeOrderReason], [CustomerPaymentMethodID], [PaymentTermsTypeID], [MaxEditions], [StartDate], [EndDate], [Status], [PauseReason], [PauseSource], [PausedAt], [PausedByUserID], [EndedAt], [EndReason], [OwnerUserID], [SalesRepUserID], [LastRunAt], [Notes])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @StandingOrderNumber, @CompanyID, @BillToPersonID, @BillToOrganizationID, @ShipToPersonID, @ShipToOrganizationID, @ShipToAddressID, @BillToAddressID, COALESCE(@IsFreeOrder, (0)), @FreeOrderReason, @CustomerPaymentMethodID, @PaymentTermsTypeID, @MaxEditions, @StartDate, @EndDate, COALESCE(@Status, ('Active')), @PauseReason, @PauseSource, @PausedAt, @PausedByUserID, @EndedAt, @EndReason, @OwnerUserID, @SalesRepUserID, @LastRunAt, @Notes);
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrders] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrder] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrder]
    @ID UNIQUEIDENTIFIER,
    @StandingOrderNumber NVARCHAR(40) = NULL,
    @CompanyID UNIQUEIDENTIFIER = NULL,
    @BillToPersonID_Clear BIT = 0,
    @BillToPersonID UNIQUEIDENTIFIER = NULL,
    @BillToOrganizationID_Clear BIT = 0,
    @BillToOrganizationID UNIQUEIDENTIFIER = NULL,
    @ShipToPersonID_Clear BIT = 0,
    @ShipToPersonID UNIQUEIDENTIFIER = NULL,
    @ShipToOrganizationID_Clear BIT = 0,
    @ShipToOrganizationID UNIQUEIDENTIFIER = NULL,
    @ShipToAddressID_Clear BIT = 0,
    @ShipToAddressID UNIQUEIDENTIFIER = NULL,
    @BillToAddressID_Clear BIT = 0,
    @BillToAddressID UNIQUEIDENTIFIER = NULL,
    @IsFreeOrder BIT = NULL,
    @FreeOrderReason_Clear BIT = 0,
    @FreeOrderReason NVARCHAR(500) = NULL,
    @CustomerPaymentMethodID_Clear BIT = 0,
    @CustomerPaymentMethodID UNIQUEIDENTIFIER = NULL,
    @PaymentTermsTypeID_Clear BIT = 0,
    @PaymentTermsTypeID UNIQUEIDENTIFIER = NULL,
    @MaxEditions_Clear BIT = 0,
    @MaxEditions INT = NULL,
    @StartDate DATE = NULL,
    @EndDate_Clear BIT = 0,
    @EndDate DATE = NULL,
    @Status NVARCHAR(20) = NULL,
    @PauseReason_Clear BIT = 0,
    @PauseReason NVARCHAR(500) = NULL,
    @PauseSource_Clear BIT = 0,
    @PauseSource NVARCHAR(20) = NULL,
    @PausedAt_Clear BIT = 0,
    @PausedAt DATETIMEOFFSET = NULL,
    @PausedByUserID_Clear BIT = 0,
    @PausedByUserID UNIQUEIDENTIFIER = NULL,
    @EndedAt_Clear BIT = 0,
    @EndedAt DATETIMEOFFSET = NULL,
    @EndReason_Clear BIT = 0,
    @EndReason NVARCHAR(500) = NULL,
    @OwnerUserID_Clear BIT = 0,
    @OwnerUserID UNIQUEIDENTIFIER = NULL,
    @SalesRepUserID_Clear BIT = 0,
    @SalesRepUserID UNIQUEIDENTIFIER = NULL,
    @LastRunAt_Clear BIT = 0,
    @LastRunAt DATETIMEOFFSET = NULL,
    @Notes_Clear BIT = 0,
    @Notes NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[StandingOrder] SET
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
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrders] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrder] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrder] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[StandingOrder] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrder] TO [cdp_Developer], [cdp_Integration];
GO

/* SQL generated to create new entity MJ_BizApps_Orders: Standing Order Lines */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('a5bee297-f932-4f69-8a03-1ffd72e57e52', 'MJ_BizApps_Orders: Standing Order Lines', 'Standing Order Lines', 'Tracks one product edition series on a standing order with optional nullable line-level overrides (Status, Pause*, StartDate, EndDate, MaxEditions).', NULL, 'StandingOrderLine', 'vwStandingOrderLines', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'a5bee297-f932-4f69-8a03-1ffd72e57e52', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a5bee297-f932-4f69-8a03-1ffd72e57e52', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a5bee297-f932-4f69-8a03-1ffd72e57e52', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a5bee297-f932-4f69-8a03-1ffd72e57e52', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[StandingOrderLine] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_StandingOrderLine___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[StandingOrderLine] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_StandingOrderLine___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7f78c314-ec4d-4246-8a0a-d1f32c319448' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7f78c314-ec4d-4246-8a0a-d1f32c319448','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'ID','ID','Unique identifier for the standing order line.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a759852d-ac76-4557-8b68-eaaf7613f98b' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'StandingOrderID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a759852d-ac76-4557-8b68-eaaf7613f98b','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'StandingOrderID','Standing Order ID','Parent standing order.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'a1e3a058-b64d-416e-8c7b-8d0aaff11658','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '75cc7e57-ba15-4607-8c0a-bcf33398dae8' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'LineNumber')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('75cc7e57-ba15-4607-8c0a-bcf33398dae8','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'LineNumber','Line Number','Line position within the standing order.','int',4,10,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6296e937-12fd-4138-87da-9051268f61b3' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'TrackedProductID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('6296e937-12fd-4138-87da-9051268f61b3','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'TrackedProductID','Tracked Product ID','Baseline product edition at signup; editions along its SuccessorProductID chain qualify.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e950d258-3faa-42ee-8cc5-1df6a78f8dc9' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'IncludeCurrentEdition')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('e950d258-3faa-42ee-8cc5-1df6a78f8dc9','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'IncludeCurrentEdition','Include Current Edition','True when TrackedProductID itself should also ship on the first eligible run.','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e3f08d1a-0c13-4eb9-81fa-23168aad795b' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'Quantity')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('e3f08d1a-0c13-4eb9-81fa-23168aad795b','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'Quantity','Quantity','Quantity to ship per qualifying edition.','decimal',9,18,4,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '6062cb19-32f3-4c49-8a32-de48d3667288' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'MinQuantity')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('6062cb19-32f3-4c49-8a32-de48d3667288','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'MinQuantity','Min Quantity','Optional lower bound for Quantity edits.','decimal',9,18,4,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f50b7e34-5107-46b0-87c8-0fe620d9812f' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'MaxQuantity')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f50b7e34-5107-46b0-87c8-0fe620d9812f','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'MaxQuantity','Max Quantity','Optional upper bound for Quantity edits.','decimal',9,18,4,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '04416851-a4a2-4dcb-80fc-b76491e085b6' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'MaxUnitPrice')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('04416851-a4a2-4dcb-80fc-b76491e085b6','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'MaxUnitPrice','Max Unit Price','Optional unit price cap; engine price above this holds the line with PriceCapExceeded.','decimal',9,19,4,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5a4ce57b-e97c-4fa0-8237-f8b0f44f836d' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'Status')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('5a4ce57b-e97c-4fa0-8237-f8b0f44f836d','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'Status','Status','Optional line-level status override; NULL inherits from header (header always gates).','nvarchar',40,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('6514ac59-afe2-40df-828e-457b7a952c70','5a4ce57b-e97c-4fa0-8237-f8b0f44f836d',1,'Active','Active',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('7abaebf2-5bc5-4984-8b64-1cb696372804','5a4ce57b-e97c-4fa0-8237-f8b0f44f836d',2,'Paused','Paused',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('b9f5c666-9972-4794-8e00-2599564b4510','5a4ce57b-e97c-4fa0-8237-f8b0f44f836d',3,'Ended','Ended',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fc0017a7-d893-46f4-817d-628e72c5f3dd' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'PauseReason')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fc0017a7-d893-46f4-817d-628e72c5f3dd','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PauseReason','Pause Reason','Required reason when line Status is Paused.','nvarchar',1000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3828c901-a4c9-419b-871d-acfb9abb1eb0' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'PauseSource')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3828c901-a4c9-419b-871d-acfb9abb1eb0','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PauseSource','Pause Source','Origin of a line-level pause.','nvarchar',40,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('e7205336-bfbe-4325-8693-9f8ee70dda89','3828c901-a4c9-419b-871d-acfb9abb1eb0',1,'Manual','Manual',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('0646c769-90b5-4398-80aa-049d78eafb15','3828c901-a4c9-419b-871d-acfb9abb1eb0',2,'CRMSignal','CRMSignal',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('0a28b3e0-05b9-4b49-8886-d4137312057e','3828c901-a4c9-419b-871d-acfb9abb1eb0',3,'PaymentFailure','PaymentFailure',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('fdf14ba7-ea45-4ce6-8536-9a9003f40b49','3828c901-a4c9-419b-871d-acfb9abb1eb0',4,'Customer','Customer',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '0c3def88-a6a8-4dc1-829c-0e159b92c3c9' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'PausedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('0c3def88-a6a8-4dc1-829c-0e159b92c3c9','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PausedAt','Paused At','Timestamp when this line was paused.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c042b320-cee8-43e2-8c67-1e0f4706098b' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'PausedByUserID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('c042b320-cee8-43e2-8c67-1e0f4706098b','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PausedByUserID','Paused By User ID','User who paused this line.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '930668d2-9b62-4cf9-8d11-fee519a2edc0' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'StartDate')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('930668d2-9b62-4cf9-8d11-fee519a2edc0','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'StartDate','Start Date','Optional line-level start date narrowing the header StartDate.','date',3,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '63bc7a9f-a601-49e6-8baa-0ff287fe7036' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'EndDate')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('63bc7a9f-a601-49e6-8baa-0ff287fe7036','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'EndDate','End Date','Optional line-level end date narrowing the header EndDate.','date',3,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '735913d0-9ec2-4765-8cc6-915f8fa32a26' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'MaxEditions')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('735913d0-9ec2-4765-8cc6-915f8fa32a26','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'MaxEditions','Max Editions','Optional line-level edition cap overriding StandingOrder.MaxEditions.','int',4,10,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '565e2e8f-23a3-4fd0-85a5-5a88b2993dee' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'Notes')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('565e2e8f-23a3-4fd0-85a5-5a88b2993dee','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'Notes','Notes','Internal line notes.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a4da9ff9-1e8b-4950-810c-dfce679594f8' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a4da9ff9-1e8b-4950-810c-dfce679594f8','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c504c93e-5269-413f-8319-06ea871d6ddd' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('c504c93e-5269-413f-8319-06ea871d6ddd','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '199e6e81-3334-479b-8bf4-4676745ec186' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'StandingOrder')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('199e6e81-3334-479b-8bf4-4676745ec186','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'StandingOrder','Standing Order',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1f3edc99-8b94-4b77-832b-804d8d8cda2a' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'TrackedProduct')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('1f3edc99-8b94-4b77-832b-804d8d8cda2a','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'TrackedProduct','Tracked Product',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '695d1d91-5c81-467d-85c7-73b5b94826cc' OR (EntityID = 'a5bee297-f932-4f69-8a03-1ffd72e57e52' AND Name = 'PausedByUser')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('695d1d91-5c81-467d-85c7-73b5b94826cc','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PausedByUser','Paused By User',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwStandingOrderLines] AS
SELECT
    s.*,
    mjBizAppsOrdersStandingOrder_StandingOrderID.[StandingOrderNumber] AS [StandingOrder],
    mjBizAppsOrdersProduct_TrackedProductID.[Name] AS [TrackedProduct],
    MJUser_PausedByUserID.[Name] AS [PausedByUser]
FROM [${flyway:defaultSchema}].[StandingOrderLine] AS s
INNER JOIN [${flyway:defaultSchema}].[StandingOrder] AS mjBizAppsOrdersStandingOrder_StandingOrderID ON [s].[StandingOrderID] = mjBizAppsOrdersStandingOrder_StandingOrderID.[ID]
INNER JOIN [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_TrackedProductID ON [s].[TrackedProductID] = mjBizAppsOrdersProduct_TrackedProductID.[ID]
LEFT OUTER JOIN [${mjSchema}].[User] AS MJUser_PausedByUserID ON [s].[PausedByUserID] = MJUser_PausedByUserID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrderLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateStandingOrderLine] ON [${flyway:defaultSchema}].[StandingOrderLine] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[StandingOrderLine] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[StandingOrderLine] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrderLine]
    @ID UNIQUEIDENTIFIER = NULL,
    @StandingOrderID UNIQUEIDENTIFIER,
    @LineNumber INT,
    @TrackedProductID UNIQUEIDENTIFIER,
    @IncludeCurrentEdition_Clear BIT = 0,
    @IncludeCurrentEdition BIT = NULL,
    @Quantity DECIMAL(18,4),
    @MinQuantity_Clear BIT = 0,
    @MinQuantity DECIMAL(18,4) = NULL,
    @MaxQuantity_Clear BIT = 0,
    @MaxQuantity DECIMAL(18,4) = NULL,
    @MaxUnitPrice_Clear BIT = 0,
    @MaxUnitPrice DECIMAL(19,4) = NULL,
    @Status_Clear BIT = 0,
    @Status NVARCHAR(20) = NULL,
    @PauseReason_Clear BIT = 0,
    @PauseReason NVARCHAR(500) = NULL,
    @PauseSource_Clear BIT = 0,
    @PauseSource NVARCHAR(20) = NULL,
    @PausedAt_Clear BIT = 0,
    @PausedAt DATETIMEOFFSET = NULL,
    @PausedByUserID_Clear BIT = 0,
    @PausedByUserID UNIQUEIDENTIFIER = NULL,
    @StartDate_Clear BIT = 0,
    @StartDate DATE = NULL,
    @EndDate_Clear BIT = 0,
    @EndDate DATE = NULL,
    @MaxEditions_Clear BIT = 0,
    @MaxEditions INT = NULL,
    @Notes_Clear BIT = 0,
    @Notes NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[StandingOrderLine] ([ID], [StandingOrderID], [LineNumber], [TrackedProductID], [IncludeCurrentEdition], [Quantity], [MinQuantity], [MaxQuantity], [MaxUnitPrice], [Status], [PauseReason], [PauseSource], [PausedAt], [PausedByUserID], [StartDate], [EndDate], [MaxEditions], [Notes])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @StandingOrderID, @LineNumber, @TrackedProductID, COALESCE(@IncludeCurrentEdition, (0)), @Quantity, @MinQuantity, @MaxQuantity, @MaxUnitPrice, @Status, @PauseReason, @PauseSource, @PausedAt, @PausedByUserID, @StartDate, @EndDate, @MaxEditions, @Notes);
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrderLines] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderLine] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrderLine]
    @ID UNIQUEIDENTIFIER,
    @StandingOrderID UNIQUEIDENTIFIER = NULL,
    @LineNumber INT = NULL,
    @TrackedProductID UNIQUEIDENTIFIER = NULL,
    @IncludeCurrentEdition BIT = NULL,
    @Quantity DECIMAL(18,4) = NULL,
    @MinQuantity_Clear BIT = 0,
    @MinQuantity DECIMAL(18,4) = NULL,
    @MaxQuantity_Clear BIT = 0,
    @MaxQuantity DECIMAL(18,4) = NULL,
    @MaxUnitPrice_Clear BIT = 0,
    @MaxUnitPrice DECIMAL(19,4) = NULL,
    @Status_Clear BIT = 0,
    @Status NVARCHAR(20) = NULL,
    @PauseReason_Clear BIT = 0,
    @PauseReason NVARCHAR(500) = NULL,
    @PauseSource_Clear BIT = 0,
    @PauseSource NVARCHAR(20) = NULL,
    @PausedAt_Clear BIT = 0,
    @PausedAt DATETIMEOFFSET = NULL,
    @PausedByUserID_Clear BIT = 0,
    @PausedByUserID UNIQUEIDENTIFIER = NULL,
    @StartDate_Clear BIT = 0,
    @StartDate DATE = NULL,
    @EndDate_Clear BIT = 0,
    @EndDate DATE = NULL,
    @MaxEditions_Clear BIT = 0,
    @MaxEditions INT = NULL,
    @Notes_Clear BIT = 0,
    @Notes NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[StandingOrderLine] SET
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
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrderLines] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderLine] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrderLine] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[StandingOrderLine] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderLine] TO [cdp_Developer], [cdp_Integration];
GO

/* SQL generated to create new entity MJ_BizApps_Orders: Standing Order Fulfillments */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('7d063663-b23f-451f-8665-8b6c73e7dd56', 'MJ_BizApps_Orders: Standing Order Fulfillments', 'Standing Order Fulfillments', 'Records the single permanent decision (Ordered, Held, Skipped, Cancelled) per (StandingOrderLineID, FulfilledProductID) inside the order-creation transaction so no edition is ever shipped twice.', NULL, 'StandingOrderFulfillment', 'vwStandingOrderFulfillments', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '7d063663-b23f-451f-8665-8b6c73e7dd56', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('7d063663-b23f-451f-8665-8b6c73e7dd56', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('7d063663-b23f-451f-8665-8b6c73e7dd56', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('7d063663-b23f-451f-8665-8b6c73e7dd56', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[StandingOrderFulfillment] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_StandingOrderFulfillment___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[StandingOrderFulfillment] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_StandingOrderFulfillment___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'dce908e2-1254-4b7b-8a92-591edff0c152' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('dce908e2-1254-4b7b-8a92-591edff0c152','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ID','ID','Unique identifier for the standing order fulfillment.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd6e4c70f-a0ff-443f-8a2d-f0408df830e1' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'StandingOrderLineID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('d6e4c70f-a0ff-443f-8a2d-f0408df830e1','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'StandingOrderLineID','Standing Order Line ID','Standing order line being decided.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'a5bee297-f932-4f69-8a03-1ffd72e57e52','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '016ca8ff-5971-46f3-84c4-3ee691be025b' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'FulfilledProductID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('016ca8ff-5971-46f3-84c4-3ee691be025b','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'FulfilledProductID','Fulfilled Product ID','Specific product edition decided.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '866e78e6-82dd-4574-8e48-4dd848b28641' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'EditionNumber')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('866e78e6-82dd-4574-8e48-4dd848b28641','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'EditionNumber','Edition Number','Product.EditionNumber stamped at write time.','int',4,10,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '0f2a1572-06bd-412b-8e7c-c3d655027ac7' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'Status')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('0f2a1572-06bd-412b-8e7c-c3d655027ac7','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'Status','Status','Decision state: Ordered, Held, Skipped, or Cancelled.','nvarchar',40,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('82da3a91-de8c-4dda-867e-fd1c9e79b5f3','0f2a1572-06bd-412b-8e7c-c3d655027ac7',1,'Ordered','Ordered',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('c50f1f51-c00d-4ce6-8dce-bc36198d4de2','0f2a1572-06bd-412b-8e7c-c3d655027ac7',2,'Held','Held',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('e3db0603-7d34-4e69-8d97-0b5b9acc21de','0f2a1572-06bd-412b-8e7c-c3d655027ac7',3,'Skipped','Skipped',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('eda8db41-c358-4b82-8ae7-4f939c46c5e9','0f2a1572-06bd-412b-8e7c-c3d655027ac7',4,'Cancelled','Cancelled',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fbb23172-955a-4538-810e-ebb9bfb9ab00' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'HoldReason')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fbb23172-955a-4538-810e-ebb9bfb9ab00','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'HoldReason','Hold Reason','Reason the edition is held for human action.','nvarchar',60,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('04dad63b-9035-402a-8cba-bd385cc75b6e','fbb23172-955a-4538-810e-ebb9bfb9ab00',1,'PriceCapExceeded','PriceCapExceeded',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('9b16657d-1fe0-4b37-87a4-9e05033fd30f','fbb23172-955a-4538-810e-ebb9bfb9ab00',2,'PaymentDeclined','PaymentDeclined',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('45df3b7e-3839-4e11-8dfe-75e99a9c54ae','fbb23172-955a-4538-810e-ebb9bfb9ab00',3,'AuthenticationRequired','AuthenticationRequired',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('7f15ef72-ac7c-48e9-877c-e7989102d549','fbb23172-955a-4538-810e-ebb9bfb9ab00',4,'PaymentOutcomeUnknown','PaymentOutcomeUnknown',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('2c14fd17-0f50-410c-8931-fd67e70c0c50','fbb23172-955a-4538-810e-ebb9bfb9ab00',5,'NoShipToAddress','NoShipToAddress',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('6d34214d-cfb7-4e48-8225-18753794ed83','fbb23172-955a-4538-810e-ebb9bfb9ab00',6,'CardInactive','CardInactive',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('a81c45b2-7d04-4e19-9c31-6f2a8b7d4e01','fbb23172-955a-4538-810e-ebb9bfb9ab00',7,'OrderConfirmFailed','OrderConfirmFailed',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '53e8ea53-4038-46be-8539-57465003b8a0' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'SkipReason')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('53e8ea53-4038-46be-8539-57465003b8a0','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'SkipReason','Skip Reason','Reason the edition was permanently skipped.','nvarchar',60,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('19f054b1-299c-4f94-872e-5646706dbd05','53e8ea53-4038-46be-8539-57465003b8a0',1,'SupersededByNewerEdition','SupersededByNewerEdition',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('e7fc0c1d-87bc-401b-8f45-79c8b1ccfcc1','53e8ea53-4038-46be-8539-57465003b8a0',2,'MaxEditionsReached','MaxEditionsReached',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('629c42ec-8f15-4623-8ebf-7fd5d39c8492','53e8ea53-4038-46be-8539-57465003b8a0',3,'ManualSkip','ManualSkip',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f9af7cb4-3d82-4ee4-8396-33450fc68c73' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'OrderHeaderID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f9af7cb4-3d82-4ee4-8396-33450fc68c73','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'OrderHeaderID','Order Header ID','Generated (possibly combined) OrderHeader for Ordered or Draft-Held rows.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'FC529BC8-FF09-44A9-B454-26EAFDAC791B','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'aafbc1dd-3c7a-43b1-8a18-2cbea2b0c8b4' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'OrderLineID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('aafbc1dd-3c7a-43b1-8a18-2cbea2b0c8b4','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'OrderLineID','Order Line ID','Generated OrderLine.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'66D82C24-9C9F-4CD6-B019-53C20274AB00','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'cc5c8264-5bcc-493f-8aa3-04f5722dac75' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'Quantity')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('cc5c8264-5bcc-493f-8aa3-04f5722dac75','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'Quantity','Quantity','Quantity ordered or held.','decimal',9,18,4,0,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2ccf4861-5d00-4fa8-80b9-fce026add645' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'UnitPrice')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2ccf4861-5d00-4fa8-80b9-fce026add645','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'UnitPrice','Unit Price','Engine unit price observed at run time (evidence for PriceCapExceeded holds).','decimal',9,19,4,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fbd62dfc-fd70-4db5-8084-dc41e33e7146' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'RunAsOfDate')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fbd62dfc-fd70-4db5-8084-dc41e33e7146','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'RunAsOfDate','Run As Of Date','Business as-of date of the run that created this row.','date',3,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '83973a47-8d8e-4526-83c3-25e61e32d75e' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'ProcessedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('83973a47-8d8e-4526-83c3-25e61e32d75e','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ProcessedAt','Processed At','Timestamp when this decision row was recorded.','datetimeoffset',10,0,0,0,'(sysdatetimeoffset())',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '406044fb-5baf-4fdc-888a-13249476e222' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'ResolvedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('406044fb-5baf-4fdc-888a-13249476e222','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ResolvedAt','Resolved At','Timestamp when a Held row was resolved.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '08b48e97-6020-4762-8ffb-c54918c76aa6' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'ResolvedByUserID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('08b48e97-6020-4762-8ffb-c54918c76aa6','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ResolvedByUserID','Resolved By User ID','User who resolved a Held row.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fee9adb6-40c0-49ec-8dc5-27dbd21110d7' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'Notes')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fee9adb6-40c0-49ec-8dc5-27dbd21110d7','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'Notes','Notes','Internal resolution notes.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'e8d92297-4924-48d7-8e09-9beeb3063db0' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('e8d92297-4924-48d7-8e09-9beeb3063db0','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '85ca008b-f1ab-4800-8268-2fb1707675ee' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('85ca008b-f1ab-4800-8268-2fb1707675ee','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2abf5687-1979-452c-872e-91d2050f827c' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'StandingOrderLine')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2abf5687-1979-452c-872e-91d2050f827c','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'StandingOrderLine','Standing Order Line',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f9a595ef-c57e-4be4-8793-1964afaa7612' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'FulfilledProduct')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f9a595ef-c57e-4be4-8793-1964afaa7612','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'FulfilledProduct','Fulfilled Product',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8f741f7a-c279-4838-898a-3f8fd4b3f86c' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'OrderHeader')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('8f741f7a-c279-4838-898a-3f8fd4b3f86c','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'OrderHeader','Order Header',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9468271c-8a57-46de-82d3-9467ce6ec3cb' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'OrderLine')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('9468271c-8a57-46de-82d3-9467ce6ec3cb','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'OrderLine','Order Line',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c2b3ae21-bbef-48e1-85e1-fc562d394842' OR (EntityID = '7d063663-b23f-451f-8665-8b6c73e7dd56' AND Name = 'ResolvedByUser')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('c2b3ae21-bbef-48e1-85e1-fc562d394842','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ResolvedByUser','Resolved By User',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwStandingOrderFulfillments] AS
SELECT
    s.*,
    mjBizAppsOrdersStandingOrderLine_StandingOrderLineID.[ID] AS [StandingOrderLine],
    mjBizAppsOrdersProduct_FulfilledProductID.[Name] AS [FulfilledProduct],
    mjBizAppsOrdersOrderHeader_OrderHeaderID.[OrderNumber] AS [OrderHeader],
    mjBizAppsOrdersOrderLine_OrderLineID.[Description] AS [OrderLine],
    MJUser_ResolvedByUserID.[Name] AS [ResolvedByUser]
FROM [${flyway:defaultSchema}].[StandingOrderFulfillment] AS s
INNER JOIN [${flyway:defaultSchema}].[StandingOrderLine] AS mjBizAppsOrdersStandingOrderLine_StandingOrderLineID ON [s].[StandingOrderLineID] = mjBizAppsOrdersStandingOrderLine_StandingOrderLineID.[ID]
INNER JOIN [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_FulfilledProductID ON [s].[FulfilledProductID] = mjBizAppsOrdersProduct_FulfilledProductID.[ID]
LEFT OUTER JOIN [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID ON [s].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
LEFT OUTER JOIN [${flyway:defaultSchema}].[OrderLine] AS mjBizAppsOrdersOrderLine_OrderLineID ON [s].[OrderLineID] = mjBizAppsOrdersOrderLine_OrderLineID.[ID]
LEFT OUTER JOIN [${mjSchema}].[User] AS MJUser_ResolvedByUserID ON [s].[ResolvedByUserID] = MJUser_ResolvedByUserID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwStandingOrderFulfillments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateStandingOrderFulfillment] ON [${flyway:defaultSchema}].[StandingOrderFulfillment] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[StandingOrderFulfillment] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[StandingOrderFulfillment] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment]
    @ID UNIQUEIDENTIFIER = NULL,
    @StandingOrderLineID UNIQUEIDENTIFIER,
    @FulfilledProductID UNIQUEIDENTIFIER,
    @EditionNumber_Clear BIT = 0,
    @EditionNumber INT = NULL,
    @Status NVARCHAR(20),
    @HoldReason_Clear BIT = 0,
    @HoldReason NVARCHAR(30) = NULL,
    @SkipReason_Clear BIT = 0,
    @SkipReason NVARCHAR(30) = NULL,
    @OrderHeaderID_Clear BIT = 0,
    @OrderHeaderID UNIQUEIDENTIFIER = NULL,
    @OrderLineID_Clear BIT = 0,
    @OrderLineID UNIQUEIDENTIFIER = NULL,
    @Quantity DECIMAL(18,4),
    @UnitPrice_Clear BIT = 0,
    @UnitPrice DECIMAL(19,4) = NULL,
    @RunAsOfDate DATE,
    @ProcessedAt_Clear BIT = 0,
    @ProcessedAt DATETIMEOFFSET = NULL,
    @ResolvedAt_Clear BIT = 0,
    @ResolvedAt DATETIMEOFFSET = NULL,
    @ResolvedByUserID_Clear BIT = 0,
    @ResolvedByUserID UNIQUEIDENTIFIER = NULL,
    @Notes_Clear BIT = 0,
    @Notes NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[StandingOrderFulfillment] ([ID], [StandingOrderLineID], [FulfilledProductID], [EditionNumber], [Status], [HoldReason], [SkipReason], [OrderHeaderID], [OrderLineID], [Quantity], [UnitPrice], [RunAsOfDate], [ProcessedAt], [ResolvedAt], [ResolvedByUserID], [Notes])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @StandingOrderLineID, @FulfilledProductID, @EditionNumber, @Status, @HoldReason, @SkipReason, @OrderHeaderID, @OrderLineID, @Quantity, @UnitPrice, @RunAsOfDate, COALESCE(@ProcessedAt, (sysdatetimeoffset())), @ResolvedAt, @ResolvedByUserID, @Notes);
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrderFulfillments] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment]
    @ID UNIQUEIDENTIFIER,
    @StandingOrderLineID UNIQUEIDENTIFIER = NULL,
    @FulfilledProductID UNIQUEIDENTIFIER = NULL,
    @EditionNumber_Clear BIT = 0,
    @EditionNumber INT = NULL,
    @Status NVARCHAR(20) = NULL,
    @HoldReason_Clear BIT = 0,
    @HoldReason NVARCHAR(30) = NULL,
    @SkipReason_Clear BIT = 0,
    @SkipReason NVARCHAR(30) = NULL,
    @OrderHeaderID_Clear BIT = 0,
    @OrderHeaderID UNIQUEIDENTIFIER = NULL,
    @OrderLineID_Clear BIT = 0,
    @OrderLineID UNIQUEIDENTIFIER = NULL,
    @Quantity DECIMAL(18,4) = NULL,
    @UnitPrice_Clear BIT = 0,
    @UnitPrice DECIMAL(19,4) = NULL,
    @RunAsOfDate DATE = NULL,
    @ProcessedAt DATETIMEOFFSET = NULL,
    @ResolvedAt_Clear BIT = 0,
    @ResolvedAt DATETIMEOFFSET = NULL,
    @ResolvedByUserID_Clear BIT = 0,
    @ResolvedByUserID UNIQUEIDENTIFIER = NULL,
    @Notes_Clear BIT = 0,
    @Notes NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[StandingOrderFulfillment] SET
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
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwStandingOrderFulfillments] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[StandingOrderFulfillment] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteStandingOrderFulfillment] TO [cdp_Developer], [cdp_Integration];
GO

/* CodeGen delta for MJ_BizApps_Orders: Products (EditionNumber) */
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '45872510-638d-4bd5-89ad-2eae5bff5905' OR (EntityID = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5' AND Name = 'EditionNumber')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('45872510-638d-4bd5-89ad-2eae5bff5905','B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'),'EditionNumber','Edition Number','Ordinal edition number within a physical product SuccessorProductID series (strictly increasing along the chain).','int',4,10,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
/* Refresh vwProducts and update spCreateProduct / spUpdateProduct for Product.EditionNumber */
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwProducts] AS
SELECT
    p.*,
    mjBizAppsOrdersProductType_ProductTypeID.[Name] AS [ProductType],
    mjBizAppsOrdersProductCategory_ProductCategoryID.[Name] AS [ProductCategory],
    MJCompany_CompanyID.[Name] AS [Company],
    mjBizAppsOrdersProduct_SuccessorProductID.[Name] AS [SuccessorProduct],
    mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID.[Name] AS [RevenueRecognitionType],
    mjBizAppsOrdersSubscriptionType_SubscriptionTypeID.[Name] AS [SubscriptionType],
    mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID.[Name] AS [SubscriptionFamily]
FROM [${flyway:defaultSchema}].[Product] AS p
INNER JOIN [${flyway:defaultSchema}].[ProductType] AS mjBizAppsOrdersProductType_ProductTypeID ON [p].[ProductTypeID] = mjBizAppsOrdersProductType_ProductTypeID.[ID]
INNER JOIN [${flyway:defaultSchema}].[ProductCategory] AS mjBizAppsOrdersProductCategory_ProductCategoryID ON [p].[ProductCategoryID] = mjBizAppsOrdersProductCategory_ProductCategoryID.[ID]
INNER JOIN [${mjSchema}].[Company] AS MJCompany_CompanyID ON [p].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN [${flyway:defaultSchema}].[Product] AS mjBizAppsOrdersProduct_SuccessorProductID ON [p].[SuccessorProductID] = mjBizAppsOrdersProduct_SuccessorProductID.[ID]
INNER JOIN [${flyway:defaultSchema}].[RevenueRecognitionType] AS mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID ON [p].[RevenueRecognitionTypeID] = mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID.[ID]
LEFT OUTER JOIN [${flyway:defaultSchema}].[SubscriptionType] AS mjBizAppsOrdersSubscriptionType_SubscriptionTypeID ON [p].[SubscriptionTypeID] = mjBizAppsOrdersSubscriptionType_SubscriptionTypeID.[ID]
LEFT OUTER JOIN [${flyway:defaultSchema}].[SubscriptionFamily] AS mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID ON [p].[SubscriptionFamilyID] = mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwProducts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateProduct]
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
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateProduct] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateProduct]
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
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateProduct] TO [cdp_Developer], [cdp_Integration];
GO
