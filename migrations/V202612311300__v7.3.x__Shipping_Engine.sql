SET QUOTED_IDENTIFIER ON;
GO
-- =============================================================================
-- V202612311300 — Shipping Engine (6 tables + OutboundEvent ShipmentStatusChanged)
-- =============================================================================
-- Adds the Shipping Engine schema per the approved v2 design:
--   1. ShippingProvider (carrier catalog: FedEx, UPS, USPS, DHLExpress, EasyPost, Manual)
--   2. ShippingProviderAccount (company carrier account pointing to MJ: Credentials)
--   3. OrderShipment (package, tracking, label/packing slip Files, carrier-possession trigger)
--   4. OrderShipmentLine (multi-box & partial-line fulfillment quantities)
--   5. ShipmentEventType (canonical carrier-neutral event milestones)
--   6. OrderShipmentEvent (deduplicated tracking scans from webhook, poll, manual, system)
--   7. Widens OutboundEvent with OrderShipmentID and ShipmentStatusChanged.
--
-- Plain DDL (no existence guards); CodeGen SQL folded below the banner.
-- =============================================================================

CREATE TABLE [${flyway:defaultSchema}].[ShippingProvider] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_ShippingProvider_ID] DEFAULT (newsequentialid()),
    [Code] NVARCHAR(40) NOT NULL,
    [Name] NVARCHAR(100) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    [CredentialTypeID] UNIQUEIDENTIFIER NULL,
    [IsAggregator] BIT NOT NULL CONSTRAINT [DF_ShippingProvider_IsAggregator] DEFAULT (0),
    [SupportsLabels] BIT NOT NULL CONSTRAINT [DF_ShippingProvider_SupportsLabels] DEFAULT (1),
    [SupportsVoid] BIT NOT NULL CONSTRAINT [DF_ShippingProvider_SupportsVoid] DEFAULT (1),
    [SupportsWebhooks] BIT NOT NULL CONSTRAINT [DF_ShippingProvider_SupportsWebhooks] DEFAULT (0),
    [SupportsAddressValidation] BIT NOT NULL CONSTRAINT [DF_ShippingProvider_SupportsAddressValidation] DEFAULT (0),
    [TrackingUrlTemplate] NVARCHAR(500) NULL,
    [Sequence] INT NOT NULL CONSTRAINT [DF_ShippingProvider_Sequence] DEFAULT (0),
    [IsActive] BIT NOT NULL CONSTRAINT [DF_ShippingProvider_IsActive] DEFAULT (1),
    CONSTRAINT [PK_ShippingProvider] PRIMARY KEY ([ID]),
    CONSTRAINT [UQ_ShippingProvider_Code] UNIQUE ([Code]),
    CONSTRAINT [FK_ShippingProvider_CredentialType] FOREIGN KEY ([CredentialTypeID]) REFERENCES [${mjSchema}].[CredentialType]([ID])
);
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Catalog of supported shipping carrier drivers (FedEx, UPS, USPS, DHL Express, EasyPost, Manual) and their capabilities.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the shipping provider.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Stable driver registration code (@RegisterClass(BaseShippingProvider, Code)): FedEx, UPS, USPS, DHLExpress, EasyPost, Manual.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'Code';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Human-readable display name of the shipping carrier or aggregator.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'Name';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Description of the shipping carrier integration and its notes.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'Description';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'MJ Credential Type that accounts for this carrier must reference; NULL for Manual.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'CredentialTypeID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when this provider is a multi-carrier aggregator (such as EasyPost).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'IsAggregator';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when the driver can generate shipping labels via API.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'SupportsLabels';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when the driver supports voiding or refunding untendered labels.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'SupportsVoid';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when the carrier supports inbound tracking webhook pushes.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'SupportsWebhooks';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when the carrier exposes an address validation or serviceability endpoint.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'SupportsAddressValidation';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'URL template containing {TrackingNumber} for customer-facing tracking links.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'TrackingUrlTemplate';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Display sort order in carrier pickers.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'Sequence';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when this carrier catalog entry is active and available for new accounts.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProvider', @level2type = N'COLUMN', @level2name = N'IsActive';
GO

CREATE TABLE [${flyway:defaultSchema}].[ShippingProviderAccount] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_ShippingProviderAccount_ID] DEFAULT (newsequentialid()),
    [ShippingProviderID] UNIQUEIDENTIFIER NOT NULL,
    [CompanyID] UNIQUEIDENTIFIER NOT NULL,
    [Name] NVARCHAR(200) NOT NULL,
    [CredentialID] UNIQUEIDENTIFIER NULL,
    [CarrierAccountNumber] NVARCHAR(50) NULL,
    [IsLiveMode] BIT NOT NULL CONSTRAINT [DF_ShippingProviderAccount_IsLiveMode] DEFAULT (0),
    [Status] NVARCHAR(20) NOT NULL CONSTRAINT [DF_ShippingProviderAccount_Status] DEFAULT ('Pending'),
    [Priority] INT NOT NULL CONSTRAINT [DF_ShippingProviderAccount_Priority] DEFAULT (100),
    [StartsAt] DATETIMEOFFSET NULL,
    [EndsAt] DATETIMEOFFSET NULL,
    [IsDefault] BIT NOT NULL CONSTRAINT [DF_ShippingProviderAccount_IsDefault] DEFAULT (0),
    [WeeklyLabelLimit] INT NULL,
    [ShipFromAddressID] UNIQUEIDENTIFIER NULL,
    [DefaultServiceLevel] NVARCHAR(60) NULL,
    [LabelFormat] NVARCHAR(10) NOT NULL CONSTRAINT [DF_ShippingProviderAccount_LabelFormat] DEFAULT ('PDF'),
    [ConfigJSON] NVARCHAR(MAX) NULL,
    [Comments] NVARCHAR(MAX) NULL,
    CONSTRAINT [PK_ShippingProviderAccount] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_SPA_ShippingProvider] FOREIGN KEY ([ShippingProviderID]) REFERENCES [${flyway:defaultSchema}].[ShippingProvider]([ID]),
    CONSTRAINT [FK_SPA_Company] FOREIGN KEY ([CompanyID]) REFERENCES [${mjSchema}].[Company]([ID]),
    CONSTRAINT [FK_SPA_Credential] FOREIGN KEY ([CredentialID]) REFERENCES [${mjSchema}].[Credential]([ID]),
    CONSTRAINT [FK_SPA_ShipFromAddress] FOREIGN KEY ([ShipFromAddressID]) REFERENCES [__mj_BizAppsCommon].[Address]([ID]),
    CONSTRAINT [UQ_SPA_Company_Name] UNIQUE ([CompanyID], [Name]),
    CONSTRAINT [CK_SPA_Status] CHECK ([Status] IN ('Active', 'Pending', 'Inactive')),
    CONSTRAINT [CK_SPA_Window] CHECK ([EndsAt] IS NULL OR [StartsAt] IS NULL OR [EndsAt] > [StartsAt]),
    CONSTRAINT [CK_SPA_LabelFormat] CHECK ([LabelFormat] IN ('PDF', 'PNG', 'ZPL')),
    CONSTRAINT [CK_SPA_WeeklyLimit] CHECK ([WeeklyLabelLimit] IS NULL OR [WeeklyLabelLimit] >= 0),
    CONSTRAINT [CK_SPA_ConfigJSON] CHECK ([ConfigJSON] IS NULL OR ISJSON([ConfigJSON]) = 1),
    CONSTRAINT [CK_SPA_DefaultActive] CHECK ([IsDefault] = 0 OR [Status] = 'Active')
);
GO
CREATE UNIQUE INDEX [UQ_SPA_Company_Default] ON [${flyway:defaultSchema}].[ShippingProviderAccount]([CompanyID]) WHERE [IsDefault] = 1;
GO
CREATE INDEX [IX_SPA_Company_Provider] ON [${flyway:defaultSchema}].[ShippingProviderAccount]([CompanyID], [ShippingProviderID], [Priority]);
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'A company account with a shipping carrier or aggregator. References MJ: Credentials for secrets and supports effective date windows, priority routing, and weekly label throttles.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the shipping provider account.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier catalog entry this account uses.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'ShippingProviderID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Selling/shipping company that owns this carrier account.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'CompanyID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Descriptive name for this carrier account (e.g., ICF FedEx - Madison warehouse).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'Name';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Pointer to an MJ: Credentials row holding encrypted carrier secrets; NULL for Manual.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'CredentialID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Non-secret carrier account number printed on labels and bills of lading.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'CarrierAccountNumber';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when this account talks to production carrier APIs; false for sandbox/test.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'IsLiveMode';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Lifecycle state: Active, Pending, or Inactive.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'Status';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Selection priority among eligible accounts (lower number wins).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'Priority';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional inclusive start timestamp when this account becomes eligible.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'StartsAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional exclusive end timestamp after which this account stops being eligible.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'EndsAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when this is the default shipping account for the company (at most one active default per company).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'IsDefault';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Optional per-account weekly label batch throttle overriding OrdersSettings.ShippingWeeklyLabelLimit.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'WeeklyLabelLimit';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Default origin warehouse address for labels created on this account.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'ShipFromAddressID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Default carrier service level code (e.g., FEDEX_GROUND, PRIORITY_MAIL).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'DefaultServiceLevel';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Default label output format: PDF, PNG, or ZPL.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'LabelFormat';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Non-secret driver settings only (package defaults, poll cadence, webhook subscription id).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'ConfigJSON';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Internal administrative notes for this carrier account.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShippingProviderAccount', @level2type = N'COLUMN', @level2name = N'Comments';
GO

CREATE TABLE [${flyway:defaultSchema}].[OrderShipment] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_OrderShipment_ID] DEFAULT (newsequentialid()),
    [OrderHeaderID] UNIQUEIDENTIFIER NOT NULL,
    [ShippingProviderAccountID] UNIQUEIDENTIFIER NOT NULL,
    [CarrierCode] NVARCHAR(40) NULL,
    [PackageSequence] INT NOT NULL,
    [ServiceLevel] NVARCHAR(60) NULL,
    [Status] NVARCHAR(20) NOT NULL CONSTRAINT [DF_OrderShipment_Status] DEFAULT ('Pending'),
    [IdempotencyKey] NVARCHAR(100) NOT NULL,
    [LabelAttempt] INT NOT NULL CONSTRAINT [DF_OrderShipment_LabelAttempt] DEFAULT (0),
    [TrackingNumber] NVARCHAR(60) NULL,
    [MasterTrackingNumber] NVARCHAR(60) NULL,
    [CarrierShipmentRef] NVARCHAR(100) NULL,
    [LabelFormat] NVARCHAR(10) NULL,
    [LabelURL] NVARCHAR(1000) NULL,
    [LabelFileID] UNIQUEIDENTIFIER NULL,
    [PackingSlipFileID] UNIQUEIDENTIFIER NULL,
    [WeightValue] DECIMAL(10,3) NULL,
    [WeightUnit] NVARCHAR(4) NULL,
    [DimensionsJSON] NVARCHAR(MAX) NULL,
    [CarrierChargeAmount] DECIMAL(18,2) NULL,
    [ShipToAddressID] UNIQUEIDENTIFIER NULL,
    [ShipToAddressSnapshot] NVARCHAR(MAX) NOT NULL,
    [ShipToPersonID] UNIQUEIDENTIFIER NULL,
    [ShipToOrganizationID] UNIQUEIDENTIFIER NULL,
    [LabelCreatedAt] DATETIMEOFFSET NULL,
    [CarrierAcceptedAt] DATETIMEOFFSET NULL,
    [ShippedAt] DATETIMEOFFSET NULL,
    [EstimatedDeliveryAt] DATETIMEOFFSET NULL,
    [DeliveredAt] DATETIMEOFFSET NULL,
    [SignedBy] NVARCHAR(200) NULL,
    [CancelledAt] DATETIMEOFFSET NULL,
    [CancelReason] NVARCHAR(500) NULL,
    [Attempts] INT NOT NULL CONSTRAINT [DF_OrderShipment_Attempts] DEFAULT (0),
    [NextAttemptAt] DATETIMEOFFSET NULL,
    [LeaseUntil] DATETIMEOFFSET NULL,
    [LastAttemptAt] DATETIMEOFFSET NULL,
    [LastErrorCode] NVARCHAR(60) NULL,
    [LastError] NVARCHAR(2000) NULL,
    [LastTrackedAt] DATETIMEOFFSET NULL,
    [Notes] NVARCHAR(MAX) NULL,
    CONSTRAINT [PK_OrderShipment] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_OrderShipment_OrderHeader] FOREIGN KEY ([OrderHeaderID]) REFERENCES [${flyway:defaultSchema}].[OrderHeader]([ID]),
    CONSTRAINT [FK_OrderShipment_ShippingProviderAccount] FOREIGN KEY ([ShippingProviderAccountID]) REFERENCES [${flyway:defaultSchema}].[ShippingProviderAccount]([ID]),
    CONSTRAINT [FK_OrderShipment_ShipToAddress] FOREIGN KEY ([ShipToAddressID]) REFERENCES [__mj_BizAppsCommon].[Address]([ID]),
    CONSTRAINT [FK_OrderShipment_ShipToPerson] FOREIGN KEY ([ShipToPersonID]) REFERENCES [__mj_BizAppsCommon].[Person]([ID]),
    CONSTRAINT [FK_OrderShipment_ShipToOrg] FOREIGN KEY ([ShipToOrganizationID]) REFERENCES [__mj_BizAppsCommon].[Organization]([ID]),
    CONSTRAINT [FK_OrderShipment_LabelFile] FOREIGN KEY ([LabelFileID]) REFERENCES [${mjSchema}].[File]([ID]),
    CONSTRAINT [FK_OrderShipment_PackingSlipFile] FOREIGN KEY ([PackingSlipFileID]) REFERENCES [${mjSchema}].[File]([ID]),
    CONSTRAINT [UQ_OrderShipment_IdempotencyKey] UNIQUE ([IdempotencyKey]),
    CONSTRAINT [UQ_OrderShipment_Order_Package] UNIQUE ([OrderHeaderID], [PackageSequence]),
    CONSTRAINT [CK_OrderShipment_Status] CHECK ([Status] IN ('Pending', 'LabelRequested', 'LabelFailed', 'LabelCreated', 'InTransit', 'OutForDelivery', 'Delivered', 'Exception', 'CancelRequested', 'Cancelled', 'Returned')),
    CONSTRAINT [CK_OrderShipment_LabelFormat] CHECK ([LabelFormat] IS NULL OR [LabelFormat] IN ('PDF', 'PNG', 'ZPL')),
    CONSTRAINT [CK_OrderShipment_WeightUnit] CHECK ([WeightUnit] IS NULL OR [WeightUnit] IN ('LB', 'KG')),
    CONSTRAINT [CK_OrderShipment_Snapshot] CHECK (ISJSON([ShipToAddressSnapshot]) = 1),
    CONSTRAINT [CK_OrderShipment_Dimensions] CHECK ([DimensionsJSON] IS NULL OR ISJSON([DimensionsJSON]) = 1),
    CONSTRAINT [CK_OrderShipment_Attempts] CHECK ([Attempts] >= 0 AND [LabelAttempt] >= 0),
    CONSTRAINT [CK_OrderShipment_Tracked] CHECK ([Status] IN ('Pending', 'LabelRequested', 'LabelFailed', 'Cancelled', 'CancelRequested') OR [TrackingNumber] IS NOT NULL),
    CONSTRAINT [CK_OrderShipment_Delivered] CHECK ([Status] <> 'Delivered' OR [DeliveredAt] IS NOT NULL)
);
GO
CREATE UNIQUE INDEX [UQ_OrderShipment_Account_Tracking] ON [${flyway:defaultSchema}].[OrderShipment]([ShippingProviderAccountID], [TrackingNumber]) WHERE [TrackingNumber] IS NOT NULL;
GO
CREATE INDEX [IX_OrderShipment_OrderHeaderID] ON [${flyway:defaultSchema}].[OrderShipment]([OrderHeaderID]);
GO
CREATE INDEX [IX_OrderShipment_Due] ON [${flyway:defaultSchema}].[OrderShipment]([Status], [NextAttemptAt]);
GO
CREATE INDEX [IX_OrderShipment_Open_Track] ON [${flyway:defaultSchema}].[OrderShipment]([ShippingProviderAccountID], [LastTrackedAt]) WHERE [Status] IN ('LabelCreated', 'InTransit', 'OutForDelivery', 'Exception');
GO
CREATE INDEX [IX_OrderShipment_LabelCreatedAt] ON [${flyway:defaultSchema}].[OrderShipment]([ShippingProviderAccountID], [LabelCreatedAt]);
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'A single physical package with one tracking number fulfilling one or more lines of a confirmed order. CarrierChargeAmount is informational only (zero accounting JEs).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the order shipment.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Confirmed order this package ships for.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'OrderHeaderID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Company shipping provider account creating and tracking this shipment.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'ShippingProviderAccountID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Actual physical carrier code that moves the box (important when using an aggregator like EasyPost).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'CarrierCode';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Stable 1-based box number within the order, printed on packing slips.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'PackageSequence';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier service code requested for this shipment.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'ServiceLevel';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Current shipment lifecycle status.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'Status';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique idempotency key (shp:<ID>:<LabelAttempt>) sent to carriers to prevent duplicate labels.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'IdempotencyKey';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Increments after a definite carrier refusal so the next attempt uses a new idempotency key.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LabelAttempt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier tracking number assigned when the label is created.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'TrackingNumber';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Master tracking number for carrier multi-piece shipments (MPS).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'MasterTrackingNumber';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier-assigned shipment identifier used by CancelLabel / refund APIs.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'CarrierShipmentRef';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Format of the generated label: PDF, PNG, or ZPL.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LabelFormat';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier-hosted label download URL when returned by the carrier.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LabelURL';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'MJ: Files record holding the durable stored copy of the shipping label.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LabelFileID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'MJ: Files record holding the rendered packing slip.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'PackingSlipFileID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Package weight value.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'WeightValue';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unit of measure for WeightValue: LB or KG.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'WeightUnit';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'JSON package dimensions {"L":..,"W":..,"H":..,"Unit":"IN"|"CM"}.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'DimensionsJSON';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Informational carrier-quoted postage charge; never booked to accounting (per D15).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'CarrierChargeAmount';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Common Address resolved for this shipment.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'ShipToAddressID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Frozen JSON snapshot of the destination address and recipient details; immutable once LabelCreated.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'ShipToAddressSnapshot';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Destination recipient Person.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'ShipToPersonID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Destination recipient Organization.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'ShipToOrganizationID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp when the shipping label was created.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LabelCreatedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'First carrier-possession scan timestamp; triggers Orders.FulfillOrderLines.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'CarrierAcceptedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Shipment departure timestamp (CarrierAcceptedAt for carriers, hand-entered for Manual).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'ShippedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier-estimated delivery timestamp.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'EstimatedDeliveryAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Confirmed delivery timestamp.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'DeliveredAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Name of the person who signed for delivery.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'SignedBy';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp when the shipment was cancelled or voided.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'CancelledAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Explanation for cancelling this shipment.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'CancelReason';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Number of carrier label creation attempts.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'Attempts';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Earliest timestamp for the next automatic retry after a transient carrier error.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'NextAttemptAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Short lease preventing concurrent label/cancel passes from calling the carrier twice.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LeaseUntil';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp of the most recent carrier API attempt.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LastAttemptAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Stable filterable error code (e.g., AddressInvalid, CarrierUnavailable, AuthFailed).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LastErrorCode';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Secret-free diagnostic message from the last failed attempt.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LastError';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Poll watermark recording the last time tracking was polled from the carrier.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'LastTrackedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Internal shipping notes.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipment', @level2type = N'COLUMN', @level2name = N'Notes';
GO

CREATE TABLE [${flyway:defaultSchema}].[OrderShipmentLine] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_OrderShipmentLine_ID] DEFAULT (newsequentialid()),
    [OrderShipmentID] UNIQUEIDENTIFIER NOT NULL,
    [OrderLineID] UNIQUEIDENTIFIER NOT NULL,
    [Quantity] DECIMAL(18,4) NOT NULL,
    CONSTRAINT [PK_OrderShipmentLine] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_OrderShipmentLine_OrderShipment] FOREIGN KEY ([OrderShipmentID]) REFERENCES [${flyway:defaultSchema}].[OrderShipment]([ID]),
    CONSTRAINT [FK_OrderShipmentLine_OrderLine] FOREIGN KEY ([OrderLineID]) REFERENCES [${flyway:defaultSchema}].[OrderLine]([ID]),
    CONSTRAINT [UQ_OrderShipmentLine_Shipment_Line] UNIQUE ([OrderShipmentID], [OrderLineID]),
    CONSTRAINT [CK_OrderShipmentLine_Quantity] CHECK ([Quantity] > 0)
);
GO
CREATE INDEX [IX_OrderShipmentLine_OrderLineID] ON [${flyway:defaultSchema}].[OrderShipmentLine]([OrderLineID]);
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Maps quantities of an OrderLine into a specific physical OrderShipment box, supporting multi-box and partial-line fulfillment.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentLine';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the shipment line.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentLine', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Parent physical package.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentLine', @level2type = N'COLUMN', @level2name = N'OrderShipmentID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Fulfillable order line packed in this box.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentLine', @level2type = N'COLUMN', @level2name = N'OrderLineID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Quantity of the order line packed in this shipment box (> 0).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentLine', @level2type = N'COLUMN', @level2name = N'Quantity';
GO

CREATE TABLE [${flyway:defaultSchema}].[ShipmentEventType] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_ShipmentEventType_ID] DEFAULT (newsequentialid()),
    [Code] NVARCHAR(40) NOT NULL,
    [Name] NVARCHAR(100) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    [Sequence] INT NOT NULL,
    [ResultingStatus] NVARCHAR(20) NOT NULL,
    [IsCarrierPossession] BIT NOT NULL CONSTRAINT [DF_ShipmentEventType_IsCarrierPossession] DEFAULT (0),
    [IsTerminal] BIT NOT NULL CONSTRAINT [DF_ShipmentEventType_IsTerminal] DEFAULT (0),
    [IsException] BIT NOT NULL CONSTRAINT [DF_ShipmentEventType_IsException] DEFAULT (0),
    [RaisesOutboundEvent] BIT NOT NULL CONSTRAINT [DF_ShipmentEventType_RaisesOutboundEvent] DEFAULT (1),
    [IsActive] BIT NOT NULL CONSTRAINT [DF_ShipmentEventType_IsActive] DEFAULT (1),
    CONSTRAINT [PK_ShipmentEventType] PRIMARY KEY ([ID]),
    CONSTRAINT [UQ_ShipmentEventType_Code] UNIQUE ([Code]),
    CONSTRAINT [CK_ShipmentEventType_ResultingStatus] CHECK ([ResultingStatus] IN ('LabelCreated', 'InTransit', 'OutForDelivery', 'Delivered', 'Exception', 'Cancelled', 'Returned'))
);
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier-neutral canonical tracking milestone catalog controlling monotonic status transitions, carrier-possession fulfillment trigger, and outbound event emission.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the shipment event type.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Canonical code: LabelCreated, DroppedOff, InTransit, OutForDelivery, Delivered, Exception, Cancelled, Returned.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'Code';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Human-readable event type name.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'Name';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Description of when this canonical event applies.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'Description';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Monotonic progress sequence; shipment status does not regress to an earlier sequence.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'Sequence';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'OrderShipment.Status this event advances the shipment to.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'ResultingStatus';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when this event proves the carrier has physical possession (triggers Orders.FulfillOrderLines).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'IsCarrierPossession';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True for terminal statuses (Delivered, Cancelled, Returned).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'IsTerminal';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True for exception or return events.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'IsException';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when this event emits a ShipmentStatusChanged OutboundEvent.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'RaisesOutboundEvent';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'True when this event type is active.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'ShipmentEventType', @level2type = N'COLUMN', @level2name = N'IsActive';
GO

CREATE TABLE [${flyway:defaultSchema}].[OrderShipmentEvent] (
    [ID] UNIQUEIDENTIFIER NOT NULL CONSTRAINT [DF_OrderShipmentEvent_ID] DEFAULT (newsequentialid()),
    [OrderShipmentID] UNIQUEIDENTIFIER NOT NULL,
    [ShipmentEventTypeID] UNIQUEIDENTIFIER NOT NULL,
    [EventAt] DATETIMEOFFSET NOT NULL,
    [ReceivedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF_OrderShipmentEvent_ReceivedAt] DEFAULT (sysdatetimeoffset()),
    [Source] NVARCHAR(20) NOT NULL,
    [CarrierEventKey] NVARCHAR(200) NOT NULL,
    [CarrierEventCode] NVARCHAR(60) NULL,
    [CarrierDescription] NVARCHAR(500) NULL,
    [LocationCity] NVARCHAR(100) NULL,
    [LocationStateProvince] NVARCHAR(100) NULL,
    [LocationPostalCode] NVARCHAR(20) NULL,
    [LocationCountry] NVARCHAR(2) NULL,
    [SignedBy] NVARCHAR(200) NULL,
    [RawPayloadJSON] NVARCHAR(MAX) NULL,
    [RecordedByUserID] UNIQUEIDENTIFIER NULL,
    CONSTRAINT [PK_OrderShipmentEvent] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_OrderShipmentEvent_OrderShipment] FOREIGN KEY ([OrderShipmentID]) REFERENCES [${flyway:defaultSchema}].[OrderShipment]([ID]),
    CONSTRAINT [FK_OrderShipmentEvent_EventType] FOREIGN KEY ([ShipmentEventTypeID]) REFERENCES [${flyway:defaultSchema}].[ShipmentEventType]([ID]),
    CONSTRAINT [FK_OrderShipmentEvent_RecordedBy] FOREIGN KEY ([RecordedByUserID]) REFERENCES [${mjSchema}].[User]([ID]),
    CONSTRAINT [UQ_OrderShipmentEvent_Dedup] UNIQUE ([OrderShipmentID], [CarrierEventKey]),
    CONSTRAINT [CK_OrderShipmentEvent_Source] CHECK ([Source] IN ('Webhook', 'Poll', 'Manual', 'System')),
    CONSTRAINT [CK_OrderShipmentEvent_Payload] CHECK ([RawPayloadJSON] IS NULL OR ISJSON([RawPayloadJSON]) = 1)
);
GO
CREATE INDEX [IX_OrderShipmentEvent_Shipment_EventAt] ON [${flyway:defaultSchema}].[OrderShipmentEvent]([OrderShipmentID], [EventAt]);
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Deduplicated carrier tracking events ingested from webhooks, polling, manual entry, or system actions.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Unique identifier for the shipment event.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'ID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Shipment this tracking event belongs to.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'OrderShipmentID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Canonical shipment event type.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'ShipmentEventTypeID';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier timestamp of the scan/event.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'EventAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Timestamp when Orders ingested this event.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'ReceivedAt';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'How the event arrived: Webhook, Poll, Manual, or System.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'Source';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Deterministic deduplication key unique per OrderShipmentID.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'CarrierEventKey';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Raw carrier event code (e.g., FedEx PU, OD, DL, DE).', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'CarrierEventCode';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Carrier human-readable scan description.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'CarrierDescription';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Scan location city.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'LocationCity';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Scan location state or province.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'LocationStateProvince';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Scan location postal code.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'LocationPostalCode';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'ISO-2 country code of scan location.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'LocationCountry';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Recipient signature name on delivery scan.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'SignedBy';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'Verbatim secret-free carrier event JSON payload.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'RawPayloadJSON';
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'User who recorded a Manual event.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OrderShipmentEvent', @level2type = N'COLUMN', @level2name = N'RecordedByUserID';
GO

-- Widen OutboundEvent for ShipmentStatusChanged
ALTER TABLE [${flyway:defaultSchema}].[OutboundEvent] ADD [OrderShipmentID] UNIQUEIDENTIFIER NULL
    CONSTRAINT [FK_OutboundEvent_OrderShipment] REFERENCES [${flyway:defaultSchema}].[OrderShipment]([ID]);
GO
ALTER TABLE [${flyway:defaultSchema}].[OutboundEvent] DROP CONSTRAINT [CK_OutboundEvent_EventType];
GO
ALTER TABLE [${flyway:defaultSchema}].[OutboundEvent] ADD CONSTRAINT [CK_OutboundEvent_EventType]
    CHECK ([EventType] IN ('OrderConfirmed', 'GrantStatusChanged', 'ShipmentStatusChanged'));
GO
ALTER TABLE [${flyway:defaultSchema}].[OutboundEvent] DROP CONSTRAINT [CK_OutboundEvent_Subject];
GO
ALTER TABLE [${flyway:defaultSchema}].[OutboundEvent] ADD CONSTRAINT [CK_OutboundEvent_Subject] CHECK (
     ([EventType] = 'OrderConfirmed'        AND [OrderHeaderID] IS NOT NULL)
  OR ([EventType] = 'GrantStatusChanged'    AND [EntitlementGrantID] IS NOT NULL)
  OR ([EventType] = 'ShipmentStatusChanged' AND [OrderShipmentID] IS NOT NULL AND [OrderHeaderID] IS NOT NULL));
GO
CREATE INDEX [IX_OutboundEvent_OrderShipmentID] ON [${flyway:defaultSchema}].[OutboundEvent]([OrderShipmentID]) WHERE [OrderShipmentID] IS NOT NULL;
GO
EXEC sp_addextendedproperty @name = N'MS_Description', @value = N'The shipment a ShipmentStatusChanged event is about. NULL for OrderConfirmed and GrantStatusChanged.', @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}', @level1type = N'TABLE', @level1name = N'OutboundEvent', @level2type = N'COLUMN', @level2name = N'OrderShipmentID';
GO

-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- =============================================================================

/* SQL generated to create new entity MJ_BizApps_Orders: Shipping Providers */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('a27b912a-865a-4a94-8659-47a0a4fac2db', 'MJ_BizApps_Orders: Shipping Providers', 'Shipping Providers', 'Catalog of supported shipping carrier drivers (FedEx, UPS, USPS, DHL Express, EasyPost, Manual) and their capabilities.', NULL, 'ShippingProvider', 'vwShippingProviders', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'a27b912a-865a-4a94-8659-47a0a4fac2db', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a27b912a-865a-4a94-8659-47a0a4fac2db', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a27b912a-865a-4a94-8659-47a0a4fac2db', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('a27b912a-865a-4a94-8659-47a0a4fac2db', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[ShippingProvider] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_ShippingProvider___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[ShippingProvider] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_ShippingProvider___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'db28f403-da96-4180-8efc-4e935f61c8eb' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('db28f403-da96-4180-8efc-4e935f61c8eb','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'ID','ID','Unique identifier for the shipping provider.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a44da4ac-834f-4342-8e9a-073cb9db46a5' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'Code')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a44da4ac-834f-4342-8e9a-073cb9db46a5','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'Code','Code','Stable driver registration code (@RegisterClass(BaseShippingProvider, Code)): FedEx, UPS, USPS, DHLExpress, EasyPost, Manual.','nvarchar',80,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '559884dc-3ed0-46f4-83e8-fa69b6913a45' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'Name')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('559884dc-3ed0-46f4-83e8-fa69b6913a45','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'Name','Name','Human-readable display name of the shipping carrier or aggregator.','nvarchar',200,0,0,0,NULL,0,1,0,0,NULL,NULL,1,1,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '74a3d264-b5bd-4578-8cc7-cfcd9f182476' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'Description')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('74a3d264-b5bd-4578-8cc7-cfcd9f182476','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'Description','Description','Description of the shipping carrier integration and its notes.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '398aab3f-ad73-4d8b-8dbd-af49e5d8ebf0' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'CredentialTypeID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('398aab3f-ad73-4d8b-8dbd-af49e5d8ebf0','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'CredentialTypeID','Credential Type ID','MJ Credential Type that accounts for this carrier must reference; NULL for Manual.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'D512FF2E-A140-45A2-979A-20657AB77137','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a87f02bf-ae8d-4e39-808a-e3e0e1e39fa0' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'IsAggregator')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a87f02bf-ae8d-4e39-808a-e3e0e1e39fa0','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'IsAggregator','Is Aggregator','True when this provider is a multi-carrier aggregator (such as EasyPost).','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '28b9aa91-492e-4887-8a01-94e72f6c896c' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'SupportsLabels')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('28b9aa91-492e-4887-8a01-94e72f6c896c','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'SupportsLabels','Supports Labels','True when the driver can generate shipping labels via API.','bit',1,1,0,0,'(1)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '007c5936-2466-4916-8df6-a6678025b38b' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'SupportsVoid')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('007c5936-2466-4916-8df6-a6678025b38b','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'SupportsVoid','Supports Void','True when the driver supports voiding or refunding untendered labels.','bit',1,1,0,0,'(1)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a2e3dc46-1b24-4a5b-85c8-f3b2c94afced' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'SupportsWebhooks')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a2e3dc46-1b24-4a5b-85c8-f3b2c94afced','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'SupportsWebhooks','Supports Webhooks','True when the carrier supports inbound tracking webhook pushes.','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7ab3cfb0-a0f1-4cf9-813c-b6ee431d6f43' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'SupportsAddressValidation')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7ab3cfb0-a0f1-4cf9-813c-b6ee431d6f43','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'SupportsAddressValidation','Supports Address Validation','True when the carrier exposes an address validation or serviceability endpoint.','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '68dfdc9b-53d9-4eb2-8d42-f3d91143b16b' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'TrackingUrlTemplate')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('68dfdc9b-53d9-4eb2-8d42-f3d91143b16b','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'TrackingUrlTemplate','Tracking URL Template','URL template containing {TrackingNumber} for customer-facing tracking links.','nvarchar',1000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '318d26c0-9d85-4d6b-8bff-ad42da1fd323' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'Sequence')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('318d26c0-9d85-4d6b-8bff-ad42da1fd323','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'Sequence','Sequence','Display sort order in carrier pickers.','int',4,10,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '23204caf-df5d-4a36-8234-da473e792335' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'IsActive')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('23204caf-df5d-4a36-8234-da473e792335','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'IsActive','Is Active','True when this carrier catalog entry is active and available for new accounts.','bit',1,1,0,0,'(1)',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3c371e2b-6ab0-4143-8146-8be1ae05990c' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3c371e2b-6ab0-4143-8146-8be1ae05990c','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '270dda83-6daa-4804-8cfe-0d3a341fc7c3' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('270dda83-6daa-4804-8cfe-0d3a341fc7c3','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2219c423-b08d-4d7b-88ff-825b3cd27f43' OR (EntityID = 'a27b912a-865a-4a94-8659-47a0a4fac2db' AND Name = 'CredentialType')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2219c423-b08d-4d7b-88ff-825b3cd27f43','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'CredentialType','Credential Type',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwShippingProviders] AS
SELECT
    s.*,
    MJCredentialType_CredentialTypeID.[Name] AS [CredentialType]
FROM [${flyway:defaultSchema}].[ShippingProvider] AS s
LEFT OUTER JOIN [${mjSchema}].[CredentialType] AS MJCredentialType_CredentialTypeID ON [s].[CredentialTypeID] = MJCredentialType_CredentialTypeID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwShippingProviders] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateShippingProvider] ON [${flyway:defaultSchema}].[ShippingProvider] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[ShippingProvider] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[ShippingProvider] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateShippingProvider]
    @ID UNIQUEIDENTIFIER = NULL,
    @Code NVARCHAR(40),
    @Name NVARCHAR(100),
    @Description_Clear BIT = 0,
    @Description NVARCHAR(MAX) = NULL,
    @CredentialTypeID_Clear BIT = 0,
    @CredentialTypeID UNIQUEIDENTIFIER = NULL,
    @IsAggregator_Clear BIT = 0,
    @IsAggregator BIT = NULL,
    @SupportsLabels_Clear BIT = 0,
    @SupportsLabels BIT = NULL,
    @SupportsVoid_Clear BIT = 0,
    @SupportsVoid BIT = NULL,
    @SupportsWebhooks_Clear BIT = 0,
    @SupportsWebhooks BIT = NULL,
    @SupportsAddressValidation_Clear BIT = 0,
    @SupportsAddressValidation BIT = NULL,
    @TrackingUrlTemplate_Clear BIT = 0,
    @TrackingUrlTemplate NVARCHAR(500) = NULL,
    @Sequence_Clear BIT = 0,
    @Sequence INT = NULL,
    @IsActive_Clear BIT = 0,
    @IsActive BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[ShippingProvider] ([ID], [Code], [Name], [Description], [CredentialTypeID], [IsAggregator], [SupportsLabels], [SupportsVoid], [SupportsWebhooks], [SupportsAddressValidation], [TrackingUrlTemplate], [Sequence], [IsActive])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @Code, @Name, @Description, @CredentialTypeID, COALESCE(@IsAggregator, (0)), COALESCE(@SupportsLabels, (1)), COALESCE(@SupportsVoid, (1)), COALESCE(@SupportsWebhooks, (0)), COALESCE(@SupportsAddressValidation, (0)), @TrackingUrlTemplate, COALESCE(@Sequence, (0)), COALESCE(@IsActive, (1)));
    SELECT * FROM [${flyway:defaultSchema}].[vwShippingProviders] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProvider] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateShippingProvider]
    @ID UNIQUEIDENTIFIER,
    @Code NVARCHAR(40) = NULL,
    @Name NVARCHAR(100) = NULL,
    @Description_Clear BIT = 0,
    @Description NVARCHAR(MAX) = NULL,
    @CredentialTypeID_Clear BIT = 0,
    @CredentialTypeID UNIQUEIDENTIFIER = NULL,
    @IsAggregator BIT = NULL,
    @SupportsLabels BIT = NULL,
    @SupportsVoid BIT = NULL,
    @SupportsWebhooks BIT = NULL,
    @SupportsAddressValidation BIT = NULL,
    @TrackingUrlTemplate_Clear BIT = 0,
    @TrackingUrlTemplate NVARCHAR(500) = NULL,
    @Sequence INT = NULL,
    @IsActive BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[ShippingProvider] SET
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
        [IsActive] = ISNULL(@IsActive, [IsActive])
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwShippingProviders] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProvider] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteShippingProvider] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[ShippingProvider] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProvider] TO [cdp_Developer], [cdp_Integration];
GO

/* SQL generated to create new entity MJ_BizApps_Orders: Shipping Provider Accounts */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('c77b0926-26a9-4452-8ed4-d72f96a66729', 'MJ_BizApps_Orders: Shipping Provider Accounts', 'Shipping Provider Accounts', 'A company account with a shipping carrier or aggregator. References MJ: Credentials for secrets and supports effective date windows, priority routing, and weekly label throttles.', NULL, 'ShippingProviderAccount', 'vwShippingProviderAccounts', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'c77b0926-26a9-4452-8ed4-d72f96a66729', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('c77b0926-26a9-4452-8ed4-d72f96a66729', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('c77b0926-26a9-4452-8ed4-d72f96a66729', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('c77b0926-26a9-4452-8ed4-d72f96a66729', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[ShippingProviderAccount] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_ShippingProviderAccount___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[ShippingProviderAccount] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_ShippingProviderAccount___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5c427828-1e53-4896-832a-48a0f717f6e5' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('5c427828-1e53-4896-832a-48a0f717f6e5','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ID','ID','Unique identifier for the shipping provider account.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '62c09e0b-3207-4f89-85a3-ca62d9ec3dff' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'ShippingProviderID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('62c09e0b-3207-4f89-85a3-ca62d9ec3dff','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ShippingProviderID','Shipping Provider ID','Carrier catalog entry this account uses.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'a27b912a-865a-4a94-8659-47a0a4fac2db','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b61b8e10-cb1e-4ecb-84c2-609b5c1a78bc' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'CompanyID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('b61b8e10-cb1e-4ecb-84c2-609b5c1a78bc','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'CompanyID','Company ID','Selling/shipping company that owns this carrier account.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'D4238F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ed847347-30df-4068-89e3-e3b649ec69cd' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'Name')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('ed847347-30df-4068-89e3-e3b649ec69cd','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Name','Name','Descriptive name for this carrier account (e.g., ICF FedEx - Madison warehouse).','nvarchar',400,0,0,0,NULL,0,1,0,0,NULL,NULL,1,1,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c43da495-d2f1-4fd3-8cb6-fe85888e4e52' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'CredentialID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('c43da495-d2f1-4fd3-8cb6-fe85888e4e52','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'CredentialID','Credential ID','Pointer to an MJ: Credentials row holding encrypted carrier secrets; NULL for Manual.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'7E023DDF-82C6-4B0C-9650-8D35699B9FD0','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ce5a961b-9e0b-49df-8b6c-0e8e4555e5d7' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'CarrierAccountNumber')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('ce5a961b-9e0b-49df-8b6c-0e8e4555e5d7','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'CarrierAccountNumber','Carrier Account Number','Non-secret carrier account number printed on labels and bills of lading.','nvarchar',100,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '64e7de3e-2e6d-4caa-8191-5e1ad3d55407' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'IsLiveMode')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('64e7de3e-2e6d-4caa-8191-5e1ad3d55407','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'IsLiveMode','Is Live Mode','True when this account talks to production carrier APIs; false for sandbox/test.','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f08cb325-97e8-4c7d-8e15-901135bedc6b' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'Status')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f08cb325-97e8-4c7d-8e15-901135bedc6b','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Status','Status','Lifecycle state: Active, Pending, or Inactive.','nvarchar',40,0,0,0,'(''Pending'')',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('5322cae3-e7ae-4f16-8195-0af0657fb514','f08cb325-97e8-4c7d-8e15-901135bedc6b',1,'Active','Active',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('095cfbf2-496b-4a06-81a7-81820b62dcee','f08cb325-97e8-4c7d-8e15-901135bedc6b',2,'Pending','Pending',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('84369e9c-89ef-4833-8efb-511a5cf854a4','f08cb325-97e8-4c7d-8e15-901135bedc6b',3,'Inactive','Inactive',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '881bd189-d661-40e9-893d-9e80ea26f11b' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'Priority')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('881bd189-d661-40e9-893d-9e80ea26f11b','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Priority','Priority','Selection priority among eligible accounts (lower number wins).','int',4,10,0,0,'(100)',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '769f5e5a-8f71-4d37-8968-ae6a88d9e41d' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'StartsAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('769f5e5a-8f71-4d37-8968-ae6a88d9e41d','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'StartsAt','Starts At','Optional inclusive start timestamp when this account becomes eligible.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '45bd5336-c94a-4aa9-8e13-dff1bb03fca8' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'EndsAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('45bd5336-c94a-4aa9-8e13-dff1bb03fca8','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'EndsAt','Ends At','Optional exclusive end timestamp after which this account stops being eligible.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '49fb5b7c-cc2a-4c30-80fb-6596fa30e216' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'IsDefault')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('49fb5b7c-cc2a-4c30-80fb-6596fa30e216','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'IsDefault','Is Default','True when this is the default shipping account for the company (at most one active default per company).','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'db992ebb-9dd1-44cd-8804-ec55c48a4359' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'WeeklyLabelLimit')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('db992ebb-9dd1-44cd-8804-ec55c48a4359','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'WeeklyLabelLimit','Weekly Label Limit','Optional per-account weekly label batch throttle overriding OrdersSettings.ShippingWeeklyLabelLimit.','int',4,10,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fd811a00-35bd-4675-863b-d0c98fd957ae' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'ShipFromAddressID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fd811a00-35bd-4675-863b-d0c98fd957ae','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ShipFromAddressID','Ship From Address ID','Default origin warehouse address for labels created on this account.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'61B5C6FB-7317-46D1-8E05-F669B7BC6F3E','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '662d665a-4f94-4c20-882c-cdabc38531b7' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'DefaultServiceLevel')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('662d665a-4f94-4c20-882c-cdabc38531b7','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'DefaultServiceLevel','Default Service Level','Default carrier service level code (e.g., FEDEX_GROUND, PRIORITY_MAIL).','nvarchar',120,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ff564e77-8608-4d61-8965-ee37e1368d24' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'LabelFormat')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('ff564e77-8608-4d61-8965-ee37e1368d24','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'LabelFormat','Label Format','Default label output format: PDF, PNG, or ZPL.','nvarchar',20,0,0,0,'(''PDF'')',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('277044c0-1876-46f8-828a-302aea8828ab','ff564e77-8608-4d61-8965-ee37e1368d24',1,'PDF','PDF',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('6ad4046c-ca5e-4941-8726-7e8046abe6ff','ff564e77-8608-4d61-8965-ee37e1368d24',2,'PNG','PNG',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('3c3e3f4b-68e4-4a78-8ede-912428125924','ff564e77-8608-4d61-8965-ee37e1368d24',3,'ZPL','ZPL',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '0ec4e764-9e17-4853-8ca9-f659bb9dd961' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'ConfigJSON')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('0ec4e764-9e17-4853-8ca9-f659bb9dd961','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ConfigJSON','Config JSON','Non-secret driver settings only (package defaults, poll cadence, webhook subscription id).','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '92e3542e-8ab8-4d73-8107-379268676228' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'Comments')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('92e3542e-8ab8-4d73-8107-379268676228','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Comments','Comments','Internal administrative notes for this carrier account.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f5651dfc-dc03-4da2-8552-872dea2e0d66' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f5651dfc-dc03-4da2-8552-872dea2e0d66','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9b2cbd7a-b131-4fd8-8ba9-9bdc796577cf' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('9b2cbd7a-b131-4fd8-8ba9-9bdc796577cf','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f7a75e3e-a639-40b6-8079-778d86d9bf0d' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'ShippingProvider')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f7a75e3e-a639-40b6-8079-778d86d9bf0d','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ShippingProvider','Shipping Provider',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '17b5b810-9668-4df5-8a3f-5a8f45684f09' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'Company')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('17b5b810-9668-4df5-8a3f-5a8f45684f09','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Company','Company',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ab34ad27-3cf2-4ab1-838d-b4e6d122dfa3' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'Credential')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('ab34ad27-3cf2-4ab1-838d-b4e6d122dfa3','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Credential','Credential',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a52e53be-2405-4a35-8e07-86417f309beb' OR (EntityID = 'c77b0926-26a9-4452-8ed4-d72f96a66729' AND Name = 'ShipFromAddress')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a52e53be-2405-4a35-8e07-86417f309beb','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ShipFromAddress','Ship From Address',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwShippingProviderAccounts] AS
SELECT
    s.*,
    mjBizAppsOrdersShippingProvider_ShippingProviderID.[Name] AS [ShippingProvider],
    MJCompany_CompanyID.[Name] AS [Company],
    MJCredential_CredentialID.[Name] AS [Credential],
    mjBizAppsCommonAddress_ShipFromAddressID.[DisplayName] AS [ShipFromAddress]
FROM [${flyway:defaultSchema}].[ShippingProviderAccount] AS s
INNER JOIN [${flyway:defaultSchema}].[ShippingProvider] AS mjBizAppsOrdersShippingProvider_ShippingProviderID ON [s].[ShippingProviderID] = mjBizAppsOrdersShippingProvider_ShippingProviderID.[ID]
INNER JOIN [${mjSchema}].[Company] AS MJCompany_CompanyID ON [s].[CompanyID] = MJCompany_CompanyID.[ID]
LEFT OUTER JOIN [${mjSchema}].[Credential] AS MJCredential_CredentialID ON [s].[CredentialID] = MJCredential_CredentialID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_ShipFromAddressID ON [s].[ShipFromAddressID] = mjBizAppsCommonAddress_ShipFromAddressID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwShippingProviderAccounts] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateShippingProviderAccount] ON [${flyway:defaultSchema}].[ShippingProviderAccount] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[ShippingProviderAccount] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[ShippingProviderAccount] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateShippingProviderAccount]
    @ID UNIQUEIDENTIFIER = NULL,
    @ShippingProviderID UNIQUEIDENTIFIER,
    @CompanyID UNIQUEIDENTIFIER,
    @Name NVARCHAR(200),
    @CredentialID_Clear BIT = 0,
    @CredentialID UNIQUEIDENTIFIER = NULL,
    @CarrierAccountNumber_Clear BIT = 0,
    @CarrierAccountNumber NVARCHAR(50) = NULL,
    @IsLiveMode_Clear BIT = 0,
    @IsLiveMode BIT = NULL,
    @Status_Clear BIT = 0,
    @Status NVARCHAR(20) = NULL,
    @Priority_Clear BIT = 0,
    @Priority INT = NULL,
    @StartsAt_Clear BIT = 0,
    @StartsAt DATETIMEOFFSET = NULL,
    @EndsAt_Clear BIT = 0,
    @EndsAt DATETIMEOFFSET = NULL,
    @IsDefault_Clear BIT = 0,
    @IsDefault BIT = NULL,
    @WeeklyLabelLimit_Clear BIT = 0,
    @WeeklyLabelLimit INT = NULL,
    @ShipFromAddressID_Clear BIT = 0,
    @ShipFromAddressID UNIQUEIDENTIFIER = NULL,
    @DefaultServiceLevel_Clear BIT = 0,
    @DefaultServiceLevel NVARCHAR(60) = NULL,
    @LabelFormat_Clear BIT = 0,
    @LabelFormat NVARCHAR(10) = NULL,
    @ConfigJSON_Clear BIT = 0,
    @ConfigJSON NVARCHAR(MAX) = NULL,
    @Comments_Clear BIT = 0,
    @Comments NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[ShippingProviderAccount] ([ID], [ShippingProviderID], [CompanyID], [Name], [CredentialID], [CarrierAccountNumber], [IsLiveMode], [Status], [Priority], [StartsAt], [EndsAt], [IsDefault], [WeeklyLabelLimit], [ShipFromAddressID], [DefaultServiceLevel], [LabelFormat], [ConfigJSON], [Comments])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @ShippingProviderID, @CompanyID, @Name, @CredentialID, @CarrierAccountNumber, COALESCE(@IsLiveMode, (0)), COALESCE(@Status, ('Pending')), COALESCE(@Priority, (100)), @StartsAt, @EndsAt, COALESCE(@IsDefault, (0)), @WeeklyLabelLimit, @ShipFromAddressID, @DefaultServiceLevel, COALESCE(@LabelFormat, ('PDF')), @ConfigJSON, @Comments);
    SELECT * FROM [${flyway:defaultSchema}].[vwShippingProviderAccounts] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShippingProviderAccount] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateShippingProviderAccount]
    @ID UNIQUEIDENTIFIER,
    @ShippingProviderID UNIQUEIDENTIFIER = NULL,
    @CompanyID UNIQUEIDENTIFIER = NULL,
    @Name NVARCHAR(200) = NULL,
    @CredentialID_Clear BIT = 0,
    @CredentialID UNIQUEIDENTIFIER = NULL,
    @CarrierAccountNumber_Clear BIT = 0,
    @CarrierAccountNumber NVARCHAR(50) = NULL,
    @IsLiveMode BIT = NULL,
    @Status NVARCHAR(20) = NULL,
    @Priority INT = NULL,
    @StartsAt_Clear BIT = 0,
    @StartsAt DATETIMEOFFSET = NULL,
    @EndsAt_Clear BIT = 0,
    @EndsAt DATETIMEOFFSET = NULL,
    @IsDefault BIT = NULL,
    @WeeklyLabelLimit_Clear BIT = 0,
    @WeeklyLabelLimit INT = NULL,
    @ShipFromAddressID_Clear BIT = 0,
    @ShipFromAddressID UNIQUEIDENTIFIER = NULL,
    @DefaultServiceLevel_Clear BIT = 0,
    @DefaultServiceLevel NVARCHAR(60) = NULL,
    @LabelFormat NVARCHAR(10) = NULL,
    @ConfigJSON_Clear BIT = 0,
    @ConfigJSON NVARCHAR(MAX) = NULL,
    @Comments_Clear BIT = 0,
    @Comments NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[ShippingProviderAccount] SET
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
        [Comments] = CASE WHEN @Comments_Clear = 1 THEN NULL ELSE ISNULL(@Comments, [Comments]) END
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwShippingProviderAccounts] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShippingProviderAccount] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteShippingProviderAccount] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[ShippingProviderAccount] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShippingProviderAccount] TO [cdp_Developer], [cdp_Integration];
GO

/* SQL generated to create new entity MJ_BizApps_Orders: Order Shipments */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('40557c86-4cef-4635-8dd1-ece9b9da36c3', 'MJ_BizApps_Orders: Order Shipments', 'Order Shipments', 'A single physical package with one tracking number fulfilling one or more lines of a confirmed order. CarrierChargeAmount is informational only (zero accounting JEs).', NULL, 'OrderShipment', 'vwOrderShipments', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '40557c86-4cef-4635-8dd1-ece9b9da36c3', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('40557c86-4cef-4635-8dd1-ece9b9da36c3', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('40557c86-4cef-4635-8dd1-ece9b9da36c3', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('40557c86-4cef-4635-8dd1-ece9b9da36c3', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[OrderShipment] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_OrderShipment___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[OrderShipment] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_OrderShipment___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fcec901a-b430-49a0-8904-4a658d8a101a' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fcec901a-b430-49a0-8904-4a658d8a101a','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ID','ID','Unique identifier for the order shipment.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '375a97d3-76ae-4c32-8966-f1b03469d576' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'OrderHeaderID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('375a97d3-76ae-4c32-8966-f1b03469d576','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'OrderHeaderID','Order Header ID','Confirmed order this package ships for.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'FC529BC8-FF09-44A9-B454-26EAFDAC791B','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'a40e74d7-0ebe-4aed-889a-d2f76338bc37' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShippingProviderAccountID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('a40e74d7-0ebe-4aed-889a-d2f76338bc37','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShippingProviderAccountID','Shipping Provider Account ID','Company shipping provider account creating and tracking this shipment.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'c77b0926-26a9-4452-8ed4-d72f96a66729','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '392310a3-1bd2-456a-8f61-2c761e33f062' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'CarrierCode')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('392310a3-1bd2-456a-8f61-2c761e33f062','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CarrierCode','Carrier Code','Actual physical carrier code that moves the box (important when using an aggregator like EasyPost).','nvarchar',80,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fbb47afb-a7e3-4fa2-8171-c9ee1f7ca9ed' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'PackageSequence')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fbb47afb-a7e3-4fa2-8171-c9ee1f7ca9ed','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'PackageSequence','Package Sequence','Stable 1-based box number within the order, printed on packing slips.','int',4,10,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fb797d2d-198e-4be7-8b5b-bf680d2eff0d' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ServiceLevel')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fb797d2d-198e-4be7-8b5b-bf680d2eff0d','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ServiceLevel','Service Level','Carrier service code requested for this shipment.','nvarchar',120,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '99d33a32-40d7-44a5-8d70-073483b0f0b2' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'Status')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('99d33a32-40d7-44a5-8d70-073483b0f0b2','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'Status','Status','Current shipment lifecycle status.','nvarchar',40,0,0,0,'(''Pending'')',0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('70666dd6-5db8-4285-8e8e-e80f73df7c64','99d33a32-40d7-44a5-8d70-073483b0f0b2',1,'Pending','Pending',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('6c307023-ba21-4cb9-87cf-f5bf285e6006','99d33a32-40d7-44a5-8d70-073483b0f0b2',2,'LabelRequested','LabelRequested',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('bc96e0b1-abe9-4542-8a2e-e1ebb9d85bdc','99d33a32-40d7-44a5-8d70-073483b0f0b2',3,'LabelFailed','LabelFailed',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('fb75d33d-d6c9-43ac-873e-81a644ba7e70','99d33a32-40d7-44a5-8d70-073483b0f0b2',4,'LabelCreated','LabelCreated',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('55c0779b-312f-46c1-861c-57a8ecc25364','99d33a32-40d7-44a5-8d70-073483b0f0b2',5,'InTransit','InTransit',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('a1ea55b3-fc49-449d-862c-368f6bdbfa51','99d33a32-40d7-44a5-8d70-073483b0f0b2',6,'OutForDelivery','OutForDelivery',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('9021c115-db9b-4120-853b-a0a3e0e64074','99d33a32-40d7-44a5-8d70-073483b0f0b2',7,'Delivered','Delivered',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('c99ddb96-69d2-484e-8698-82fbdb4ae19b','99d33a32-40d7-44a5-8d70-073483b0f0b2',8,'Exception','Exception',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('9e0f8320-09b8-47fb-8c4d-630ea0316b30','99d33a32-40d7-44a5-8d70-073483b0f0b2',9,'CancelRequested','CancelRequested',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('2c0d3121-9242-4d80-8872-5bad6cb8dd5d','99d33a32-40d7-44a5-8d70-073483b0f0b2',10,'Cancelled','Cancelled',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('52f6f483-103a-432a-87fd-8ad3fa383f25','99d33a32-40d7-44a5-8d70-073483b0f0b2',11,'Returned','Returned',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '705e46ab-d0f6-4362-83b9-6735d5dbb63f' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'IdempotencyKey')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('705e46ab-d0f6-4362-83b9-6735d5dbb63f','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'IdempotencyKey','Idempotency Key','Unique idempotency key (shp:<ID>:<LabelAttempt>) sent to carriers to prevent duplicate labels.','nvarchar',200,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '71353fcd-0249-4609-8144-57101a667d69' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LabelAttempt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('71353fcd-0249-4609-8144-57101a667d69','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelAttempt','Label Attempt','Increments after a definite carrier refusal so the next attempt uses a new idempotency key.','int',4,10,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '10b984b1-d3c8-43fc-856c-5352369ee555' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'TrackingNumber')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('10b984b1-d3c8-43fc-856c-5352369ee555','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'TrackingNumber','Tracking Number','Carrier tracking number assigned when the label is created.','nvarchar',120,0,0,1,NULL,0,1,0,0,NULL,NULL,1,1,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd55a4df7-80bc-47fe-8b58-ebfa5afb253b' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'MasterTrackingNumber')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('d55a4df7-80bc-47fe-8b58-ebfa5afb253b','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'MasterTrackingNumber','Master Tracking Number','Master tracking number for carrier multi-piece shipments (MPS).','nvarchar',120,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd4acef1f-8521-406a-81f0-dd5df851712b' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'CarrierShipmentRef')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('d4acef1f-8521-406a-81f0-dd5df851712b','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CarrierShipmentRef','Carrier Shipment Ref','Carrier-assigned shipment identifier used by CancelLabel / refund APIs.','nvarchar',200,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LabelFormat')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelFormat','Label Format','Format of the generated label: PDF, PNG, or ZPL.','nvarchar',20,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('e391dd30-403a-4fa2-85a4-eeb9263d7865','db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2',1,'PDF','PDF',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('238cb0cc-a7c3-40d6-8431-f1cbebb0ffef','db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2',2,'PNG','PNG',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('d484cf75-b0d2-4513-807e-c61d9872d28c','db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2',3,'ZPL','ZPL',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '88dc9083-f1ad-4a48-89b5-66aebb622db5' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LabelURL')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('88dc9083-f1ad-4a48-89b5-66aebb622db5','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelURL','Label URL','Carrier-hosted label download URL when returned by the carrier.','nvarchar',2000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f50ec604-5fc3-4000-849e-c5194cd7a53f' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LabelFileID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f50ec604-5fc3-4000-849e-c5194cd7a53f','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelFileID','Label File ID','MJ: Files record holding the durable stored copy of the shipping label.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'29248F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '512153da-023e-46a5-8eb7-c0afb39ef7ce' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'PackingSlipFileID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('512153da-023e-46a5-8eb7-c0afb39ef7ce','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'PackingSlipFileID','Packing Slip File ID','MJ: Files record holding the rendered packing slip.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'29248F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ff260e3d-bea5-40fc-894f-9083ce9f5d79' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'WeightValue')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('ff260e3d-bea5-40fc-894f-9083ce9f5d79','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'WeightValue','Weight Value','Package weight value.','decimal',9,10,3,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '368110a2-3847-4589-81c7-c69e39c03b03' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'WeightUnit')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('368110a2-3847-4589-81c7-c69e39c03b03','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'WeightUnit','Weight Unit','Unit of measure for WeightValue: LB or KG.','nvarchar',8,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('5afdac68-2bb0-4f5f-8f07-c1b134d46e35','368110a2-3847-4589-81c7-c69e39c03b03',1,'LB','LB',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('0103cd7f-be1f-4185-8e11-df5c2e608c65','368110a2-3847-4589-81c7-c69e39c03b03',2,'KG','KG',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fc573a4e-ca04-442c-8ef6-6fc38577bc3b' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'DimensionsJSON')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fc573a4e-ca04-442c-8ef6-6fc38577bc3b','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'DimensionsJSON','Dimensions JSON','JSON package dimensions {"L":..,"W":..,"H":..,"Unit":"IN"|"CM"}.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '436514ea-56c8-4c68-8000-78c044c0d212' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'CarrierChargeAmount')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('436514ea-56c8-4c68-8000-78c044c0d212','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CarrierChargeAmount','Carrier Charge Amount','Informational carrier-quoted postage charge; never booked to accounting (per D15).','decimal',9,18,2,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2cc2da67-ccdd-41da-8e02-91a4806ec71c' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShipToAddressID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2cc2da67-ccdd-41da-8e02-91a4806ec71c','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToAddressID','Ship To Address ID','Common Address resolved for this shipment.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'61B5C6FB-7317-46D1-8E05-F669B7BC6F3E','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b060f3ff-8678-4c7d-8c46-5a6941a5da24' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShipToAddressSnapshot')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('b060f3ff-8678-4c7d-8c46-5a6941a5da24','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToAddressSnapshot','Ship To Address Snapshot','Frozen JSON snapshot of the destination address and recipient details; immutable once LabelCreated.','nvarchar',-1,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd2c528e0-a4c5-4295-8bdb-2e378f4a10b3' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShipToPersonID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('d2c528e0-a4c5-4295-8bdb-2e378f4a10b3','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToPersonID','Ship To Person ID','Destination recipient Person.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3bc94464-84b8-4fa7-8a62-77aad6be43b2' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShipToOrganizationID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3bc94464-84b8-4fa7-8a62-77aad6be43b2','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToOrganizationID','Ship To Organization ID','Destination recipient Organization.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'C70448F9-9792-41D7-A82C-784B66429D54','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7e5da9f4-2e27-4aee-8b0e-1e2c74b45239' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LabelCreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7e5da9f4-2e27-4aee-8b0e-1e2c74b45239','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelCreatedAt','Label Created At','Timestamp when the shipping label was created.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2a79087a-0f21-4856-82dc-08b791e2ed68' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'CarrierAcceptedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2a79087a-0f21-4856-82dc-08b791e2ed68','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CarrierAcceptedAt','Carrier Accepted At','First carrier-possession scan timestamp; triggers Orders.FulfillOrderLines.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'ae9659c7-ee24-4c22-846d-9862f28f1028' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShippedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('ae9659c7-ee24-4c22-846d-9862f28f1028','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShippedAt','Shipped At','Shipment departure timestamp (CarrierAcceptedAt for carriers, hand-entered for Manual).','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '43f5320e-3d9d-428a-83ab-a8dd3dac3430' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'EstimatedDeliveryAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('43f5320e-3d9d-428a-83ab-a8dd3dac3430','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'EstimatedDeliveryAt','Estimated Delivery At','Carrier-estimated delivery timestamp.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '246cfcbe-1ef9-4c62-8608-91e63665571a' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'DeliveredAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('246cfcbe-1ef9-4c62-8608-91e63665571a','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'DeliveredAt','Delivered At','Confirmed delivery timestamp.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '453b8076-60f7-413d-8381-ba04f31886e9' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'SignedBy')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('453b8076-60f7-413d-8381-ba04f31886e9','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'SignedBy','Signed By','Name of the person who signed for delivery.','nvarchar',400,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8e17ec0b-4d4a-4aad-8f00-bd90fcce9751' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'CancelledAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('8e17ec0b-4d4a-4aad-8f00-bd90fcce9751','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CancelledAt','Cancelled At','Timestamp when the shipment was cancelled or voided.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5a16dae5-5270-4402-8cd0-6b682dc6f641' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'CancelReason')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('5a16dae5-5270-4402-8cd0-6b682dc6f641','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CancelReason','Cancel Reason','Explanation for cancelling this shipment.','nvarchar',1000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '16cbf78c-672d-48de-8ea9-4d1eddebf774' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'Attempts')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('16cbf78c-672d-48de-8ea9-4d1eddebf774','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'Attempts','Attempts','Number of carrier label creation attempts.','int',4,10,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1052bbdc-da40-44a7-8411-748cedfce74b' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'NextAttemptAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('1052bbdc-da40-44a7-8411-748cedfce74b','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'NextAttemptAt','Next Attempt At','Earliest timestamp for the next automatic retry after a transient carrier error.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2b53f77b-9900-4a43-85d1-28c16eff776c' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LeaseUntil')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2b53f77b-9900-4a43-85d1-28c16eff776c','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LeaseUntil','Lease Until','Short lease preventing concurrent label/cancel passes from calling the carrier twice.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '47593615-988f-4f6c-8fbe-12ad14c5fa79' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LastAttemptAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('47593615-988f-4f6c-8fbe-12ad14c5fa79','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LastAttemptAt','Last Attempt At','Timestamp of the most recent carrier API attempt.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b931d047-5038-4128-8b2c-8fb053ab218f' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LastErrorCode')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('b931d047-5038-4128-8b2c-8fb053ab218f','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LastErrorCode','Last Error Code','Stable filterable error code (e.g., AddressInvalid, CarrierUnavailable, AuthFailed).','nvarchar',120,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '528022a4-7af0-447d-83b8-05f8ace745c3' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LastError')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('528022a4-7af0-447d-83b8-05f8ace745c3','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LastError','Last Error','Secret-free diagnostic message from the last failed attempt.','nvarchar',4000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '446fd0e0-bed5-4766-8648-af2e7f63504c' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LastTrackedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('446fd0e0-bed5-4766-8648-af2e7f63504c','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LastTrackedAt','Last Tracked At','Poll watermark recording the last time tracking was polled from the carrier.','datetimeoffset',10,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '43d1326e-19ba-4fdc-83ee-ad6a9fe88531' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'Notes')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('43d1326e-19ba-4fdc-83ee-ad6a9fe88531','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'Notes','Notes','Internal shipping notes.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9662621a-1357-456b-8657-408ba0f1ffa2' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('9662621a-1357-456b-8657-408ba0f1ffa2','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '40bbb63d-6670-48f5-8835-d10faf19dcb0' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('40bbb63d-6670-48f5-8835-d10faf19dcb0','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fb834b07-d302-4cd1-8996-d573dce62aee' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'OrderHeader')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fb834b07-d302-4cd1-8996-d573dce62aee','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'OrderHeader','Order Header',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2daf0542-722a-4320-84b6-c5061119902d' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShippingProviderAccount')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2daf0542-722a-4320-84b6-c5061119902d','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShippingProviderAccount','Shipping Provider Account',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '35da1f83-fa50-4d33-879c-7bc8ae3025b5' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'LabelFile')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('35da1f83-fa50-4d33-879c-7bc8ae3025b5','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelFile','Label File',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7b4fd031-a40d-44c7-8e36-4e6ebbc501d6' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'PackingSlipFile')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7b4fd031-a40d-44c7-8e36-4e6ebbc501d6','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'PackingSlipFile','Packing Slip File',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '15d72a4f-2d3c-49ed-8a95-c1df6b400dee' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShipToAddress')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('15d72a4f-2d3c-49ed-8a95-c1df6b400dee','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToAddress','Ship To Address',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '70753ea7-4ca6-4de6-886b-1c8d8e0a6111' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShipToPerson')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('70753ea7-4ca6-4de6-886b-1c8d8e0a6111','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToPerson','Ship To Person',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2d541031-ae76-4426-876e-72db58ed2680' OR (EntityID = '40557c86-4cef-4635-8dd1-ece9b9da36c3' AND Name = 'ShipToOrganization')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2d541031-ae76-4426-876e-72db58ed2680','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToOrganization','Ship To Organization',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwOrderShipments] AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID.[OrderNumber] AS [OrderHeader],
    mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID.[Name] AS [ShippingProviderAccount],
    MJFile_LabelFileID.[Name] AS [LabelFile],
    MJFile_PackingSlipFileID.[Name] AS [PackingSlipFile],
    mjBizAppsCommonAddress_ShipToAddressID.[DisplayName] AS [ShipToAddress],
    mjBizAppsCommonPerson_ShipToPersonID.[DisplayName] AS [ShipToPerson],
    mjBizAppsCommonOrganization_ShipToOrganizationID.[Name] AS [ShipToOrganization]
FROM [${flyway:defaultSchema}].[OrderShipment] AS o
INNER JOIN [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID ON [o].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
INNER JOIN [${flyway:defaultSchema}].[ShippingProviderAccount] AS mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID ON [o].[ShippingProviderAccountID] = mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID.[ID]
LEFT OUTER JOIN [${mjSchema}].[File] AS MJFile_LabelFileID ON [o].[LabelFileID] = MJFile_LabelFileID.[ID]
LEFT OUTER JOIN [${mjSchema}].[File] AS MJFile_PackingSlipFileID ON [o].[PackingSlipFileID] = MJFile_PackingSlipFileID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Address] AS mjBizAppsCommonAddress_ShipToAddressID ON [o].[ShipToAddressID] = mjBizAppsCommonAddress_ShipToAddressID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Person] AS mjBizAppsCommonPerson_ShipToPersonID ON [o].[ShipToPersonID] = mjBizAppsCommonPerson_ShipToPersonID.[ID]
LEFT OUTER JOIN [__mj_BizAppsCommon].[Organization] AS mjBizAppsCommonOrganization_ShipToOrganizationID ON [o].[ShipToOrganizationID] = mjBizAppsCommonOrganization_ShipToOrganizationID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipments] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateOrderShipment] ON [${flyway:defaultSchema}].[OrderShipment] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[OrderShipment] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[OrderShipment] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipment]
    @ID UNIQUEIDENTIFIER = NULL,
    @OrderHeaderID UNIQUEIDENTIFIER,
    @ShippingProviderAccountID UNIQUEIDENTIFIER,
    @CarrierCode_Clear BIT = 0,
    @CarrierCode NVARCHAR(40) = NULL,
    @PackageSequence INT,
    @ServiceLevel_Clear BIT = 0,
    @ServiceLevel NVARCHAR(60) = NULL,
    @Status_Clear BIT = 0,
    @Status NVARCHAR(20) = NULL,
    @IdempotencyKey NVARCHAR(100),
    @LabelAttempt_Clear BIT = 0,
    @LabelAttempt INT = NULL,
    @TrackingNumber_Clear BIT = 0,
    @TrackingNumber NVARCHAR(60) = NULL,
    @MasterTrackingNumber_Clear BIT = 0,
    @MasterTrackingNumber NVARCHAR(60) = NULL,
    @CarrierShipmentRef_Clear BIT = 0,
    @CarrierShipmentRef NVARCHAR(100) = NULL,
    @LabelFormat_Clear BIT = 0,
    @LabelFormat NVARCHAR(10) = NULL,
    @LabelURL_Clear BIT = 0,
    @LabelURL NVARCHAR(1000) = NULL,
    @LabelFileID_Clear BIT = 0,
    @LabelFileID UNIQUEIDENTIFIER = NULL,
    @PackingSlipFileID_Clear BIT = 0,
    @PackingSlipFileID UNIQUEIDENTIFIER = NULL,
    @WeightValue_Clear BIT = 0,
    @WeightValue DECIMAL(10,3) = NULL,
    @WeightUnit_Clear BIT = 0,
    @WeightUnit NVARCHAR(4) = NULL,
    @DimensionsJSON_Clear BIT = 0,
    @DimensionsJSON NVARCHAR(MAX) = NULL,
    @CarrierChargeAmount_Clear BIT = 0,
    @CarrierChargeAmount DECIMAL(18,2) = NULL,
    @ShipToAddressID_Clear BIT = 0,
    @ShipToAddressID UNIQUEIDENTIFIER = NULL,
    @ShipToAddressSnapshot NVARCHAR(MAX),
    @ShipToPersonID_Clear BIT = 0,
    @ShipToPersonID UNIQUEIDENTIFIER = NULL,
    @ShipToOrganizationID_Clear BIT = 0,
    @ShipToOrganizationID UNIQUEIDENTIFIER = NULL,
    @LabelCreatedAt_Clear BIT = 0,
    @LabelCreatedAt DATETIMEOFFSET = NULL,
    @CarrierAcceptedAt_Clear BIT = 0,
    @CarrierAcceptedAt DATETIMEOFFSET = NULL,
    @ShippedAt_Clear BIT = 0,
    @ShippedAt DATETIMEOFFSET = NULL,
    @EstimatedDeliveryAt_Clear BIT = 0,
    @EstimatedDeliveryAt DATETIMEOFFSET = NULL,
    @DeliveredAt_Clear BIT = 0,
    @DeliveredAt DATETIMEOFFSET = NULL,
    @SignedBy_Clear BIT = 0,
    @SignedBy NVARCHAR(200) = NULL,
    @CancelledAt_Clear BIT = 0,
    @CancelledAt DATETIMEOFFSET = NULL,
    @CancelReason_Clear BIT = 0,
    @CancelReason NVARCHAR(500) = NULL,
    @Attempts_Clear BIT = 0,
    @Attempts INT = NULL,
    @NextAttemptAt_Clear BIT = 0,
    @NextAttemptAt DATETIMEOFFSET = NULL,
    @LeaseUntil_Clear BIT = 0,
    @LeaseUntil DATETIMEOFFSET = NULL,
    @LastAttemptAt_Clear BIT = 0,
    @LastAttemptAt DATETIMEOFFSET = NULL,
    @LastErrorCode_Clear BIT = 0,
    @LastErrorCode NVARCHAR(60) = NULL,
    @LastError_Clear BIT = 0,
    @LastError NVARCHAR(2000) = NULL,
    @LastTrackedAt_Clear BIT = 0,
    @LastTrackedAt DATETIMEOFFSET = NULL,
    @Notes_Clear BIT = 0,
    @Notes NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[OrderShipment] ([ID], [OrderHeaderID], [ShippingProviderAccountID], [CarrierCode], [PackageSequence], [ServiceLevel], [Status], [IdempotencyKey], [LabelAttempt], [TrackingNumber], [MasterTrackingNumber], [CarrierShipmentRef], [LabelFormat], [LabelURL], [LabelFileID], [PackingSlipFileID], [WeightValue], [WeightUnit], [DimensionsJSON], [CarrierChargeAmount], [ShipToAddressID], [ShipToAddressSnapshot], [ShipToPersonID], [ShipToOrganizationID], [LabelCreatedAt], [CarrierAcceptedAt], [ShippedAt], [EstimatedDeliveryAt], [DeliveredAt], [SignedBy], [CancelledAt], [CancelReason], [Attempts], [NextAttemptAt], [LeaseUntil], [LastAttemptAt], [LastErrorCode], [LastError], [LastTrackedAt], [Notes])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @OrderHeaderID, @ShippingProviderAccountID, @CarrierCode, @PackageSequence, @ServiceLevel, COALESCE(@Status, ('Pending')), @IdempotencyKey, COALESCE(@LabelAttempt, (0)), @TrackingNumber, @MasterTrackingNumber, @CarrierShipmentRef, @LabelFormat, @LabelURL, @LabelFileID, @PackingSlipFileID, @WeightValue, @WeightUnit, @DimensionsJSON, @CarrierChargeAmount, @ShipToAddressID, @ShipToAddressSnapshot, @ShipToPersonID, @ShipToOrganizationID, @LabelCreatedAt, @CarrierAcceptedAt, @ShippedAt, @EstimatedDeliveryAt, @DeliveredAt, @SignedBy, @CancelledAt, @CancelReason, COALESCE(@Attempts, (0)), @NextAttemptAt, @LeaseUntil, @LastAttemptAt, @LastErrorCode, @LastError, @LastTrackedAt, @Notes);
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipments] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipment] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipment]
    @ID UNIQUEIDENTIFIER,
    @OrderHeaderID UNIQUEIDENTIFIER = NULL,
    @ShippingProviderAccountID UNIQUEIDENTIFIER = NULL,
    @CarrierCode_Clear BIT = 0,
    @CarrierCode NVARCHAR(40) = NULL,
    @PackageSequence INT = NULL,
    @ServiceLevel_Clear BIT = 0,
    @ServiceLevel NVARCHAR(60) = NULL,
    @Status NVARCHAR(20) = NULL,
    @IdempotencyKey NVARCHAR(100) = NULL,
    @LabelAttempt INT = NULL,
    @TrackingNumber_Clear BIT = 0,
    @TrackingNumber NVARCHAR(60) = NULL,
    @MasterTrackingNumber_Clear BIT = 0,
    @MasterTrackingNumber NVARCHAR(60) = NULL,
    @CarrierShipmentRef_Clear BIT = 0,
    @CarrierShipmentRef NVARCHAR(100) = NULL,
    @LabelFormat_Clear BIT = 0,
    @LabelFormat NVARCHAR(10) = NULL,
    @LabelURL_Clear BIT = 0,
    @LabelURL NVARCHAR(1000) = NULL,
    @LabelFileID_Clear BIT = 0,
    @LabelFileID UNIQUEIDENTIFIER = NULL,
    @PackingSlipFileID_Clear BIT = 0,
    @PackingSlipFileID UNIQUEIDENTIFIER = NULL,
    @WeightValue_Clear BIT = 0,
    @WeightValue DECIMAL(10,3) = NULL,
    @WeightUnit_Clear BIT = 0,
    @WeightUnit NVARCHAR(4) = NULL,
    @DimensionsJSON_Clear BIT = 0,
    @DimensionsJSON NVARCHAR(MAX) = NULL,
    @CarrierChargeAmount_Clear BIT = 0,
    @CarrierChargeAmount DECIMAL(18,2) = NULL,
    @ShipToAddressID_Clear BIT = 0,
    @ShipToAddressID UNIQUEIDENTIFIER = NULL,
    @ShipToAddressSnapshot NVARCHAR(MAX) = NULL,
    @ShipToPersonID_Clear BIT = 0,
    @ShipToPersonID UNIQUEIDENTIFIER = NULL,
    @ShipToOrganizationID_Clear BIT = 0,
    @ShipToOrganizationID UNIQUEIDENTIFIER = NULL,
    @LabelCreatedAt_Clear BIT = 0,
    @LabelCreatedAt DATETIMEOFFSET = NULL,
    @CarrierAcceptedAt_Clear BIT = 0,
    @CarrierAcceptedAt DATETIMEOFFSET = NULL,
    @ShippedAt_Clear BIT = 0,
    @ShippedAt DATETIMEOFFSET = NULL,
    @EstimatedDeliveryAt_Clear BIT = 0,
    @EstimatedDeliveryAt DATETIMEOFFSET = NULL,
    @DeliveredAt_Clear BIT = 0,
    @DeliveredAt DATETIMEOFFSET = NULL,
    @SignedBy_Clear BIT = 0,
    @SignedBy NVARCHAR(200) = NULL,
    @CancelledAt_Clear BIT = 0,
    @CancelledAt DATETIMEOFFSET = NULL,
    @CancelReason_Clear BIT = 0,
    @CancelReason NVARCHAR(500) = NULL,
    @Attempts INT = NULL,
    @NextAttemptAt_Clear BIT = 0,
    @NextAttemptAt DATETIMEOFFSET = NULL,
    @LeaseUntil_Clear BIT = 0,
    @LeaseUntil DATETIMEOFFSET = NULL,
    @LastAttemptAt_Clear BIT = 0,
    @LastAttemptAt DATETIMEOFFSET = NULL,
    @LastErrorCode_Clear BIT = 0,
    @LastErrorCode NVARCHAR(60) = NULL,
    @LastError_Clear BIT = 0,
    @LastError NVARCHAR(2000) = NULL,
    @LastTrackedAt_Clear BIT = 0,
    @LastTrackedAt DATETIMEOFFSET = NULL,
    @Notes_Clear BIT = 0,
    @Notes NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[OrderShipment] SET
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
        [Notes] = CASE WHEN @Notes_Clear = 1 THEN NULL ELSE ISNULL(@Notes, [Notes]) END
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipments] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipment] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipment] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[OrderShipment] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipment] TO [cdp_Developer], [cdp_Integration];
GO

/* SQL generated to create new entity MJ_BizApps_Orders: Order Shipment Lines */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('02dc91ac-f8ff-4c02-8cc9-4f782837accb', 'MJ_BizApps_Orders: Order Shipment Lines', 'Order Shipment Lines', 'Maps quantities of an OrderLine into a specific physical OrderShipment box, supporting multi-box and partial-line fulfillment.', NULL, 'OrderShipmentLine', 'vwOrderShipmentLines', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '02dc91ac-f8ff-4c02-8cc9-4f782837accb', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('02dc91ac-f8ff-4c02-8cc9-4f782837accb', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('02dc91ac-f8ff-4c02-8cc9-4f782837accb', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('02dc91ac-f8ff-4c02-8cc9-4f782837accb', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[OrderShipmentLine] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_OrderShipmentLine___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[OrderShipmentLine] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_OrderShipmentLine___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '67c3e1fc-b8c6-48ca-8842-79cda028e9c4' OR (EntityID = '02dc91ac-f8ff-4c02-8cc9-4f782837accb' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('67c3e1fc-b8c6-48ca-8842-79cda028e9c4','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'ID','ID','Unique identifier for the shipment line.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '39ea6487-6cec-4054-8cec-799106983242' OR (EntityID = '02dc91ac-f8ff-4c02-8cc9-4f782837accb' AND Name = 'OrderShipmentID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('39ea6487-6cec-4054-8cec-799106983242','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'OrderShipmentID','Order Shipment ID','Parent physical package.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'40557c86-4cef-4635-8dd1-ece9b9da36c3','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c201c06a-797b-4c0b-8a12-007577934bba' OR (EntityID = '02dc91ac-f8ff-4c02-8cc9-4f782837accb' AND Name = 'OrderLineID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('c201c06a-797b-4c0b-8a12-007577934bba','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'OrderLineID','Order Line ID','Fulfillable order line packed in this box.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'66D82C24-9C9F-4CD6-B019-53C20274AB00','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '283a2f33-28a9-4aa1-8dd5-5444fa3e488c' OR (EntityID = '02dc91ac-f8ff-4c02-8cc9-4f782837accb' AND Name = 'Quantity')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('283a2f33-28a9-4aa1-8dd5-5444fa3e488c','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'Quantity','Quantity','Quantity of the order line packed in this shipment box (> 0).','decimal',9,18,4,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'de8caf09-298c-4e84-8a70-fe52a5ec5e30' OR (EntityID = '02dc91ac-f8ff-4c02-8cc9-4f782837accb' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('de8caf09-298c-4e84-8a70-fe52a5ec5e30','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3b18ce6b-5017-40a3-87ce-9e7656162c94' OR (EntityID = '02dc91ac-f8ff-4c02-8cc9-4f782837accb' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3b18ce6b-5017-40a3-87ce-9e7656162c94','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3940dda9-1929-4650-8a13-ef22adceed5d' OR (EntityID = '02dc91ac-f8ff-4c02-8cc9-4f782837accb' AND Name = 'OrderShipment')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3940dda9-1929-4650-8a13-ef22adceed5d','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'OrderShipment','Order Shipment',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'da259d31-6386-4808-88b6-4cce27f0c2c0' OR (EntityID = '02dc91ac-f8ff-4c02-8cc9-4f782837accb' AND Name = 'OrderLine')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('da259d31-6386-4808-88b6-4cce27f0c2c0','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'OrderLine','Order Line',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwOrderShipmentLines] AS
SELECT
    o.*,
    mjBizAppsOrdersOrderShipment_OrderShipmentID.[TrackingNumber] AS [OrderShipment],
    mjBizAppsOrdersOrderLine_OrderLineID.[Description] AS [OrderLine]
FROM [${flyway:defaultSchema}].[OrderShipmentLine] AS o
INNER JOIN [${flyway:defaultSchema}].[OrderShipment] AS mjBizAppsOrdersOrderShipment_OrderShipmentID ON [o].[OrderShipmentID] = mjBizAppsOrdersOrderShipment_OrderShipmentID.[ID]
INNER JOIN [${flyway:defaultSchema}].[OrderLine] AS mjBizAppsOrdersOrderLine_OrderLineID ON [o].[OrderLineID] = mjBizAppsOrdersOrderLine_OrderLineID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentLines] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateOrderShipmentLine] ON [${flyway:defaultSchema}].[OrderShipmentLine] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[OrderShipmentLine] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[OrderShipmentLine] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipmentLine]
    @ID UNIQUEIDENTIFIER = NULL,
    @OrderShipmentID UNIQUEIDENTIFIER,
    @OrderLineID UNIQUEIDENTIFIER,
    @Quantity DECIMAL(18,4)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[OrderShipmentLine] ([ID], [OrderShipmentID], [OrderLineID], [Quantity])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @OrderShipmentID, @OrderLineID, @Quantity);
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipmentLines] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentLine] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipmentLine]
    @ID UNIQUEIDENTIFIER,
    @OrderShipmentID UNIQUEIDENTIFIER = NULL,
    @OrderLineID UNIQUEIDENTIFIER = NULL,
    @Quantity DECIMAL(18,4) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[OrderShipmentLine] SET
        [OrderShipmentID] = ISNULL(@OrderShipmentID, [OrderShipmentID]),
        [OrderLineID] = ISNULL(@OrderLineID, [OrderLineID]),
        [Quantity] = ISNULL(@Quantity, [Quantity])
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipmentLines] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentLine] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipmentLine] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[OrderShipmentLine] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentLine] TO [cdp_Developer], [cdp_Integration];
GO

/* SQL generated to create new entity MJ_BizApps_Orders: Shipment Event Types */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('76c86153-0719-47bf-8257-5030f0a599c4', 'MJ_BizApps_Orders: Shipment Event Types', 'Shipment Event Types', 'Carrier-neutral canonical tracking milestone catalog controlling monotonic status transitions, carrier-possession fulfillment trigger, and outbound event emission.', NULL, 'ShipmentEventType', 'vwShipmentEventTypes', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '76c86153-0719-47bf-8257-5030f0a599c4', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('76c86153-0719-47bf-8257-5030f0a599c4', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('76c86153-0719-47bf-8257-5030f0a599c4', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('76c86153-0719-47bf-8257-5030f0a599c4', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[ShipmentEventType] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_ShipmentEventType___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[ShipmentEventType] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_ShipmentEventType___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9399f397-b9e2-47c5-8c1a-6b330cc6eb4f' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('9399f397-b9e2-47c5-8c1a-6b330cc6eb4f','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'ID','ID','Unique identifier for the shipment event type.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7cd91f1c-fbc0-4780-8a6b-bf29b41eeed8' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'Code')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7cd91f1c-fbc0-4780-8a6b-bf29b41eeed8','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'Code','Code','Canonical code: LabelCreated, DroppedOff, InTransit, OutForDelivery, Delivered, Exception, Cancelled, Returned.','nvarchar',80,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2b8dccff-d93c-4837-8547-7be5eee255a8' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'Name')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2b8dccff-d93c-4837-8547-7be5eee255a8','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'Name','Name','Human-readable event type name.','nvarchar',200,0,0,0,NULL,0,1,0,0,NULL,NULL,1,1,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '0134d6fc-b464-4743-895d-77b447393552' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'Description')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('0134d6fc-b464-4743-895d-77b447393552','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'Description','Description','Description of when this canonical event applies.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '4583cd6a-0e92-4fea-8d79-daf8e6fa266d' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'Sequence')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('4583cd6a-0e92-4fea-8d79-daf8e6fa266d','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'Sequence','Sequence','Monotonic progress sequence; shipment status does not regress to an earlier sequence.','int',4,10,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '5f675cc0-a55e-481b-8a2b-ba8d2729c43e' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'ResultingStatus')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('5f675cc0-a55e-481b-8a2b-ba8d2729c43e','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'ResultingStatus','Resulting Status','OrderShipment.Status this event advances the shipment to.','nvarchar',40,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('cae5c7b6-78cc-46f8-8faa-409d3b5409b1','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',1,'LabelCreated','LabelCreated',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('055b5b30-aa3a-4637-8547-f93222176bfe','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',2,'InTransit','InTransit',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('e88675ae-6fd3-4c5f-872c-032713de956b','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',3,'OutForDelivery','OutForDelivery',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('0961a149-d3fc-49b1-8720-b003e35a91a5','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',4,'Delivered','Delivered',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('6837402a-bff9-45a9-8606-87c179af3dce','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',5,'Exception','Exception',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('bce4f1d7-d6e6-4fc6-8eed-bbfd3439194b','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',6,'Cancelled','Cancelled',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('5e1cf689-e3be-45d4-8977-b7738abe2872','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',7,'Returned','Returned',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f7927740-117a-4af3-828e-160c127d94a0' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'IsCarrierPossession')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f7927740-117a-4af3-828e-160c127d94a0','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'IsCarrierPossession','Is Carrier Possession','True when this event proves the carrier has physical possession (triggers Orders.FulfillOrderLines).','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'd4aa5d0a-0302-4d6e-8937-5efc975cd29a' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'IsTerminal')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('d4aa5d0a-0302-4d6e-8937-5efc975cd29a','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'IsTerminal','Is Terminal','True for terminal statuses (Delivered, Cancelled, Returned).','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '44d31a8e-9ac8-4353-89d5-97b611d88fec' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'IsException')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('44d31a8e-9ac8-4353-89d5-97b611d88fec','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'IsException','Is Exception','True for exception or return events.','bit',1,1,0,0,'(0)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b916861a-a84e-4c39-8547-cff59aad19bf' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'RaisesOutboundEvent')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('b916861a-a84e-4c39-8547-cff59aad19bf','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'RaisesOutboundEvent','Raises Outbound Event','True when this event emits a ShipmentStatusChanged OutboundEvent.','bit',1,1,0,0,'(1)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'b10b355e-e50f-48cd-8dc6-8ca9be472b12' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = 'IsActive')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('b10b355e-e50f-48cd-8dc6-8ca9be472b12','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'IsActive','Is Active','True when this event type is active.','bit',1,1,0,0,'(1)',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '395f4c72-a59e-4dba-87ca-497434883210' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('395f4c72-a59e-4dba-87ca-497434883210','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7ae01f6f-c17b-410e-8363-1e456606231c' OR (EntityID = '76c86153-0719-47bf-8257-5030f0a599c4' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7ae01f6f-c17b-410e-8363-1e456606231c','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '76c86153-0719-47bf-8257-5030f0a599c4'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwShipmentEventTypes] AS
SELECT
    s.*
FROM [${flyway:defaultSchema}].[ShipmentEventType] AS s;
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwShipmentEventTypes] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateShipmentEventType] ON [${flyway:defaultSchema}].[ShipmentEventType] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[ShipmentEventType] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[ShipmentEventType] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateShipmentEventType]
    @ID UNIQUEIDENTIFIER = NULL,
    @Code NVARCHAR(40),
    @Name NVARCHAR(100),
    @Description_Clear BIT = 0,
    @Description NVARCHAR(MAX) = NULL,
    @Sequence INT,
    @ResultingStatus NVARCHAR(20),
    @IsCarrierPossession_Clear BIT = 0,
    @IsCarrierPossession BIT = NULL,
    @IsTerminal_Clear BIT = 0,
    @IsTerminal BIT = NULL,
    @IsException_Clear BIT = 0,
    @IsException BIT = NULL,
    @RaisesOutboundEvent_Clear BIT = 0,
    @RaisesOutboundEvent BIT = NULL,
    @IsActive_Clear BIT = 0,
    @IsActive BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[ShipmentEventType] ([ID], [Code], [Name], [Description], [Sequence], [ResultingStatus], [IsCarrierPossession], [IsTerminal], [IsException], [RaisesOutboundEvent], [IsActive])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @Code, @Name, @Description, @Sequence, @ResultingStatus, COALESCE(@IsCarrierPossession, (0)), COALESCE(@IsTerminal, (0)), COALESCE(@IsException, (0)), COALESCE(@RaisesOutboundEvent, (1)), COALESCE(@IsActive, (1)));
    SELECT * FROM [${flyway:defaultSchema}].[vwShipmentEventTypes] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateShipmentEventType] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateShipmentEventType]
    @ID UNIQUEIDENTIFIER,
    @Code NVARCHAR(40) = NULL,
    @Name NVARCHAR(100) = NULL,
    @Description_Clear BIT = 0,
    @Description NVARCHAR(MAX) = NULL,
    @Sequence INT = NULL,
    @ResultingStatus NVARCHAR(20) = NULL,
    @IsCarrierPossession BIT = NULL,
    @IsTerminal BIT = NULL,
    @IsException BIT = NULL,
    @RaisesOutboundEvent BIT = NULL,
    @IsActive BIT = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[ShipmentEventType] SET
        [Code] = ISNULL(@Code, [Code]),
        [Name] = ISNULL(@Name, [Name]),
        [Description] = CASE WHEN @Description_Clear = 1 THEN NULL ELSE ISNULL(@Description, [Description]) END,
        [Sequence] = ISNULL(@Sequence, [Sequence]),
        [ResultingStatus] = ISNULL(@ResultingStatus, [ResultingStatus]),
        [IsCarrierPossession] = ISNULL(@IsCarrierPossession, [IsCarrierPossession]),
        [IsTerminal] = ISNULL(@IsTerminal, [IsTerminal]),
        [IsException] = ISNULL(@IsException, [IsException]),
        [RaisesOutboundEvent] = ISNULL(@RaisesOutboundEvent, [RaisesOutboundEvent]),
        [IsActive] = ISNULL(@IsActive, [IsActive])
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwShipmentEventTypes] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateShipmentEventType] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteShipmentEventType] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[ShipmentEventType] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteShipmentEventType] TO [cdp_Developer], [cdp_Integration];
GO

/* SQL generated to create new entity MJ_BizApps_Orders: Order Shipment Events */
INSERT INTO [${mjSchema}].[Entity] ([ID], [Name], [DisplayName], [Description], [NameSuffix], [BaseTable], [BaseView], [SchemaName], [IncludeInAPI], [AllowUserSearchAPI], [AllowCaching], [TrackRecordChanges], [AuditRecordAccess], [AuditViewRuns], [AllowAllRowsAPI], [AllowCreateAPI], [AllowUpdateAPI], [AllowDeleteAPI], [UserViewMaxRows], [__mj_CreatedAt], [__mj_UpdatedAt])
VALUES ('e1d837af-1af3-4db6-8fb4-a150d98dc72f', 'MJ_BizApps_Orders: Order Shipment Events', 'Order Shipment Events', 'Deduplicated carrier tracking events ingested from webhooks, polling, manual entry, or system actions.', NULL, 'OrderShipmentEvent', 'vwOrderShipmentEvents', '${flyway:defaultSchema}', 1, 1, 0, 1, 0, 0, 0, 1, 1, 1, 1000, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[ApplicationEntity] ([ApplicationID], [EntityID], [Sequence], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'e1d837af-1af3-4db6-8fb4-a150d98dc72f', (SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[ApplicationEntity] WHERE [ApplicationID] = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('e1d837af-1af3-4db6-8fb4-a150d98dc72f', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 0, 0, 0, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('e1d837af-1af3-4db6-8fb4-a150d98dc72f', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityPermission] ([EntityID], [RoleID], [CanRead], [CanCreate], [CanUpdate], [CanDelete], [__mj_CreatedAt], [__mj_UpdatedAt]) VALUES ('e1d837af-1af3-4db6-8fb4-a150d98dc72f', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', 1, 1, 1, 1, GETUTCDATE(), GETUTCDATE());
GO
ALTER TABLE [${flyway:defaultSchema}].[OrderShipmentEvent] ADD [__mj_CreatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_OrderShipmentEvent___mj_CreatedAt] DEFAULT GETUTCDATE();
GO
ALTER TABLE [${flyway:defaultSchema}].[OrderShipmentEvent] ADD [__mj_UpdatedAt] DATETIMEOFFSET NOT NULL CONSTRAINT [DF___mj_BizAppsOrders_OrderShipmentEvent___mj_UpdatedAt] DEFAULT GETUTCDATE();
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f60d702e-28c2-492b-83fa-46aa5e95704f' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'ID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f60d702e-28c2-492b-83fa-46aa5e95704f','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'ID','ID','Unique identifier for the shipment event.','uniqueidentifier',16,0,0,0,'(newsequentialid())',0,0,0,0,NULL,NULL,0,0,0,0,1,1,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '9e2d437f-f4f3-41d2-8866-e846b237ccf9' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'OrderShipmentID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('9e2d437f-f4f3-41d2-8866-e846b237ccf9','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'OrderShipmentID','Order Shipment ID','Shipment this tracking event belongs to.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'40557c86-4cef-4635-8dd1-ece9b9da36c3','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '4d3aa77e-4096-493d-8473-4fd501df75a1' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'ShipmentEventTypeID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('4d3aa77e-4096-493d-8473-4fd501df75a1','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'ShipmentEventTypeID','Shipment Event Type ID','Canonical shipment event type.','uniqueidentifier',16,0,0,0,NULL,0,1,0,0,'76c86153-0719-47bf-8257-5030f0a599c4','ID',0,0,1,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'f22bffd3-3f60-4ffd-85aa-1b6615ced15f' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'EventAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('f22bffd3-3f60-4ffd-85aa-1b6615ced15f','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'EventAt','Event At','Carrier timestamp of the scan/event.','datetimeoffset',10,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '62d9d17f-ef27-4974-8401-c76a2c6425f4' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'ReceivedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('62d9d17f-ef27-4974-8401-c76a2c6425f4','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'ReceivedAt','Received At','Timestamp when Orders ingested this event.','datetimeoffset',10,0,0,0,'(sysdatetimeoffset())',0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '7d5af92a-7775-4671-8119-f953777e4080' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'Source')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('7d5af92a-7775-4671-8119-f953777e4080','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'Source','Source','How the event arrived: Webhook, Poll, Manual, or System.','nvarchar',40,0,0,0,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','List',GETUTCDATE(),GETUTCDATE());
END;
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('ab75c2b1-c57f-4998-8f23-295ac69c8ad2','7d5af92a-7775-4671-8119-f953777e4080',1,'Webhook','Webhook',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('47cf2fb5-3d4a-4f05-8e73-070f83bd08d3','7d5af92a-7775-4671-8119-f953777e4080',2,'Poll','Poll',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('b8b31d0a-1f42-48cf-8ad6-df912ee97669','7d5af92a-7775-4671-8119-f953777e4080',3,'Manual','Manual',GETUTCDATE(),GETUTCDATE());
GO
INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt]) VALUES ('21500835-548e-4509-8507-77352adcfcfb','7d5af92a-7775-4671-8119-f953777e4080',4,'System','System',GETUTCDATE(),GETUTCDATE());
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2a46a94b-d30b-4c60-802e-9c3eee96f3c9' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'CarrierEventKey')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2a46a94b-d30b-4c60-802e-9c3eee96f3c9','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'CarrierEventKey','Carrier Event Key','Deterministic deduplication key unique per OrderShipmentID.','nvarchar',400,0,0,0,NULL,0,1,0,0,NULL,NULL,1,1,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '2eb16ca8-1b11-463c-87fb-809c60457456' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'CarrierEventCode')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('2eb16ca8-1b11-463c-87fb-809c60457456','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'CarrierEventCode','Carrier Event Code','Raw carrier event code (e.g., FedEx PU, OD, DL, DE).','nvarchar',120,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'cac6deef-d0e5-4cc7-898f-23e68ed4c2a5' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'CarrierDescription')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('cac6deef-d0e5-4cc7-898f-23e68ed4c2a5','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'CarrierDescription','Carrier Description','Carrier human-readable scan description.','nvarchar',1000,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,1,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '089d8f1c-eebd-49d0-8fe2-00ed00067b21' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'LocationCity')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('089d8f1c-eebd-49d0-8fe2-00ed00067b21','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'LocationCity','Location City','Scan location city.','nvarchar',200,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '05e12a22-d664-49c7-8eec-a9b65dec6cc0' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'LocationStateProvince')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('05e12a22-d664-49c7-8eec-a9b65dec6cc0','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'LocationStateProvince','Location State / Province','Scan location state or province.','nvarchar',200,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '60440e7c-d229-405c-843e-487089f278e4' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'LocationPostalCode')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('60440e7c-d229-405c-843e-487089f278e4','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'LocationPostalCode','Location Postal Code','Scan location postal code.','nvarchar',40,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '210d6b95-be20-4137-87aa-2419610f76d1' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'LocationCountry')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('210d6b95-be20-4137-87aa-2419610f76d1','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'LocationCountry','Location Country','ISO-2 country code of scan location.','nvarchar',4,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '3576a8f0-7502-44ef-8c77-e6a0d0b563ef' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'SignedBy')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('3576a8f0-7502-44ef-8c77-e6a0d0b563ef','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'SignedBy','Signed By','Recipient signature name on delivery scan.','nvarchar',400,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8f1041fb-66e2-4859-834e-72aa1a86f4e5' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'RawPayloadJSON')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('8f1041fb-66e2-4859-834e-72aa1a86f4e5','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'RawPayloadJSON','Raw Payload JSON','Verbatim secret-free carrier event JSON payload.','nvarchar',-1,0,0,1,NULL,0,1,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '1003b1c1-3675-49cb-8e93-50e07386d118' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'RecordedByUserID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('1003b1c1-3675-49cb-8e93-50e07386d118','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'RecordedByUserID','Recorded By User ID','User who recorded a Manual event.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '50c0b37c-9ec9-4ad0-89c5-097d9d661c1c' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = '__mj_CreatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('50c0b37c-9ec9-4ad0-89c5-097d9d661c1c','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'fb882efc-e699-42f2-8be9-226be9c7feaa' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = '__mj_UpdatedAt')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('fb882efc-e699-42f2-8be9-226be9c7feaa','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,0,'(getutcdate())',0,0,0,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8c317815-3da0-4c41-8465-e50de9dcc58b' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'OrderShipment')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('8c317815-3da0-4c41-8465-e50de9dcc58b','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'OrderShipment','Order Shipment',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = 'c0dd0ede-f34d-418e-8ce7-a140c6265727' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'ShipmentEventType')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('c0dd0ede-f34d-418e-8ce7-a140c6265727','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'ShipmentEventType','Shipment Event Type',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '434598bb-6fd3-4c3b-8148-c68e8696b4b1' OR (EntityID = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f' AND Name = 'RecordedByUser')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('434598bb-6fd3-4c3b-8148-c68e8696b4b1','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'RecordedByUser','Recorded By User',NULL,'nvarchar',400,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwOrderShipmentEvents] AS
SELECT
    o.*,
    mjBizAppsOrdersOrderShipment_OrderShipmentID.[TrackingNumber] AS [OrderShipment],
    mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID.[Name] AS [ShipmentEventType],
    MJUser_RecordedByUserID.[Name] AS [RecordedByUser]
FROM [${flyway:defaultSchema}].[OrderShipmentEvent] AS o
INNER JOIN [${flyway:defaultSchema}].[OrderShipment] AS mjBizAppsOrdersOrderShipment_OrderShipmentID ON [o].[OrderShipmentID] = mjBizAppsOrdersOrderShipment_OrderShipmentID.[ID]
INNER JOIN [${flyway:defaultSchema}].[ShipmentEventType] AS mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID ON [o].[ShipmentEventTypeID] = mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID.[ID]
LEFT OUTER JOIN [${mjSchema}].[User] AS MJUser_RecordedByUserID ON [o].[RecordedByUserID] = MJUser_RecordedByUserID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwOrderShipmentEvents] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER TRIGGER [${flyway:defaultSchema}].[trgUpdateOrderShipmentEvent] ON [${flyway:defaultSchema}].[OrderShipmentEvent] AFTER UPDATE AS BEGIN SET NOCOUNT ON; UPDATE [${flyway:defaultSchema}].[OrderShipmentEvent] SET [__mj_UpdatedAt] = GETUTCDATE() FROM [${flyway:defaultSchema}].[OrderShipmentEvent] AS t INNER JOIN inserted AS i ON t.[ID] = i.[ID]; END;
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateOrderShipmentEvent]
    @ID UNIQUEIDENTIFIER = NULL,
    @OrderShipmentID UNIQUEIDENTIFIER,
    @ShipmentEventTypeID UNIQUEIDENTIFIER,
    @EventAt DATETIMEOFFSET,
    @ReceivedAt_Clear BIT = 0,
    @ReceivedAt DATETIMEOFFSET = NULL,
    @Source NVARCHAR(20),
    @CarrierEventKey NVARCHAR(200),
    @CarrierEventCode_Clear BIT = 0,
    @CarrierEventCode NVARCHAR(60) = NULL,
    @CarrierDescription_Clear BIT = 0,
    @CarrierDescription NVARCHAR(500) = NULL,
    @LocationCity_Clear BIT = 0,
    @LocationCity NVARCHAR(100) = NULL,
    @LocationStateProvince_Clear BIT = 0,
    @LocationStateProvince NVARCHAR(100) = NULL,
    @LocationPostalCode_Clear BIT = 0,
    @LocationPostalCode NVARCHAR(20) = NULL,
    @LocationCountry_Clear BIT = 0,
    @LocationCountry NVARCHAR(2) = NULL,
    @SignedBy_Clear BIT = 0,
    @SignedBy NVARCHAR(200) = NULL,
    @RawPayloadJSON_Clear BIT = 0,
    @RawPayloadJSON NVARCHAR(MAX) = NULL,
    @RecordedByUserID_Clear BIT = 0,
    @RecordedByUserID UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[OrderShipmentEvent] ([ID], [OrderShipmentID], [ShipmentEventTypeID], [EventAt], [ReceivedAt], [Source], [CarrierEventKey], [CarrierEventCode], [CarrierDescription], [LocationCity], [LocationStateProvince], [LocationPostalCode], [LocationCountry], [SignedBy], [RawPayloadJSON], [RecordedByUserID])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @OrderShipmentID, @ShipmentEventTypeID, @EventAt, COALESCE(@ReceivedAt, (sysdatetimeoffset())), @Source, @CarrierEventKey, @CarrierEventCode, @CarrierDescription, @LocationCity, @LocationStateProvince, @LocationPostalCode, @LocationCountry, @SignedBy, @RawPayloadJSON, @RecordedByUserID);
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipmentEvents] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent]
    @ID UNIQUEIDENTIFIER,
    @OrderShipmentID UNIQUEIDENTIFIER = NULL,
    @ShipmentEventTypeID UNIQUEIDENTIFIER = NULL,
    @EventAt DATETIMEOFFSET = NULL,
    @ReceivedAt DATETIMEOFFSET = NULL,
    @Source NVARCHAR(20) = NULL,
    @CarrierEventKey NVARCHAR(200) = NULL,
    @CarrierEventCode_Clear BIT = 0,
    @CarrierEventCode NVARCHAR(60) = NULL,
    @CarrierDescription_Clear BIT = 0,
    @CarrierDescription NVARCHAR(500) = NULL,
    @LocationCity_Clear BIT = 0,
    @LocationCity NVARCHAR(100) = NULL,
    @LocationStateProvince_Clear BIT = 0,
    @LocationStateProvince NVARCHAR(100) = NULL,
    @LocationPostalCode_Clear BIT = 0,
    @LocationPostalCode NVARCHAR(20) = NULL,
    @LocationCountry_Clear BIT = 0,
    @LocationCountry NVARCHAR(2) = NULL,
    @SignedBy_Clear BIT = 0,
    @SignedBy NVARCHAR(200) = NULL,
    @RawPayloadJSON_Clear BIT = 0,
    @RawPayloadJSON NVARCHAR(MAX) = NULL,
    @RecordedByUserID_Clear BIT = 0,
    @RecordedByUserID UNIQUEIDENTIFIER = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[OrderShipmentEvent] SET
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
        [RecordedByUserID] = CASE WHEN @RecordedByUserID_Clear = 1 THEN NULL ELSE ISNULL(@RecordedByUserID, [RecordedByUserID]) END
    WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwOrderShipmentEvents] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent] @ID UNIQUEIDENTIFIER AS BEGIN SET NOCOUNT ON; DELETE FROM [${flyway:defaultSchema}].[OrderShipmentEvent] WHERE [ID] = @ID; SELECT @ID AS [ID]; END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spDeleteOrderShipmentEvent] TO [cdp_Developer], [cdp_Integration];
GO

/* CodeGen delta for MJ_BizApps_Orders: Outbound Events */
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '8eb64802-0045-4bf6-8c01-e5e35db1d2b9' OR (EntityID = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND Name = 'OrderShipmentID')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('8eb64802-0045-4bf6-8c01-e5e35db1d2b9','154DCE03-C019-43B0-B293-1E6D93E303A2',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '154DCE03-C019-43B0-B293-1E6D93E303A2'),'OrderShipmentID','Order Shipment ID','The shipment a ShipmentStatusChanged event is about. NULL for OrderConfirmed and GrantStatusChanged.','uniqueidentifier',16,0,0,1,NULL,0,1,0,0,'40557c86-4cef-4635-8dd1-ece9b9da36c3','ID',0,0,1,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityField] WHERE ID = '43caeb61-9fe5-455d-854d-680b4290bcef' OR (EntityID = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND Name = 'OrderShipment')) BEGIN
  INSERT INTO [${mjSchema}].[EntityField] ([ID],[EntityID],[Sequence],[Name],[DisplayName],[Description],[Type],[Length],[Precision],[Scale],[AllowsNull],[DefaultValue],[AutoIncrement],[AllowUpdateAPI],[IsVirtual],[IsComputed],[RelatedEntityID],[RelatedEntityFieldName],[IsNameField],[IncludeInUserSearchAPI],[IncludeRelatedEntityNameFieldInBaseView],[DefaultInView],[IsPrimaryKey],[IsUnique],[RelatedEntityDisplayType],[ValueListType],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('43caeb61-9fe5-455d-854d-680b4290bcef','154DCE03-C019-43B0-B293-1E6D93E303A2',(SELECT COALESCE(MAX([Sequence]),0)+1 FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '154DCE03-C019-43B0-B293-1E6D93E303A2'),'OrderShipment','Order Shipment',NULL,'nvarchar',120,0,0,1,NULL,0,0,1,0,NULL,NULL,0,0,0,0,0,0,'Search','None',GETUTCDATE(),GETUTCDATE());
END;
GO
DECLARE @OutboundEventTypeFieldID UNIQUEIDENTIFIER = (SELECT [ID] FROM [${mjSchema}].[EntityField] WHERE [EntityID] = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND [Name] = 'EventType');
IF @OutboundEventTypeFieldID IS NOT NULL AND NOT EXISTS (SELECT 1 FROM [${mjSchema}].[EntityFieldValue] WHERE [EntityFieldID] = @OutboundEventTypeFieldID AND [Value] = 'ShipmentStatusChanged') BEGIN
  INSERT INTO [${mjSchema}].[EntityFieldValue] ([ID],[EntityFieldID],[Sequence],[Value],[Code],[__mj_CreatedAt],[__mj_UpdatedAt])
  VALUES ('296d0888-ac0f-4aa4-87e1-9b6e47ceef91', @OutboundEventTypeFieldID, 3, 'ShipmentStatusChanged', 'ShipmentStatusChanged', GETUTCDATE(), GETUTCDATE());
END;
GO
CREATE OR ALTER VIEW [${flyway:defaultSchema}].[vwOutboundEvents] AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID.[OrderNumber] AS [OrderHeader],
    mjBizAppsOrdersOrderShipment_OrderShipmentID.[TrackingNumber] AS [OrderShipment]
FROM [${flyway:defaultSchema}].[OutboundEvent] AS o
LEFT OUTER JOIN [${flyway:defaultSchema}].[OrderHeader] AS mjBizAppsOrdersOrderHeader_OrderHeaderID ON [o].[OrderHeaderID] = mjBizAppsOrdersOrderHeader_OrderHeaderID.[ID]
LEFT OUTER JOIN [${flyway:defaultSchema}].[OrderShipment] AS mjBizAppsOrdersOrderShipment_OrderShipmentID ON [o].[OrderShipmentID] = mjBizAppsOrdersOrderShipment_OrderShipmentID.[ID];
GO
GRANT SELECT ON [${flyway:defaultSchema}].[vwOutboundEvents] TO [cdp_UI], [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spCreateOutboundEvent]
    @ID UNIQUEIDENTIFIER = NULL,
    @EventType NVARCHAR(40),
    @OrderHeaderID_Clear BIT = 0,
    @OrderHeaderID UNIQUEIDENTIFIER = NULL,
    @EntitlementGrantID_Clear BIT = 0,
    @EntitlementGrantID UNIQUEIDENTIFIER = NULL,
    @OrderShipmentID_Clear BIT = 0,
    @OrderShipmentID UNIQUEIDENTIFIER = NULL,
    @PayloadJSON NVARCHAR(MAX),
    @OccurredAt_Clear BIT = 0,
    @OccurredAt DATETIMEOFFSET = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @InsertedRow TABLE ([ID] UNIQUEIDENTIFIER);
    INSERT INTO [${flyway:defaultSchema}].[OutboundEvent] ([ID],[EventType],[OrderHeaderID],[EntitlementGrantID],[OrderShipmentID],[PayloadJSON],[OccurredAt])
    OUTPUT INSERTED.[ID] INTO @InsertedRow
    VALUES (COALESCE(@ID, NEWID()), @EventType, @OrderHeaderID, @EntitlementGrantID, @OrderShipmentID, @PayloadJSON, COALESCE(@OccurredAt, SYSDATETIMEOFFSET()));
    SELECT * FROM [${flyway:defaultSchema}].[vwOutboundEvents] WHERE [ID] = (SELECT [ID] FROM @InsertedRow);
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spCreateOutboundEvent] TO [cdp_Developer], [cdp_Integration];
GO
CREATE OR ALTER PROCEDURE [${flyway:defaultSchema}].[spUpdateOutboundEvent]
    @ID UNIQUEIDENTIFIER,
    @EventType NVARCHAR(40) = NULL,
    @OrderHeaderID_Clear BIT = 0,
    @OrderHeaderID UNIQUEIDENTIFIER = NULL,
    @EntitlementGrantID_Clear BIT = 0,
    @EntitlementGrantID UNIQUEIDENTIFIER = NULL,
    @OrderShipmentID_Clear BIT = 0,
    @OrderShipmentID UNIQUEIDENTIFIER = NULL,
    @PayloadJSON NVARCHAR(MAX) = NULL,
    @OccurredAt DATETIMEOFFSET = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE [${flyway:defaultSchema}].[OutboundEvent]
       SET [EventType] = ISNULL(@EventType, [EventType]),
           [OrderHeaderID] = CASE WHEN @OrderHeaderID_Clear = 1 THEN NULL ELSE ISNULL(@OrderHeaderID, [OrderHeaderID]) END,
           [EntitlementGrantID] = CASE WHEN @EntitlementGrantID_Clear = 1 THEN NULL ELSE ISNULL(@EntitlementGrantID, [EntitlementGrantID]) END,
           [OrderShipmentID] = CASE WHEN @OrderShipmentID_Clear = 1 THEN NULL ELSE ISNULL(@OrderShipmentID, [OrderShipmentID]) END,
           [PayloadJSON] = ISNULL(@PayloadJSON, [PayloadJSON]),
           [OccurredAt] = ISNULL(@OccurredAt, [OccurredAt])
     WHERE [ID] = @ID;
    SELECT * FROM [${flyway:defaultSchema}].[vwOutboundEvents] WHERE [ID] = @ID;
END;
GO
GRANT EXECUTE ON [${flyway:defaultSchema}].[spUpdateOutboundEvent] TO [cdp_Developer], [cdp_Integration];
GO
