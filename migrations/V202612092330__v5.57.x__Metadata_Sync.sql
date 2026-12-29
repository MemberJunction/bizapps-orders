-- =============================================================================================
-- BizApps Orders v5.57.x -- Metadata_Sync (Bill.com deep-link URL pattern settings + CreditCard
-- BookProcessingFeeInline default)
-- =============================================================================================
-- Ships the two substantive metadata/ changes since v5.56.0:
--   1. metadata/application-settings/.orders-settings.json:
--      - BillComInvoiceUrlPattern   (ID: C6DFECD5-3F10-4DDE-A101-36D55453B98B)
--      - BillComPaymentUrlPattern   (ID: BC550651-351E-4E78-BE6D-F0B5E82BA707)
--      - BillComCustomerUrlPattern  (ID: 1F41DD90-A2B4-4E13-9072-24231F7B611C)
--   2. metadata/payment-types/.payment-types.json:
--      - CreditCard (ID: 2F1A6D30-0C41-4E7B-9E51-0A1B7C2D3E01): BookProcessingFeeInline 0 -> 1
--
-- Idempotent:
--   - ApplicationSetting rows resolve ApplicationID by Name ('__mj_BizAppsOrders'), pinned ID
--     first, and insert only when neither ID nor (ApplicationID, Name) already exists.
--   - PaymentType resolves by Code ('CreditCard'), pinned ID first, and updates only when
--     BookProcessingFeeInline = 0, so a rerun writes nothing.
-- =============================================================================================

-- Save MJ: Application Settings (BillComInvoiceUrlPattern)
DECLARE @ID_c6dfecd53f10 UNIQUEIDENTIFIER,
@ApplicationID_c6dfecd53f10 UNIQUEIDENTIFIER,
@Name_c6dfecd53f10 NVARCHAR(100),
@Value_c6dfecd53f10 NVARCHAR(MAX),
@Comments_c6dfecd53f10 NVARCHAR(MAX)
SET
  @ID_c6dfecd53f10 = 'C6DFECD5-3F10-4DDE-A101-36D55453B98B'
SET
  @ApplicationID_c6dfecd53f10 = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'
SET
  @Name_c6dfecd53f10 = N'BillComInvoiceUrlPattern'
SET
  @Value_c6dfecd53f10 = N'https://app02.us.bill.com/neo/invoice/{ref}'
SET
  @Comments_c6dfecd53f10 = N'The address that opens a Bill.com invoice, with {ref} where the invoice reference goes. The order form''s External invoicing section shows each Bill.com invoice reference as a link built from it, and the invoice-ready task and webhook carry the same address (bc-aidp-next-golive#514). Empty shows the reference as plain text. The address is the production site''s: a provider row that is not in live mode (IsLiveMode off) is never linked. Every provider type has its own setting, named <PaymentProviderType.Code>InvoiceUrlPattern; a type with no setting has no link.'
-- Lookups resolve on this database by Name, the pinned ID first.
SELECT TOP 1 @ApplicationID_c6dfecd53f10 = [ID] FROM [${mjSchema}].[Application] WHERE [Name] = N'__mj_BizAppsOrders' ORDER BY CASE WHEN [ID] = @ApplicationID_c6dfecd53f10 THEN 0 ELSE 1 END
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting]
               WHERE [ID] = @ID_c6dfecd53f10
                  OR ([ApplicationID] = @ApplicationID_c6dfecd53f10 AND [Name] = @Name_c6dfecd53f10))
BEGIN
EXEC [${mjSchema}].spCreateApplicationSetting @ID = @ID_c6dfecd53f10,
  @ApplicationID = @ApplicationID_c6dfecd53f10,
  @Name = @Name_c6dfecd53f10,
  @Value = @Value_c6dfecd53f10,
  @Comments = @Comments_c6dfecd53f10
END;

GO

-- Save MJ: Application Settings (BillComPaymentUrlPattern)
DECLARE @ID_bc550651351e UNIQUEIDENTIFIER,
@ApplicationID_bc550651351e UNIQUEIDENTIFIER,
@Name_bc550651351e NVARCHAR(100),
@Value_bc550651351e NVARCHAR(MAX),
@Comments_bc550651351e NVARCHAR(MAX)
SET
  @ID_bc550651351e = 'BC550651-351E-4E78-BE6D-F0B5E82BA707'
SET
  @ApplicationID_bc550651351e = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'
SET
  @Name_bc550651351e = N'BillComPaymentUrlPattern'
SET
  @Value_bc550651351e = N'https://app02.us.bill.com/neo/advanced-payments-in/{ref}'
SET
  @Comments_bc550651351e = N'The address that opens a received payment in Bill.com, with {ref} where the payment reference goes. When set, a payment''s side panel on Receivables > External invoicing > Payments shows its reference as a link built from it (bc-aidp-next-golive#514). Empty shows no link. The address is the production site''s: a provider row that is not in live mode (IsLiveMode off) is never linked. Every provider type has its own setting, named <PaymentProviderType.Code>PaymentUrlPattern.'
-- Lookups resolve on this database by Name, the pinned ID first.
SELECT TOP 1 @ApplicationID_bc550651351e = [ID] FROM [${mjSchema}].[Application] WHERE [Name] = N'__mj_BizAppsOrders' ORDER BY CASE WHEN [ID] = @ApplicationID_bc550651351e THEN 0 ELSE 1 END
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting]
               WHERE [ID] = @ID_bc550651351e
                  OR ([ApplicationID] = @ApplicationID_bc550651351e AND [Name] = @Name_bc550651351e))
BEGIN
EXEC [${mjSchema}].spCreateApplicationSetting @ID = @ID_bc550651351e,
  @ApplicationID = @ApplicationID_bc550651351e,
  @Name = @Name_bc550651351e,
  @Value = @Value_bc550651351e,
  @Comments = @Comments_bc550651351e
END;

GO

-- Save MJ: Application Settings (BillComCustomerUrlPattern)
DECLARE @ID_1f41dd90a2b4 UNIQUEIDENTIFIER,
@ApplicationID_1f41dd90a2b4 UNIQUEIDENTIFIER,
@Name_1f41dd90a2b4 NVARCHAR(100),
@Value_1f41dd90a2b4 NVARCHAR(MAX),
@Comments_1f41dd90a2b4 NVARCHAR(MAX)
SET
  @ID_1f41dd90a2b4 = '1F41DD90-A2B4-4E13-9072-24231F7B611C'
SET
  @ApplicationID_1f41dd90a2b4 = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'
SET
  @Name_1f41dd90a2b4 = N'BillComCustomerUrlPattern'
SET
  @Value_1f41dd90a2b4 = N'https://app02.us.bill.com/neo/frame/customers/{ref}'
SET
  @Comments_1f41dd90a2b4 = N'The address that opens a customer in Bill.com, with {ref} where the customer reference goes. The order form''s External invoicing section shows the bill-to party''s Bill.com customer as a link built from it, and so does the customer reference in a payment''s side panel on Receivables > Invoicing queue (bc-aidp-next-golive#514). Empty shows the reference as plain text. The address is the production site''s: a provider row that is not in live mode (IsLiveMode off) is never linked. Every provider type has its own setting, named <PaymentProviderType.Code>CustomerUrlPattern.'
-- Lookups resolve on this database by Name, the pinned ID first.
SELECT TOP 1 @ApplicationID_1f41dd90a2b4 = [ID] FROM [${mjSchema}].[Application] WHERE [Name] = N'__mj_BizAppsOrders' ORDER BY CASE WHEN [ID] = @ApplicationID_1f41dd90a2b4 THEN 0 ELSE 1 END
IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting]
               WHERE [ID] = @ID_1f41dd90a2b4
                  OR ([ApplicationID] = @ApplicationID_1f41dd90a2b4 AND [Name] = @Name_1f41dd90a2b4))
BEGIN
EXEC [${mjSchema}].spCreateApplicationSetting @ID = @ID_1f41dd90a2b4,
  @ApplicationID = @ApplicationID_1f41dd90a2b4,
  @Name = @Name_1f41dd90a2b4,
  @Value = @Value_1f41dd90a2b4,
  @Comments = @Comments_1f41dd90a2b4
END;

GO

-- Update MJ_BizApps_Orders: Payment Types (CreditCard: BookProcessingFeeInline 0 -> 1)
DECLARE @ID_2f1a6d300c41 UNIQUEIDENTIFIER
SET
  @ID_2f1a6d300c41 = '2F1A6D30-0C41-4E7B-9E51-0A1B7C2D3E01'
SELECT TOP 1 @ID_2f1a6d300c41 = [ID] FROM [${flyway:defaultSchema}].[PaymentType] WHERE [Code] = N'CreditCard' ORDER BY CASE WHEN [ID] = @ID_2f1a6d300c41 THEN 0 ELSE 1 END
IF EXISTS (SELECT 1 FROM [${flyway:defaultSchema}].[PaymentType]
           WHERE [ID] = @ID_2f1a6d300c41 AND [BookProcessingFeeInline] = 0)
BEGIN
EXEC [${flyway:defaultSchema}].[spUpdatePaymentType] @ID = @ID_2f1a6d300c41,
  @BookProcessingFeeInline = 1
END;

GO
