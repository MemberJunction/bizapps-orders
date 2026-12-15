-- ============================================================================
-- PostgreSQL counterpart of V202612170200__v7.1.x__SourceRecordUUID_EntityFields.sql
-- ============================================================================
-- What it does: registers the two SourceRecordUUID fields (Order Line Price Components
-- 44aef903…, Order Line Progress Measurements c8c08331…, the same IDs and guards as the
-- T-SQL file), carries the CodeGen metadata the T-SQL file carries (356 EntityIndex rows
-- with their EntityIndexField rows, 62 EntityUniqueKey rows, EntityField and
-- EntityFieldValue updates), and rebuilds the two views so they return SourceRecordUUID.
--
-- How it was made:
--   1. `mj migrate convert --split --bake-codegen --schema ${flyway:defaultSchema} --core-schema __mj`
--      against a PostgreSQL 17 database built to orders `next` (MJ core v6.3.0-edge.4, then
--      bizapps-common, -tasks, -accounting and orders migrations-pg). Baking types every
--      column from the live database, so BIT values are written as TRUE/FALSE.
--   2. The source given to the converter was a copy of the T-SQL file in which each
--      EntityIndexField insert finds its EntityFieldID by (EntityID, Name) rather than by the
--      SQL Server ID. PostgreSQL builds can hold another ID for the same field:
--      OrderHeader.SourceCheckoutWidgetID is ad35e8e7… on SQL Server and 8950ccfc… on
--      PostgreSQL, and the ID-keyed insert broke FK_EntityIndexField_EntityField. A field
--      that is not found writes no row. The T-SQL file itself is unchanged.
--   3. Kept: the converted metadata DML, the converter's one PostgreSQL-only correction
--      (External Invoices.UnitScheduleKey is a generated column, so its DefaultValue is
--      NULL), and the two view rebuilds ($vw_regen$ blocks) from the baked CodeGen output.
--      Left out: the rest of the baked CodeGen output. It re-created the whole orders
--      PostgreSQL layer (59 views, about 400 CRUD functions, 71 new update triggers that
--      would sit beside the existing trg_update_mj_updated_at, and core __mj functions),
--      which is not this migration's change.
--   4. The core and app schema names the converter wrote were put back as
--      ${mjSchema} and ${flyway:defaultSchema}.
--
-- Not carried: the three indexes the T-SQL file adds (DimensionDefault.RecordID,
-- OrderLinePriceComponent.SourceRecordID, OrderLineProgressMeasurement.SourceRecordID) and
-- their EntityIndex rows. They are not on PostgreSQL at `next` either; their absence costs
-- only lookup speed. The T-SQL file's two sp_refreshview calls on vwOrderHeadersGenerated
-- need nothing here: this migration changes no OrderHeader column.
-- ============================================================================

SET search_path TO ${mjSchema}, public;
SET standard_conforming_strings = on;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."EntityField" WHERE "ID" = '44aef903-aa61-4db3-be16-d0d9eb9ea7f1' OR ("EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73' AND "Name" = 'SourceRecordUUID')) THEN
    INSERT INTO "${mjSchema}"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('44aef903-aa61-4db3-be16-d0d9eb9ea7f1', 'FCFACC31-40B4-41D4-954B-C46A74DCFF73' /* Entity: MJ_BizApps_Orders: Order Line Price Components */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "${mjSchema}"."EntityField" WHERE "EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'), 'SourceRecordUUID', 'Source Record UUID', NULL, 'uniqueidentifier', 16, 0, 0, TRUE, NULL, FALSE, FALSE, TRUE, TRUE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."EntityField" WHERE "ID" = 'c8c08331-acaf-422e-91eb-4b9e3eb322b3' OR ("EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498' AND "Name" = 'SourceRecordUUID')) THEN
    INSERT INTO "${mjSchema}"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('c8c08331-acaf-422e-91eb-4b9e3eb322b3', '9F5508E8-9F4F-4F5D-B991-C98BF0043498' /* Entity: MJ_BizApps_Orders: Order Line Progress Measurements */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "${mjSchema}"."EntityField" WHERE "EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'), 'SourceRecordUUID', 'Source Record UUID', NULL, 'uniqueidentifier', 16, 0, 0, TRUE, NULL, FALSE, FALSE, TRUE, TRUE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

/* SQL text to sync entity unique keys (62 added, 0 updated, 0 removed) */
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'e44c0b9b-03f8-41d0-9659-22cdb4b5b7aa',
    '0D654D66-FC8D-4690-BF29-B497EFC6CBEC',
    'UQ_ChargeType_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '7263dc30-2f86-4203-b7df-b9f7ae1dad35',
    '0E13E45B-0FF1-4B09-8919-CE576829E178',
    'UQ_OrderConcession_CreditMemoNumber',
    'CreditMemoNumber',
    '([CreditMemoNumber] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '2b09c914-525f-4516-8c2f-21c0435a6e81',
    '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A',
    'UQ_CheckoutWidgetDistribution_Slug',
    'Slug',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'ab85adfb-6403-4d2a-82ac-d0c75a554742',
    '22E31028-E862-424B-8C10-C167B2C9E304',
    'UQ_SubscriptionTerm_Subscription_TermNumber',
    'SubscriptionID,TermNumber',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '6c4dae1e-2a9a-436b-9f1d-33c7fe4a3d94',
    '2719A581-1FE7-4728-9649-5B95175AE1F9',
    'UQ_OrderCheckoutAnswer_Order_Question',
    'OrderHeaderID,QuestionKey',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '109251a6-04c5-484e-bf30-fa2e4d879987',
    '38FD445D-E8A3-4242-99D7-10888AD953D8',
    'UQ_PaymentType_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '096b63ff-bf5f-462f-af64-dbfc5436bc25',
    '3CE400FF-48BE-43CD-87CB-610E180E24E3',
    'UQ_InstalmentLineBilling_Schedule_Line_Part_ChargeType',
    'OrderHeaderPaymentScheduleID,OrderLineID,Part,ChargeTypeID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '0505e56a-9cbb-43b3-9ef6-7b2f0b370559',
    '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E',
    'UQ_StoredValueAccount_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '743bfaff-7f3a-4fe6-95e7-1dd120f76578',
    '577D9989-A672-41F5-ABB2-A44B3ACAC74F',
    'UQ_SubscriptionFamily_Company_Code',
    'CompanyID,Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '1167c88a-5118-4696-a621-e2bef746b649',
    '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25',
    'UX_ProductPrice_Category_Name',
    'ProductCategoryID,Name',
    '([ProductCategoryID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '03551026-12a1-4464-b10d-ff8f400ba062',
    '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25',
    'UX_ProductPrice_Product_Name',
    'ProductID,Name',
    '([ProductID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'a3f061b7-4248-4bee-b47a-51d08c16de08',
    '609E4679-D662-4ECD-9C54-722B8ACB1724',
    'UQ_CheckoutSessionStep_Session_Step',
    'CheckoutSessionID,StepName',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '1c3658dc-b798-4d62-92d0-3b55cb3f5dc6',
    '66D82C24-9C9F-4CD6-B019-53C20274AB00',
    'UQ_OrderLine_OrderHeader_LineNumber',
    'OrderHeaderID,LineNumber',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'ef583c49-cb3f-4900-941b-4fea98e98a73',
    '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
    'UQ_ExternalCustomer_Org',
    'PaymentProviderID,BillToOrganizationID',
    '([BillToOrganizationID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'a5424eb1-5ddf-4b32-9305-6248b23ec175',
    '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
    'UQ_ExternalCustomer_Person',
    'PaymentProviderID,BillToPersonID',
    '([BillToPersonID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '260aac02-43a9-4c6a-b207-dabd93e154ef',
    '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
    'UQ_ExternalCustomer_Ref',
    'PaymentProviderID,ExternalCustomerRef',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'aa73aef8-0580-4aa0-997c-f7b1caba099c',
    '7D7C4D5F-E410-4803-9762-A060C536C098',
    'UQ_PaymentIntent_ProviderEventID',
    'ProviderEventID',
    '([ProviderEventID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '3dfc778d-84e6-4e1a-a977-a671a7bdacf1',
    '7D7C4D5F-E410-4803-9762-A060C536C098',
    'UQ_PaymentIntent_ProviderIntentID',
    'ProviderIntentID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'd93cbc2b-79a1-4467-b2ae-397d1c33c27c',
    '93A09D1A-0859-4F69-BD5F-3B3E6C7A9A88',
    'UQ_SubscriptionType_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'fd167ab2-4310-493f-8073-0fdea9edc416',
    '9915A9E7-6BC6-4518-BAEA-206B18C86622',
    'UQ_ExternalInvoice_LiveUnit',
    'PaymentProviderID,OrderHeaderID,CompanyID,UnitScheduleKey',
    '([Status] IN (N''Sending'', N''Sent''))'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '1cc3e812-8c28-499c-95e2-d3883dd1a8a0',
    '9915A9E7-6BC6-4518-BAEA-206B18C86622',
    'UQ_ExternalInvoice_Ref',
    'PaymentProviderID,ExternalInvoiceRef',
    '([ExternalInvoiceRef] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'a634b4c4-48e3-4744-b9b1-1ba12dd547c8',
    '9AC6B2A9-9695-4CB0-B7BB-BAF12B0DA19F',
    'UQ_PromotionType_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '2911be5d-32b5-4473-87c3-0df031592c97',
    '9D092635-F655-4EB3-B462-85BEDDF6C7E5',
    'UQ_ProductEntitlement_Product_Code',
    'ProductID,Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'df0cbd8a-53df-4377-ad8f-eefc6d1b4260',
    '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00',
    'UQ_ProductType_Code',
    'Code',
    '([Code] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '7bb64e6e-94a6-4150-84e6-33ce85fb7851',
    '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00',
    'UQ_ProductType_Name',
    'Name',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '36e0cbbd-6e82-418e-b4c8-f5d2aaebd237',
    '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
    'UQ_OLPM_Period',
    'OrderLineID,MeasurementDate',
    '([SupersedesMeasurementID] IS NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'daf2987b-a65f-4780-94d8-0e8d411660af',
    '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
    'UQ_OLPM_Supersedes',
    'SupersedesMeasurementID',
    '([SupersedesMeasurementID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '1984d86a-2146-4d2d-98a9-482f19d5fed9',
    '9FD46312-B70B-4060-A3E9-1CA489E556A9',
    'UQ_PriceList_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'b7def72e-a873-4b85-8d48-dce8188a4906',
    'A43999B7-1427-4F1A-B366-DF7F7A389ABA',
    'UQ_InstalmentLineAllocation_Schedule_Line',
    'OrderHeaderPaymentScheduleID,OrderLineID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '97606dfd-305a-4878-aa1a-3f8b8352ba23',
    'AAA87268-A880-44BA-AFFE-173A89FC1EEA',
    'UQ_OutboundDelivery_Event_Consumer',
    'OutboundEventID,ConsumerKey',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '7e1e7789-0ca5-4836-baae-466e971a9f65',
    'AF2EAF51-4097-425F-BAAE-DB3773F5EF03',
    'UQ_PaymentProviderPrice_NewSubscriptionProduct',
    'PaymentProviderID,ProductID',
    '([UseForNewSubscriptions]=(1) AND [IsActive]=(1))'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '4c7118d9-3fe6-4277-976a-945ae634170a',
    'AF2EAF51-4097-425F-BAAE-DB3773F5EF03',
    'UQ_PaymentProviderPrice_Provider_Price',
    'PaymentProviderID,ProviderPriceID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '64f1b224-06b9-4bb0-9340-20874cbef8bf',
    'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3',
    'UQ_ProductCategory_Company_Code',
    'CompanyID,Code',
    '([Code] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '3b511653-98d0-46e7-b9e9-a3899272ab45',
    'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
    'UQ_Product_SKU',
    'SKU',
    '([SKU] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'acc066c1-22bc-4d4c-86b2-781a65602e58',
    'B611425A-630F-4CF7-A639-02E5C938923A',
    'UQ_RevenueRecognitionType_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '4db6f08d-2e17-495a-bacb-30ddb52f5fa0',
    'B6B98602-B619-42F6-AE10-ECA962693360',
    'UQ_ProductBundleItem_Pair',
    'BundleProductID,ComponentProductID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'd96f57b3-8997-41fb-9ee6-8da27129c9db',
    'BA50DDD3-3B17-4E85-8102-D3E96BB820C9',
    'UQ_OrderLineDimension_Line_Dimension',
    'OrderLineID,DimensionID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '9e762ec2-eb27-459b-be8f-b9dda4bb3af7',
    'BB027C31-4A48-4394-BEF0-C92A09C0E2B2',
    'UQ_Promotion_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '8b51ee0e-27dc-487b-bb2f-915e17a16571',
    'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D',
    'UQ_ExternalPayment_Ref',
    'PaymentProviderID,ExternalPaymentRef',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'e3830d46-8534-4f63-afb0-20ae44c287ba',
    'C2778F51-CA0A-45CD-AD39-202307D83D9A',
    'UQ_PaymentProviderType_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '16af046f-fb17-4ef4-8464-93d71f1b6ce0',
    'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
    'UX_CheckoutSession_OpenPerClientKey',
    'CheckoutWidgetID,ClientSessionKey',
    '([Status]=N''Open'' AND [DraftOrderID] IS NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '28fc996d-20a1-4654-addf-90e0aa698496',
    'C96F379A-3E15-4DE5-BA94-4ECC90960C6D',
    'UQ_CustomerPaymentMethod_PaymentDetail',
    'PaymentDetailID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '3f059000-cf58-4958-92b6-4b632a61dcf4',
    'CC876FF9-D182-498D-8D34-E109ADF56A0E',
    'UQ_PaymentProviderSyncState',
    'PaymentProviderID,ObjectName',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '83b21d69-8930-474a-900b-db91cdbabe52',
    'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
    'UQ_PaymentHeader_PaymentDetail',
    'PaymentDetailID',
    '([PaymentDetailID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'dda3a078-2d84-44ab-afdf-d4d66331b232',
    'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
    'UQ_PaymentHeader_PaymentNumber',
    'PaymentNumber',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '96b35ca1-c2dc-4575-b09f-3ce6daf4bc66',
    'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
    'UX_PaymentHeader_IdempotencyKey',
    'IdempotencyKey',
    '([IdempotencyKey] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'c68956f4-27d7-4bee-9b2f-bd26e3f56143',
    'D024EA5C-F1A4-4202-B758-6C23DAE59996',
    'UQ_OrderAdjustmentAllocation',
    'OrderAdjustmentID,OrderLineID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '8bbda843-c1ac-4459-b1e2-b7cefedf0a92',
    'D344C546-4B63-422C-8636-64B29893F2FE',
    'UQ_PaymentWebhookDelivery_Provider_Event',
    'PaymentProviderID,ProviderEventID',
    '([ProviderEventID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '112fe661-15f4-4d38-80bf-f93dfde470d6',
    'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E',
    'UQ_ReferralProgram_Company_Name',
    'CompanyID,Name',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'faed85a3-7a17-4b5d-8631-9cc3f9bad0b3',
    'E49F94DA-17AC-428C-8956-C3A760FC71D7',
    'UQ_SalesAuthorityMixTier_Authority_MinProductTypes',
    'SalesAuthorityID,MinProductTypes',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '46a1e90e-701a-41d8-b420-ba3d07b24f83',
    'E5FC8970-8D06-4D58-BE59-FF8715F84890',
    'UQ_OrderLineChoice_Line_Group_Option',
    'OrderLineID,GroupKey,OptionValue',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '98160a46-bf06-41ac-9a17-c396f7ab06ca',
    'E9B55146-3351-440C-AD47-FD4DE05BDA05',
    'UQ_Subscription_Number',
    'SubscriptionNumber',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'a1e91c0d-3091-4752-b528-869ed866e5af',
    'E9B55146-3351-440C-AD47-FD4DE05BDA05',
    'UQ_Subscription_ProviderSubscriptionID',
    'PaymentProviderID,ProviderSubscriptionID',
    '([ProviderSubscriptionID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'fa533ca9-f72a-4664-9161-d9ff75b2eebf',
    'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
    'UQ_OrderHeaderPaymentSchedule_Installment',
    'OrderHeaderID,CompanyID,InstallmentNumber',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'eb7932bb-d4f3-4bd1-8036-c07fbc4d3ad8',
    'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
    'UX_OrderHeaderPaymentSchedule_DocumentNumber',
    'DocumentNumber',
    '([DocumentNumber] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'b17239e3-e5ee-48fc-95fb-8f7522c9f9ea',
    'EC59C50D-92BD-4247-80B1-51139BE93D35',
    'UQ_SubscriptionEvent_ProviderEventID',
    'ProviderEventID',
    '([ProviderEventID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'f94439e0-c4d8-4957-a028-7d4718079ed8',
    'EF63CD70-4A7F-424F-9E00-7D0606699056',
    'UQ_OrderChargeAllocation',
    'OrderChargeID,OrderLineID',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '8e74b65d-d840-46ee-9a0a-b1f8cbf9368b',
    'F2E35E56-323C-4988-89FB-29F512B85AD2',
    'UQ_PromotionCode_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '3ba7ef12-4df5-4b00-a472-6df4405fe94c',
    'F6B29704-686E-47BF-B01C-61F7B99BDFFD',
    'UQ_PaymentTermsType_Code',
    'Code',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '9000cdad-0c67-4ad5-92be-86c30e56ec8b',
    'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
    'UQ_OrderHeader_InitialPaymentDetail',
    'InitialPaymentDetailID',
    '([InitialPaymentDetailID] IS NOT NULL)'
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    '01b30151-766a-4cd0-9527-5be6d074b637',
    'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
    'UQ_OrderHeader_OrderNumber',
    'OrderNumber',
    NULL
  );
INSERT INTO "${mjSchema}"."EntityUniqueKey" (
  "ID",
  "EntityID",
  "Name",
  "FieldNames",
  "FilterDefinition"
)
VALUES
  (
    'b718a32f-927a-4712-a219-bdd794787e87',
    'FCD8DC48-D198-430C-A684-67F3A36A96A7',
    'UX_EntitlementAccessOverride_OpenPerOrder',
    'OrderHeaderID,OverrideType',
    '([Status] IN (''Requested'', ''Approved''))'
  );
/* SQL text to sync entity indexes (356 added, 0 updated, 0 removed) */
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a9bb7c1e-ef7f-4bd2-bdab-0f58d9534430',
  '0342BEB0-51CE-4284-B5CC-E0811D413335',
  'IDX_AUTO_MJ_FKEY_PriceTier_ProductPriceID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0342BEB0-51CE-4284-B5CC-E0811D413335'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PriceTier_ProductPriceID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4e81447c-1545-4650-9e84-acab2cff511b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductPriceID'
WHERE
  "ei"."EntityID" = '0342BEB0-51CE-4284-B5CC-E0811D413335'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PriceTier_ProductPriceID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '25630b31-4b26-4fa7-b483-2b16adbd9c9f',
  '0342BEB0-51CE-4284-B5CC-E0811D413335',
  'PK_PriceTier',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0342BEB0-51CE-4284-B5CC-E0811D413335'
      AND "existing"."Name" = 'PK_PriceTier'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4582051b-49a1-4024-819a-517af22ac1ac',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '0342BEB0-51CE-4284-B5CC-E0811D413335'
  AND "ei"."Name" = 'PK_PriceTier'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b4d4fb0b-79a9-44b8-b091-eaa487a61b8c',
  '0D654D66-FC8D-4690-BF29-B497EFC6CBEC',
  'PK_ChargeType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0D654D66-FC8D-4690-BF29-B497EFC6CBEC'
      AND "existing"."Name" = 'PK_ChargeType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9be15334-758c-401a-b59c-b7ac691cceb4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '0D654D66-FC8D-4690-BF29-B497EFC6CBEC'
  AND "ei"."Name" = 'PK_ChargeType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1a15e0ef-a160-4adf-80e1-98fade62712d',
  '0D654D66-FC8D-4690-BF29-B497EFC6CBEC',
  'UQ_ChargeType_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0D654D66-FC8D-4690-BF29-B497EFC6CBEC'
      AND "existing"."Name" = 'UQ_ChargeType_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7ec35ae4-0364-4464-9007-450255d363f8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '0D654D66-FC8D-4690-BF29-B497EFC6CBEC'
  AND "ei"."Name" = 'UQ_ChargeType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e0e3a796-6af1-4e8d-be61-d27d8498363b',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_AppliesToPaymentScheduleID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_AppliesToPaymentScheduleID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9e087a3f-35a6-4a98-bca4-d345c10cfb91',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'AppliesToPaymentScheduleID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_AppliesToPaymentScheduleID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7c91f783-ea3e-4c91-b83d-f7b204dc8e13',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_AuthorizedBySalesAuthorityID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_AuthorizedBySalesAuthorityID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1d1de2e6-d3e4-4c11-8ad8-ad6f800f9c9c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'AuthorizedBySalesAuthorityID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_AuthorizedBySalesAuthorityID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '5ec45c05-2307-45b3-a319-0fa6b0174625',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_DecidedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_DecidedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c482129c-6704-40a4-9a5c-a5cc810905e6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DecidedByUserID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_DecidedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1be8ce0f-0f34-409c-956f-20112fe4c6d9',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_NewPaymentTermsTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_NewPaymentTermsTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '73faaf4f-1988-4f36-b57a-6a53afabb3c0',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'NewPaymentTermsTypeID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_NewPaymentTermsTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '04542de9-cdb6-44b9-a177-3b8adb2fb8ed',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'aad66e3b-9b8d-4782-8286-e326514832f9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '69321090-7c67-4dd9-b765-4e8b6c18aea4',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7a07597e-7d0e-4753-90cc-9f6f3a34ac1b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '20153de0-bc3c-428f-a6f0-7d76eaa0c282',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_PriorPaymentTermsTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_PriorPaymentTermsTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f07e59e7-9e6a-4545-979c-858a6f956b38',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PriorPaymentTermsTypeID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_PriorPaymentTermsTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2115053a-1064-4263-8067-bf56fbe6ce93',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_ReferralProgramID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_ReferralProgramID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '87aa53ee-34cc-48a9-978e-fed9633fcc32',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ReferralProgramID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_ReferralProgramID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '04805b03-3d6f-475d-a8bf-d21fbfb3a829',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_RequestedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_RequestedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fa6f20b6-7a50-4a39-ae5c-760a857b4326',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RequestedByUserID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_RequestedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f5a89e68-b761-4c6f-b482-78a57084abe6',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_SalesRuleID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_SalesRuleID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'dd93417f-006c-4dba-bc6b-ec2571092ffa',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SalesRuleID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_SalesRuleID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7ca00cdf-b068-48df-b1ba-f6d4d5e33270',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_SubscriptionTermID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_SubscriptionTermID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7ecb90f7-a986-4b32-8bd5-fdd83e12297c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionTermID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_SubscriptionTermID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '71e1c9bc-7c97-4f43-a3b8-691e4be51e8e',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'IDX_AUTO_MJ_FKEY_OrderConcession_WithdrawnByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_WithdrawnByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bf06fe4d-23a7-4f1d-9657-d75a15849cf9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'WithdrawnByUserID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderConcession_WithdrawnByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4b7a4509-298e-4df8-8947-52c0c5de46d9',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'PK_OrderConcession',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'PK_OrderConcession'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '03509299-b5b0-4dfb-81dc-a803bc667c0d',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'PK_OrderConcession'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7ac7ea13-e9cc-46b6-ada9-a243e0f835d7',
  '0E13E45B-0FF1-4B09-8919-CE576829E178',
  'UQ_OrderConcession_CreditMemoNumber',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([CreditMemoNumber] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
      AND "existing"."Name" = 'UQ_OrderConcession_CreditMemoNumber'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e9b05870-cceb-4f35-9dd6-6d6e8b3e9ced',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CreditMemoNumber'
WHERE
  "ei"."EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'
  AND "ei"."Name" = 'UQ_OrderConcession_CreditMemoNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fedee2c8-cc47-4bcd-800f-1b500b973820',
  '154DCE03-C019-43B0-B293-1E6D93E303A2',
  'IDX_AUTO_MJ_FKEY_OutboundEvent_EntitlementGrantID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OutboundEvent_EntitlementGrantID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e700cabd-2be4-4f0d-bf15-59f557542d50',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'EntitlementGrantID'
WHERE
  "ei"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OutboundEvent_EntitlementGrantID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b578cdf5-a9d6-45af-857c-fcf683b5ddb4',
  '154DCE03-C019-43B0-B293-1E6D93E303A2',
  'IDX_AUTO_MJ_FKEY_OutboundEvent_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OutboundEvent_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '641fc879-9ebd-4a68-b9fb-b27b8767c9eb',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OutboundEvent_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '748557d4-4a6a-4ac2-891b-1e9064ae428e',
  '154DCE03-C019-43B0-B293-1E6D93E303A2',
  'IX_OutboundEvent_OrderHeaderID',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
      AND "existing"."Name" = 'IX_OutboundEvent_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bb41b80e-bd3f-453b-888c-305f94ce1081',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
  AND "ei"."Name" = 'IX_OutboundEvent_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '16e84727-7d85-4d7f-9805-d1bc97b656f9',
  '154DCE03-C019-43B0-B293-1E6D93E303A2',
  'PK_OutboundEvent',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
      AND "existing"."Name" = 'PK_OutboundEvent'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '2b2136ae-ac7a-4b25-91b7-091a8d9ee14b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'
  AND "ei"."Name" = 'PK_OutboundEvent'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '453f3a85-6b5c-4183-8362-ed21b402f528',
  '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A',
  'IDX_AUTO_MJ_FKEY_CheckoutWidgetDistribution_CheckoutWidgetID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutWidgetDistribution_CheckoutWidgetID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '64651115-45e5-4a22-8f82-38ffdd7ac85c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CheckoutWidgetID'
WHERE
  "ei"."EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutWidgetDistribution_CheckoutWidgetID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'efbb2e2a-6704-4396-8ae6-ea9c48ca3dfc',
  '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A',
  'IDX_AUTO_MJ_FKEY_CheckoutWidgetDistribution_MagicLinkInviteID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutWidgetDistribution_MagicLinkInviteID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7fda22c5-98c2-4f6e-9244-78b71fa43a1e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'MagicLinkInviteID'
WHERE
  "ei"."EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutWidgetDistribution_MagicLinkInviteID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c332b59c-83a0-40cb-9637-71dc9166d782',
  '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A',
  'PK_CheckoutWidgetDistribution',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'
      AND "existing"."Name" = 'PK_CheckoutWidgetDistribution'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1b5d04b3-d4f0-48e0-9c81-f3318b99cb2c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'
  AND "ei"."Name" = 'PK_CheckoutWidgetDistribution'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c31e5b65-a148-4006-b514-f476c93b9c6e',
  '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A',
  'UQ_CheckoutWidgetDistribution_Slug',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'
      AND "existing"."Name" = 'UQ_CheckoutWidgetDistribution_Slug'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a1700ad0-25c2-4afa-99bf-9cf84fe634ae',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Slug'
WHERE
  "ei"."EntityID" = '1669524B-BD0B-41CE-9AC5-93F3D6F8DB7A'
  AND "ei"."Name" = 'UQ_CheckoutWidgetDistribution_Slug'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b34152e9-d461-4d92-92d0-5e3f2caeb07d',
  '17A081C1-BC91-461D-B16B-C5464A807640',
  'PK_PaymentSequence',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '17A081C1-BC91-461D-B16B-C5464A807640'
      AND "existing"."Name" = 'PK_PaymentSequence'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '069d8b2d-f9df-4cc5-946c-b597857da015',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '17A081C1-BC91-461D-B16B-C5464A807640'
  AND "ei"."Name" = 'PK_PaymentSequence'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '903675c5-2bcf-477f-87c9-c91532641c61',
  '22E31028-E862-424B-8C10-C167B2C9E304',
  'IDX_AUTO_MJ_FKEY_SubscriptionTerm_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionTerm_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0994acdd-37a6-44e3-bb81-b50500fc0996',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionTerm_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd70d0b7a-fbf8-4f67-8f4b-b42b2c50a1eb',
  '22E31028-E862-424B-8C10-C167B2C9E304',
  'IDX_AUTO_MJ_FKEY_SubscriptionTerm_RevenueRecognitionTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionTerm_RevenueRecognitionTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'aae1984f-6237-4338-9065-b4d962b2d944',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RevenueRecognitionTypeID'
WHERE
  "ei"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionTerm_RevenueRecognitionTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '912ebc83-e329-4e9d-bef9-bcc2fdb0420e',
  '22E31028-E862-424B-8C10-C167B2C9E304',
  'IDX_AUTO_MJ_FKEY_SubscriptionTerm_SubscriptionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionTerm_SubscriptionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '13395c8c-734e-4759-a22a-d9e72356ad49',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionID'
WHERE
  "ei"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionTerm_SubscriptionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '500a5c13-dfc2-4167-adaa-ef55f59ed35a',
  '22E31028-E862-424B-8C10-C167B2C9E304',
  'PK_SubscriptionTerm',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
      AND "existing"."Name" = 'PK_SubscriptionTerm'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a19d7c1a-7447-4bd5-ab4d-991e433eac7b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
  AND "ei"."Name" = 'PK_SubscriptionTerm'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '62a599d3-e8ee-41eb-bdd1-f130fcad8977',
  '22E31028-E862-424B-8C10-C167B2C9E304',
  'UQ_SubscriptionTerm_Subscription_TermNumber',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
      AND "existing"."Name" = 'UQ_SubscriptionTerm_Subscription_TermNumber'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '74fca99d-2981-479b-8378-4d8892bedfb8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionID'
WHERE
  "ei"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
  AND "ei"."Name" = 'UQ_SubscriptionTerm_Subscription_TermNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '70f182ae-615d-4a67-8f6c-32a8f47370e9',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'TermNumber'
WHERE
  "ei"."EntityID" = '22E31028-E862-424B-8C10-C167B2C9E304'
  AND "ei"."Name" = 'UQ_SubscriptionTerm_Subscription_TermNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a15c8a3e-e512-4721-b31c-e34fea999cd4',
  '2719A581-1FE7-4728-9649-5B95175AE1F9',
  'IDX_AUTO_MJ_FKEY_OrderCheckoutAnswer_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderCheckoutAnswer_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '277bef93-d1a4-4d59-bd41-b7e6f9cdcce7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderCheckoutAnswer_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '441f3ebf-736e-4c60-a4ae-7d713eab58b3',
  '2719A581-1FE7-4728-9649-5B95175AE1F9',
  'PK_OrderCheckoutAnswer',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
      AND "existing"."Name" = 'PK_OrderCheckoutAnswer'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '55eae41a-8f36-42d9-8efb-56e5aaa5cd6a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
  AND "ei"."Name" = 'PK_OrderCheckoutAnswer'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f2ac7af3-1793-42c8-a152-e41322934f67',
  '2719A581-1FE7-4728-9649-5B95175AE1F9',
  'UQ_OrderCheckoutAnswer_Order_Question',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
      AND "existing"."Name" = 'UQ_OrderCheckoutAnswer_Order_Question'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0d3c2e80-36ba-4206-b48a-0da768f75673',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
  AND "ei"."Name" = 'UQ_OrderCheckoutAnswer_Order_Question'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '368956c0-88cb-4aa9-8919-83a0b59fc69d',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'QuestionKey'
WHERE
  "ei"."EntityID" = '2719A581-1FE7-4728-9649-5B95175AE1F9'
  AND "ei"."Name" = 'UQ_OrderCheckoutAnswer_Order_Question'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '26207939-f26c-443e-bb17-b8b8d4d92a18',
  '29E748BF-E356-4AC1-BCE5-71E05279BAF8',
  'IDX_AUTO_MJ_FKEY_SalesAuthority_SalesRepUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SalesAuthority_SalesRepUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4f604148-b596-46ce-8401-3e73074841e7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SalesRepUserID'
WHERE
  "ei"."EntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SalesAuthority_SalesRepUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2effe591-8b98-41cd-a679-278ef4b33b40',
  '29E748BF-E356-4AC1-BCE5-71E05279BAF8',
  'PK_SalesAuthority',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'
      AND "existing"."Name" = 'PK_SalesAuthority'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ca3dec0b-6f9a-4ba6-bb60-1002e7f41ba5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '29E748BF-E356-4AC1-BCE5-71E05279BAF8'
  AND "ei"."Name" = 'PK_SalesAuthority'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd65dfc90-4384-41e1-b737-9e8682d9fab2',
  '2AD377E1-E237-443C-B41B-CE5064361326',
  'IDX_AUTO_MJ_FKEY_PromotionTarget_ProductCategoryID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionTarget_ProductCategoryID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6e9ad053-55e1-4518-b606-008cdc3a05da',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductCategoryID'
WHERE
  "ei"."EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionTarget_ProductCategoryID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '5c5c3320-6d99-4ecc-be56-04cf5317be8e',
  '2AD377E1-E237-443C-B41B-CE5064361326',
  'IDX_AUTO_MJ_FKEY_PromotionTarget_ProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionTarget_ProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '77532962-579d-4294-99de-7c9399b7f98c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionTarget_ProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8cdf84a7-8e76-4d9d-865d-d8845a11a2cb',
  '2AD377E1-E237-443C-B41B-CE5064361326',
  'IDX_AUTO_MJ_FKEY_PromotionTarget_PromotionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionTarget_PromotionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a578b6fa-429b-4685-8bed-b40b1afe80a7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PromotionID'
WHERE
  "ei"."EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionTarget_PromotionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '22dd47fb-800a-4d5b-9915-16c020f0482f',
  '2AD377E1-E237-443C-B41B-CE5064361326',
  'PK_PromotionTarget',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'
      AND "existing"."Name" = 'PK_PromotionTarget'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b5bb0fca-d404-49a8-862e-b339705e8a60',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '2AD377E1-E237-443C-B41B-CE5064361326'
  AND "ei"."Name" = 'PK_PromotionTarget'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '194821e4-2f5c-4056-94af-c3307fc394c3',
  '389EA03A-52CC-4BCA-859C-82356777E76E',
  'IDX_AUTO_MJ_FKEY_SalesRule_ApprovalRequiredRoleID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '389EA03A-52CC-4BCA-859C-82356777E76E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SalesRule_ApprovalRequiredRoleID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '31146423-caa6-42bf-b916-7d0d8129ec01',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ApprovalRequiredRoleID'
WHERE
  "ei"."EntityID" = '389EA03A-52CC-4BCA-859C-82356777E76E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SalesRule_ApprovalRequiredRoleID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '15f3a804-c6e1-4ccc-b7bc-df9ef2363083',
  '389EA03A-52CC-4BCA-859C-82356777E76E',
  'PK_SalesRule',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '389EA03A-52CC-4BCA-859C-82356777E76E'
      AND "existing"."Name" = 'PK_SalesRule'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b1087bc0-9275-4509-854d-517f3a306c29',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '389EA03A-52CC-4BCA-859C-82356777E76E'
  AND "ei"."Name" = 'PK_SalesRule'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a7094add-1cf9-4e9f-ad02-630d8cdbe3ca',
  '38FD445D-E8A3-4242-99D7-10888AD953D8',
  'PK_PaymentType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '38FD445D-E8A3-4242-99D7-10888AD953D8'
      AND "existing"."Name" = 'PK_PaymentType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7fdb0912-6bde-4100-805c-3113ccf45d2e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '38FD445D-E8A3-4242-99D7-10888AD953D8'
  AND "ei"."Name" = 'PK_PaymentType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fefddd00-ef6b-4504-8bb4-428a63340388',
  '38FD445D-E8A3-4242-99D7-10888AD953D8',
  'UQ_PaymentType_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '38FD445D-E8A3-4242-99D7-10888AD953D8'
      AND "existing"."Name" = 'UQ_PaymentType_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '03d3f74f-bfe0-4bc4-aa11-cc01d9c8f47a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '38FD445D-E8A3-4242-99D7-10888AD953D8'
  AND "ei"."Name" = 'UQ_PaymentType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '57bf7160-b733-43b4-a2ce-5ad79d20dd72',
  '3CE400FF-48BE-43CD-87CB-610E180E24E3',
  'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_ChargeTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_ChargeTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e1d4a05a-dc44-43ee-b33c-726808100baa',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ChargeTypeID'
WHERE
  "ei"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_ChargeTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd4daba72-d5e3-402e-9bd3-14f6b03e0eba',
  '3CE400FF-48BE-43CD-87CB-610E180E24E3',
  'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_OrderHeaderPaymentScheduleID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_OrderHeaderPaymentScheduleID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e3e1a75c-d836-408f-9818-97c7672b344f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderPaymentScheduleID'
WHERE
  "ei"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_OrderHeaderPaymentScheduleID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '9da86514-b3c1-4817-8f18-e56531cc464e',
  '3CE400FF-48BE-43CD-87CB-610E180E24E3',
  'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '55224f7e-3f19-460e-b809-1b3ba3625694',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineBilling_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e0cc1c1f-8c17-4e58-817d-30274f0bbe4b',
  '3CE400FF-48BE-43CD-87CB-610E180E24E3',
  'PK_InstalmentLineBilling',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
      AND "existing"."Name" = 'PK_InstalmentLineBilling'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '062c9b03-2a18-4372-81a7-e5e1f2bbfa8f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
  AND "ei"."Name" = 'PK_InstalmentLineBilling'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '06819779-a24d-499c-ad9c-f002b0f46620',
  '3CE400FF-48BE-43CD-87CB-610E180E24E3',
  'UQ_InstalmentLineBilling_Schedule_Line_Part_ChargeType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
      AND "existing"."Name" = 'UQ_InstalmentLineBilling_Schedule_Line_Part_ChargeType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3646e183-9535-423c-acc7-170e4b44f797',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderPaymentScheduleID'
WHERE
  "ei"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
  AND "ei"."Name" = 'UQ_InstalmentLineBilling_Schedule_Line_Part_ChargeType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b15545e8-7597-4e3c-9bbf-eb2d2ad04206',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
  AND "ei"."Name" = 'UQ_InstalmentLineBilling_Schedule_Line_Part_ChargeType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'becd2cff-ffff-49e4-b8a6-b40f324fea82',
  "ei"."ID",
  "f"."ID",
  NULL,
  3,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Part'
WHERE
  "ei"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
  AND "ei"."Name" = 'UQ_InstalmentLineBilling_Schedule_Line_Part_ChargeType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 3
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '36b93587-b24d-4b5a-b2a7-707dad20f235',
  "ei"."ID",
  "f"."ID",
  NULL,
  4,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ChargeTypeID'
WHERE
  "ei"."EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'
  AND "ei"."Name" = 'UQ_InstalmentLineBilling_Schedule_Line_Part_ChargeType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 4
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f4f838d8-1084-435e-8f49-b8d479af6414',
  '43597C3A-8C6D-4A9A-9159-2C9F33264287',
  'IDX_AUTO_MJ_FKEY_CustomerPaymentTerms_PaymentTermsTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerPaymentTerms_PaymentTermsTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '76588252-25e6-4131-b079-8465d114368a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentTermsTypeID'
WHERE
  "ei"."EntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerPaymentTerms_PaymentTermsTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd3135c35-5bb3-49fc-958a-9911e7305a9d',
  '43597C3A-8C6D-4A9A-9159-2C9F33264287',
  'PK_CustomerPaymentTerms',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'
      AND "existing"."Name" = 'PK_CustomerPaymentTerms'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cb8e2ca1-a662-411f-95de-afbe5dc8a957',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '43597C3A-8C6D-4A9A-9159-2C9F33264287'
  AND "ei"."Name" = 'PK_CustomerPaymentTerms'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '9d957c3d-7d3d-4183-9884-0dd513ce9671',
  '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E',
  'IDX_AUTO_MJ_FKEY_StoredValueAccount_BeneficiaryOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueAccount_BeneficiaryOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6e62c49b-58bd-436f-8575-b05eb62ca438',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BeneficiaryOrganizationID'
WHERE
  "ei"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueAccount_BeneficiaryOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd55b904c-88b7-438d-a660-c0411dcd60d5',
  '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E',
  'IDX_AUTO_MJ_FKEY_StoredValueAccount_BeneficiaryPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueAccount_BeneficiaryPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f61433e0-cc4d-4051-89ad-7208e2a2cf06',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BeneficiaryPersonID'
WHERE
  "ei"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueAccount_BeneficiaryPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7657185e-0bf5-452a-9fad-d1ee1e1de22a',
  '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E',
  'IDX_AUTO_MJ_FKEY_StoredValueAccount_IssuedFromOrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueAccount_IssuedFromOrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c7bba418-5d6e-4d8a-8a0c-898618a0c087',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'IssuedFromOrderLineID'
WHERE
  "ei"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueAccount_IssuedFromOrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '548d234d-200a-43cc-bded-6e8409a4ada6',
  '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E',
  'IDX_AUTO_MJ_FKEY_StoredValueAccount_IssuingCompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueAccount_IssuingCompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'aa6609de-790c-4f0d-8cdc-6a061176c5de',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'IssuingCompanyID'
WHERE
  "ei"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueAccount_IssuingCompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '15e42969-ca7d-43a6-a893-220f848b8aaf',
  '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E',
  'PK_StoredValueAccount',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
      AND "existing"."Name" = 'PK_StoredValueAccount'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0a57d2df-a5ee-43d4-8fcb-791faa8bedb8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
  AND "ei"."Name" = 'PK_StoredValueAccount'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '44222f62-cc8a-41e3-9889-e38527c54209',
  '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E',
  'UQ_StoredValueAccount_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
      AND "existing"."Name" = 'UQ_StoredValueAccount_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '87eb467a-19b6-42f0-aa6c-c373d30cf1ba',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '44F9C4DE-CC6B-4070-8AC9-604C5D0C7B9E'
  AND "ei"."Name" = 'UQ_StoredValueAccount_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '55d44534-c18a-47f6-92b0-9c16d769eaaf',
  '4B5B0D73-496E-4CFA-92B9-3299A1E29E17',
  'IDX_AUTO_MJ_FKEY_PaymentDetail_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'abaf7d68-aa0c-4219-a16a-b972ab835c3d',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '21b4c122-a8e6-4070-8e9e-ac4406f4fe83',
  '4B5B0D73-496E-4CFA-92B9-3299A1E29E17',
  'IDX_AUTO_MJ_FKEY_PaymentDetail_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4ed4f316-6950-401b-9afa-fb8fd5578ccc',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a76becdb-c95f-4be8-999a-0083432277e0',
  '4B5B0D73-496E-4CFA-92B9-3299A1E29E17',
  'IDX_AUTO_MJ_FKEY_PaymentDetail_PaymentTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_PaymentTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '43ab19a8-76de-4c28-b056-9d6fbb7f2ead',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentTypeID'
WHERE
  "ei"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_PaymentTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '90f4f29f-f9b7-4470-b4c8-55ba9da4bfc4',
  '4B5B0D73-496E-4CFA-92B9-3299A1E29E17',
  'IDX_AUTO_MJ_FKEY_PaymentDetail_SourceCustomerPaymentMethodID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_SourceCustomerPaymentMethodID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c6ae8bc8-4263-4bd8-a2c3-aacb7580e0f2',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceCustomerPaymentMethodID'
WHERE
  "ei"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_SourceCustomerPaymentMethodID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c1fca9d8-96b8-4965-899e-7c112f76032c',
  '4B5B0D73-496E-4CFA-92B9-3299A1E29E17',
  'IDX_AUTO_MJ_FKEY_PaymentDetail_SourceOrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_SourceOrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'acaea7ad-0062-40b9-b269-48b41845f917',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceOrderHeaderID'
WHERE
  "ei"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_SourceOrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2aff5713-3d1e-41fe-970c-fac87fc64559',
  '4B5B0D73-496E-4CFA-92B9-3299A1E29E17',
  'IDX_AUTO_MJ_FKEY_PaymentDetail_StoredValueAccountID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_StoredValueAccountID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c14c6fa5-4d44-41ce-b6b3-e845e0738ed5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'StoredValueAccountID'
WHERE
  "ei"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentDetail_StoredValueAccountID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c793f2c9-e610-43dc-bf69-5d3ed975c61d',
  '4B5B0D73-496E-4CFA-92B9-3299A1E29E17',
  'PK_PaymentDetail',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
      AND "existing"."Name" = 'PK_PaymentDetail'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '324301c1-d4bf-49f8-abac-fac5492af718',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '4B5B0D73-496E-4CFA-92B9-3299A1E29E17'
  AND "ei"."Name" = 'PK_PaymentDetail'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c14af6b4-d03b-48b0-8efe-56a8c98de5b8',
  '4D44DAA8-8E3B-4728-8320-EBC5D52BCD6D',
  'PK_SubscriptionSequence',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '4D44DAA8-8E3B-4728-8320-EBC5D52BCD6D'
      AND "existing"."Name" = 'PK_SubscriptionSequence'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '241e88b2-cd17-45d3-98ee-5ea68891acc4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '4D44DAA8-8E3B-4728-8320-EBC5D52BCD6D'
  AND "ei"."Name" = 'PK_SubscriptionSequence'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '9ff4ef6a-5577-4a24-86a9-08c48a5a8956',
  '572AC8CE-8446-418B-979A-A7EE4E1F5AFD',
  'IDX_AUTO_MJ_FKEY_StoredValueTransaction_RelatedOrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueTransaction_RelatedOrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c5c9624c-76d2-4c65-ad5b-a88cb44ee5bc',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RelatedOrderHeaderID'
WHERE
  "ei"."EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueTransaction_RelatedOrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8e1dd0f6-3341-455b-8f8e-9f14cab85b16',
  '572AC8CE-8446-418B-979A-A7EE4E1F5AFD',
  'IDX_AUTO_MJ_FKEY_StoredValueTransaction_RelatedPaymentID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueTransaction_RelatedPaymentID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '61785c43-316c-4690-97c1-fffa5526c59f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RelatedPaymentID'
WHERE
  "ei"."EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueTransaction_RelatedPaymentID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0e29f6f6-ab10-4670-8448-75288c9d0f23',
  '572AC8CE-8446-418B-979A-A7EE4E1F5AFD',
  'IDX_AUTO_MJ_FKEY_StoredValueTransaction_StoredValueAccountID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueTransaction_StoredValueAccountID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '56e7fd00-5263-4c6f-950a-6b59d845f089',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'StoredValueAccountID'
WHERE
  "ei"."EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_StoredValueTransaction_StoredValueAccountID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0c623f27-d815-463c-8353-69ad2067c114',
  '572AC8CE-8446-418B-979A-A7EE4E1F5AFD',
  'PK_StoredValueTransaction',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'
      AND "existing"."Name" = 'PK_StoredValueTransaction'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '445ba4ac-6e64-4241-9af6-1880583e2acf',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '572AC8CE-8446-418B-979A-A7EE4E1F5AFD'
  AND "ei"."Name" = 'PK_StoredValueTransaction'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2084ddb1-5ad3-4ec7-8242-700a9479f269',
  '577D9989-A672-41F5-ABB2-A44B3ACAC74F',
  'IDX_AUTO_MJ_FKEY_SubscriptionFamily_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionFamily_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0c524ee6-3a8c-45c6-aeb8-8e590ce94a49',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionFamily_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '77fb71e6-5f2c-4007-88a2-59b254d0193f',
  '577D9989-A672-41F5-ABB2-A44B3ACAC74F',
  'PK_SubscriptionFamily',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'
      AND "existing"."Name" = 'PK_SubscriptionFamily'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd7518d72-4c2c-4591-bf86-448fbdf8504f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'
  AND "ei"."Name" = 'PK_SubscriptionFamily'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f6634859-2817-4bd1-bbd5-191c2146c236',
  '577D9989-A672-41F5-ABB2-A44B3ACAC74F',
  'UQ_SubscriptionFamily_Company_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'
      AND "existing"."Name" = 'UQ_SubscriptionFamily_Company_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '12e0f1d2-2ac3-49ed-97bf-47d0e35134c5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'
  AND "ei"."Name" = 'UQ_SubscriptionFamily_Company_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5456d7c4-03ae-4673-a379-2abdbb27e31c',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F'
  AND "ei"."Name" = 'UQ_SubscriptionFamily_Company_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e990b14b-57c0-4f24-90ae-bc47bc5ff55a',
  '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25',
  'IDX_AUTO_MJ_FKEY_ProductPrice_PriceListID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductPrice_PriceListID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e58b1b67-3216-456f-8446-941a84e1778b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PriceListID'
WHERE
  "ei"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductPrice_PriceListID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '3a13a1df-9961-40de-85ad-95448531d919',
  '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25',
  'IDX_AUTO_MJ_FKEY_ProductPrice_ProductCategoryID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductPrice_ProductCategoryID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f627a1c9-f70d-4839-a366-a1676cbb4d82',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductCategoryID'
WHERE
  "ei"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductPrice_ProductCategoryID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '03b2438e-12e8-4cb3-9187-b1fc446d2db0',
  '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25',
  'IDX_AUTO_MJ_FKEY_ProductPrice_ProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductPrice_ProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '769c0188-09b0-4e0f-9820-2e82d959f220',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductPrice_ProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e1f15a29-df81-4534-a051-47d06ec475ca',
  '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25',
  'PK_ProductPrice',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
      AND "existing"."Name" = 'PK_ProductPrice'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6866ad09-34a1-48eb-816a-974bbaf40748',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
  AND "ei"."Name" = 'PK_ProductPrice'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6ae536ba-adc8-43bf-964c-ff9f4095f2a1',
  '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25',
  'UX_ProductPrice_Category_Name',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([ProductCategoryID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
      AND "existing"."Name" = 'UX_ProductPrice_Category_Name'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3f67c61e-68b2-4895-bb77-a3015d436f38',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductCategoryID'
WHERE
  "ei"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
  AND "ei"."Name" = 'UX_ProductPrice_Category_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f011a3a9-893a-4152-a8a5-5171d1911109',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Name'
WHERE
  "ei"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
  AND "ei"."Name" = 'UX_ProductPrice_Category_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '74212d37-6ca8-4151-a195-c9e117b01be1',
  '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25',
  'UX_ProductPrice_Product_Name',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([ProductID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
      AND "existing"."Name" = 'UX_ProductPrice_Product_Name'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '725912d7-561c-4db7-b272-858bea0f744b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
  AND "ei"."Name" = 'UX_ProductPrice_Product_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '002df4a6-7bb5-46a4-ac03-2e818ee38c45',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Name'
WHERE
  "ei"."EntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25'
  AND "ei"."Name" = 'UX_ProductPrice_Product_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4f2f23ab-88e4-4360-a08e-2f6a0aca51a4',
  '609E4679-D662-4ECD-9C54-722B8ACB1724',
  'IDX_AUTO_MJ_FKEY_CheckoutSessionStep_CheckoutSessionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSessionStep_CheckoutSessionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'adb6448f-7305-4c06-ad4e-b1d044597e03',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CheckoutSessionID'
WHERE
  "ei"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSessionStep_CheckoutSessionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'dff296a3-7190-4953-93c5-1f6f95524041',
  '609E4679-D662-4ECD-9C54-722B8ACB1724',
  'IDX_AUTO_MJ_FKEY_CheckoutSessionStep_LastReplayedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSessionStep_LastReplayedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd74e8727-9d52-41bd-aba1-f493b9e7e45d',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'LastReplayedByUserID'
WHERE
  "ei"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSessionStep_LastReplayedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a1e7edc2-2125-4e4e-8567-87686ea9f4f0',
  '609E4679-D662-4ECD-9C54-722B8ACB1724',
  'PK_CheckoutSessionStep',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
      AND "existing"."Name" = 'PK_CheckoutSessionStep'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0593f2c1-68d6-4be5-a2e2-d274c8d64275',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
  AND "ei"."Name" = 'PK_CheckoutSessionStep'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2f4cdcb9-21f8-4124-ab24-4ed914f89b87',
  '609E4679-D662-4ECD-9C54-722B8ACB1724',
  'UQ_CheckoutSessionStep_Session_Step',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
      AND "existing"."Name" = 'UQ_CheckoutSessionStep_Session_Step'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fbf1a9eb-730a-4680-8c3f-f43ce98181e1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CheckoutSessionID'
WHERE
  "ei"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
  AND "ei"."Name" = 'UQ_CheckoutSessionStep_Session_Step'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b44e4d1b-ce29-4079-be3c-e2478ab549e3',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'StepName'
WHERE
  "ei"."EntityID" = '609E4679-D662-4ECD-9C54-722B8ACB1724'
  AND "ei"."Name" = 'UQ_CheckoutSessionStep_Session_Step'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '95f236e6-7412-4d97-9393-e4921a9489ed',
  '646F03F8-C718-4DFF-B83D-F90A079C370D',
  'IDX_AUTO_MJ_FKEY_OrderCompanyPolicy_DefaultPriceListID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderCompanyPolicy_DefaultPriceListID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '07b45c26-a154-49ca-9050-720575b9dd92',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DefaultPriceListID'
WHERE
  "ei"."EntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderCompanyPolicy_DefaultPriceListID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c2c616ba-c511-401c-8dcf-7d4820d587e4',
  '646F03F8-C718-4DFF-B83D-F90A079C370D',
  'PK_OrderCompanyPolicy',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'
      AND "existing"."Name" = 'PK_OrderCompanyPolicy'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '12f6b5f2-d566-4df9-9c9a-fd7ea75ee1ad',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '646F03F8-C718-4DFF-B83D-F90A079C370D'
  AND "ei"."Name" = 'PK_OrderCompanyPolicy'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '73f6cbe8-9582-4565-b47c-ac6c1f935741',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '92aab4c2-9cf8-4425-875a-f3e1a6bbe782',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a774e71b-6a95-4a34-bd94-789325fdf16c',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_DimensionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_DimensionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '79f9052c-4f13-47e7-8190-a2590ce267ee',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DimensionID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_DimensionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4240af17-3a46-4597-a6d1-aa0c0642d143',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_DimensionValueID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_DimensionValueID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a24bf9ed-4a89-4403-92bb-4ae19aad6af3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DimensionValueID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_DimensionValueID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'cd51203c-8790-4b68-b7b0-67a6c5e27b72',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_JournalEntryID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_JournalEntryID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b9b975fd-4245-4bda-b9a6-936b391ec78f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'JournalEntryID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_JournalEntryID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'dc58978a-7cd9-4839-9b6d-2b6edbeda521',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '08755c77-b7f5-42b0-af02-19c31ee4080a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a3dcf8be-5ca5-4278-b0fc-27445f9cce94',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_ParentOrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ParentOrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '56dec545-c0d6-440f-bae0-418f9b308f3c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ParentOrderLineID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ParentOrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '08f02db0-bcc7-4e05-a4b7-0a057e65da76',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_ProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '645c7062-9bd1-4aad-bec1-395c8157d39f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '732d5f61-5783-4d0b-bcbf-918f8b2a664d',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_ProductPriceID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ProductPriceID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd624b568-08c8-45ae-aabc-c357e4231be0',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductPriceID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ProductPriceID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '449c209c-3a23-47ae-bb3f-aa4a0eaf7f0c',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_ReversesOrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ReversesOrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f7a25ac9-3828-4b55-a4fd-a0eb0d22a9d3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ReversesOrderLineID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ReversesOrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c82e2189-b7bd-4a80-89ee-21377573a31b',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_ShipToAddressID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToAddressID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0de252fa-2b8a-40cf-b9a0-f614946d5595',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ShipToAddressID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToAddressID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b4c23a9a-1820-4258-8703-1e1559d5b8ed',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_ShipToOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3e6157e3-0fbb-4c23-8cd2-3fa088d5eff6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ShipToOrganizationID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7dad73ed-e7ae-4dfe-80b6-f3d95f473b18',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_ShipToPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '80ac0249-b9aa-4be5-b7c9-491b619653c3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ShipToPersonID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_ShipToPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c05894f2-aa18-4d7c-8ee1-35533002afc6',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_SourceBundleProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_SourceBundleProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '36146409-6332-4106-8eb7-09fdd62da5e9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceBundleProductID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_SourceBundleProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2d6bbc57-8abd-44af-b389-d262385ecde9',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IDX_AUTO_MJ_FKEY_OrderLine_SubscriptionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_SubscriptionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3d5e5e40-3c35-4cd7-86b7-2845a8ebd95c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLine_SubscriptionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '579031c2-c16f-466b-8704-1797f9f6922e',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IX_OrderLine_ParentOrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  '([ParentOrderLineID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IX_OrderLine_ParentOrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '415b9a12-bb61-46e6-9673-ec7d576529e7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ParentOrderLineID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IX_OrderLine_ParentOrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e033a517-4703-475b-b15a-49735a26e255',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'IX_OrderLine_RenewsSubscription',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  '([RenewsSubscriptionID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'IX_OrderLine_RenewsSubscription'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5c2eb181-dd20-4be7-96ea-79bfa353fbbb',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RenewsSubscriptionID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'IX_OrderLine_RenewsSubscription'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2e800ecb-f197-45fd-bca4-1152c46493ca',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'PK_OrderLine',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'PK_OrderLine'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ff5b09c8-1383-4664-bffb-ea046db10fd7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'PK_OrderLine'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b17d4387-2d02-4ee4-bfcd-97d86d8bd42b',
  '66D82C24-9C9F-4CD6-B019-53C20274AB00',
  'UQ_OrderLine_OrderHeader_LineNumber',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
      AND "existing"."Name" = 'UQ_OrderLine_OrderHeader_LineNumber'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ae420e16-eea4-4986-8c64-f91e982385c9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'UQ_OrderLine_OrderHeader_LineNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3c1f8b63-03ac-4e4d-9bc7-26b1dd4bcd76',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'LineNumber'
WHERE
  "ei"."EntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00'
  AND "ei"."Name" = 'UQ_OrderLine_OrderHeader_LineNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '9b09d3e5-791b-446e-855d-4a56c6a34b27',
  '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
  'IDX_AUTO_MJ_FKEY_ExternalCustomer_BillToOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalCustomer_BillToOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '29d28bc3-63e9-48e7-adda-87948e7950e8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToOrganizationID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalCustomer_BillToOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0ddaa72d-6c17-445b-9893-60c52a3c5619',
  '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
  'IDX_AUTO_MJ_FKEY_ExternalCustomer_BillToPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalCustomer_BillToPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cf118a1c-9907-4bbd-b006-d399c4fe9cdf',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToPersonID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalCustomer_BillToPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '06e8e74f-cb69-4133-8b01-d8557c955874',
  '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
  'IDX_AUTO_MJ_FKEY_ExternalCustomer_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalCustomer_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '45c112bf-f8d5-4237-bb5d-469d60616153',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalCustomer_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '52822964-936d-4d7b-9587-cb8d449544c2',
  '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
  'PK_ExternalCustomer',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
      AND "existing"."Name" = 'PK_ExternalCustomer'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7af2819c-04e8-4507-98a3-e79910f06b93',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'PK_ExternalCustomer'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4c96c19b-ee1e-4ffc-b2bf-14225e5762b7',
  '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
  'UQ_ExternalCustomer_Org',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([BillToOrganizationID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
      AND "existing"."Name" = 'UQ_ExternalCustomer_Org'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f56cb743-a994-41c5-9799-db28bddc5bcb',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'UQ_ExternalCustomer_Org'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '54ebab7e-a597-401b-99b5-a90c7bea9ef4',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToOrganizationID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'UQ_ExternalCustomer_Org'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ed7375e8-8bc0-40f7-97fb-99b94bb5027e',
  '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
  'UQ_ExternalCustomer_Person',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([BillToPersonID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
      AND "existing"."Name" = 'UQ_ExternalCustomer_Person'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '44791a4e-a8b2-4050-81f6-5a58bbe68366',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'UQ_ExternalCustomer_Person'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a0482564-1a81-43a8-9ab1-de09664791ff',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToPersonID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'UQ_ExternalCustomer_Person'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f069530f-7838-491f-96bd-03f5c7120cb8',
  '6F739DCD-46E0-44A1-9A94-51E4E6E849FF',
  'UQ_ExternalCustomer_Ref',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
      AND "existing"."Name" = 'UQ_ExternalCustomer_Ref'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '81728da3-04f0-4b8c-8db1-3243b5441ef9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'UQ_ExternalCustomer_Ref'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '97b44f77-d5d9-4e00-8850-4c581927e333',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ExternalCustomerRef'
WHERE
  "ei"."EntityID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF'
  AND "ei"."Name" = 'UQ_ExternalCustomer_Ref'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b856794d-4337-4278-9d59-e2529e06d5b7',
  '7D7C4D5F-E410-4803-9762-A060C536C098',
  'IDX_AUTO_MJ_FKEY_PaymentIntent_BillToOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentIntent_BillToOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f0de618a-d4e7-42f4-9326-9f48f74ac73e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToOrganizationID'
WHERE
  "ei"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentIntent_BillToOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '77216c33-7613-421a-b64e-40dc95332087',
  '7D7C4D5F-E410-4803-9762-A060C536C098',
  'IDX_AUTO_MJ_FKEY_PaymentIntent_BillToPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentIntent_BillToPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '18be533e-a607-41f8-8b85-9aef35ccfdec',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToPersonID'
WHERE
  "ei"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentIntent_BillToPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '29402cff-cc42-41d2-9c12-676b32ad0d26',
  '7D7C4D5F-E410-4803-9762-A060C536C098',
  'IDX_AUTO_MJ_FKEY_PaymentIntent_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentIntent_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '076f9e18-d626-432e-98b6-479288fbe6a2',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentIntent_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b2d9b350-01be-4b90-ac5a-dfeaab863975',
  '7D7C4D5F-E410-4803-9762-A060C536C098',
  'IDX_AUTO_MJ_FKEY_PaymentIntent_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentIntent_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '656a40b7-f8a0-46b2-8a92-e09f9e1174d5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentIntent_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6d385849-93da-413d-b4b0-8d9e485a8ccf',
  '7D7C4D5F-E410-4803-9762-A060C536C098',
  'PK_PaymentIntent',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
      AND "existing"."Name" = 'PK_PaymentIntent'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '48bb2264-b034-49b9-8c8c-1098d92d9d88',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
  AND "ei"."Name" = 'PK_PaymentIntent'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b5f1f460-b9c2-498f-9085-ff484bc3f41a',
  '7D7C4D5F-E410-4803-9762-A060C536C098',
  'UQ_PaymentIntent_ProviderEventID',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([ProviderEventID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
      AND "existing"."Name" = 'UQ_PaymentIntent_ProviderEventID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6b141fb6-2405-4718-b3a9-2d1ce116c762',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProviderEventID'
WHERE
  "ei"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
  AND "ei"."Name" = 'UQ_PaymentIntent_ProviderEventID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f9be11ca-3e39-41f5-8fe3-95d51c871e2e',
  '7D7C4D5F-E410-4803-9762-A060C536C098',
  'UQ_PaymentIntent_ProviderIntentID',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
      AND "existing"."Name" = 'UQ_PaymentIntent_ProviderIntentID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bd54fa74-b8d4-4923-ab03-cd54a476a2ac',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProviderIntentID'
WHERE
  "ei"."EntityID" = '7D7C4D5F-E410-4803-9762-A060C536C098'
  AND "ei"."Name" = 'UQ_PaymentIntent_ProviderIntentID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1c5d840b-e709-41ea-bdf8-5d905d8cc6ae',
  '83A06268-2C96-400F-9CC8-21EEEF6654D1',
  'IDX_AUTO_MJ_FKEY_PaymentLine_AllocatedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_AllocatedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cc0b0d1c-e372-40e8-8ee8-862d76a82b0c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'AllocatedByUserID'
WHERE
  "ei"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_AllocatedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '9fd77452-de6c-4b8f-a582-8f586f03d8a2',
  '83A06268-2C96-400F-9CC8-21EEEF6654D1',
  'IDX_AUTO_MJ_FKEY_PaymentLine_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fa7a3e33-a82b-4649-8e5c-9b67ffb63c13',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8d84291b-fc93-4e89-9a24-b7df52afba71',
  '83A06268-2C96-400F-9CC8-21EEEF6654D1',
  'IDX_AUTO_MJ_FKEY_PaymentLine_OrderHeaderPaymentScheduleID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_OrderHeaderPaymentScheduleID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5f1dfcbd-4af4-4e10-ad5a-a6cf7d28510c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderPaymentScheduleID'
WHERE
  "ei"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_OrderHeaderPaymentScheduleID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ac8759fa-d018-4af1-9531-cd8eca23fa8d',
  '83A06268-2C96-400F-9CC8-21EEEF6654D1',
  'IDX_AUTO_MJ_FKEY_PaymentLine_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fbfb801d-0717-474a-b071-3cd7a39022cb',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f8bc94f4-676d-4a23-9ac2-df805b75a5ce',
  '83A06268-2C96-400F-9CC8-21EEEF6654D1',
  'IDX_AUTO_MJ_FKEY_PaymentLine_PaymentHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_PaymentHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3280a30f-1c02-4e5e-b79f-d5b961e2667f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentHeaderID'
WHERE
  "ei"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentLine_PaymentHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '63d2d8bb-4c14-47f4-8728-3e4b54740f4f',
  '83A06268-2C96-400F-9CC8-21EEEF6654D1',
  'PK_PaymentLine',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
      AND "existing"."Name" = 'PK_PaymentLine'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '42a907dd-addb-4633-b5d2-1d0a192841d4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'
  AND "ei"."Name" = 'PK_PaymentLine'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '08f56e31-ec0d-4f2f-90a0-a9e96c751831',
  '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8',
  'IDX_AUTO_MJ_FKEY_OrderAdjustment_AuthorizedBySalesAuthorityID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_AuthorizedBySalesAuthorityID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'df0da218-4c6a-4113-bcc0-56e7d5113f8b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'AuthorizedBySalesAuthorityID'
WHERE
  "ei"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_AuthorizedBySalesAuthorityID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'dee2e35f-1451-44ce-bf0b-5c0abcebeb2c',
  '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8',
  'IDX_AUTO_MJ_FKEY_OrderAdjustment_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '93fd848c-d788-46b2-a42f-3b3c936ab348',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '444d1c13-b0de-4090-b4ab-6699ebcc95ef',
  '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8',
  'IDX_AUTO_MJ_FKEY_OrderAdjustment_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '878576b4-c983-4e3f-a019-09484a702216',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '17124e4f-ca98-43ec-863e-fd7dd5c576e4',
  '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8',
  'IDX_AUTO_MJ_FKEY_OrderAdjustment_PromotionCodeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_PromotionCodeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '00a4cf3d-447c-4797-9988-e94e41a384e6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PromotionCodeID'
WHERE
  "ei"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_PromotionCodeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '514861e8-9d7d-4eab-8ba6-ac26f9d30d9a',
  '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8',
  'IDX_AUTO_MJ_FKEY_OrderAdjustment_PromotionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_PromotionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c2daa0fd-361c-41ae-a057-0e403b7f2190',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PromotionID'
WHERE
  "ei"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustment_PromotionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a5587f2f-166e-441a-a7e1-0f4e74b8b44d',
  '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8',
  'PK_OrderAdjustment',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
      AND "existing"."Name" = 'PK_OrderAdjustment'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '647a3d26-4b1b-41e3-9cb2-f5ba29c75956',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '8936D4D1-EB07-4EE8-A7AC-24131A1C48A8'
  AND "ei"."Name" = 'PK_OrderAdjustment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fd930f34-4857-4983-931d-95ad2defb43c',
  '90A1060F-35D6-44A7-9076-A9053BBF60E6',
  'IDX_AUTO_MJ_FKEY_EventOrderLine_PersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EventOrderLine_PersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f735eace-bc2d-40ac-9249-105119d5e0ab',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PersonID'
WHERE
  "ei"."EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EventOrderLine_PersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '30b582a4-0525-4bdd-b159-b2149b78fb1b',
  '90A1060F-35D6-44A7-9076-A9053BBF60E6',
  'PK_EventOrderLine',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'
      AND "existing"."Name" = 'PK_EventOrderLine'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f66aa5aa-1f53-4341-a5b8-be60843177d7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6'
  AND "ei"."Name" = 'PK_EventOrderLine'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '280b1530-aeb7-467e-be07-73f34568ff45',
  '93A09D1A-0859-4F69-BD5F-3B3E6C7A9A88',
  'PK_SubscriptionType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '93A09D1A-0859-4F69-BD5F-3B3E6C7A9A88'
      AND "existing"."Name" = 'PK_SubscriptionType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bf85efcd-6ef5-4d45-8552-2d726dfb204f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '93A09D1A-0859-4F69-BD5F-3B3E6C7A9A88'
  AND "ei"."Name" = 'PK_SubscriptionType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f76bec45-280c-42ad-906a-87b6f228baf3',
  '93A09D1A-0859-4F69-BD5F-3B3E6C7A9A88',
  'UQ_SubscriptionType_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '93A09D1A-0859-4F69-BD5F-3B3E6C7A9A88'
      AND "existing"."Name" = 'UQ_SubscriptionType_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4429d7cb-95b3-45b1-8e4c-df6f0c59d138',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '93A09D1A-0859-4F69-BD5F-3B3E6C7A9A88'
  AND "ei"."Name" = 'UQ_SubscriptionType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '56da906a-0fba-4ac3-88d2-a4ebf7af9b16',
  '9915A9E7-6BC6-4518-BAEA-206B18C86622',
  'IDX_AUTO_MJ_FKEY_ExternalInvoice_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3531ddee-d294-4ed4-9d7f-0de6fce083c6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '49219b1d-6e90-4b4c-9a5a-77b0147dff46',
  '9915A9E7-6BC6-4518-BAEA-206B18C86622',
  'IDX_AUTO_MJ_FKEY_ExternalInvoice_IssuedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_IssuedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '85f34eb9-eea8-42aa-b747-53920f196af9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'IssuedByUserID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_IssuedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fdd3917d-3ff8-45a3-ac12-cee6c9eafef9',
  '9915A9E7-6BC6-4518-BAEA-206B18C86622',
  'IDX_AUTO_MJ_FKEY_ExternalInvoice_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '63adaf7f-f487-474e-8ca3-b78bf0b4b4e5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4393abad-dcb2-41c8-873d-93133a7f229e',
  '9915A9E7-6BC6-4518-BAEA-206B18C86622',
  'IDX_AUTO_MJ_FKEY_ExternalInvoice_OrderHeaderPaymentScheduleID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_OrderHeaderPaymentScheduleID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fa899f17-ddc0-43d2-aa21-a056e3c69322',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderPaymentScheduleID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_OrderHeaderPaymentScheduleID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a06d6e63-89a0-42be-b1bb-8f2e89300974',
  '9915A9E7-6BC6-4518-BAEA-206B18C86622',
  'IDX_AUTO_MJ_FKEY_ExternalInvoice_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4e7a8231-1f86-4a9a-98ff-0bbc1f1fb8fe',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalInvoice_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2df3c2a9-e6ad-4c66-8655-5be7542eb7eb',
  '9915A9E7-6BC6-4518-BAEA-206B18C86622',
  'PK_ExternalInvoice',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
      AND "existing"."Name" = 'PK_ExternalInvoice'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '93839d73-ec25-454f-a6fe-3ae9b1f8b38b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'PK_ExternalInvoice'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '127f7281-8002-4c89-8e91-771273243b75',
  '9915A9E7-6BC6-4518-BAEA-206B18C86622',
  'UQ_ExternalInvoice_LiveUnit',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([Status] IN (N''Sending'', N''Sent''))',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
      AND "existing"."Name" = 'UQ_ExternalInvoice_LiveUnit'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c06826e7-9880-4f53-bc5a-e07a8d93d34c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'UQ_ExternalInvoice_LiveUnit'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd3f4ab7d-84f2-4d4c-a3c8-71d2baabc7f2',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'UQ_ExternalInvoice_LiveUnit'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3f29f740-5696-4e04-8d9c-f9fa2c8eb8b6',
  "ei"."ID",
  "f"."ID",
  NULL,
  3,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'UQ_ExternalInvoice_LiveUnit'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 3
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b2b6d67f-579c-40ae-a9c4-f6d7c6d77def',
  "ei"."ID",
  "f"."ID",
  NULL,
  4,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'UnitScheduleKey'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'UQ_ExternalInvoice_LiveUnit'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 4
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '3842857d-e254-44a0-92f2-fb143e5ba2a3',
  '9915A9E7-6BC6-4518-BAEA-206B18C86622',
  'UQ_ExternalInvoice_Ref',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([ExternalInvoiceRef] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
      AND "existing"."Name" = 'UQ_ExternalInvoice_Ref'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8cc1727c-07ba-4096-ae7f-a98a540777a6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'UQ_ExternalInvoice_Ref'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bea46c33-79b6-413f-960b-f817e6413f90',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ExternalInvoiceRef'
WHERE
  "ei"."EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'
  AND "ei"."Name" = 'UQ_ExternalInvoice_Ref'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '667f37e8-620f-4a83-8b5d-6ceaaef1d375',
  '9AC6B2A9-9695-4CB0-B7BB-BAF12B0DA19F',
  'PK_PromotionType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9AC6B2A9-9695-4CB0-B7BB-BAF12B0DA19F'
      AND "existing"."Name" = 'PK_PromotionType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '22f6113e-61d5-4505-9477-881235e22e05',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '9AC6B2A9-9695-4CB0-B7BB-BAF12B0DA19F'
  AND "ei"."Name" = 'PK_PromotionType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f6e6c4c8-8100-4f79-b7a3-fa5239a8ba9f',
  '9AC6B2A9-9695-4CB0-B7BB-BAF12B0DA19F',
  'UQ_PromotionType_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9AC6B2A9-9695-4CB0-B7BB-BAF12B0DA19F'
      AND "existing"."Name" = 'UQ_PromotionType_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7af83c17-98b5-45ab-b799-5b028a7599b9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '9AC6B2A9-9695-4CB0-B7BB-BAF12B0DA19F'
  AND "ei"."Name" = 'UQ_PromotionType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b2c8fb19-727f-4fbd-89e4-feddd934ef4d',
  '9D092635-F655-4EB3-B462-85BEDDF6C7E5',
  'IDX_AUTO_MJ_FKEY_ProductEntitlement_ProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductEntitlement_ProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f4ee71f0-40dc-4e84-98e5-ec017f383f26',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductEntitlement_ProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6b8beaa9-59d8-4e00-a6dd-113397053fd1',
  '9D092635-F655-4EB3-B462-85BEDDF6C7E5',
  'PK_ProductEntitlement',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5'
      AND "existing"."Name" = 'PK_ProductEntitlement'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '77946e0a-b0a8-4454-bda1-e49b4ed70b1a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5'
  AND "ei"."Name" = 'PK_ProductEntitlement'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '803fbe3b-7813-40fa-9995-7074253d4dbe',
  '9D092635-F655-4EB3-B462-85BEDDF6C7E5',
  'UQ_ProductEntitlement_Product_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5'
      AND "existing"."Name" = 'UQ_ProductEntitlement_Product_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4b07dada-f1b1-4611-b955-b95b7330c50a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5'
  AND "ei"."Name" = 'UQ_ProductEntitlement_Product_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e9920ebd-d873-4646-98d6-eb1f8e7f730f',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5'
  AND "ei"."Name" = 'UQ_ProductEntitlement_Product_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ea951750-9d86-4cc3-87ff-aa9baf5cdb9c',
  '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00',
  'IDX_AUTO_MJ_FKEY_ProductType_DefaultRevenueRecognitionTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductType_DefaultRevenueRecognitionTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '208ed9bb-1ee2-4ca9-b34c-33f181aa7604',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID"
  AND "f"."Name" = 'DefaultRevenueRecognitionTypeID'
WHERE
  "ei"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductType_DefaultRevenueRecognitionTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4372f295-6d73-4619-9fca-272ed19ec394',
  '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00',
  'IDX_AUTO_MJ_FKEY_ProductType_DefaultSubscriptionTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductType_DefaultSubscriptionTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cadc18ea-95df-4fba-a64d-a21dfac2396d',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DefaultSubscriptionTypeID'
WHERE
  "ei"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductType_DefaultSubscriptionTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c958a0c1-de19-4148-9cde-3997056b1e11',
  '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00',
  'PK_ProductType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
      AND "existing"."Name" = 'PK_ProductType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bd7325e5-4f81-4f0a-bd01-e5b54b073089',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
  AND "ei"."Name" = 'PK_ProductType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c7dd1e18-edd3-4bbb-90ea-c8102a5771c2',
  '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00',
  'UQ_ProductType_Code',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([Code] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
      AND "existing"."Name" = 'UQ_ProductType_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8be90bfc-108e-47f6-8b13-2acd2411d024',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
  AND "ei"."Name" = 'UQ_ProductType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1f6e42c4-7c4b-4144-8e7e-76782eb8bdd4',
  '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00',
  'UQ_ProductType_Name',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
      AND "existing"."Name" = 'UQ_ProductType_Name'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '65fd621c-7ec1-4bd9-9ff0-d8b71bf129e1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Name'
WHERE
  "ei"."EntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00'
  AND "ei"."Name" = 'UQ_ProductType_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e47eb291-299a-40b1-87d8-1728c00040ef',
  '9E638C8F-6447-45D9-9137-B24E1047BCE5',
  'IDX_AUTO_MJ_FKEY_EntitlementGrant_BeneficiaryOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_BeneficiaryOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1a53fc00-81a4-475c-8d16-2dad060c4c17',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BeneficiaryOrganizationID'
WHERE
  "ei"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_BeneficiaryOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ff5c288d-60bf-4773-b13d-5685fb427ffe',
  '9E638C8F-6447-45D9-9137-B24E1047BCE5',
  'IDX_AUTO_MJ_FKEY_EntitlementGrant_BeneficiaryPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_BeneficiaryPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c219349b-b757-420b-8145-f84d353337ff',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BeneficiaryPersonID'
WHERE
  "ei"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_BeneficiaryPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '13603869-781d-450a-8b17-cffa4a28a115',
  '9E638C8F-6447-45D9-9137-B24E1047BCE5',
  'IDX_AUTO_MJ_FKEY_EntitlementGrant_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f26c9cdf-c9b7-4b13-ab79-efda6f0845f0',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0cce57cc-12c5-44be-8293-6dffabfef247',
  '9E638C8F-6447-45D9-9137-B24E1047BCE5',
  'IDX_AUTO_MJ_FKEY_EntitlementGrant_ProductEntitlementID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_ProductEntitlementID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '2db84a5c-572c-4733-9ad0-0b254f3fdf8a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductEntitlementID'
WHERE
  "ei"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_ProductEntitlementID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '12f2688e-40d6-4924-a205-9275c76a83ae',
  '9E638C8F-6447-45D9-9137-B24E1047BCE5',
  'IDX_AUTO_MJ_FKEY_EntitlementGrant_SubscriptionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_SubscriptionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a02a8361-0d5e-48b0-ab45-7795f3aca2fb',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionID'
WHERE
  "ei"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_SubscriptionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a9313d2a-8c1f-42c1-80ec-07db18c7d3bc',
  '9E638C8F-6447-45D9-9137-B24E1047BCE5',
  'IDX_AUTO_MJ_FKEY_EntitlementGrant_SubscriptionTermID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_SubscriptionTermID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5c538523-3fc1-405e-9465-4dc81005e783',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionTermID'
WHERE
  "ei"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementGrant_SubscriptionTermID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f71c004c-eb6c-4d4b-8a3c-729f10bba657',
  '9E638C8F-6447-45D9-9137-B24E1047BCE5',
  'PK_EntitlementGrant',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
      AND "existing"."Name" = 'PK_EntitlementGrant'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'dbf840df-0f24-450a-9a55-fe8495cf8ef8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '9E638C8F-6447-45D9-9137-B24E1047BCE5'
  AND "ei"."Name" = 'PK_EntitlementGrant'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd9ead7c5-788d-4efd-80e9-516d82cff6f3',
  '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
  'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_AttestedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_AttestedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '98ed5832-3ee5-4210-b5f4-e36a153f4575',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'AttestedByUserID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_AttestedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'bd27484f-2b7c-44cc-a281-123b83bcd699',
  '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
  'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '551cf08f-426e-422a-8f29-bb7dc6623341',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '289f64e1-265b-41e3-96ce-c5344746ce49',
  '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
  'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_SourceEntityID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_SourceEntityID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '2fc0a1cc-8b3b-4299-b1ba-7ef24a440a3a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceEntityID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_SourceEntityID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '91921e2d-9395-41a8-bf3e-a62c2a758749',
  '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
  'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_SupersedesMeasurementID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_SupersedesMeasurementID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '39f9db50-5555-4b82-9a49-6396169f1b40',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SupersedesMeasurementID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineProgressMeasurement_SupersedesMeasurementID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6161ef2e-7bc2-4e91-91cb-e70024dba106',
  '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
  'IDX_OrderLineProgressMeasurement_SourceEntity_RecordUUID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  '([SourceEntityID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
      AND "existing"."Name" = 'IDX_OrderLineProgressMeasurement_SourceEntity_RecordUUID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'db32fa7b-1902-4295-b6fb-92ee44898ca6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceEntityID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'IDX_OrderLineProgressMeasurement_SourceEntity_RecordUUID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7a6945f9-734f-4be8-b8a2-e0027d39e5c0',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceRecordUUID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'IDX_OrderLineProgressMeasurement_SourceEntity_RecordUUID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6f50ed55-a787-4e7e-bda6-9f3b3b5bdd6a',
  '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
  'PK_OrderLineProgressMeasurement',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
      AND "existing"."Name" = 'PK_OrderLineProgressMeasurement'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fc934d41-541c-4550-a0ea-6c4aa898e210',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'PK_OrderLineProgressMeasurement'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '46a58537-96ef-400a-aa0c-73d0239b7cae',
  '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
  'UQ_OLPM_Period',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([SupersedesMeasurementID] IS NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
      AND "existing"."Name" = 'UQ_OLPM_Period'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '839b9f02-2a39-406e-b040-404ff7bb5b0e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'UQ_OLPM_Period'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '2fbf6177-50b1-48c1-8687-3ceb0ba98765',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'MeasurementDate'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'UQ_OLPM_Period'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '288ad3aa-7b88-498d-b98f-8b7c1d2d5245',
  '9F5508E8-9F4F-4F5D-B991-C98BF0043498',
  'UQ_OLPM_Supersedes',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([SupersedesMeasurementID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
      AND "existing"."Name" = 'UQ_OLPM_Supersedes'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4b90b497-93fa-48e5-bb85-0941acc8e839',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SupersedesMeasurementID'
WHERE
  "ei"."EntityID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498'
  AND "ei"."Name" = 'UQ_OLPM_Supersedes'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e383e639-cf55-4e86-9ec9-72adde65d95a',
  '9FD46312-B70B-4060-A3E9-1CA489E556A9',
  'PK_PriceList',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9FD46312-B70B-4060-A3E9-1CA489E556A9'
      AND "existing"."Name" = 'PK_PriceList'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a06cf011-8f79-4b1a-8c38-65b5a317352a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = '9FD46312-B70B-4060-A3E9-1CA489E556A9'
  AND "ei"."Name" = 'PK_PriceList'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '89c75d4d-3f24-4cd3-bbcf-f6d50703ab6c',
  '9FD46312-B70B-4060-A3E9-1CA489E556A9',
  'UQ_PriceList_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = '9FD46312-B70B-4060-A3E9-1CA489E556A9'
      AND "existing"."Name" = 'UQ_PriceList_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '37a5eafa-a9b6-4924-b370-3c6531b490dc',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = '9FD46312-B70B-4060-A3E9-1CA489E556A9'
  AND "ei"."Name" = 'UQ_PriceList_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1e714294-7623-439d-9f8b-5b503fda2ee5',
  'A43999B7-1427-4F1A-B366-DF7F7A389ABA',
  'IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderHeaderPaymentScheduleID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderHeaderPaymentScheduleID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b99f31b0-bdb3-4b47-8b04-e40bfb5eec86',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderPaymentScheduleID'
WHERE
  "ei"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderHeaderPaymentScheduleID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '396c7230-296c-4526-8d06-79260ffeb0fe',
  'A43999B7-1427-4F1A-B366-DF7F7A389ABA',
  'IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '07b9d7f8-03a2-4a3b-a202-422bcf8c7cb2',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_InstalmentLineAllocation_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7bed29a5-e31f-4f69-bf76-99dddbb55a52',
  'A43999B7-1427-4F1A-B366-DF7F7A389ABA',
  'PK_InstalmentLineAllocation',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
      AND "existing"."Name" = 'PK_InstalmentLineAllocation'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '593d32b4-128f-4f9c-ae8b-e0bb5c156309',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
  AND "ei"."Name" = 'PK_InstalmentLineAllocation'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '75b6d4b5-e332-4446-9de2-5cb1d20987b0',
  'A43999B7-1427-4F1A-B366-DF7F7A389ABA',
  'UQ_InstalmentLineAllocation_Schedule_Line',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
      AND "existing"."Name" = 'UQ_InstalmentLineAllocation_Schedule_Line'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'dedf187e-784b-479e-9c22-b6dbe1538638',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderPaymentScheduleID'
WHERE
  "ei"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
  AND "ei"."Name" = 'UQ_InstalmentLineAllocation_Schedule_Line'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd35be36b-399f-4c55-aa75-9ddae4a50fc5',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'
  AND "ei"."Name" = 'UQ_InstalmentLineAllocation_Schedule_Line'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8883adc3-0817-4d7e-b26d-a02b6992988f',
  'AAA87268-A880-44BA-AFFE-173A89FC1EEA',
  'IDX_AUTO_MJ_FKEY_OutboundDelivery_OutboundEventID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OutboundDelivery_OutboundEventID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bdaf8f60-321d-4d4f-85d9-b7289d0e4ce9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OutboundEventID'
WHERE
  "ei"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OutboundDelivery_OutboundEventID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '145ea34a-71b1-4f00-9f69-c5a266f14356',
  'AAA87268-A880-44BA-AFFE-173A89FC1EEA',
  'IX_OutboundDelivery_Due',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
      AND "existing"."Name" = 'IX_OutboundDelivery_Due'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '57aad4a0-33c1-4cdd-ad9e-ee0aaac89ba3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Status'
WHERE
  "ei"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
  AND "ei"."Name" = 'IX_OutboundDelivery_Due'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '79765956-9d08-463a-b29f-c0553c79b0d1',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'NextAttemptAt'
WHERE
  "ei"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
  AND "ei"."Name" = 'IX_OutboundDelivery_Due'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'cd24db39-7e76-4efa-ab37-8c250cbffead',
  'AAA87268-A880-44BA-AFFE-173A89FC1EEA',
  'PK_OutboundDelivery',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
      AND "existing"."Name" = 'PK_OutboundDelivery'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '06395072-6093-4441-9cfd-0dee87b54903',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
  AND "ei"."Name" = 'PK_OutboundDelivery'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4431a9b5-a30e-4a1b-a40b-ccf7370fb102',
  'AAA87268-A880-44BA-AFFE-173A89FC1EEA',
  'UQ_OutboundDelivery_Event_Consumer',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
      AND "existing"."Name" = 'UQ_OutboundDelivery_Event_Consumer'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '54049f89-0295-40b7-af6b-9e35acbe3dfc',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OutboundEventID'
WHERE
  "ei"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
  AND "ei"."Name" = 'UQ_OutboundDelivery_Event_Consumer'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '2dd66be7-f18e-4106-a3f9-ee1cef6429c6',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ConsumerKey'
WHERE
  "ei"."EntityID" = 'AAA87268-A880-44BA-AFFE-173A89FC1EEA'
  AND "ei"."Name" = 'UQ_OutboundDelivery_Event_Consumer'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b58a36ef-2bc0-4e0d-a954-5453dbe598d1',
  'AF2EAF51-4097-425F-BAAE-DB3773F5EF03',
  'IDX_AUTO_MJ_FKEY_PaymentProviderPrice_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProviderPrice_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '70ef13a8-2371-48a2-a036-90007e57e754',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProviderPrice_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8306b999-1d9c-432a-b983-9dabbfb99c67',
  'AF2EAF51-4097-425F-BAAE-DB3773F5EF03',
  'IDX_AUTO_MJ_FKEY_PaymentProviderPrice_ProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProviderPrice_ProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '970f6750-7b40-4494-94fd-4593de69c48b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProviderPrice_ProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fbdd24b8-ceea-46db-b7e4-a577fb6f3645',
  'AF2EAF51-4097-425F-BAAE-DB3773F5EF03',
  'PK_PaymentProviderPrice',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
      AND "existing"."Name" = 'PK_PaymentProviderPrice'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bc5f4d1b-2d97-40e3-bce6-350ca6f8280e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
  AND "ei"."Name" = 'PK_PaymentProviderPrice'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '60b11fea-7c68-45b3-a18f-7677eb4445cd',
  'AF2EAF51-4097-425F-BAAE-DB3773F5EF03',
  'UQ_PaymentProviderPrice_NewSubscriptionProduct',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([UseForNewSubscriptions]=(1) AND [IsActive]=(1))',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
      AND "existing"."Name" = 'UQ_PaymentProviderPrice_NewSubscriptionProduct'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e7f9fe87-9243-4293-974d-8bfef172be9a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
  AND "ei"."Name" = 'UQ_PaymentProviderPrice_NewSubscriptionProduct'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f404d7ea-3e5b-4d5c-994f-9b7bf744fec5',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
  AND "ei"."Name" = 'UQ_PaymentProviderPrice_NewSubscriptionProduct'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ac16502c-b213-4f03-8d54-6b8a3fe4c798',
  'AF2EAF51-4097-425F-BAAE-DB3773F5EF03',
  'UQ_PaymentProviderPrice_Provider_Price',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
      AND "existing"."Name" = 'UQ_PaymentProviderPrice_Provider_Price'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4ca6cd15-a0b5-4f21-b85f-9e24d70d737c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
  AND "ei"."Name" = 'UQ_PaymentProviderPrice_Provider_Price'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6c16decd-3673-49b6-99e9-3dcc17e047ed',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProviderPriceID'
WHERE
  "ei"."EntityID" = 'AF2EAF51-4097-425F-BAAE-DB3773F5EF03'
  AND "ei"."Name" = 'UQ_PaymentProviderPrice_Provider_Price'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd302132a-5615-42c1-9bc2-cc7177da5c07',
  'B090A662-A97A-4748-B109-2FA716C14651',
  'IDX_AUTO_MJ_FKEY_EventProduct_VenueAddressID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EventProduct_VenueAddressID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f261fe2b-4d55-441b-94d5-44a3312c1128',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'VenueAddressID'
WHERE
  "ei"."EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EventProduct_VenueAddressID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '667fdaa4-1fc6-4645-9f30-f278d7363c89',
  'B090A662-A97A-4748-B109-2FA716C14651',
  'PK_EventProduct',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651'
      AND "existing"."Name" = 'PK_EventProduct'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0323793b-34a4-45d3-a0c7-8e9dfc59b5ee',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651'
  AND "ei"."Name" = 'PK_EventProduct'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4f60d988-5504-4b5b-ba45-422de0a342c9',
  'B09B73AA-FC79-4382-88A3-02576657EFF3',
  'IDX_AUTO_MJ_FKEY_PriceListAssignment_OrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PriceListAssignment_OrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '975bfc54-f35c-4f83-a37b-a3227272d8cd',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrganizationID'
WHERE
  "ei"."EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PriceListAssignment_OrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '3db5438b-1692-4c32-9dcf-411fc5d79f53',
  'B09B73AA-FC79-4382-88A3-02576657EFF3',
  'IDX_AUTO_MJ_FKEY_PriceListAssignment_PersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PriceListAssignment_PersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6e3aaa91-3feb-4942-9792-6e3f4b10678d',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PersonID'
WHERE
  "ei"."EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PriceListAssignment_PersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '23826a6c-ca26-404f-a4ab-e575521d582a',
  'B09B73AA-FC79-4382-88A3-02576657EFF3',
  'IDX_AUTO_MJ_FKEY_PriceListAssignment_PriceListID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PriceListAssignment_PriceListID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4f717ea0-6f04-48c1-bf20-45f1e85efcdb',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PriceListID'
WHERE
  "ei"."EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PriceListAssignment_PriceListID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '934c9661-93f3-4245-9faf-0d478902fca0',
  'B09B73AA-FC79-4382-88A3-02576657EFF3',
  'PK_PriceListAssignment',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'
      AND "existing"."Name" = 'PK_PriceListAssignment'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8d440504-6f00-47d1-a61b-0c80dc5bc53f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'B09B73AA-FC79-4382-88A3-02576657EFF3'
  AND "ei"."Name" = 'PK_PriceListAssignment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6aa3dea5-68a4-402f-822d-a466e2067e6f',
  'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3',
  'IDX_AUTO_MJ_FKEY_ProductCategory_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductCategory_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '63bdae11-4943-4977-93e6-8c90a5860c10',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductCategory_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '81b34187-6dee-4619-a532-ffa49bbadf07',
  'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3',
  'IDX_AUTO_MJ_FKEY_ProductCategory_ParentProductCategoryID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductCategory_ParentProductCategoryID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a7050cc0-e5ed-49f5-b5a0-8defb07a0a16',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ParentProductCategoryID'
WHERE
  "ei"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductCategory_ParentProductCategoryID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1333dc82-3330-4cd5-b409-7edb103d1491',
  'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3',
  'PK_ProductCategory',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
      AND "existing"."Name" = 'PK_ProductCategory'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8f604339-4059-4ad5-972b-1801744526e7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
  AND "ei"."Name" = 'PK_ProductCategory'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e49b42fa-7a1b-4dc5-a37b-07b159e5d95d',
  'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3',
  'UQ_ProductCategory_Company_Code',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([Code] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
      AND "existing"."Name" = 'UQ_ProductCategory_Company_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4e61fa79-4853-46a7-abbf-51600512d461',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
  AND "ei"."Name" = 'UQ_ProductCategory_Company_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ae248586-2696-4cd0-a3f4-e070bc620bef',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3'
  AND "ei"."Name" = 'UQ_ProductCategory_Company_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd22b5578-0d54-453f-b0d9-cfda85ed9371',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'IDX_AUTO_MJ_FKEY_Product_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Product_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f69b050c-2e76-4358-995c-298512f3c1b4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Product_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ede3ca3f-22b5-4fe6-8f61-63c5e6333e89',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'IDX_AUTO_MJ_FKEY_Product_ProductCategoryID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Product_ProductCategoryID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9bb6489f-8173-4502-bd01-169489e6bbb7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductCategoryID'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Product_ProductCategoryID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c6e87449-f990-4b00-858b-97515d776c84',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'IDX_AUTO_MJ_FKEY_Product_ProductTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Product_ProductTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '46f93cb6-9152-47fe-bfde-22c488a37933',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductTypeID'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Product_ProductTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b7c3566c-1d42-436b-9af0-b6107425f17f',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'IDX_AUTO_MJ_FKEY_Product_RevenueRecognitionTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Product_RevenueRecognitionTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'acd1731b-9969-4d67-941d-32bbf8a89492',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RevenueRecognitionTypeID'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Product_RevenueRecognitionTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '565672cb-7293-4465-84b3-5591b1c2c2a6',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'IDX_AUTO_MJ_FKEY_Product_SubscriptionFamilyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Product_SubscriptionFamilyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8e4f05db-cf9c-4627-bbef-6ee592f959e6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionFamilyID'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Product_SubscriptionFamilyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'de213e27-54b0-4a49-b92f-745833f8838a',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'IDX_AUTO_MJ_FKEY_Product_SubscriptionTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Product_SubscriptionTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7bdc8486-9000-4046-ae02-f8a650e936f1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionTypeID'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Product_SubscriptionTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '38fa6335-b984-4df3-8014-e3036f6f35b9',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'IDX_AUTO_MJ_FKEY_Product_SuccessorProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Product_SuccessorProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '97141f14-770b-4089-8735-eb4b4f852a21',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SuccessorProductID'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Product_SuccessorProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '5bfa05a5-62a1-421d-890b-b66c65b16d2e',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'PK_Product',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'PK_Product'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1922c5ca-0f47-4cfc-85af-675a0fbdf819',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'PK_Product'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b0e423ac-47ce-4e2e-86f6-d7c8fdc5a84a',
  'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',
  'UQ_Product_SKU',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([SKU] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
      AND "existing"."Name" = 'UQ_Product_SKU'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '641678e8-3b8f-46f5-a1be-fe10d61be3c9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SKU'
WHERE
  "ei"."EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'
  AND "ei"."Name" = 'UQ_Product_SKU'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '57d0159e-e26a-4a18-a9b7-5816bd17103a',
  'B611425A-630F-4CF7-A639-02E5C938923A',
  'PK_RevenueRecognitionType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B611425A-630F-4CF7-A639-02E5C938923A'
      AND "existing"."Name" = 'PK_RevenueRecognitionType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'dc41f153-8d26-41ad-b4c2-bad27c67b826',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'B611425A-630F-4CF7-A639-02E5C938923A'
  AND "ei"."Name" = 'PK_RevenueRecognitionType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '00b6f78d-47f6-4007-b151-df87d1207b0a',
  'B611425A-630F-4CF7-A639-02E5C938923A',
  'UQ_RevenueRecognitionType_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B611425A-630F-4CF7-A639-02E5C938923A'
      AND "existing"."Name" = 'UQ_RevenueRecognitionType_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '46c47da5-808c-494f-8dac-07673e13d22e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = 'B611425A-630F-4CF7-A639-02E5C938923A'
  AND "ei"."Name" = 'UQ_RevenueRecognitionType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b5de7173-1691-48e6-b00c-ae5feb807d4e',
  'B6B98602-B619-42F6-AE10-ECA962693360',
  'IDX_AUTO_MJ_FKEY_ProductBundleItem_BundleProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductBundleItem_BundleProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a6a3e391-a14a-47b9-985a-bf06d44d41de',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BundleProductID'
WHERE
  "ei"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductBundleItem_BundleProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '84ff46d2-955e-4e93-8b32-d92130e32b78',
  'B6B98602-B619-42F6-AE10-ECA962693360',
  'IDX_AUTO_MJ_FKEY_ProductBundleItem_ComponentProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ProductBundleItem_ComponentProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4b2e8216-0b82-4e05-b0f4-7980e0af276a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ComponentProductID'
WHERE
  "ei"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ProductBundleItem_ComponentProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '50f42594-e545-4cf5-93b9-aad16a65d0af',
  'B6B98602-B619-42F6-AE10-ECA962693360',
  'PK_ProductBundleItem',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
      AND "existing"."Name" = 'PK_ProductBundleItem'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3b344d11-0c94-41c6-a2b5-3736b06c9649',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
  AND "ei"."Name" = 'PK_ProductBundleItem'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2ecd229c-25ee-4338-8ba3-7bd30d21b058',
  'B6B98602-B619-42F6-AE10-ECA962693360',
  'UQ_ProductBundleItem_Pair',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
      AND "existing"."Name" = 'UQ_ProductBundleItem_Pair'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5a90b902-8f90-4a12-a15d-c90699e067de',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BundleProductID'
WHERE
  "ei"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
  AND "ei"."Name" = 'UQ_ProductBundleItem_Pair'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6dedf1d3-e553-4184-96ef-ef9e97e992dd',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ComponentProductID'
WHERE
  "ei"."EntityID" = 'B6B98602-B619-42F6-AE10-ECA962693360'
  AND "ei"."Name" = 'UQ_ProductBundleItem_Pair'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd7fa29d5-2f11-4c71-8ad5-3d91ce1f7d92',
  'BA50DDD3-3B17-4E85-8102-D3E96BB820C9',
  'IDX_AUTO_MJ_FKEY_OrderLineDimension_DimensionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineDimension_DimensionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4f19f914-ecac-48d8-af82-3efb2616a3b5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DimensionID'
WHERE
  "ei"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineDimension_DimensionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '513540f9-9da3-462c-8b9e-d7b75a2d2e82',
  'BA50DDD3-3B17-4E85-8102-D3E96BB820C9',
  'IDX_AUTO_MJ_FKEY_OrderLineDimension_DimensionValueID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineDimension_DimensionValueID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1987f8fb-c391-4f26-bbbd-3ef17522709e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DimensionValueID'
WHERE
  "ei"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineDimension_DimensionValueID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e1ac275e-7cff-49c0-bf20-3b43a0819e8e',
  'BA50DDD3-3B17-4E85-8102-D3E96BB820C9',
  'IDX_AUTO_MJ_FKEY_OrderLineDimension_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineDimension_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b76a544c-a802-49e7-828e-bbc013e01191',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineDimension_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a5e6cfba-9996-4aa8-9cb6-c6654b5b841f',
  'BA50DDD3-3B17-4E85-8102-D3E96BB820C9',
  'PK_OrderLineDimension',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
      AND "existing"."Name" = 'PK_OrderLineDimension'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e2ccd116-06e5-48e0-a817-89e31a14f83d',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
  AND "ei"."Name" = 'PK_OrderLineDimension'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '5994ca90-510f-48e2-ae57-9cda28328971',
  'BA50DDD3-3B17-4E85-8102-D3E96BB820C9',
  'UQ_OrderLineDimension_Line_Dimension',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
      AND "existing"."Name" = 'UQ_OrderLineDimension_Line_Dimension'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '354b178d-32d7-43fc-8413-90dd59b544fb',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
  AND "ei"."Name" = 'UQ_OrderLineDimension_Line_Dimension'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9ce222a2-f3d6-4bb1-9c85-dc968086b2f7',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DimensionID'
WHERE
  "ei"."EntityID" = 'BA50DDD3-3B17-4E85-8102-D3E96BB820C9'
  AND "ei"."Name" = 'UQ_OrderLineDimension_Line_Dimension'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '07697bc0-eb89-47f4-947b-122088bf1677',
  'BB027C31-4A48-4394-BEF0-C92A09C0E2B2',
  'IDX_AUTO_MJ_FKEY_Promotion_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Promotion_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c32cd9ca-07d6-49c0-891f-bd044b2a29a7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Promotion_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2acf9015-080f-4b47-9e76-1217535419db',
  'BB027C31-4A48-4394-BEF0-C92A09C0E2B2',
  'IDX_AUTO_MJ_FKEY_Promotion_PromotionTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Promotion_PromotionTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8f522367-cd0d-43a5-b003-506e3550e944',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PromotionTypeID'
WHERE
  "ei"."EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Promotion_PromotionTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fe752cfc-4e95-4141-8168-99e2f652ac6b',
  'BB027C31-4A48-4394-BEF0-C92A09C0E2B2',
  'PK_Promotion',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'
      AND "existing"."Name" = 'PK_Promotion'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '2e48b5a5-5090-4f57-a963-c69772d0a71f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'
  AND "ei"."Name" = 'PK_Promotion'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd81b1dad-b997-4862-abd6-66d71f6fced2',
  'BB027C31-4A48-4394-BEF0-C92A09C0E2B2',
  'UQ_Promotion_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'
      AND "existing"."Name" = 'UQ_Promotion_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ae887021-8817-4e25-9265-836f2fb12e81',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = 'BB027C31-4A48-4394-BEF0-C92A09C0E2B2'
  AND "ei"."Name" = 'UQ_Promotion_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ee823bd7-9da1-4f0d-901c-44cee42b5c25',
  'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D',
  'IDX_AUTO_MJ_FKEY_ExternalPayment_PaymentHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalPayment_PaymentHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3f28eaac-3466-4518-b48f-39be4b0ed8c6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentHeaderID'
WHERE
  "ei"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalPayment_PaymentHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '30d0bf91-b424-47fd-b177-cc6114c7a0f2',
  'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D',
  'IDX_AUTO_MJ_FKEY_ExternalPayment_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalPayment_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'deffad3a-bca8-47d9-9513-b9916ef5e1a1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ExternalPayment_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '9da0dfcf-0da1-4d3f-a1b2-7ce1fcd8d2a3',
  'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D',
  'PK_ExternalPayment',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
      AND "existing"."Name" = 'PK_ExternalPayment'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '96a7550e-957a-4c8c-ad27-b8e9a44257c8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
  AND "ei"."Name" = 'PK_ExternalPayment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e7141d24-abb4-4648-a04b-9ba7fabae64e',
  'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D',
  'UQ_ExternalPayment_Ref',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
      AND "existing"."Name" = 'UQ_ExternalPayment_Ref'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fb514ebe-7896-4a0d-8708-e0912052441a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
  AND "ei"."Name" = 'UQ_ExternalPayment_Ref'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '952cbc04-fedc-47cd-ad5f-511cc64ca2e9',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ExternalPaymentRef'
WHERE
  "ei"."EntityID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D'
  AND "ei"."Name" = 'UQ_ExternalPayment_Ref'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '714ab8fd-8d5c-4bec-bed1-07e28c799dec',
  'C2778F51-CA0A-45CD-AD39-202307D83D9A',
  'PK_PaymentProviderType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2778F51-CA0A-45CD-AD39-202307D83D9A'
      AND "existing"."Name" = 'PK_PaymentProviderType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9cdfb75c-a5b3-4482-8def-ee2eb328a637',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'C2778F51-CA0A-45CD-AD39-202307D83D9A'
  AND "ei"."Name" = 'PK_PaymentProviderType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1d1f81a6-89c6-4885-8b27-bfff2ada468a',
  'C2778F51-CA0A-45CD-AD39-202307D83D9A',
  'UQ_PaymentProviderType_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2778F51-CA0A-45CD-AD39-202307D83D9A'
      AND "existing"."Name" = 'UQ_PaymentProviderType_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7a964f12-0d7e-4178-ae59-25d690b513d4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = 'C2778F51-CA0A-45CD-AD39-202307D83D9A'
  AND "ei"."Name" = 'UQ_PaymentProviderType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '37d60d17-4490-4af5-9f1d-b6d2c6674d9b',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'IDX_AUTO_MJ_FKEY_CheckoutSession_CheckoutWidgetID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_CheckoutWidgetID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'adbf2e37-622d-4804-9516-16e82e26989a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CheckoutWidgetID'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_CheckoutWidgetID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '205241a0-5732-4449-a9c5-3bd7096b381e',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'IDX_AUTO_MJ_FKEY_CheckoutSession_DistributionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_DistributionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'be7cc7ec-c708-4641-9273-596684aa139e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DistributionID'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_DistributionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a8472576-82b4-49e7-af1c-90e2c85877ce',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'IDX_AUTO_MJ_FKEY_CheckoutSession_DraftOrderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_DraftOrderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '398def10-ecf1-47a2-968e-b5dc6672bbfd',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DraftOrderID'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_DraftOrderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b8d6777b-44a0-41de-afbd-f53834f6c17e',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'IDX_AUTO_MJ_FKEY_CheckoutSession_PaymentIntentID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_PaymentIntentID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ba1348ad-4a3b-4306-8b52-9e572bb294b3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentIntentID'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_PaymentIntentID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e287995e-d387-4842-9c37-6ce8fd4325f5',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'IDX_AUTO_MJ_FKEY_CheckoutSession_PersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_PersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '628e0010-dfb0-4f5c-9c43-4f8b733c7329',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PersonID'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutSession_PersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7f8a99e2-53a3-488c-b730-662f5f4ff667',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'IX_CheckoutSession_CheckoutWidgetID_Status',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'IX_CheckoutSession_CheckoutWidgetID_Status'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b0c8bf24-12b2-4794-9a48-4b7f7331b783',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CheckoutWidgetID'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IX_CheckoutSession_CheckoutWidgetID_Status'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '98c69164-d6bc-4b3d-9a10-5aa8f21d46e4',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Status'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IX_CheckoutSession_CheckoutWidgetID_Status'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fb486e03-b021-4fd4-8a10-7d9f7b572673',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'IX_CheckoutSession_ClientSessionKey_Status',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'IX_CheckoutSession_ClientSessionKey_Status'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0453746f-ba14-419c-bb09-148b24440ec4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ClientSessionKey'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IX_CheckoutSession_ClientSessionKey_Status'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8aca68c9-f25a-4450-affd-fc369e15244c',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Status'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'IX_CheckoutSession_ClientSessionKey_Status'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7056c070-7a2d-42be-a316-a5c7e88704ca',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'PK_CheckoutSession',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'PK_CheckoutSession'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b20de081-9d5f-489d-ba51-9f3e5757f29f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'PK_CheckoutSession'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '70009067-2e38-448a-93e6-2ff8cbbf5586',
  'C2F418C4-8239-4486-B036-0BC4EAE4D24E',
  'UX_CheckoutSession_OpenPerClientKey',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([Status]=N''Open'' AND [DraftOrderID] IS NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
      AND "existing"."Name" = 'UX_CheckoutSession_OpenPerClientKey'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9c4456d6-bdf5-4e86-8ce6-b0c2cc272d13',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CheckoutWidgetID'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'UX_CheckoutSession_OpenPerClientKey'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '37b4b764-36a0-406d-b957-67f9e8632b62',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ClientSessionKey'
WHERE
  "ei"."EntityID" = 'C2F418C4-8239-4486-B036-0BC4EAE4D24E'
  AND "ei"."Name" = 'UX_CheckoutSession_OpenPerClientKey'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b67fc75e-aa61-4f7c-82b0-06cb9518bf54',
  'C96F379A-3E15-4DE5-BA94-4ECC90960C6D',
  'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_OwnerOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_OwnerOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '55dbe43d-517f-4735-a392-232f6491ed0a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OwnerOrganizationID'
WHERE
  "ei"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_OwnerOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a858e6e1-9c1f-4921-8030-ac3103cefeed',
  'C96F379A-3E15-4DE5-BA94-4ECC90960C6D',
  'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_OwnerPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_OwnerPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '61ad262b-2ec0-4fbe-acef-605fb617329a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OwnerPersonID'
WHERE
  "ei"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_OwnerPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8227e9ca-d78e-49c9-b265-71173755aeba',
  'C96F379A-3E15-4DE5-BA94-4ECC90960C6D',
  'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_PaymentDetailID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_PaymentDetailID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ee367124-c7ae-4ee2-93f4-b8d8ba5fe976',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentDetailID'
WHERE
  "ei"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerPaymentMethod_PaymentDetailID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a88e3101-1ac2-443f-9fd2-14d3d3543645',
  'C96F379A-3E15-4DE5-BA94-4ECC90960C6D',
  'PK_CustomerPaymentMethod',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
      AND "existing"."Name" = 'PK_CustomerPaymentMethod'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '963e4b2d-bf99-4315-987a-dd18d9b29c40',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
  AND "ei"."Name" = 'PK_CustomerPaymentMethod'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1a20b122-a929-49b1-b422-361ac9c36b8e',
  'C96F379A-3E15-4DE5-BA94-4ECC90960C6D',
  'UQ_CustomerPaymentMethod_PaymentDetail',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
      AND "existing"."Name" = 'UQ_CustomerPaymentMethod_PaymentDetail'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '12bd7a28-067b-45e7-bf15-e81f0b200337',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentDetailID'
WHERE
  "ei"."EntityID" = 'C96F379A-3E15-4DE5-BA94-4ECC90960C6D'
  AND "ei"."Name" = 'UQ_CustomerPaymentMethod_PaymentDetail'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e06b3cb6-2f06-4831-af4a-ae9e68644217',
  'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE',
  'IDX_AUTO_MJ_FKEY_CheckoutWidget_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutWidget_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cba2338a-3b17-4483-bd9d-3da2af3dfa5b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CheckoutWidget_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'cd167a33-fdcf-485f-9381-6bce48131c4b',
  'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE',
  'PK_CheckoutWidget',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'
      AND "existing"."Name" = 'PK_CheckoutWidget'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8957b76e-2ed6-4639-9221-4251ef723855',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'CC67C1C1-7A85-4342-ADA2-82FDDDE138EE'
  AND "ei"."Name" = 'PK_CheckoutWidget'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '5ae0c6dc-10e3-419f-9bbc-abe1496648d4',
  'CC876FF9-D182-498D-8D34-E109ADF56A0E',
  'IDX_AUTO_MJ_FKEY_PaymentProviderSyncState_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProviderSyncState_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e95a237d-f392-475d-b737-de5b594a7834',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProviderSyncState_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '181d3d9c-f325-4960-9222-c5f5b3b1f852',
  'CC876FF9-D182-498D-8D34-E109ADF56A0E',
  'PK_PaymentProviderSyncState',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
      AND "existing"."Name" = 'PK_PaymentProviderSyncState'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6f104fa4-0f5c-4cd1-b09a-0106d4365490',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
  AND "ei"."Name" = 'PK_PaymentProviderSyncState'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '94eacff0-c714-4ad9-81e8-c7e01c698e23',
  'CC876FF9-D182-498D-8D34-E109ADF56A0E',
  'UQ_PaymentProviderSyncState',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
      AND "existing"."Name" = 'UQ_PaymentProviderSyncState'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '162fe03f-a05e-444a-8675-752c35ea3fb2',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
  AND "ei"."Name" = 'UQ_PaymentProviderSyncState'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ef08f954-4668-4134-9476-813660a65374',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ObjectName'
WHERE
  "ei"."EntityID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E'
  AND "ei"."Name" = 'UQ_PaymentProviderSyncState'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '410b2d9a-18f7-4757-9747-59425e0f2259',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_BillToOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_BillToOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '83dbcc24-fecb-4a2b-8aa2-0abf1612f801',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToOrganizationID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_BillToOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'acb43c11-e505-46f7-aa35-78bcd84493ae',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_BillToPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_BillToPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '42ac47de-07da-47f8-961e-8632833301c3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToPersonID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_BillToPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'eac75ec6-7adc-4930-9f13-313f6a2f9be0',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_JournalEntryID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_JournalEntryID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'da5f866b-3b4a-4b48-9a53-9efd9f4e7848',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'JournalEntryID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_JournalEntryID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '709e83ff-8cba-4798-a732-eab380c6116f',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentDetailID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentDetailID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a4c850cc-ffd1-442b-8c5a-f0821340e05c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentDetailID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentDetailID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6bee2e99-5f80-40fc-8336-b0e91a37c246',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentIntentID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentIntentID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1dc92c5b-ea7c-457a-b30a-e761102c3295',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentIntentID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentIntentID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6a7b662a-39c2-4cd7-b424-855d63512002',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fc6e8ef4-0f69-46f6-9dbd-cfc545ebcae1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'be5c6104-5f37-4959-85fb-8bc7fc7c9338',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9621bc6c-6225-4e37-bbee-70f62902aa79',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentTypeID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_PaymentTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '73732d1f-2101-4438-b979-8f7ddeed7836',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_ReceivingCompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_ReceivingCompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '868d6384-ad99-4476-aeaf-25a504792c17',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ReceivingCompanyID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_ReceivingCompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4902f6d4-434a-408a-929c-2ac378fd10bc',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'IDX_AUTO_MJ_FKEY_PaymentHeader_ReversesPaymentHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_ReversesPaymentHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c7090d67-8e5c-442e-b662-92b1fb564937',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ReversesPaymentHeaderID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentHeader_ReversesPaymentHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '07ecded1-9293-4897-b084-8b512575d9c9',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'PK_PaymentHeader',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'PK_PaymentHeader'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '36884fd6-a201-4b9d-88a2-4e2befc7b65b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'PK_PaymentHeader'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ad2cca7a-cdf0-4ffa-92c0-dd4d412aa8ec',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'UQ_PaymentHeader_PaymentDetail',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([PaymentDetailID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'UQ_PaymentHeader_PaymentDetail'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7477bfe5-6514-44cc-9b7d-70ff6eed7c8a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentDetailID'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'UQ_PaymentHeader_PaymentDetail'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '64afa53f-92b5-4cc9-b67f-ec9e1067dba2',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'UQ_PaymentHeader_PaymentNumber',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'UQ_PaymentHeader_PaymentNumber'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8bb698c7-bd01-4c27-9b1f-138248b50c7b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentNumber'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'UQ_PaymentHeader_PaymentNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'da146684-2604-469d-a975-a1933d10b009',
  'CE97BF15-F7C6-4C50-A744-A89C714A4DDD',
  'UX_PaymentHeader_IdempotencyKey',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([IdempotencyKey] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
      AND "existing"."Name" = 'UX_PaymentHeader_IdempotencyKey'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ed7beed7-56d5-44a0-875f-f1cb9834405c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'IdempotencyKey'
WHERE
  "ei"."EntityID" = 'CE97BF15-F7C6-4C50-A744-A89C714A4DDD'
  AND "ei"."Name" = 'UX_PaymentHeader_IdempotencyKey'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '998cb80c-5069-4e9c-8af4-9df22ba93df5',
  'D024EA5C-F1A4-4202-B758-6C23DAE59996',
  'IDX_AUTO_MJ_FKEY_OrderAdjustmentAllocation_OrderAdjustmentID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustmentAllocation_OrderAdjustmentID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4312a205-d938-4cd3-aa23-7eb92412e2b0',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderAdjustmentID'
WHERE
  "ei"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustmentAllocation_OrderAdjustmentID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '13aba667-cbfc-40b4-8026-2a85650c6d7c',
  'D024EA5C-F1A4-4202-B758-6C23DAE59996',
  'IDX_AUTO_MJ_FKEY_OrderAdjustmentAllocation_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustmentAllocation_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c8e7a7f2-9a79-41d3-a7ec-43849ccf0bc9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderAdjustmentAllocation_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c0b3962c-9230-4c99-af06-8969c70fc312',
  'D024EA5C-F1A4-4202-B758-6C23DAE59996',
  'PK_OrderAdjustmentAllocation',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
      AND "existing"."Name" = 'PK_OrderAdjustmentAllocation'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '436a31a5-f656-4c6e-8550-882c93d33e8b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
  AND "ei"."Name" = 'PK_OrderAdjustmentAllocation'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '62ae9c10-be44-4d90-a0f9-c3964d7b148e',
  'D024EA5C-F1A4-4202-B758-6C23DAE59996',
  'UQ_OrderAdjustmentAllocation',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
      AND "existing"."Name" = 'UQ_OrderAdjustmentAllocation'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '055e040c-5b89-45ca-af12-17dc768705a1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderAdjustmentID'
WHERE
  "ei"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
  AND "ei"."Name" = 'UQ_OrderAdjustmentAllocation'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7d9d1b0e-39b7-466f-9615-e3cff6fdf3f1',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'D024EA5C-F1A4-4202-B758-6C23DAE59996'
  AND "ei"."Name" = 'UQ_OrderAdjustmentAllocation'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '3cd5c67e-5333-4e88-a0b4-f84f1c19b20c',
  'D344C546-4B63-422C-8636-64B29893F2FE',
  'IDX_AUTO_MJ_FKEY_PaymentWebhookDelivery_PaymentIntentID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentWebhookDelivery_PaymentIntentID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '98a583bd-a5de-4ef5-b0a8-95668ab389e6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentIntentID'
WHERE
  "ei"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentWebhookDelivery_PaymentIntentID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ec0af23e-ef81-4dcd-bca6-fbc1ebbb4154',
  'D344C546-4B63-422C-8636-64B29893F2FE',
  'IDX_AUTO_MJ_FKEY_PaymentWebhookDelivery_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentWebhookDelivery_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'fdba0d3a-cc08-4cb9-ba8a-5d26cb539fed',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentWebhookDelivery_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1dbb6d27-a31b-4d9f-95f0-0f928692dde9',
  'D344C546-4B63-422C-8636-64B29893F2FE',
  'PK_PaymentWebhookDelivery',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
      AND "existing"."Name" = 'PK_PaymentWebhookDelivery'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ef60c60b-4931-4b74-ba91-b7268df433f7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
  AND "ei"."Name" = 'PK_PaymentWebhookDelivery'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1a833ab8-9f8b-4b0e-bf7f-fae385d6673d',
  'D344C546-4B63-422C-8636-64B29893F2FE',
  'UQ_PaymentWebhookDelivery_Provider_Event',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([ProviderEventID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
      AND "existing"."Name" = 'UQ_PaymentWebhookDelivery_Provider_Event'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '64e68bd1-eb67-461d-8816-e13c556b035a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
  AND "ei"."Name" = 'UQ_PaymentWebhookDelivery_Provider_Event'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a3f255b0-4896-4327-ae5f-0060d5bcf524',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProviderEventID'
WHERE
  "ei"."EntityID" = 'D344C546-4B63-422C-8636-64B29893F2FE'
  AND "ei"."Name" = 'UQ_PaymentWebhookDelivery_Provider_Event'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '3c89a3ed-fcdd-4d7a-916f-14d39aa40e19',
  'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E',
  'IDX_AUTO_MJ_FKEY_ReferralProgram_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_ReferralProgram_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7dc281cd-6776-4008-8260-107d7369630b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_ReferralProgram_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f8860d51-8b06-483b-ab7f-c664b404774f',
  'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E',
  'PK_ReferralProgram',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'
      AND "existing"."Name" = 'PK_ReferralProgram'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '796ab99c-17f8-4817-b85d-9fecbbbde3b9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'
  AND "ei"."Name" = 'PK_ReferralProgram'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a7e6e477-7497-462e-8bc3-c7f385f28a57',
  'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E',
  'UQ_ReferralProgram_Company_Name',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'
      AND "existing"."Name" = 'UQ_ReferralProgram_Company_Name'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bca64032-edc0-4356-b90d-66f396f36482',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'
  AND "ei"."Name" = 'UQ_ReferralProgram_Company_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a53cd67a-3425-41a2-b920-413a1511c87a',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Name'
WHERE
  "ei"."EntityID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E'
  AND "ei"."Name" = 'UQ_ReferralProgram_Company_Name'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7c347d13-f122-43be-8c77-6d1af6fb471b',
  'D80AAA3D-50F9-4410-96DE-DC8A609DCADD',
  'IDX_AUTO_MJ_FKEY_DimensionDefault_DimensionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_DimensionDefault_DimensionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a02acdfc-8ae4-4a57-9b05-335078b998ea',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DimensionID'
WHERE
  "ei"."EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_DimensionDefault_DimensionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '90629c61-9123-467c-b777-ee99c584cb82',
  'D80AAA3D-50F9-4410-96DE-DC8A609DCADD',
  'IDX_AUTO_MJ_FKEY_DimensionDefault_DimensionValueID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_DimensionDefault_DimensionValueID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5ce71378-0ec4-43bf-8054-0249bb9e4b27',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DimensionValueID'
WHERE
  "ei"."EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_DimensionDefault_DimensionValueID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '04f0b351-c4ce-4a66-a9f5-af8dd40e1f1a',
  'D80AAA3D-50F9-4410-96DE-DC8A609DCADD',
  'IDX_AUTO_MJ_FKEY_DimensionDefault_EntityID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_DimensionDefault_EntityID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd6448315-c445-4292-a852-5b605d30106f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'EntityID'
WHERE
  "ei"."EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_DimensionDefault_EntityID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f6d79469-5c4e-4d0a-9766-7bf721ea5885',
  'D80AAA3D-50F9-4410-96DE-DC8A609DCADD',
  'PK_DimensionDefault',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'
      AND "existing"."Name" = 'PK_DimensionDefault'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '53a47812-d264-4b81-926a-77bb25759bcc',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD'
  AND "ei"."Name" = 'PK_DimensionDefault'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a0faf5a7-9bde-4bb7-961b-c4f0238b29d6',
  'DB79D055-C4E1-4966-90D0-8948CF2EA103',
  'IDX_AUTO_MJ_FKEY_CustomerTaxExemption_OrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerTaxExemption_OrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd566b382-910f-4b48-99e0-91f4c874f89e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrganizationID'
WHERE
  "ei"."EntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerTaxExemption_OrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2a01dd50-233c-4f66-abaf-3a0a953753de',
  'DB79D055-C4E1-4966-90D0-8948CF2EA103',
  'IDX_AUTO_MJ_FKEY_CustomerTaxExemption_PersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerTaxExemption_PersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5f1112c6-3b94-424f-83c8-1ab2779b4495',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PersonID'
WHERE
  "ei"."EntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_CustomerTaxExemption_PersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ccc289c6-ae2a-400c-a289-9ec0e027f598',
  'DB79D055-C4E1-4966-90D0-8948CF2EA103',
  'PK_CustomerTaxExemption',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'
      AND "existing"."Name" = 'PK_CustomerTaxExemption'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b72502de-838f-43cc-9caa-34382d33f759',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'DB79D055-C4E1-4966-90D0-8948CF2EA103'
  AND "ei"."Name" = 'PK_CustomerTaxExemption'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'deb90b4b-26c6-41db-a47b-ed9439b9eefe',
  'E49F94DA-17AC-428C-8956-C3A760FC71D7',
  'IDX_AUTO_MJ_FKEY_SalesAuthorityMixTier_SalesAuthorityID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E49F94DA-17AC-428C-8956-C3A760FC71D7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SalesAuthorityMixTier_SalesAuthorityID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '739143a0-4b8f-4011-88e9-68bda5a84925',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SalesAuthorityID'
WHERE
  "ei"."EntityID" = 'E49F94DA-17AC-428C-8956-C3A760FC71D7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SalesAuthorityMixTier_SalesAuthorityID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd93f55cc-863d-41ca-8c78-7be3c196261b',
  'E49F94DA-17AC-428C-8956-C3A760FC71D7',
  'PK_SalesAuthorityMixTier',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E49F94DA-17AC-428C-8956-C3A760FC71D7'
      AND "existing"."Name" = 'PK_SalesAuthorityMixTier'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '53e6a53e-5281-4346-8171-e4146dbe9a1c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'E49F94DA-17AC-428C-8956-C3A760FC71D7'
  AND "ei"."Name" = 'PK_SalesAuthorityMixTier'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1eff3342-d301-425d-a753-bce4737f1d38',
  'E49F94DA-17AC-428C-8956-C3A760FC71D7',
  'UQ_SalesAuthorityMixTier_Authority_MinProductTypes',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E49F94DA-17AC-428C-8956-C3A760FC71D7'
      AND "existing"."Name" = 'UQ_SalesAuthorityMixTier_Authority_MinProductTypes'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '75b1ab33-057f-4877-bec6-8bd03a4e9602',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SalesAuthorityID'
WHERE
  "ei"."EntityID" = 'E49F94DA-17AC-428C-8956-C3A760FC71D7'
  AND "ei"."Name" = 'UQ_SalesAuthorityMixTier_Authority_MinProductTypes'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '862e4cfb-da34-4cd8-a340-b3fa3c11937f',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'MinProductTypes'
WHERE
  "ei"."EntityID" = 'E49F94DA-17AC-428C-8956-C3A760FC71D7'
  AND "ei"."Name" = 'UQ_SalesAuthorityMixTier_Authority_MinProductTypes'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd19bef16-3bac-4f2f-ae8d-ab9ef9a3303f',
  'E5FC8970-8D06-4D58-BE59-FF8715F84890',
  'IDX_AUTO_MJ_FKEY_OrderLineChoice_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineChoice_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '158390ce-5d1c-4f08-a9f5-41302cb4db1a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLineChoice_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '74694668-b222-4a3f-937b-981044bd0327',
  'E5FC8970-8D06-4D58-BE59-FF8715F84890',
  'PK_OrderLineChoice',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'
      AND "existing"."Name" = 'PK_OrderLineChoice'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ba7a3274-5587-4732-9122-3a168d1351fd',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'
  AND "ei"."Name" = 'PK_OrderLineChoice'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ff146f2b-398b-4dc8-a485-497e4dda4f94',
  'E5FC8970-8D06-4D58-BE59-FF8715F84890',
  'UQ_OrderLineChoice_Line_Group_Option',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'
      AND "existing"."Name" = 'UQ_OrderLineChoice_Line_Group_Option'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'db65546f-8aa6-4ba3-b31f-61f6225c7fce',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'
  AND "ei"."Name" = 'UQ_OrderLineChoice_Line_Group_Option'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b49883d2-8ff6-4456-b960-899f0d3d8b57',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'GroupKey'
WHERE
  "ei"."EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'
  AND "ei"."Name" = 'UQ_OrderLineChoice_Line_Group_Option'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ccefc448-bb8a-4edd-a9ae-90e746739d85',
  "ei"."ID",
  "f"."ID",
  NULL,
  3,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OptionValue'
WHERE
  "ei"."EntityID" = 'E5FC8970-8D06-4D58-BE59-FF8715F84890'
  AND "ei"."Name" = 'UQ_OrderLineChoice_Line_Group_Option'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 3
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0b61e2ee-d7fd-47f0-9d10-f5f9a582db55',
  'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7',
  'IDX_AUTO_MJ_FKEY_RefundRequest_ApprovalTaskID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_ApprovalTaskID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '710d7b41-fa16-46cd-8cb8-b8d0a25b0418',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ApprovalTaskID'
WHERE
  "ei"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_ApprovalTaskID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0e7db2e5-9058-400c-abd9-1d9efb3adbaa',
  'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7',
  'IDX_AUTO_MJ_FKEY_RefundRequest_DecidedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_DecidedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e48800dc-bb3f-4866-9aaa-418a5bff138b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DecidedByUserID'
WHERE
  "ei"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_DecidedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b129e45c-d6a5-4133-8ea5-1efafabe539e',
  'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7',
  'IDX_AUTO_MJ_FKEY_RefundRequest_PaymentHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_PaymentHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1496b7d1-f9f6-4cc6-b55b-78ad5afb91d7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentHeaderID'
WHERE
  "ei"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_PaymentHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0769b7df-aa8b-468c-b167-695834dcfc0f',
  'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7',
  'IDX_AUTO_MJ_FKEY_RefundRequest_RefundPaymentHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_RefundPaymentHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b21d806b-2df5-4622-a6ee-09234e8f51c3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RefundPaymentHeaderID'
WHERE
  "ei"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_RefundPaymentHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '44a72285-cba3-491f-b87f-4b072683c406',
  'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7',
  'IDX_AUTO_MJ_FKEY_RefundRequest_RequestedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_RequestedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '049a3918-a54e-48ff-917c-5a4f95dc70f4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RequestedByUserID'
WHERE
  "ei"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_RefundRequest_RequestedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '68543ce0-fb16-4588-9d0d-4fbcedf4b02b',
  'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7',
  'PK_RefundRequest',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
      AND "existing"."Name" = 'PK_RefundRequest'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f01003d7-342b-4450-9d8d-2feeb0a24a83',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
  AND "ei"."Name" = 'PK_RefundRequest'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'da1d483c-bd3e-47d2-b17a-500ff4f728de',
  'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7',
  'UX_RefundRequest_OpenPerPayment',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([Status] IN (''Requested'', ''Approved''))',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
      AND "existing"."Name" = 'UX_RefundRequest_OpenPerPayment'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e88e81a1-1ed7-48b1-8845-62800df05df0',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentHeaderID'
WHERE
  "ei"."EntityID" = 'E9ACA8AB-5EF2-491F-B801-34B6AF03FCE7'
  AND "ei"."Name" = 'UX_RefundRequest_OpenPerPayment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b081055c-48ac-4105-9905-d2148b6490c6',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_BeneficiaryPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_BeneficiaryPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6e5506bc-cfe0-44e9-8619-d3dca1f8b943',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BeneficiaryPersonID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_BeneficiaryPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '4b9ac97e-8762-4891-aabf-cc640ea37e14',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3bc89234-1c07-4f37-8383-15e115622c67',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '87689335-83ba-49e4-9f26-69a5abc6be4e',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_DefaultCustomerPaymentMethodID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_DefaultCustomerPaymentMethodID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '91333a7b-5489-49a3-ae57-9f4fa8f3d45f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID"
  AND "f"."Name" = 'DefaultCustomerPaymentMethodID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_DefaultCustomerPaymentMethodID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c9f297f6-4ca3-430f-a6c7-af3acc91dbd8',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_HolderOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_HolderOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0ffa57e9-f7a5-4cc2-9332-0b0e30c1071a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'HolderOrganizationID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_HolderOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7b84cb59-74a8-43e2-9876-287f48dc30d2',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_MigratesFromSubscriptionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_MigratesFromSubscriptionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7d9f53e2-9eb9-456d-99cc-05b6040664cc',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'MigratesFromSubscriptionID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_MigratesFromSubscriptionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ade16b5c-dbc8-41cb-9e90-8eee85a15ad2',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_MigratesToSubscriptionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_MigratesToSubscriptionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1ca79cdc-17ae-4ca9-b51e-8371b7a3ce72',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'MigratesToSubscriptionID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_MigratesToSubscriptionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '5ab85c9e-c26e-43d8-bea4-4ad64d455e97',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9a4e161c-9f28-4e62-845e-275fe160ec0d',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '72f8a7d0-2322-4e3b-8a36-fbc406509169',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_PaymentProviderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_PaymentProviderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '47846d85-b7ff-4b2f-8d58-73ccc24623a6',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_PaymentProviderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6141f87b-047b-496c-9f89-f39a44148d3f',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_ProductID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_ProductID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '8d57fbf1-5e5b-4568-8d2b-500472a7d7b4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProductID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_ProductID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '91a517c2-92ba-4869-a0f5-07a1347605a0',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'IDX_AUTO_MJ_FKEY_Subscription_SubscriptionTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_SubscriptionTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '2a654194-c694-4f2c-bd23-0d7581e32654',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionTypeID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_Subscription_SubscriptionTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0ce2bff9-5d13-4488-aa37-266a54fa8dcd',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'PK_Subscription',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'PK_Subscription'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'df03e6c3-0398-4a01-abfa-596dc15d42b9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'PK_Subscription'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '6650c12e-e4c9-4efb-ad72-ffb17b7d87d4',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'UQ_Subscription_Number',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'UQ_Subscription_Number'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'dcd2e946-aba5-4bf7-85fc-a9585d141d7c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionNumber'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'UQ_Subscription_Number'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'edbf918c-a770-49d4-8785-72339a268b51',
  'E9B55146-3351-440C-AD47-FD4DE05BDA05',
  'UQ_Subscription_ProviderSubscriptionID',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([ProviderSubscriptionID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
      AND "existing"."Name" = 'UQ_Subscription_ProviderSubscriptionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6622b33b-5ff2-43bd-b3ba-f05149773c17',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'UQ_Subscription_ProviderSubscriptionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e1b80a04-c120-469d-81c9-a3166e341601',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProviderSubscriptionID'
WHERE
  "ei"."EntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05'
  AND "ei"."Name" = 'UQ_Subscription_ProviderSubscriptionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a1049473-ba6d-4ce1-aa3a-8b28d270c36b',
  'EB009F74-F4C5-4596-86C3-5893B9453200',
  'IDX_AUTO_MJ_FKEY_OrderCharge_ChargeTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EB009F74-F4C5-4596-86C3-5893B9453200'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderCharge_ChargeTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c0cdedd0-7c09-4d2a-859c-c79dc2740c50',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ChargeTypeID'
WHERE
  "ei"."EntityID" = 'EB009F74-F4C5-4596-86C3-5893B9453200'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderCharge_ChargeTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '74bf7540-420c-40dc-9a65-1c8d18ac29fd',
  'EB009F74-F4C5-4596-86C3-5893B9453200',
  'IDX_AUTO_MJ_FKEY_OrderCharge_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EB009F74-F4C5-4596-86C3-5893B9453200'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderCharge_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '95949472-3a88-45ba-ab58-96f1f981769f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = 'EB009F74-F4C5-4596-86C3-5893B9453200'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderCharge_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '5c9610dc-ccca-4df0-a9b4-00d8628c3996',
  'EB009F74-F4C5-4596-86C3-5893B9453200',
  'PK_OrderCharge',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EB009F74-F4C5-4596-86C3-5893B9453200'
      AND "existing"."Name" = 'PK_OrderCharge'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cc25f60a-407c-488e-ab81-614bdfbda21c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'EB009F74-F4C5-4596-86C3-5893B9453200'
  AND "ei"."Name" = 'PK_OrderCharge'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1ec72eca-02f6-42b9-8b20-abf3c31ade1a',
  'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
  'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cb2fd261-444d-487c-86ea-aa36c61c58dd',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'bc5b9e4b-321c-4af0-a463-52b1ff708512',
  'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
  'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_InvoicedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_InvoicedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '165d8e7b-f065-4560-b432-8603de6cd360',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'InvoicedByUserID'
WHERE
  "ei"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_InvoicedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '165c9d83-3d59-4509-8e12-128cd4d39a6a',
  'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
  'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '56f464be-327d-4080-a967-60c2c31f5459',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeaderPaymentSchedule_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '957bf873-24a2-4a6e-8017-2e89cef9e2de',
  'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
  'PK_OrderHeaderPaymentSchedule',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
      AND "existing"."Name" = 'PK_OrderHeaderPaymentSchedule'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e086c253-db5d-4351-a36e-26a955f61522',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
  AND "ei"."Name" = 'PK_OrderHeaderPaymentSchedule'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8a0c1216-e5cd-4f3c-9bd3-3050b23cf4f2',
  'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
  'UQ_OrderHeaderPaymentSchedule_Installment',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
      AND "existing"."Name" = 'UQ_OrderHeaderPaymentSchedule_Installment'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '32303385-2e13-4086-9e4d-34feadf5b66c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
  AND "ei"."Name" = 'UQ_OrderHeaderPaymentSchedule_Installment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '070f5ae4-abc1-435d-8701-e7e1ad8586b0',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
  AND "ei"."Name" = 'UQ_OrderHeaderPaymentSchedule_Installment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'bf168af4-50ad-49fc-ac99-630976151e93',
  "ei"."ID",
  "f"."ID",
  NULL,
  3,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'InstallmentNumber'
WHERE
  "ei"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
  AND "ei"."Name" = 'UQ_OrderHeaderPaymentSchedule_Installment'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 3
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '57e87401-73c2-4ec8-adf8-e5973cef35b4',
  'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560',
  'UX_OrderHeaderPaymentSchedule_DocumentNumber',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([DocumentNumber] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
      AND "existing"."Name" = 'UX_OrderHeaderPaymentSchedule_DocumentNumber'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a4981079-ec94-472a-b346-33a61b3b56e5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DocumentNumber'
WHERE
  "ei"."EntityID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560'
  AND "ei"."Name" = 'UX_OrderHeaderPaymentSchedule_DocumentNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '75a61eae-eff8-45f4-8e3a-71037a2a3298',
  'EC59C50D-92BD-4247-80B1-51139BE93D35',
  'IDX_AUTO_MJ_FKEY_SubscriptionEvent_RelatedOrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionEvent_RelatedOrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0f7027dc-02ae-48f8-8f82-43b98ae7cdce',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RelatedOrderHeaderID'
WHERE
  "ei"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionEvent_RelatedOrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ae553aaa-5681-4375-99ef-7a89543517d0',
  'EC59C50D-92BD-4247-80B1-51139BE93D35',
  'IDX_AUTO_MJ_FKEY_SubscriptionEvent_RelatedPaymentID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionEvent_RelatedPaymentID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a0dcc8e1-3daa-44a5-b948-537256c72e23',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RelatedPaymentID'
WHERE
  "ei"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionEvent_RelatedPaymentID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fba1c207-ea05-42d1-a0cc-c89e651b0edb',
  'EC59C50D-92BD-4247-80B1-51139BE93D35',
  'IDX_AUTO_MJ_FKEY_SubscriptionEvent_SubscriptionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionEvent_SubscriptionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '90ae3215-8839-4df9-9e8b-dc4b9162a3e5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SubscriptionID'
WHERE
  "ei"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_SubscriptionEvent_SubscriptionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '26daa9b9-bea1-4f3d-b381-4bd9a8a02f8e',
  'EC59C50D-92BD-4247-80B1-51139BE93D35',
  'PK_SubscriptionEvent',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
      AND "existing"."Name" = 'PK_SubscriptionEvent'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '67a28871-c56b-44d9-aca1-7f50f2352ca1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
  AND "ei"."Name" = 'PK_SubscriptionEvent'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd6c85d21-f623-4311-940f-dd3c3ff0fe4b',
  'EC59C50D-92BD-4247-80B1-51139BE93D35',
  'UQ_SubscriptionEvent_ProviderEventID',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([ProviderEventID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
      AND "existing"."Name" = 'UQ_SubscriptionEvent_ProviderEventID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1d055815-a03e-4069-9c18-52724f15a127',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ProviderEventID'
WHERE
  "ei"."EntityID" = 'EC59C50D-92BD-4247-80B1-51139BE93D35'
  AND "ei"."Name" = 'UQ_SubscriptionEvent_ProviderEventID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '431ee3d6-a9f8-4fc1-85d3-2b5872c11024',
  'EF63CD70-4A7F-424F-9E00-7D0606699056',
  'IDX_AUTO_MJ_FKEY_OrderChargeAllocation_OrderChargeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderChargeAllocation_OrderChargeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '5a161655-bf0e-462e-9309-7e4e30334199',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderChargeID'
WHERE
  "ei"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderChargeAllocation_OrderChargeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd2f9fc49-a8ec-44de-aff1-f0fcfcb6fc67',
  'EF63CD70-4A7F-424F-9E00-7D0606699056',
  'IDX_AUTO_MJ_FKEY_OrderChargeAllocation_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderChargeAllocation_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '12bd2138-313d-45f8-9770-67c082beff21',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderChargeAllocation_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f82e42f6-9966-426f-9bb6-95352dd673f8',
  'EF63CD70-4A7F-424F-9E00-7D0606699056',
  'PK_OrderChargeAllocation',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
      AND "existing"."Name" = 'PK_OrderChargeAllocation'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '61e3609a-47d1-409a-887a-bede961807db',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
  AND "ei"."Name" = 'PK_OrderChargeAllocation'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b8af2f29-c9ce-4720-8780-e57aed632b1a',
  'EF63CD70-4A7F-424F-9E00-7D0606699056',
  'UQ_OrderChargeAllocation',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
      AND "existing"."Name" = 'UQ_OrderChargeAllocation'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b77ec197-223f-4844-bca9-a3985e680249',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderChargeID'
WHERE
  "ei"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
  AND "ei"."Name" = 'UQ_OrderChargeAllocation'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e58b89f0-5d0d-46cd-83ef-9d012f3550dd',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'EF63CD70-4A7F-424F-9E00-7D0606699056'
  AND "ei"."Name" = 'UQ_OrderChargeAllocation'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'adf05c5b-65da-4695-9bc5-620c966f9e13',
  'F2E35E56-323C-4988-89FB-29F512B85AD2',
  'IDX_AUTO_MJ_FKEY_PromotionCode_AssignedOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionCode_AssignedOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '3315ea84-4cbf-46ff-a83d-91b04bd8b9a8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'AssignedOrganizationID'
WHERE
  "ei"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionCode_AssignedOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0bb15497-9e2c-404c-90f4-ec3a46ba280d',
  'F2E35E56-323C-4988-89FB-29F512B85AD2',
  'IDX_AUTO_MJ_FKEY_PromotionCode_AssignedPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionCode_AssignedPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '324df61f-c573-4f3a-910c-3ff3a29f644c',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'AssignedPersonID'
WHERE
  "ei"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionCode_AssignedPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '12535d6f-6e72-432e-b169-1c32eab29f17',
  'F2E35E56-323C-4988-89FB-29F512B85AD2',
  'IDX_AUTO_MJ_FKEY_PromotionCode_PromotionID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionCode_PromotionID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'eefc5707-502e-420a-8d1d-68586c97cd3a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PromotionID'
WHERE
  "ei"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PromotionCode_PromotionID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a3248c98-2457-495b-91f2-02a7ff3377de',
  'F2E35E56-323C-4988-89FB-29F512B85AD2',
  'PK_PromotionCode',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
      AND "existing"."Name" = 'PK_PromotionCode'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '73e6e77d-7072-4f51-abd8-114774678040',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
  AND "ei"."Name" = 'PK_PromotionCode'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c6797cde-f6af-4b6a-9e4a-a7ccb3fc04e7',
  'F2E35E56-323C-4988-89FB-29F512B85AD2',
  'UQ_PromotionCode_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
      AND "existing"."Name" = 'UQ_PromotionCode_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c19a995c-926f-4f51-86a6-716c047b0299',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = 'F2E35E56-323C-4988-89FB-29F512B85AD2'
  AND "ei"."Name" = 'UQ_PromotionCode_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '46808a38-4271-4276-a63f-265de9fa12db',
  'F551DEDF-0E2C-41C6-A265-154F11BC4B3D',
  'PK_OrderSequence',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'F551DEDF-0E2C-41C6-A265-154F11BC4B3D'
      AND "existing"."Name" = 'PK_OrderSequence'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '45d7a084-241e-4c34-a999-c4c2f20b1f30',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'F551DEDF-0E2C-41C6-A265-154F11BC4B3D'
  AND "ei"."Name" = 'PK_OrderSequence'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0a75470d-d8f9-48f0-a1f2-f966a379d272',
  'F6B29704-686E-47BF-B01C-61F7B99BDFFD',
  'PK_PaymentTermsType',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'F6B29704-686E-47BF-B01C-61F7B99BDFFD'
      AND "existing"."Name" = 'PK_PaymentTermsType'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '06ea5370-a600-4a24-a4ae-7fb087c5e31a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'F6B29704-686E-47BF-B01C-61F7B99BDFFD'
  AND "ei"."Name" = 'PK_PaymentTermsType'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'abe4be15-c97f-4271-a223-ce23203e74d3',
  'F6B29704-686E-47BF-B01C-61F7B99BDFFD',
  'UQ_PaymentTermsType_Code',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'F6B29704-686E-47BF-B01C-61F7B99BDFFD'
      AND "existing"."Name" = 'UQ_PaymentTermsType_Code'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '7428ae01-64fc-4f4b-b8df-5e1abbaa8e69',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'Code'
WHERE
  "ei"."EntityID" = 'F6B29704-686E-47BF-B01C-61F7B99BDFFD'
  AND "ei"."Name" = 'UQ_PaymentTermsType_Code'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '75938de9-a809-47bb-bddf-fd9b659ac23d',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_ApprovalTaskID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ApprovalTaskID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c9417001-2e5d-4a00-b8bb-128f6dabd9f4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ApprovalTaskID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ApprovalTaskID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '9363c69c-3750-4cd3-a4ca-7166e82dcdcf',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_BillToAddressID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToAddressID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f6609e92-4406-46da-9781-94d2b996c18b',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToAddressID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToAddressID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '12e3641b-0ccc-4103-b1c0-6f0fd338ae6c',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_BillToOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c0b9d385-e3a0-42c3-b890-12738139cec1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToOrganizationID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '3adae2ba-f8bb-49ae-a0ff-65541a270084',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_BillToPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '9d4c8ea0-1945-4d02-8cab-fda8e17f9eb3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'BillToPersonID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_BillToPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '5fe67656-af33-4e08-b318-0910678c1d57',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'ffa2db30-2a33-4b14-86ea-c8f666ad3a11',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8aa6116a-6995-44dd-b9b5-88c9114c4176',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_ConfirmedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ConfirmedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd65f782f-6db9-422c-adf8-5e7669b38ccd',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ConfirmedByUserID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ConfirmedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c919ab66-6dc9-481c-96f8-2a05e6370274',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentDetailID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentDetailID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4e6107f1-5510-464b-9b5a-121c6f3c6404',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'InitialPaymentDetailID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentDetailID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e024f6bd-5221-406f-983d-7a6033f84b1e',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '0ae881ce-bb84-451f-92c4-fa8db9b71d76',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'InitialPaymentTypeID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_InitialPaymentTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '7221a0cf-570e-4c4e-b0ef-88db0c4f548b',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_PaymentTermsTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_PaymentTermsTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1717cc2e-9cc2-40d6-9ce2-9c435d8352e7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentTermsTypeID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_PaymentTermsTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '17c4a269-d8f8-44fa-82a6-c538cd7b9758',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_PostedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_PostedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '06b8cc35-7817-46e7-b7c5-c7e0e25f01ea',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PostedByUserID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_PostedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '2f07cf7d-2c01-4c17-833c-6f5b7ffc87f9',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_ReversesOrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ReversesOrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'db895fd3-cc11-4403-a20c-f2423249b580',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ReversesOrderHeaderID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ReversesOrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd0324ad0-acea-4a98-ae15-e5b4596621d2',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_SalesRepUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_SalesRepUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '019ef993-82b2-4358-ab20-8d2211295b22',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SalesRepUserID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_SalesRepUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '53220dad-fd25-401b-8f93-5fe2e1cc6d56',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToAddressID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToAddressID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '1db21a54-bf63-4d9f-9ece-1077d29937c0',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ShipToAddressID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToAddressID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '693748bb-5e1d-45f9-bff1-aee9f8eaee80',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToOrganizationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToOrganizationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '82ec8920-6a3a-41e9-90bd-92c0ade611d5',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ShipToOrganizationID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToOrganizationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e5683a86-1459-4124-8830-bc863aceb879',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToPersonID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToPersonID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f36d3fe6-7f58-463f-8a53-62474a9d15bb',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ShipToPersonID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_ShipToPersonID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'f5a4c989-340a-4357-b9b4-9b6bb94a41c7',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'IDX_AUTO_MJ_FKEY_OrderHeader_SourceCheckoutWidgetID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_SourceCheckoutWidgetID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '6538a294-5081-4495-a03b-79fb3e0eb152',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceCheckoutWidgetID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderHeader_SourceCheckoutWidgetID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'fa9fcc2d-77fe-47c9-807f-c7557dc46f70',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'PK_OrderHeader',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'PK_OrderHeader'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '93abc33f-7847-42d3-b1ae-5e292a6071a4',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'PK_OrderHeader'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a0409382-6adf-4096-819e-dc9120f7b156',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'UQ_OrderHeader_InitialPaymentDetail',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([InitialPaymentDetailID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'UQ_OrderHeader_InitialPaymentDetail'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'c0fb3c06-8285-49ca-b8f1-a308f9e4206f',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'InitialPaymentDetailID'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'UQ_OrderHeader_InitialPaymentDetail'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0c615528-b318-4e66-8ab4-e50dc34132e1',
  'FC529BC8-FF09-44A9-B454-26EAFDAC791B',
  'UQ_OrderHeader_OrderNumber',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
      AND "existing"."Name" = 'UQ_OrderHeader_OrderNumber'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '35e995aa-8a1b-4e43-b00c-c3e5aa9a92e3',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderNumber'
WHERE
  "ei"."EntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B'
  AND "ei"."Name" = 'UQ_OrderHeader_OrderNumber'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'd34b5943-f37e-4194-8607-efcab5265371',
  'FCD8DC48-D198-430C-A684-67F3A36A96A7',
  'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_ApprovalTaskID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_ApprovalTaskID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '25ca5f02-ed52-4dbd-ac12-9a84d4d7699d',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ApprovalTaskID'
WHERE
  "ei"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_ApprovalTaskID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '8d960b80-9325-41bc-892e-509254c4c448',
  'FCD8DC48-D198-430C-A684-67F3A36A96A7',
  'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_DecidedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_DecidedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '4713b041-5bc2-4702-8d09-a6b455eb0ab9',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'DecidedByUserID'
WHERE
  "ei"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_DecidedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'b6445f88-80c5-4df3-98c6-64bf9c54a754',
  'FCD8DC48-D198-430C-A684-67F3A36A96A7',
  'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_OrderHeaderID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_OrderHeaderID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd8639508-9dd0-4f60-bfe9-aa5596efa7e8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_OrderHeaderID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '1d0750cb-88a5-4ab8-860d-1a8053122414',
  'FCD8DC48-D198-430C-A684-67F3A36A96A7',
  'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_RequestedByUserID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_RequestedByUserID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'b69aedb9-b42a-4eed-86c5-790659278512',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'RequestedByUserID'
WHERE
  "ei"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_EntitlementAccessOverride_RequestedByUserID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '0f5ccddd-5b78-467e-9ad8-a3b24386bda7',
  'FCD8DC48-D198-430C-A684-67F3A36A96A7',
  'PK_EntitlementAccessOverride',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
      AND "existing"."Name" = 'PK_EntitlementAccessOverride'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'a69567a1-7283-4397-9026-74e08cfe2b99',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
  AND "ei"."Name" = 'PK_EntitlementAccessOverride'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'a3219dfb-bd00-4b3f-b196-c530b5c4cbe7',
  'FCD8DC48-D198-430C-A684-67F3A36A96A7',
  'UX_EntitlementAccessOverride_OpenPerOrder',
  'BTree',
  'NONCLUSTERED',
  TRUE,
  FALSE,
  FALSE,
  '([Status] IN (''Requested'', ''Approved''))',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
      AND "existing"."Name" = 'UX_EntitlementAccessOverride_OpenPerOrder'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '54c321b2-39b6-4c26-a512-c2c6277d01c0',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderHeaderID'
WHERE
  "ei"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
  AND "ei"."Name" = 'UX_EntitlementAccessOverride_OpenPerOrder'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '94e13b7d-eefe-49ee-bf6b-1450b3266b03',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OverrideType'
WHERE
  "ei"."EntityID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7'
  AND "ei"."Name" = 'UX_EntitlementAccessOverride_OpenPerOrder'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e2a93104-7c42-4c20-a748-49e0723efdeb',
  'FCFACC31-40B4-41D4-954B-C46A74DCFF73',
  'IDX_AUTO_MJ_FKEY_OrderLinePriceComponent_OrderLineID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLinePriceComponent_OrderLineID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f783dc0d-f27c-4b16-ac8b-63f9707dd1f7',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'OrderLineID'
WHERE
  "ei"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLinePriceComponent_OrderLineID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'c5e56d12-a135-4e82-a987-e6a0da993299',
  'FCFACC31-40B4-41D4-954B-C46A74DCFF73',
  'IDX_AUTO_MJ_FKEY_OrderLinePriceComponent_SourceEntityID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLinePriceComponent_SourceEntityID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'e9c85708-813c-4b6b-9b80-8df1888e803a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceEntityID'
WHERE
  "ei"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_OrderLinePriceComponent_SourceEntityID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '66a347e4-aa10-4ea4-a482-e3571ba02f8e',
  'FCFACC31-40B4-41D4-954B-C46A74DCFF73',
  'IDX_OrderLinePriceComponent_SourceEntity_RecordUUID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  '([SourceEntityID] IS NOT NULL)',
  FALSE,
  'Database',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
      AND "existing"."Name" = 'IDX_OrderLinePriceComponent_SourceEntity_RecordUUID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '397f1a3b-b970-4214-9ee9-978ee1542a58',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceEntityID'
WHERE
  "ei"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
  AND "ei"."Name" = 'IDX_OrderLinePriceComponent_SourceEntity_RecordUUID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'cc4e947a-9159-423f-8091-2240de9ba7fb',
  "ei"."ID",
  "f"."ID",
  NULL,
  2,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'SourceRecordUUID'
WHERE
  "ei"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
  AND "ei"."Name" = 'IDX_OrderLinePriceComponent_SourceEntity_RecordUUID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 2
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ae7931e5-db0a-4763-ba4a-5fd07af3ce98',
  'FCFACC31-40B4-41D4-954B-C46A74DCFF73',
  'PK_OrderLinePriceComponent',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
      AND "existing"."Name" = 'PK_OrderLinePriceComponent'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'f5e242bd-0cce-43cb-a9aa-0cd2a2e95ce1',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'FCFACC31-40B4-41D4-954B-C46A74DCFF73'
  AND "ei"."Name" = 'PK_OrderLinePriceComponent'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'cc6b11db-c18d-4100-8617-32030a1ee7a9',
  'FDC49E63-B229-40BB-9ABC-F384D7750123',
  'IDX_AUTO_MJ_FKEY_PaymentProvider_CompanyID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProvider_CompanyID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '76692944-c88a-476b-b8b2-5de02b31d40e',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyID'
WHERE
  "ei"."EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProvider_CompanyID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  '46f8198e-a585-41c6-9765-ad854562d186',
  'FDC49E63-B229-40BB-9ABC-F384D7750123',
  'IDX_AUTO_MJ_FKEY_PaymentProvider_CompanyIntegrationID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProvider_CompanyIntegrationID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  'd779b036-5618-4851-93e1-ca06c6574771',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'CompanyIntegrationID'
WHERE
  "ei"."EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProvider_CompanyIntegrationID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'ac908625-8054-4fce-91bc-ff37b7622be3',
  'FDC49E63-B229-40BB-9ABC-F384D7750123',
  'IDX_AUTO_MJ_FKEY_PaymentProvider_PaymentProviderTypeID',
  'BTree',
  'NONCLUSTERED',
  FALSE,
  FALSE,
  FALSE,
  NULL,
  FALSE,
  'CodeGen',
  'Active',
  NULL
WHERE
  NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'
      AND "existing"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProvider_PaymentProviderTypeID'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '31b03414-1bc1-4ced-8533-aebca1bc1ed8',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'PaymentProviderTypeID'
WHERE
  "ei"."EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'
  AND "ei"."Name" = 'IDX_AUTO_MJ_FKEY_PaymentProvider_PaymentProviderTypeID'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
INSERT INTO "${mjSchema}"."EntityIndex" (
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
  'e3b14797-a248-4996-92f9-59cae156dc58',
  'FDC49E63-B229-40BB-9ABC-F384D7750123',
  'PK_PaymentProvider',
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
    FROM "${mjSchema}"."EntityIndex" AS "existing"
    WHERE
      "existing"."EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'
      AND "existing"."Name" = 'PK_PaymentProvider'
  );
INSERT INTO "${mjSchema}"."EntityIndexField" (
  "ID",
  "EntityIndexID",
  "EntityFieldID",
  "Expression",
  "Sequence",
  "Role",
  "SortDirection"
)
SELECT
  '24b226bb-5cbb-46bf-a19a-38d1ddfc5a8a',
  "ei"."ID",
  "f"."ID",
  NULL,
  1,
  'Key',
  'ASC'
FROM "${mjSchema}"."EntityIndex" AS "ei"
INNER JOIN "${mjSchema}"."EntityField" AS "f"
  ON "f"."EntityID" = "ei"."EntityID" AND "f"."Name" = 'ID'
WHERE
  "ei"."EntityID" = 'FDC49E63-B229-40BB-9ABC-F384D7750123'
  AND "ei"."Name" = 'PK_PaymentProvider'
  AND "ei"."Status" = 'Active'
  AND NOT EXISTS(
    SELECT
      1
    FROM "${mjSchema}"."EntityIndexField" AS "existingField"
    WHERE
      "existingField"."EntityIndexID" = "ei"."ID" AND "existingField"."Sequence" = 1
  );
/* Update IS-A parent field OrderHeaderID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'FC529BC8-FF09-44A9-B454-26EAFDAC791B', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'FB53B4DF-C3D6-487C-AB92-4CE09BD1E6E4';
/* Update IS-A parent field ProductID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'D985CCB0-F51F-42AC-9041-C5546724AB46';
/* Update IS-A parent field CompanyID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'D4238F34-2837-EF11-86D4-6045BDEE16E6', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '6CA2A55C-8141-44DC-9279-9B3F0967B152';
/* Update IS-A parent field ProductPriceID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '59BDA289-C9E8-4B0A-9234-D0F551DEC4FF';
/* Update IS-A parent field ShipToAddressID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = '61B5C6FB-7317-46D1-8E05-F669B7BC6F3E', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'F55BAA8A-87CF-4A24-9B19-6A9D1F2CBB52';
/* Update IS-A parent field ShipToOrganizationID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'C70448F9-9792-41D7-A82C-784B66429D54', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'D6A31140-9F34-46D4-AA45-C55DCE0EE6BF';
/* Update IS-A parent field ShipToPersonID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = '7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'BDA33245-581D-4460-A7F1-928847EDF176';
/* Update IS-A parent field ReversesOrderLineID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '54A36586-0B3B-4F63-A484-E2CC5D7F629E';
/* Update IS-A parent field SourceBundleProductID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '89E6A847-70C1-4301-ACFA-064B3645369F';
/* Update IS-A parent field ParentOrderLineID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = '66D82C24-9C9F-4CD6-B019-53C20274AB00', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'CA191672-E8F5-48F1-A530-7755EBA87A1A';
/* Update IS-A parent field SubscriptionID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '3119B845-2246-4146-B9B0-BEB51D88996E';
/* Update IS-A parent field JournalEntryID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'C040A1FC-16CE-49CB-B0E2-4F233BD0D762', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '6CD16076-E8AF-4BC6-9E86-E7ACC9F09126';
/* Update IS-A parent field DimensionID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'F15DE0FC-C7FC-4080-8F33-9308DECB0E46', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '7FFBDB65-9A8E-4BA6-89A0-2829D242BC54';
/* Update IS-A parent field DimensionValueID on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'E382FFAB-748C-4EB6-BEA9-1E8DCB7DBC3F', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '1C59BAB9-81BA-4699-A895-9EC6728A5461';
/* Update IS-A parent field BilledToDate on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'decimal', "Length" = 9, "Precision" = 18, "Scale" = 2, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '062F706D-6C84-4685-B2B0-D53EF2742020';
/* Update IS-A parent field RecognizedToDate on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'decimal', "Length" = 9, "Precision" = 18, "Scale" = 2, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'DF56421F-D884-405F-A9FC-648634AB8ADD';
/* Update IS-A parent field ShipToAddressSnapshot on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'nvarchar', "Length" = -1, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '7E8BDF43-C644-4DC5-B771-FCAD55C1403C';
/* Update IS-A parent field SubscriptionAction on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'nvarchar', "Length" = 40, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '932C4A37-CBFE-421F-83DB-C2186C3EFC54';
/* Update IS-A parent field AcknowledgesCoverageOverlap on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'bit', "Length" = 1, "Precision" = 1, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '934F41F0-835C-4168-B763-88DD987A94C3';
/* Update IS-A parent field ExtendedAmount on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'decimal', "Length" = 9, "Precision" = 18, "Scale" = 2, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'E16DEEFE-61E5-49E9-8137-6C908986258F';
/* Update IS-A parent field CoverageOverlapReason on MJ_BizApps_Orders: Event Order Lines */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'nvarchar', "Length" = 2000, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '5917F1C9-292E-4718-8E8F-DDBABD89BDB9';
/* Update entity timestamp for MJ_BizApps_Orders: Event Order Lines after IS-A field sync */
UPDATE "${mjSchema}"."Entity" SET "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6';
/* Update IS-A parent field ProductTypeID on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = '9D578BD2-B7BB-40BD-88B7-6494C9B8DC00', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '027F8C3A-EBB3-49E5-8DE8-EF4E7E6F2FBA';
/* Update IS-A parent field ProductCategoryID on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'B0FA90A6-6975-4C5E-ABC7-3AEA97700CC3', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '288D2275-0FAE-41FA-9B6E-4BC37CDB6826';
/* Update IS-A parent field CompanyID on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'D4238F34-2837-EF11-86D4-6045BDEE16E6', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'C6BD2C01-53B5-49EF-8F97-0A4B0F1AF003';
/* Update IS-A parent field SuccessorProductID on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'CF0D3394-F528-437B-B65B-6BA5CB469E57';
/* Update IS-A parent field RevenueRecognitionTypeID on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = 'B611425A-630F-4CF7-A639-02E5C938923A', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'C8AF4F42-A9D7-4AB8-81F1-9EAFE7035A6A';
/* Update IS-A parent field SubscriptionTypeID on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = '93A09D1A-0859-4F69-BD5F-3B3E6C7A9A88', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '983AD5C1-1FD3-40D7-9E76-977A9DCA3501';
/* Update IS-A parent field PricingDriverClass on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'nvarchar', "Length" = 510, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '8EAE6DE6-0A09-4ED8-A1E0-C4ECC5BC0038';
/* Update IS-A parent field MaxQuantityPerLine on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'decimal', "Length" = 9, "Precision" = 18, "Scale" = 4, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '282102E7-AC8B-4D20-B92E-C23B11052CD3';
/* Update IS-A parent field SubscriptionFamilyID on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'uniqueidentifier', "Length" = 16, "Precision" = 0, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F', "RelatedEntityFieldName" = 'ID', "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'E253820B-4D8B-4FF4-9782-2C5CC3972FEE';
/* Update IS-A parent field RenewalIncreasePercent on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'decimal', "Length" = 5, "Precision" = 7, "Scale" = 4, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '1B95CCC9-C160-496A-988D-9BB6B54EEEC1';
/* Update IS-A parent field RequiresSaleApproval on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'bit', "Length" = 1, "Precision" = 1, "Scale" = 0, "AllowsNull" = TRUE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = 'D15A1170-8887-47B3-93F2-47C7F544BB84';
/* Update IS-A parent field IsSellableNew on MJ_BizApps_Orders: Event Products */
UPDATE "${mjSchema}"."EntityField" SET "IsVirtual" = TRUE, "Type" = 'bit', "Length" = 1, "Precision" = 1, "Scale" = 0, "AllowsNull" = FALSE, "AllowUpdateAPI" = TRUE, "IncludeRelatedEntityNameFieldInBaseView" = FALSE, "RelatedEntityID" = NULL, "RelatedEntityFieldName" = NULL, "RelatedEntityDisplayType" = 'Search'
WHERE
  "ID" = '1ABF1396-A79F-4D48-B605-2B42224F1CC2';
/* Update entity timestamp for MJ_BizApps_Orders: Event Products after IS-A field sync */
UPDATE "${mjSchema}"."Entity" SET "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'B090A662-A97A-4748-B109-2FA716C14651';
/* SQL text to sync 4 entity field value row(s) for entity field ID 50759908-3245-4A3C-92F9-3ADC9185135F */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9D2702E8-143B-42D6-8507-136566858063';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CBFA6E87-3A8F-47ED-B742-51D3A19286EC';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'AF507517-6E99-415A-8F80-283B3348374E';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '7401AF38-56A0-4126-BA28-E083E85A2E6A';
/* SQL text to sync 5 entity field value row(s) for entity field ID DDC44F43-A668-4AA8-B3C7-D55B4846AA03 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '408C7B47-4D52-44D6-B484-8838AD7280DC';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '478B33A5-3EA0-4C44-A77B-76038A638DAF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '89D373C9-7673-4328-AA48-46987603EB66';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9860ADC8-C3AF-4DEA-B795-4F76C04BDBA6';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E243C429-4611-4C27-BA72-2AB6E26177C2';
/* SQL text to sync 4 entity field value row(s) for entity field ID 8C84CEBF-0851-4EA5-9C3F-83B663CB303F */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'BBD8E740-8996-4702-8876-E3369BB112F3';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '163E084C-CA2E-4FC9-BFF1-70F6CB0F5024';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '27F70916-1308-4FE9-9405-7C3627579197';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2D38E15B-B472-4920-8A84-6BBFE4698CD9';
/* SQL text to sync 3 entity field value row(s) for entity field ID 4753B406-4561-45DC-9D8A-330C02446BF3 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '79DC7802-E5B5-4C36-906B-2A7B597C79CE';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1C048E2A-F135-49FB-A385-AC60A00AFF99';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A96340EB-8946-42D5-902D-1D2A90698AE7';
/* SQL text to sync 4 entity field value row(s) for entity field ID BDB7B969-A58A-4273-931D-9BD37AC0693E */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1E7AB2AA-B70F-497B-9879-A05E215BB53C';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E3DBB1EF-B090-42AE-9680-FD505649FFEC';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '87CB0B01-BF14-49CD-A5FA-FB95F49863E3';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C788497F-571F-4CD6-8ECF-D0DC058C0B4D';
/* SQL text to sync 3 entity field value row(s) for entity field ID 06FD7569-3A9F-41FD-B11D-3F60EC2ECC22 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '4818B029-1BE4-429F-916F-ACB3A422B67D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9C730B8A-FC1B-48B2-964F-910430DBC9F3';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3C19DE26-F6F6-4D6C-A941-C35091FA268B';
/* SQL text to sync 3 entity field value row(s) for entity field ID 7482D14D-FC11-4DB7-A5F2-820F7186E8D9 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '202A0A57-9301-4B9A-8902-111FA479E242';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8BD376D9-CAD7-41C3-9AC3-C720AEBDB794';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '14F514BB-980A-43BE-9CBB-527A28F40C45';
/* SQL text to sync 4 entity field value row(s) for entity field ID C3898D14-7DAF-42AC-9174-9E637EDEC8FF */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '598A925F-0748-44F2-9756-9E8BFA1760CF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9D32596C-50D8-4208-A9CA-C7E3C4E91F81';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'BC348F59-113C-4216-B5DD-5136DE2FCC8E';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '962307CA-9839-42A6-9FF6-294C3C786314';
/* SQL text to sync 2 entity field value row(s) for entity field ID 29701F5E-C68D-4B1C-98CB-C87B75852343 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C1240B5D-971A-4E48-8417-175F1F7EE6B8';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '4683AE3E-535E-4002-A35C-8385CF69311A';
/* SQL text to sync 2 entity field value row(s) for entity field ID 77945A3A-1C62-402E-80F6-A9316C938656 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E78C5260-C816-4338-936D-8E6A36930835';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '08595161-B9B8-44DF-B834-AC7E1FEACC88';
/* SQL text to sync 4 entity field value row(s) for entity field ID 18C10F63-C6BE-4924-AF5B-3D69BC07C3EA */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'BA72377D-E517-4B2A-B0B1-4C17FE64A46F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D3211E63-7CD7-47B6-81C0-76C2F9B04910';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EFF4C223-B8BB-4D1B-871D-4A3603A01850';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '917E4D31-E5B1-4365-A647-5EAFAEE5CA15';
/* SQL text to sync 3 entity field value row(s) for entity field ID EDF84A26-1F31-4059-A391-64DAD41689AC */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2D2D7D23-8DF3-4AEC-8548-8BC2C9AF129F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '69376F7A-0078-46F3-9E33-0264EB92C43C';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '08B0357F-8AFF-4CA0-849C-F7CB56ED9C94';
/* SQL text to sync 2 entity field value row(s) for entity field ID BCC208D2-C19A-4221-B430-01F60417374D */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1B86595A-A79C-4954-B1BC-9A155484FA6D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C478E3D6-CE18-468C-B59C-D74B61AA43FE';
/* SQL text to sync 3 entity field value row(s) for entity field ID 8E2F1AAE-4AE3-449D-962C-0C30DD824C80 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '039A808A-27AC-4C63-931D-7A2674DEC557';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0127E3D4-54CF-459E-8804-076FF429A5EE';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0196C21D-5E0F-415C-910B-A5C2CD22EF4A';
/* SQL text to sync 3 entity field value row(s) for entity field ID 0FF6AA9D-ED28-471A-8A1A-78C36B32DBD7 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '329B5CA1-BF7F-4184-9166-16E2B65869E9';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '17957FB7-2F9D-4105-BC0D-FC0937BB5C5A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1FD6B4FD-773B-4FA0-991A-AF9CC4E358B8';
/* SQL text to sync 3 entity field value row(s) for entity field ID 0135EE57-6069-4C28-8019-D50BCC7A0ADB */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B94FA861-64F5-46BC-B355-91E555508C87';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D3EBC8FA-6DF6-454D-81CD-2A13AEEC7EC1';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '93FCE599-47BF-46D7-8F31-B673FFC1AFE2';
/* SQL text to sync 3 entity field value row(s) for entity field ID 27964D06-8F50-4FCF-A8DE-8087B0833674 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1E242579-D263-4B5A-B82A-4C47D8B09EA2';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8651044F-4CA5-482F-AA0D-6302B3B8CD49';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'AE1721E7-DEF7-4139-B10F-7B2E65547FE9';
/* SQL text to sync 5 entity field value row(s) for entity field ID 8EA871F4-D5B5-4B25-871B-CD4C90D16863 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '93DF4E1B-0815-4581-8A12-A33A42B060AF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9B68B322-4747-4B2C-B46C-DE580C0A5037';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0E43F6A0-C9F5-4464-9BDD-86108782982B';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '4D3F65D6-412C-4E63-8DC2-6102C2C4AA6E';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '758FE25C-75BA-4C6C-9638-AAC3C4EB6A0C';
/* SQL text to sync 5 entity field value row(s) for entity field ID 67CD1EC4-60B7-446D-8745-6B26C64C1B46 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C95CF0AC-E6D9-4D0D-8C95-8D6C1BD3ADB6';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3A7BB7BD-AAB6-4BA5-9B72-BCCDB9069838';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'BA0C207B-1D6C-4962-8647-001E63E251A7';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3AF2D0BD-C343-4660-B181-4171D799A875';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C545F78B-4AD4-4811-8717-EB2EE13940F3';
/* SQL text to sync 3 entity field value row(s) for entity field ID CD04E98D-BDBB-4A3D-87CC-AE94824A76AF */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '333B4B22-2467-4314-B32C-C3077B34829F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B3188640-7EB5-4112-AD55-956DCAE559F7';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '97E54BFE-BB12-44FF-B443-06B590DDD962';
/* SQL text to sync 4 entity field value row(s) for entity field ID DFCEE14E-6200-4025-BF35-06E5A2FDDD8A */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '72445612-D5C5-4D8C-AB13-80C6F0C21DCF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CE04C1EA-2CDB-4011-9ADB-4CF7E26EA768';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1077619F-A6F8-4F0A-9635-6EE2E61F0DEF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '073A46F3-C42F-48C8-A4F9-B434BD942099';
/* SQL text to sync 5 entity field value row(s) for entity field ID F04330BA-4A37-4674-A2FE-237CE04E2C52 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5D4C455F-8D8D-4DCC-8FDD-439738BAAD16';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3875AD27-8BAC-47FE-90F2-F3D4FEFFF227';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A24D12A8-2732-4895-8550-83AD3789F8C5';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '37332B77-AB7D-4410-BEE9-AD3D7611C6A4';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D657350E-E67D-4E8A-9AEB-A67EEBC1BDEB';
/* SQL text to sync 3 entity field value row(s) for entity field ID BE1B6707-CED9-4594-BC53-46BACAD7CE32 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E2E4D968-62C1-4A9A-A0A8-BD97AC3EEC45';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'FDF5A53D-5A0A-4D87-BE56-70B4532A2AEB';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'BF360464-BB01-46E3-B0BA-D947511623F7';
/* SQL text to sync 4 entity field value row(s) for entity field ID F518F674-1DF9-47BF-9582-12941C987BAC */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '530EF7FB-2E1A-47D9-A530-61A0D4860FBC';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'F533B506-688A-4D9E-BE4D-1074D2BD0D7F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '73C7A5F0-7EC4-4BAD-B5D6-DD78BD5C8EF6';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5473EBBA-515D-42B0-A271-B5DCDB31AFAA';
/* SQL text to sync 2 entity field value row(s) for entity field ID 694A13EF-B8BA-4133-A7DE-C3C1FA7643E1 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '4194889A-9FE5-4947-BC74-4C43019C5BF9';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A575D0FD-04ED-4696-A227-B24C662E6776';
/* SQL text to sync 5 entity field value row(s) for entity field ID 7B26BC95-AF8B-4043-87BE-B0FED0424B5D */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A3474371-61B7-47F1-88AA-8DB7D31A9D9B';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'DC3ACE06-F319-482C-96A3-C9D1B6DD7EB5';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EC64423C-8F29-4019-96B4-AB273EC50F4A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '851AECBD-65B1-44D5-8460-8E54826E9D1F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '74AA37D0-7A72-4D64-8989-B87C12310EBF';
/* SQL text to sync 2 entity field value row(s) for entity field ID 97AE2987-5CED-4510-AC22-478651C08654 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D2BA6941-74C0-477E-9FD6-020E5CECC51A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2D2D96D7-0CFC-40C2-A4A6-3FD1D9E59E9F';
/* SQL text to sync 2 entity field value row(s) for entity field ID 8A1E2C12-6D18-45D4-A489-A559B96D9858 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '58BE70FC-21F3-47AA-A5B7-469F2C7F4380';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8B7DADEC-939D-4BB0-8434-D972FD3EB6D2';
/* SQL text to sync 4 entity field value row(s) for entity field ID CB76D493-C537-4AEB-A056-084434933F4F */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C92C4EBA-D2F8-448B-BDE4-618E639F7B91';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '04D28D5E-2E16-4DA1-B40B-DAD6F1103BA6';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'F81753FB-EBFC-4259-9192-055A383ADA80';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '567F5CF9-CE29-4B05-AF7C-EB98BE9E852D';
/* SQL text to sync 2 entity field value row(s) for entity field ID 3E03C872-2A07-4939-8C01-39C5365D9346 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1421BF56-4AE3-4FB6-B357-E457E5EAFD91';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2A398881-4514-4EEE-A128-B10DDF177C9D';
/* SQL text to sync 3 entity field value row(s) for entity field ID 635FE909-3C59-4E41-9EB2-B566B6A03CE1 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'F7BCC5DB-6BE7-49A2-871B-A529C2F12BB9';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0C694FE7-FC5C-43BB-B31D-4DF92159F839';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E6AC0D03-0EAA-473E-B647-C4566B861725';
/* SQL text to sync 5 entity field value row(s) for entity field ID 3D0FC519-4CFB-4E8D-B82A-13380AF14A58 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '66B46739-BA58-4CE3-85CD-ED32AF3824E9';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9DAB040E-961B-4174-A04E-8EA7E63AE937';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '325C44E1-1814-48F2-98D3-64D53C350F37';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C2BC92E9-6207-4572-A536-383313EC6EE7';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1DF2EE06-7192-42B8-ABA6-B39431918862';
/* SQL text to sync 5 entity field value row(s) for entity field ID 0719EF52-1AAF-43AD-8125-401BF64AEAC7 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A391E281-819D-496F-91DB-324C7E4551F8';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1F111090-176A-4DA8-B957-B761E96FF1F2';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '45B4144B-FF16-403E-882A-605A90693DE0';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'FC8EC2E2-A882-487A-A10F-7BD19B09DD1A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6C94D09F-6126-4D2F-B454-6F36F6BDB60B';
/* SQL text to sync 2 entity field value row(s) for entity field ID B0CAD038-AEC6-4152-8120-E90C126217C0 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6A995705-31EE-41CA-A81E-23AE9FD53577';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EF96E133-ED60-43B9-9F04-E393D0311F8E';
/* SQL text to sync 2 entity field value row(s) for entity field ID 7D62D2CF-C52E-47CD-A838-F7D5618F8748 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '49902D00-A4C3-4185-A885-E24CCDB571DD';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'FC7E661F-692D-4A66-A4DF-05E49AA4B629';
/* SQL text to sync 4 entity field value row(s) for entity field ID F54D4044-F292-443C-8BE1-F8BEE8A87149 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2668B431-C10B-4F8D-B6C3-52B4702EE617';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '76631B07-D169-4090-8306-3D5724365A79';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '15FE3594-86BE-447D-B16C-1BA1E322577D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '4341D853-1AB7-4B6E-8B44-6FF03738AF1F';
/* SQL text to sync 3 entity field value row(s) for entity field ID D3D719CE-8F97-4F8E-802F-1DD83FF868B2 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9AFEF5DF-5461-4693-AF16-BAB0F83DE299';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8ADE639C-3FC1-4D28-989F-EB281993AEC3';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'FAC8D102-756C-4362-AF65-9ADFE6E05257';
/* SQL text to sync 4 entity field value row(s) for entity field ID 50926F30-3D74-41B9-95D1-D69AFAE6C315 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '70DCD611-59D9-4275-AF84-6A5C325FF89F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9C98C697-A42A-4F27-B9D8-B5EC4DC90AFA';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B26FF237-F839-4E3B-BDD7-36F5BA9D2B3F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A999EFCA-C6DA-4E76-A514-2B11B2FF36F9';
/* SQL text to sync 2 entity field value row(s) for entity field ID 67487A8C-4726-4472-A880-F45BC2CEE646 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'DB8EF619-8AA9-4968-9196-22FE6F3D9503';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8ED0DECA-DA48-40CF-8364-D01AF0552E3B';
/* SQL text to sync 4 entity field value row(s) for entity field ID 1FE1AC62-F1FB-4939-955A-8624544A9AE5 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5594DA83-146F-4E51-B841-D63857191040';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6B911919-C53A-43D7-AA62-B4DDC9068DA8';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'DA3B9B68-9A70-45C0-A27D-BA6F68AD5838';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CD64905A-BCB2-4196-B154-05F3B26FB99A';
/* SQL text to sync 8 entity field value row(s) for entity field ID 8662A268-9580-42FD-9D59-A91BE9237AE9 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A12C2ADE-22D4-4E99-B024-CCACC28A7564';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'FB0399F6-33CA-4006-840E-C202B721B0BF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5A689EBD-C723-459E-BE1D-DB41B9564235';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '23446E44-984C-4F67-9E2C-0BC35982741E';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6D3EF1AB-B80B-4F7B-BEF3-C955612E723D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1A0943A9-7CD5-453B-A039-E8B49F7E7E36';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C892EB79-8175-40E7-AA5D-28AC06C13214';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '06AEFED8-BE86-42EE-857F-87A5703A58CA';
/* SQL text to sync 7 entity field value row(s) for entity field ID 0A5E5AD8-EE0A-461B-A63D-987D7A3D8334 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1292E72D-7FDE-4FCD-9554-BEB7BCBA5817';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'F37EDBEA-26CD-4370-872D-BA4FF692D622';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9C5839D0-AB1F-4788-B819-A6C647A5979A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EFE755DE-057A-4F16-8234-B3C5400EC12B';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A3E5EFA9-D550-48ED-8099-2B199385FD4A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6590BA62-4EEC-41E8-B434-B73A6CA1EB29';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6A07B005-0DBE-4B33-914D-ABAEB08949B6';
/* SQL text to sync 2 entity field value row(s) for entity field ID BBF54AB0-BB0D-46A2-9D6A-612E77B7E3F3 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C1E5D8B1-9BDC-42C0-87A4-7C25CA1573C0';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'DC73612B-08BB-4545-953D-AC5424FE3120';
/* SQL text to sync 5 entity field value row(s) for entity field ID A20A797F-E710-4807-8941-88D240441DE7 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '781EB4B1-7632-4740-B770-9954E09CBBE3';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'BD097080-782E-40AB-A5FF-27A3483442B7';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '39626BCC-8907-47D4-93AE-44B8B2F0C44B';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'FC94EC0B-0A76-44F0-BECB-4E5D2CD32379';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '98389DE0-C998-477E-8130-98E1D822399C';
/* SQL text to sync 4 entity field value row(s) for entity field ID EE4B03E7-64C7-47EB-9BC2-3CA5A47A231B */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '38563BC0-04EA-4AB2-AB83-78200E038C23';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EEA953CC-6660-43CB-8894-0F5B100623D8';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B420FE3D-D391-4819-9186-35F38C3104A5';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CDCE3DA7-8612-4091-9C3E-18BEC67A242B';
/* SQL text to sync 4 entity field value row(s) for entity field ID F70FB042-7F85-4D3A-8AD3-9DC615FB0367 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E8E380FA-C3D4-4D6D-8EF5-D5065DC684C1';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3257B8E4-B485-4995-A909-D895ADD9137C';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '7B7546A9-B6EF-434C-8449-17C43ED04DE1';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B0C1A1A7-1DE1-4C78-8985-54AC89EAA77B';
/* SQL text to sync 5 entity field value row(s) for entity field ID C7C1BD22-6968-499B-9FFA-1931BEB97C0C */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6797AE12-3079-49E1-AE06-72A0BBCEB2B3';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0DE2C84E-C660-441E-9D0C-9197B40420BD';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'DC60F113-B6D8-4FF2-870F-EE0FE9B9E82D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'BBD51393-C31C-44F2-931C-824445FFDF79';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '84BF7F93-2F69-4A8F-9B7D-A533E1B7A981';
/* SQL text to sync 4 entity field value row(s) for entity field ID 808A32CC-D217-4750-873B-40B70B0D241B */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8D7A9571-2993-4BE3-9D73-7E1F70863F5D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C24109EC-A575-47C5-8FA2-EB5C601A7EEF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0085DA27-BF4E-45DD-89E2-9D21938A932F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D0418B4D-42E7-43F5-8DCD-7F00CC861F50';
/* SQL text to sync 3 entity field value row(s) for entity field ID 7CE7EF27-614C-49E0-A853-B4D809DA8DA8 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9F13F050-8186-4E3E-8FF5-137439A028B7';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '89A2C186-2F24-49FB-9B44-B0D393FC8D02';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E0C691D7-876D-463C-89F5-460BC533911B';
/* SQL text to sync 4 entity field value row(s) for entity field ID 5214C1CF-7583-469C-AA86-D1699063A784 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '727D683B-C74A-4C16-A696-ADBF859EA93D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B2516E6E-6DFA-4A88-A46E-9091160BC71A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6FFE8FC7-6670-4914-852C-D05096B209DD';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '4552341E-F7AD-4C47-BE41-AD38A1EDAA6D';
/* SQL text to sync 4 entity field value row(s) for entity field ID 4C59CC82-FA2A-4837-8E54-4D280B4B023F */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0060F4C5-9807-40B2-8737-92DB448FB28D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '967B1B88-1442-4B68-82A1-D5C769228F8F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '81DDE2A8-E73B-4415-8058-3856EFCDE9A8';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E6ABFF0B-889C-424B-83C5-DEA5D6B6BB45';
/* SQL text to sync 2 entity field value row(s) for entity field ID 65BC9DF4-88EC-46F9-BE8C-E66740B7EAD1 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '35292864-11BA-4CBC-B2A0-EBB99648BE81';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C0696744-57FD-4A5F-9465-4B613070B9F3';
/* SQL text to sync 4 entity field value row(s) for entity field ID 1BAA4D04-4210-4698-B294-0DC36066068A */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '078A297D-0FF1-49F4-A6CA-6CE25C5FDCE1';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3DE0AAEC-6024-4DC1-AEBE-CA18897B171A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '73FE2E91-EBF4-4B64-AAAB-1A69B80A6531';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '890B1504-2D4D-4574-A346-765C2E3943CE';
/* SQL text to sync 4 entity field value row(s) for entity field ID 04045555-8BEB-481C-8E8F-BAA92CB0F67A */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'AB6C8285-7864-4131-8FFC-371FFAE39D0C';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '338C8C2E-1AD7-43D0-9EC8-604F9B13CD36';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3A1ECB83-D843-4A42-8A8F-A61BDA8F328F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B93E4B80-8054-45C0-8359-83DBA2E752F0';
/* SQL text to sync 2 entity field value row(s) for entity field ID 529EED0A-ABE7-4AAE-8F56-BF87FAB1E380 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2DECF023-168F-4D89-96EA-EC4FCF8ED139';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '10252719-820C-450A-92D8-60CF998577A7';
/* SQL text to sync 5 entity field value row(s) for entity field ID 3C27BAA3-701F-4F54-8316-C4B1C58268CF */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2417AE63-737A-4D63-9A5F-603753D2AA65';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '46755526-D538-411C-A445-926E6C411BDD';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C3A2AEAA-78CF-436F-A381-D85A09A61372';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '79446E56-383A-4A27-ACBA-DA884D53D0AF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EB21C09D-7BA7-4FAE-B5C5-F2A1426C60A9';
/* SQL text to sync 3 entity field value row(s) for entity field ID 6BFBDB3D-F153-40AA-8BAE-1D28E860FE77 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '81A6DBAE-5382-4EDD-BB3F-E412EA15815A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CB3A7085-725E-40BF-BA5F-6B8E95FDE3A5';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5D334652-B416-4F85-8515-06F77DD47062';
/* SQL text to sync 5 entity field value row(s) for entity field ID C615094E-72CC-4D1D-9896-65E0A2FBB571 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '630369F3-035D-493B-94CA-0AE81FD10E78';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E17C56B3-FA21-4D9C-80B5-ED95B13905AE';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A84D66FB-81C8-496E-B3C9-1CDAFBF5DF16';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '939B15CD-097D-4077-A7B7-27DF245B3A60';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '309389CC-613B-4BAF-8A2E-D5F01999DE32';
/* SQL text to sync 2 entity field value row(s) for entity field ID F48B20B4-31D3-4E85-9E96-02A0521C1E61 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '51103875-71D5-4478-ABA0-F37795D5F3E9';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '509132FB-F541-4960-8809-322D2A86B88B';
/* SQL text to sync 3 entity field value row(s) for entity field ID 3B537734-19C4-4CB6-950E-D345F52F8859 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B7B0F014-3F0D-4064-9784-E47B4EBC7785';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EDA62DEB-83D4-40D5-AD85-5E021D40BC51';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D857A56F-039D-4C21-B061-F4381DC700B1';
/* SQL text to sync 3 entity field value row(s) for entity field ID FD3C0816-DE9B-4917-A4B6-79BA623E424E */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '135403BC-19F7-4C20-AFE3-2C450DC43DB2';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '34281422-BEA7-4F16-9D20-EAA89DC75D67';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A6A523EB-A5C1-45CF-9704-F02A95DF6199';
/* SQL text to sync 5 entity field value row(s) for entity field ID 9729E5C9-F439-4C24-ACEA-20A2077D138C */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CA33F4D7-0E8C-4E0F-8B8E-751CBA98070C';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '003C640D-4B32-4EA9-B57A-6EBD009135C0';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '979FA5E2-154F-44DD-B474-C8F31E725B68';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6A5A7F11-A934-4E82-9310-E870A70049C7';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '130A34C8-E2EA-4DDE-B86F-A76FC1452708';
/* SQL text to sync 4 entity field value row(s) for entity field ID 3C5F69B5-EAD0-4B19-8B1B-DC59C4917F88 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '554933D1-9C03-42CD-B5D6-98D78A62D5AF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'FA054729-111E-4906-9ACC-F1E3F88348AB';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '03F97B27-BB34-436B-987A-3735F8C71D53';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CB4EC4F9-6295-4403-BE07-7C5A38504B1E';
/* SQL text to sync 5 entity field value row(s) for entity field ID 697D5408-25C7-49E9-8B61-08750F929541 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'B242F3B2-4E63-47CD-8FF6-1AEA03F56D7D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C153E156-D880-471C-825D-ED87CE0C1485';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '28EE2F12-FA7F-4C89-A9AE-428542E52235';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'FBFE3920-B780-4514-A6A2-C73197098387';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '37100862-EA9F-4914-8922-7CB64CE9F444';
/* SQL text to sync 4 entity field value row(s) for entity field ID D041E084-D89A-4E9A-BDA1-3BDAC61DC6F2 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9428ED8E-21D6-4071-8946-9751DB3EF073';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EE5E305E-5C1E-4EE4-ADDE-F67A0890C6FB';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EBE600F0-F201-4EA7-93D9-05E650DB52CD';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'ABAC803F-A48D-4F22-B136-68ADE2CA5E11';
/* SQL text to sync 2 entity field value row(s) for entity field ID 5E447721-46FF-4E66-83B8-41CF888D58E0 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3A25E8A5-BE01-4AAF-BF47-580EAA1A90A6';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6E46983C-B106-456F-BA2E-7742338713EB';
/* SQL text to sync 2 entity field value row(s) for entity field ID 7C3A1E0F-F43D-4D91-BFF8-CA152D301E24 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0D06BBA4-2391-497F-9A81-A56963E7E7EF';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '36FB9536-958E-4679-9CD6-66296F25C5C6';
/* SQL text to sync 3 entity field value row(s) for entity field ID 7857579E-5DD3-44DB-9226-97855A09AA2D */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '426BBDFF-8C6B-46E7-B79E-D769ECB59E7D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E672F01C-EB62-4125-9EC3-2840A42BA88C';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5C447CAC-32B4-4F0D-B4D1-F54D4C141622';
/* SQL text to sync 5 entity field value row(s) for entity field ID 823EBB60-20F6-49ED-AFCE-805F0EA9E715 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6112F2E5-F056-4CC6-897D-DF14AD6A473E';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '838A25E7-CE95-4805-AB77-0AF026A7C7DD';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2F1035AF-94EA-4C1E-9BE2-37A1F0B5C2D9';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'F4E2E851-6CDD-423E-90BD-C63324036D71';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '52333379-0D6A-47BF-8F63-93EA82EA7F5F';
/* SQL text to sync 7 entity field value row(s) for entity field ID BB6560E3-6E78-4B6D-A11B-F7D45253C370 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C7DE496C-3AA1-4032-84FB-6B080FD69983';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '877ECCDF-4A54-4D9E-9CCC-75875BCDCB3B';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A344C7BC-BFB5-4721-8161-D69C17CEFB18';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C65EE29E-8878-43BB-B584-9C1EA89E24E9';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D03C23DC-F91D-4FEA-B9E8-16B024F010BC';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9D29E943-550F-44CE-86DC-DA3667DD1F0A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '50FBB213-0C8C-4D6A-839E-6144FD4B02EC';
/* SQL text to sync 2 entity field value row(s) for entity field ID 836F2FDD-8E36-43BF-AB35-135EB2E77CE9 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'A02FE3FA-D71B-47AB-B305-2984CC310777';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C3341D7B-DA1B-4678-93F6-AE14305EFCA7';
/* SQL text to sync 4 entity field value row(s) for entity field ID 44330A58-EAC2-4B6B-A834-F5C3E33BC8F2 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '15A49FF3-554F-4A1A-9BAF-18E8FE7453B4';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '078F1818-DDAC-4B38-990E-C07589AC37FE';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2AAA6755-5100-4990-8292-75CE81E0F2F0';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '6CBB848E-A1B2-4D67-8947-32EB7ADC9205';
/* SQL text to sync 16 entity field value row(s) for entity field ID E2EDA043-B7D5-45C9-8606-AF585833EB10 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C65206E7-393C-4EB0-8C91-516E332C631D';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'AD091492-029B-4138-90BD-4BD8B67CC6C0';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'AAFE86AB-C59F-4DBF-80C3-EBAA173FD6B7';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CFE9AC5A-D2AE-4D6E-B696-9C2C9D8B6CD4';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '5644D706-A91A-4345-91D0-3AAAC31F9195';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D2964612-B74A-4DC8-B494-8E615404A3FA';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '547A82EC-F15E-41E0-8FF7-DF40850CF51F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CEF6095C-9F0E-4522-8F59-33D013F38114';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0C002CE3-4C41-4D06-A934-CA7E745C3F5B';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '93F6F9C3-CCA0-4073-8E50-0377DEC3A69A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '56C03837-0A43-45A7-9061-F405D7D06374';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '673968EA-DBE8-47D4-BFC1-92C3BF7F5238';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'F51C8686-A10E-4655-A06C-466B469B89E6';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '706BBA1B-51E8-4664-A471-7A99E3FC9808';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'D9945CF3-A591-4C90-9384-287538F38E14';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8079E095-2576-49E6-8718-49D0AEC04981';
/* SQL text to sync 2 entity field value row(s) for entity field ID 1C0B326C-7EAC-40D2-BAB7-5BD2DD00418D */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'EE4D4031-EB18-4298-B7F0-A442C48BC2C6';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3FD922C3-EC28-40C7-B023-6FAD3B6D4078';
/* SQL text to sync 6 entity field value row(s) for entity field ID 416959B0-5D81-4619-865A-8B22466F02F2 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '950A26D6-CC3E-4071-A14A-179BA7B46C3E';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8FA878A8-467F-4DFE-9E38-BAFE3233B1C5';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C06FACDF-783D-4CFD-BFA3-395BFC55A255';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '53E10F10-A705-4567-AAD8-BC9FB6AD5CE5';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9FA191FE-B4A8-44E3-8358-1833F0B455FB';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '223850A0-4D45-47F5-A051-3E30CBB5107F';
/* SQL text to sync 5 entity field value row(s) for entity field ID 64AF75F2-8846-4F4B-91E6-06A1CDFC53DA */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8656C644-AB00-45E7-8C50-39907FD36E74';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '9BAA6A9E-5D9D-4C3A-A522-495910ECC7B6';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '2C6F41B0-048A-4F2C-B049-AFD6F09D649B';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '3A33C4DD-C6D5-4A51-9AB6-BC16454EFADA';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CD1B41E7-BB2C-4181-BA06-4E6A56C7BD55';
/* SQL text to sync 4 entity field value row(s) for entity field ID 97A7E7EC-C57F-4475-AF54-023B0BAEF483 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'E12CEE4A-9341-430A-9532-A798722BFD8A';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'C0047094-C041-4A6F-9A40-96659A546596';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '03CDA722-5F67-450D-8B5A-6AB7FA407C73';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1B17248C-6459-4FCC-B2A6-D9BDF8BE4319';
/* SQL text to sync 2 entity field value row(s) for entity field ID 929ED0C5-9BC6-4762-9325-CC6C5A6019FB */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '8B329FB5-7B0A-4A39-828A-64F3558F818C';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CE7D876E-8EC9-4BCC-9AF2-50F92CD4DB67';
/* SQL text to sync 3 entity field value row(s) for entity field ID 91454D18-29A8-4915-A153-DF937F8FEB06 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '320AD895-CD51-45FF-836A-A93D5395F51B';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'CF93B2BA-8566-40DF-9035-84DCB8F98B24';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '4D72BFB1-A421-4B9E-9081-325F63C8878C';
/* SQL text to sync 4 entity field value row(s) for entity field ID 7463B605-D458-49D6-8D62-93DA1059275A */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '99AC2A93-E4D3-475F-A366-89DD07570F7F';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '4343FF9D-C687-4811-8E22-131DE3A04EED';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '1BCBBCDC-A30D-45F0-808F-7F140A46D177';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '79BF8603-ADFA-428E-BA66-ECC12D27CCC1';
/* SQL text to sync 3 entity field value row(s) for entity field ID 4F101828-E38C-4A0C-A76D-EC02C35D9154 */
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '7E831BA9-2727-4A84-BAAB-D121286427DC';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = '0AEEA88D-DDD0-4B9D-BA30-19A7196A6692';
UPDATE "${mjSchema}"."EntityFieldValue" SET "Source" = 'Check'
WHERE
  "ID" = 'DFB728D6-0FFB-4F44-A0C4-292AF6CA5865';
/* Deterministic search-flag hygiene — clear AllowUserSearchAPI */
UPDATE "${mjSchema}"."Entity" SET "AllowUserSearchAPI" = FALSE
WHERE
  "ID" IN (
    SELECT
      "e"."ID"
    FROM "${mjSchema}"."Entity" AS "e"
    WHERE
      "e"."AllowUserSearchAPI" = TRUE
      AND "e"."AutoUpdateAllowUserSearchAPI" = TRUE
      AND "e"."VirtualEntity" = FALSE
      AND COALESCE("e"."FullTextSearchEnabled", FALSE) = FALSE
      AND "e"."SchemaName" IN ('${flyway:defaultSchema}')
      AND NOT EXISTS(
        SELECT
          1
        FROM "${mjSchema}"."EntityField" AS "f2"
        WHERE
          "f2"."EntityID" = "e"."ID" AND "f2"."IncludeInUserSearchAPI" = TRUE
      )
  );

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = '77945A3A-1C62-402E-80F6-A9316C938656' AND "AutoUpdateIsNameField" = TRUE;

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Checkout Session Steps.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D8AF2354-54A9-4CA4-AB4D-6E5C0F8909E7';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Checkout Session Steps.CheckoutSession */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Step Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'FA9B659E-8641-4B30-90BA-040BC27E2063';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Checkout Session Steps.LastReplayedByUser */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Attempts', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7DCB05A1-A540-41C7-9173-2CFDB66A0065';

/* Set entity icon to fa fa-tasks */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-tasks', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '609E4679-D662-4ECD-9C54-722B8ACB1724';

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Checkout Sessions.Distribution */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Checkout Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '3E82B098-66D2-4140-BB4E-CB641BD202E3';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = '3E03C872-2A07-4939-8C01-39C5365D9346' AND "AutoUpdateIsNameField" = TRUE;
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '4AF3234A-05DC-4EFA-81F0-AF5F73006C2A'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 4 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Dimension Defaults.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '95404C2E-113F-4B5E-B7C8-17D4E03C6272';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Dimension Defaults.Entity */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Default Assignment', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1D32EE96-DA54-4064-A629-795BCBA96C51';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Dimension Defaults.Dimension */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Default Assignment', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'B5D3594D-D32D-49E1-9C08-62F0D8E60F2B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Dimension Defaults.DimensionValue */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Default Assignment', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '4658BBB3-7E77-48CF-96A8-A8151B009A68';

/* Set entity icon to fa fa-sliders-h */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-sliders-h', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'D80AAA3D-50F9-4410-96DE-DC8A609DCADD';

/* Set categories for 4 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Entitlement Access Overrides.OrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Override Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2E1A9EEB-6793-4387-9AFE-F2E55D86150F';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Entitlement Access Overrides.RequestedByUser */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Request', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '4AF3234A-05DC-4EFA-81F0-AF5F73006C2A';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Entitlement Access Overrides.ApprovalTask */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Request', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'BAFF21C2-A6EB-42D9-A098-B843FE7F56D1';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Entitlement Access Overrides.DecidedByUser */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Decision', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DF411D46-57D5-409A-98C6-F74121FEA4FC';

/* Set entity icon to fa fa-shield-alt */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-shield-alt', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = '4B274763-06F1-410C-9A8F-60EF285DA244' AND "AutoUpdateIsNameField" = TRUE;

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = '024C4A3E-67E5-466B-9878-0F8B5EDC9210' AND "AutoUpdateIsNameField" = TRUE;

/* Set categories for 4 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Invoices.PaymentProvider */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Invoice Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1390CAEE-9E1D-415A-B663-964F6D3020C5';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Invoices.OrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Invoice Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '74942EFF-6FA3-4C69-8400-6860FA2C129D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Invoices.Company */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Invoice Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'EA7652ED-6B8F-42EC-8E0C-A7FD11335542';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Invoices.IssuedByUser */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Invoice Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A6207A06-05AC-4EA0-A916-8FD75930AE2F';

/* Set entity icon to fa fa-file-invoice-dollar */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-file-invoice-dollar', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622';

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Payments.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '035C9D20-EA33-4144-ABA6-369D1D66F935';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Payments.PaymentProvider */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Payment Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'B6B0BB4D-1C04-42D8-B4EA-44CC9DDEEAF5';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Payments.PaymentHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Disposition', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'B4CCEE7A-E75D-476E-A702-DDB040FEC7E3';

/* Set entity icon to fa fa-credit-card */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-credit-card', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'BF3B92DA-2C31-4C81-87BA-6CE08FC5B85D';

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Event Order Lines.Person */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Attendee Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '024DAD21-CEC6-4D95-93BD-AFB041195D80';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = '4DFE941D-EF3B-4095-A2B3-1D0FFC1FF5DE' AND "AutoUpdateIsNameField" = TRUE;

/* Set categories for 4 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Header Payment Schedules.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Instalment', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '852A46CF-86AB-44DC-A760-3261BAC621DD';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Header Payment Schedules.OrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Instalment', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A3E2AAB0-53C2-4B01-9EC7-724149BA8B75';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Header Payment Schedules.Company */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Instalment', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C3812C66-52ED-42AC-B2AE-E43F3576809B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Header Payment Schedules.InvoicedByUser */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Invoicing', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'AF2FE195-4BCB-401A-99B2-A17FFC9E59F3';

/* Set entity icon to fa fa-file-invoice-dollar */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-file-invoice-dollar', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560';

/* Set categories for 4 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Line Progress Measurements.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Measurement', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '73C34A99-16C9-4866-86BB-111759FCB1E2';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Line Progress Measurements.SourceRecordUUID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Measurement', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C8C08331-ACAF-422E-91EB-4B9E3EB322B3';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Line Progress Measurements.AttestedByUser */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Measurement', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'CD612866-B396-40A8-A8AE-F687F8D06DBA';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Line Progress Measurements.SourceEntity */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Measurement', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '6DDC4B4B-EC85-48F1-A0C3-7A07C6AE9CCB';

/* Set entity icon to fa fa-chart-line */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-chart-line', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '9F5508E8-9F4F-4F5D-B991-C98BF0043498';

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Line Price Components.SourceRecordUUID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Provenance', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '44AEF903-AA61-4DB3-BE16-D0D9EB9EA7F1';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = 'C664D31A-9723-4653-B271-9DD4403952E3' AND "AutoUpdateIsNameField" = TRUE;

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '4245AC58-1710-4CB3-AFC3-20794B979D0F'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 2 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Webhook Deliveries.PaymentProvider */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Delivery Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'F4ADFC7F-6546-4BE1-9218-06D3BE50DCF8';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Webhook Deliveries.PaymentIntent */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Payment References', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'B540CBD8-2A10-45A2-98A5-3834B75DBA44';

/* Set entity icon to fa fa-exchange-alt */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-exchange-alt', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'D344C546-4B63-422C-8636-64B29893F2FE';

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Details.SourceCustomerPaymentMethod */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Payment Provider Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'A2F49B67-7EC9-4F28-9460-AA6B9282FDCF';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Details.StoredValueAccount */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Transaction Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '93FE715D-C1B7-4B6E-8B8E-6C2A6E59B188';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Details.SourceOrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Transaction Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C013DBBA-0D05-42A3-9DAC-38C6B76B20CA';

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Intents.OrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Associated Entities', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '9AB69181-36E9-41F0-9DE7-446DBD94F6F1';

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Headers.PaymentIntent */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Processing Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '01F0A304-3092-4142-A73D-75A4CE08DBEB';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Headers.PaymentDetail */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Processing Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '05C789E5-552A-4F06-A338-562A50997129';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Headers.ReversesPaymentHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Reversal Information', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C5147B9E-E2B3-465A-B563-31C6CC7B8E7A';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '57A56E08-E0C0-4B26-B2E3-7A211327CD23'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Products.SubscriptionFamily */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Subscription and Entitlements', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '19744BA4-2E43-4DA1-B2CB-5C40DD122969';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = 'CBB17833-A6EA-4EB8-B998-86EE50F3AD2B'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = 'DCCFA411-8284-4D9B-9243-66EF94C64753'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = 'AD2A9CC4-154A-4FEA-83E8-15852D32DFED'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Subscription Events.Subscription */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Event Context', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DCCFA411-8284-4D9B-9243-66EF94C64753';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Subscription Events.RelatedPayment */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Related Records', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '67E58DD5-3C96-403E-993A-92EB854E31CA';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Subscription Events.RelatedOrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Related Records', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D1CE5C9F-5185-475C-A909-5327D88D1770';

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Stored Value Transactions.StoredValueAccount */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Related Entities', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'AD2A9CC4-154A-4FEA-83E8-15852D32DFED';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Stored Value Transactions.RelatedPayment */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Related Entities', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'EBACB7A7-14C7-49F3-A98D-AFF742013A2B';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Stored Value Transactions.RelatedOrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Related Entities', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'E5D261EC-C90F-438D-95D6-269464E6F24A';

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Subscriptions.MigratesFromSubscription */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Display Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '122DE4CB-E05C-40A5-AE72-518F5ADBCD7A';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Subscriptions.MigratesToSubscription */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Display Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1B6D24D8-8693-4D61-84A3-CA5D96A825A8';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Subscriptions.DefaultCustomerPaymentMethod */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Display Labels', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1140750A-1714-40DA-8A95-A97DF42C91F8';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '43597C3A-8C6D-4A9A-9159-2C9F33264287' AND "Name" = 'ValidateEndedAtAfterStartedAt') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('6cdff330-64bf-4c95-a766-00d80708de6d', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([StartedAt] IS NULL OR [EndedAt] IS NULL OR [EndedAt]>[StartedAt])', 'public ValidateEndedAtAfterStartedAt(result: ValidationResult) {
	if (this.StartedAt != null && this.EndedAt != null && this.EndedAt <= this.StartedAt) {
		result.Errors.push(new ValidationErrorInfo(
			"EndedAt",
			"End date must be after start date.",
			this.EndedAt,
			ValidationErrorType.Failure
		));
	}
}', 'When both start and end dates are provided, the end date must be after the start date.', 'ValidateEndedAtAfterStartedAt', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '43597C3A-8C6D-4A9A-9159-2C9F33264287');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'FCD8DC48-D198-430C-A684-67F3A36A96A7' AND "Name" = 'ValidateStatusDecisionFields') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('45a5d40b-ad66-419f-8b21-78c047c97170', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]=''Requested'' AND [DecidedByUserID] IS NULL AND [DecidedAt] IS NULL OR [Status]=''Withdrawn'' AND [DecidedAt] IS NOT NULL OR ([Status]=''Expired'' OR [Status]=''Rejected'' OR [Status]=''Approved'') AND [DecidedByUserID] IS NOT NULL AND [DecidedAt] IS NOT NULL)', 'public ValidateStatusDecisionFields(result: ValidationResult) {
	if (this.Status === ''Requested'') {
		if (this.DecidedByUserID != null || this.DecidedAt != null) {
			result.Errors.push(new ValidationErrorInfo(
				"Status",
				"Requested overrides cannot have a decision user or decision date.",
				this.Status,
				ValidationErrorType.Failure
			));
		}
	} else if (this.Status === ''Withdrawn'') {
		if (this.DecidedAt == null) {
			result.Errors.push(new ValidationErrorInfo(
				"DecidedAt",
				"Withdrawn overrides must have a decision date.",
				this.DecidedAt,
				ValidationErrorType.Failure
			));
		}
	} else if (this.Status === ''Expired'' || this.Status === ''Rejected'' || this.Status === ''Approved'') {
		if (this.DecidedByUserID == null || this.DecidedAt == null) {
			result.Errors.push(new ValidationErrorInfo(
				"Status",
				"Expired, rejected, or approved overrides must have both a decision user and a decision date.",
				this.Status,
				ValidationErrorType.Failure
			));
		}
	}
}', 'Ensures decision tracking fields match the override status: requested overrides cannot have a decision user or decision date, withdrawn overrides must have a decision date, and expired, rejected, or approved overrides must have both a decision user and a decision date.', 'ValidateStatusDecisionFields', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'FCD8DC48-D198-430C-A684-67F3A36A96A7');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '9E638C8F-6447-45D9-9137-B24E1047BCE5' AND "Name" = 'ValidateRevokedAtComparedToStatus') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('52c2e587-f4e9-4f57-94b7-5b93232d6e6c', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]=''Revoked'' AND [RevokedAt] IS NOT NULL OR [Status]<>''Revoked'' AND [RevokedAt] IS NULL)', 'public ValidateRevokedAtComparedToStatus(result: ValidationResult) {
	if (this.Status === ''Revoked'' && this.RevokedAt == null) {
		result.Errors.push(new ValidationErrorInfo(
			''RevokedAt'',
			''Revocation date must be set when status is Revoked.'',
			this.RevokedAt,
			ValidationErrorType.Failure
		));
	} else if (this.Status !== ''Revoked'' && this.RevokedAt != null) {
		result.Errors.push(new ValidationErrorInfo(
			''RevokedAt'',
			''Revocation date cannot be set unless status is Revoked.'',
			this.RevokedAt,
			ValidationErrorType.Failure
		));
	}
}', 'A revocation date must be set when the status is Revoked, and cannot be set for any other status', 'ValidateRevokedAtComparedToStatus', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '9E638C8F-6447-45D9-9137-B24E1047BCE5');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '9E638C8F-6447-45D9-9137-B24E1047BCE5' AND "Name" = 'ValidateSuspensionFieldsWhenActive') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('22301bf5-860a-487c-8be5-7615dc9aa871', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Status]<>''Active'' OR [SuspendedAt] IS NULL AND [SuspensionReason] IS NULL)', 'public ValidateSuspensionFieldsWhenActive(result: ValidationResult) {
	if (this.Status === ''Active'') {
		if (this.SuspendedAt != null) {
			result.Errors.push(new ValidationErrorInfo(
				"SuspendedAt",
				"An active record cannot have a suspension date set.",
				this.SuspendedAt,
				ValidationErrorType.Failure
			));
		}
		if (this.SuspensionReason != null) {
			result.Errors.push(new ValidationErrorInfo(
				"SuspensionReason",
				"An active record cannot have a suspension reason set.",
				this.SuspensionReason,
				ValidationErrorType.Failure
			));
		}
	}
}', 'Active records cannot have a suspension date or suspension reason set', 'ValidateSuspensionFieldsWhenActive', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '9E638C8F-6447-45D9-9137-B24E1047BCE5');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '3CE400FF-48BE-43CD-87CB-610E180E24E3' AND "Name" = 'ValidateChargeTypeIDComparedToPart') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('c80666d0-0cd1-4107-bf9e-7d66af7ac691', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([Part]=N''Charge'' AND [ChargeTypeID] IS NOT NULL OR [Part]<>N''Charge'' AND [ChargeTypeID] IS NULL)', 'public ValidateChargeTypeIDComparedToPart(result: ValidationResult) {
	if (this.Part === ''Charge'' && this.ChargeTypeID == null) {
		result.Errors.push(new ValidationErrorInfo(
			"ChargeTypeID",
			"ChargeTypeID is required when Part is ''Charge''.",
			this.ChargeTypeID,
			ValidationErrorType.Failure
		));
	} else if (this.Part !== ''Charge'' && this.ChargeTypeID != null) {
		result.Errors.push(new ValidationErrorInfo(
			"ChargeTypeID",
			"ChargeTypeID must be empty when Part is not ''Charge''.",
			this.ChargeTypeID,
			ValidationErrorType.Failure
		));
	}
}', 'A ChargeTypeID is required when Part is ''Charge'', and must be empty when Part is anything else.', 'ValidateChargeTypeIDComparedToPart', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '3CE400FF-48BE-43CD-87CB-610E180E24E3');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '0E13E45B-0FF1-4B09-8919-CE576829E178' AND "Name" = 'ValidateDeliveryFormTimingFields') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('c87fdd89-32e7-4dab-8d0d-7622e930fb53', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DeliveryForm]=''Timing'' AND [TimingFacts] IS NOT NULL AND [OrderLineID] IS NULL AND [SubscriptionTermID] IS NULL AND [AddedDays] IS NULL AND [AddedQuantity] IS NULL AND [ComputedValue]=(0) OR [DeliveryForm]<>''Timing'' AND [TimingFacts] IS NULL)', 'public ValidateDeliveryFormTimingFields(result: ValidationResult) {
	if (this.DeliveryForm === ''Timing'') {
		if (this.TimingFacts == null) {
			result.Errors.push(new ValidationErrorInfo(
				"TimingFacts",
				"TimingFacts is required when DeliveryForm is ''Timing''.",
				this.TimingFacts,
				ValidationErrorType.Failure
			));
		}
		if (this.OrderLineID != null) {
			result.Errors.push(new ValidationErrorInfo(
				"OrderLineID",
				"OrderLineID must be empty when DeliveryForm is ''Timing''.",
				this.OrderLineID,
				ValidationErrorType.Failure
			));
		}
		if (this.SubscriptionTermID != null) {
			result.Errors.push(new ValidationErrorInfo(
				"SubscriptionTermID",
				"SubscriptionTermID must be empty when DeliveryForm is ''Timing''.",
				this.SubscriptionTermID,
				ValidationErrorType.Failure
			));
		}
		if (this.AddedDays != null) {
			result.Errors.push(new ValidationErrorInfo(
				"AddedDays",
				"AddedDays must be empty when DeliveryForm is ''Timing''.",
				this.AddedDays,
				ValidationErrorType.Failure
			));
		}
		if (this.AddedQuantity != null) {
			result.Errors.push(new ValidationErrorInfo(
				"AddedQuantity",
				"AddedQuantity must be empty when DeliveryForm is ''Timing''.",
				this.AddedQuantity,
				ValidationErrorType.Failure
			));
		}
		if (this.ComputedValue !== 0) {
			result.Errors.push(new ValidationErrorInfo(
				"ComputedValue",
				"ComputedValue must be 0 when DeliveryForm is ''Timing''.",
				this.ComputedValue,
				ValidationErrorType.Failure
			));
		}
	} else {
		if (this.TimingFacts != null) {
			result.Errors.push(new ValidationErrorInfo(
				"TimingFacts",
				"TimingFacts must be empty when DeliveryForm is not ''Timing''.",
				this.TimingFacts,
				ValidationErrorType.Failure
			));
		}
	}
}', 'When DeliveryForm is ''Timing'', TimingFacts must be provided, ComputedValue must be 0, and OrderLineID, SubscriptionTermID, AddedDays, and AddedQuantity must be empty. When DeliveryForm is not ''Timing'', TimingFacts must be empty.', 'ValidateDeliveryFormTimingFields', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '0E13E45B-0FF1-4B09-8919-CE576829E178');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560' AND "Name" = 'ValidateAmountCreditedRange') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('aa7833b0-4daf-47c5-b5aa-035b90d5f159', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([AmountCredited]>=(0) AND [AmountCredited]<=[Amount])', 'public ValidateAmountCreditedRange(result: ValidationResult) {
	if (this.AmountCredited < 0 || this.AmountCredited > this.Amount) {
		result.Errors.push(new ValidationErrorInfo(
			"AmountCredited",
			"Amount credited must be between 0 and the total amount.",
			this.AmountCredited,
			ValidationErrorType.Failure
		));
	}
}', 'The credited amount must be at least 0 and cannot exceed the total amount', 'ValidateAmountCreditedRange', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'EBFF8EAF-1EDE-4988-B32D-92CDE85E5560');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'ValidateCreditMemoAmountAndReversesOrderLine') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('63602e64-cb99-4d41-a81a-35ab9a12841b', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([CreditMemoAmount] IS NULL OR [CreditMemoAmount]>=(0) AND [ReversesOrderLineID] IS NOT NULL)', 'public ValidateCreditMemoAmountAndReversesOrderLine(result: ValidationResult) {
	if (this.CreditMemoAmount != null) {
		if (this.CreditMemoAmount < 0) {
			result.Errors.push(new ValidationErrorInfo(
				"CreditMemoAmount",
				"Credit memo amount must be zero or greater.",
				this.CreditMemoAmount,
				ValidationErrorType.Failure
			));
		}
		if (this.ReversesOrderLineID == null) {
			result.Errors.push(new ValidationErrorInfo(
				"ReversesOrderLineID",
				"A reversed order line must be specified when a credit memo amount is provided.",
				this.ReversesOrderLineID,
				ValidationErrorType.Failure
			));
		}
	}
}', 'When a credit memo amount is specified, it must be zero or greater and must reference the order line being reversed.', 'ValidateCreditMemoAmountAndReversesOrderLine', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '66D82C24-9C9F-4CD6-B019-53C20274AB00');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'ValidateDimensionAndDimensionValuePair') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('407ec4a2-2f72-4e7d-a2de-0631afcc1c4d', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([DimensionID] IS NULL AND [DimensionValueID] IS NULL OR [DimensionID] IS NOT NULL AND [DimensionValueID] IS NOT NULL)', 'public ValidateDimensionAndDimensionValuePair(result: ValidationResult) {
	if ((this.DimensionID != null && this.DimensionValueID == null) || (this.DimensionID == null && this.DimensionValueID != null)) {
		result.Errors.push(new ValidationErrorInfo(
			"DimensionID",
			"Dimension and Dimension Value must either both be specified or both be left blank.",
			this.DimensionID,
			ValidationErrorType.Failure
		));
	}
}', 'Dimension and Dimension Value must either both be specified or both be left blank to ensure complete dimension tracking.', 'ValidateDimensionAndDimensionValuePair', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '66D82C24-9C9F-4CD6-B019-53C20274AB00');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'ValidateRollupParentAmounts') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('dfe20fb2-4ec3-4a18-8a22-e7a1ec1dae80', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([IsRollupParent]=(0) OR [DiscountAmount]=(0) AND [ChargeAmount]=(0) AND [LineTax]=(0))', 'public ValidateRollupParentAmounts(result: ValidationResult) {
	if (this.IsRollupParent && (this.DiscountAmount !== 0 || this.ChargeAmount !== 0 || this.LineTax !== 0)) {
		result.Errors.push(new ValidationErrorInfo(
			"IsRollupParent",
			"Rollup parent order lines cannot have discount, charge, or tax amounts.",
			this.IsRollupParent,
			ValidationErrorType.Failure
		));
	}
}', 'Rollup parent order lines cannot have discount, charge, or tax amounts; those values must all be zero when IsRollupParent is enabled.', 'ValidateRollupParentAmounts', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '66D82C24-9C9F-4CD6-B019-53C20274AB00');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '66D82C24-9C9F-4CD6-B019-53C20274AB00' AND "Name" = 'ValidateScheduleReductionAndReversesOrderLine') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('6ec07ce0-ec67-4543-8a15-33efc420c820', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([ScheduleReduction] IS NULL OR [ScheduleReduction]>=(0) AND [ReversesOrderLineID] IS NOT NULL)', 'public ValidateScheduleReductionAndReversesOrderLine(result: ValidationResult) {
	if (this.ScheduleReduction != null && (this.ScheduleReduction < 0 || this.ReversesOrderLineID == null)) {
		result.Errors.push(new ValidationErrorInfo(
			"ScheduleReduction",
			"Schedule reduction must be zero or greater and requires a reversed order line.",
			this.ScheduleReduction,
			ValidationErrorType.Failure
		));
	}
}', 'When a schedule reduction is specified, it must be zero or greater and the order line must reference an original order line that it reverses.', 'ValidateScheduleReductionAndReversesOrderLine', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '66D82C24-9C9F-4CD6-B019-53C20274AB00');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'B09B73AA-FC79-4382-88A3-02576657EFF3' AND "Name" = 'ValidateOrganizationOrPersonExclusive') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('9ef587bf-c369-4f3e-bf91-f717477133d9', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([OrganizationID] IS NOT NULL AND [PersonID] IS NULL OR [OrganizationID] IS NULL AND [PersonID] IS NOT NULL)', 'public ValidateOrganizationOrPersonExclusive(result: ValidationResult) {
	const hasOrganization = this.OrganizationID != null;
	const hasPerson = this.PersonID != null;
	if (hasOrganization === hasPerson) {
		result.Errors.push(new ValidationErrorInfo(
			"OrganizationID",
			"Either Organization or Person must be specified, but not both.",
			this.OrganizationID,
			ValidationErrorType.Failure
		));
	}
}', 'Each record must be associated with either an organization or a person, but not both.', 'ValidateOrganizationOrPersonExclusive', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'B09B73AA-FC79-4382-88A3-02576657EFF3');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '9D092635-F655-4EB3-B462-85BEDDF6C7E5' AND "Name" = 'ValidateValidityDurationDaysForFixedDuration') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('27f50782-8916-417a-b1de-ac6a8b2dfa47', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([ValidityMode]<>''FixedDuration'' OR [ValidityDurationDays]>(0))', 'public ValidateValidityDurationDaysForFixedDuration(result: ValidationResult) {
	if (this.ValidityMode === ''FixedDuration'' && (this.ValidityDurationDays == null || this.ValidityDurationDays <= 0)) {
		result.Errors.push(new ValidationErrorInfo(
			"ValidityDurationDays",
			"Validity Duration Days must be greater than 0 when Validity Mode is FixedDuration.",
			this.ValidityDurationDays,
			ValidationErrorType.Failure
		));
	}
}', 'When Validity Mode is set to FixedDuration, Validity Duration Days must be greater than 0.', 'ValidateValidityDurationDaysForFixedDuration', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '9D092635-F655-4EB3-B462-85BEDDF6C7E5');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25' AND "Name" = 'ValidateProductOrProductCategory') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('4c790992-cc20-4b79-ab4a-f9eab36e7f2f', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([ProductID] IS NOT NULL AND [ProductCategoryID] IS NULL OR [ProductID] IS NULL AND [ProductCategoryID] IS NOT NULL)', 'public ValidateProductOrProductCategory(result: ValidationResult) {
	const hasProduct = this.ProductID != null;
	const hasCategory = this.ProductCategoryID != null;
	if (hasProduct === hasCategory) {
		result.Errors.push(new ValidationErrorInfo(
			"ProductID",
			"Either a Product or a Product Category must be specified, but not both.",
			this.ProductID,
			ValidationErrorType.Failure
		));
	}
}', 'Each record must be associated with either a product or a product category, but not both.', 'ValidateProductOrProductCategory', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', '58018ECE-83EF-4E05-A9D0-2F7E47F9AF25');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."GeneratedCode" WHERE "CategoryID" = (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators') AND "LinkedEntityID" = 'E0238F34-2837-EF11-86D4-6045BDEE16E6' AND "LinkedRecordPrimaryKey" = 'E9B55146-3351-440C-AD47-FD4DE05BDA05' AND "Name" = 'ValidateMigratesFromSubscriptionIDNotEqualToID') THEN
    INSERT INTO "${mjSchema}"."GeneratedCode" ("ID", "CategoryID", "GeneratedByModelID", "GeneratedAt", "Language", "Status", "Source", "Code", "Description", "Name", "LinkedEntityID", "LinkedRecordPrimaryKey") VALUES ('c15cdc1d-e748-4be9-b529-9c4d1b67983c', (SELECT "ID" FROM "${mjSchema}"."vwGeneratedCodeCategories" WHERE "Name" = 'CodeGen: Validators'), '18A12ED9-DABD-4432-85DC-08FEFD58B917', NOW(), 'TypeScript', 'Approved', '([MigratesFromSubscriptionID] IS NULL OR [MigratesFromSubscriptionID]<>[ID])', 'public ValidateMigratesFromSubscriptionIDNotEqualToID(result: ValidationResult) {
	if (this.MigratesFromSubscriptionID != null && UUIDsEqual(this.MigratesFromSubscriptionID, this.ID)) {
		result.Errors.push(new ValidationErrorInfo(
			"MigratesFromSubscriptionID",
			"A subscription cannot migrate from itself.",
			this.MigratesFromSubscriptionID,
			ValidationErrorType.Failure
		));
	}
}', 'A subscription cannot migrate from itself; if a source subscription is specified, it must be different from the current subscription.', 'ValidateMigratesFromSubscriptionIDNotEqualToID', 'E0238F34-2837-EF11-86D4-6045BDEE16E6', 'E9B55146-3351-440C-AD47-FD4DE05BDA05');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."EntityField" WHERE "ID" = '91e07bfb-32be-484b-8402-4dca91eefba9' OR ("EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622' AND "Name" = 'OrderHeaderPaymentSchedule')) THEN
    INSERT INTO "${mjSchema}"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('91e07bfb-32be-484b-8402-4dca91eefba9', '9915A9E7-6BC6-4518-BAEA-206B18C86622' /* Entity: MJ_BizApps_Orders: External Invoices */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "${mjSchema}"."EntityField" WHERE "EntityID" = '9915A9E7-6BC6-4518-BAEA-206B18C86622'), 'OrderHeaderPaymentSchedule', 'Order Header Payment Schedule', NULL, 'nvarchar', 80, 0, 0, TRUE, NULL, FALSE, FALSE, TRUE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."EntityField" WHERE "ID" = 'c500eff2-8bc1-41bb-aed5-5f2a4df5543f' OR ("EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1' AND "Name" = 'OrderHeaderPaymentSchedule')) THEN
    INSERT INTO "${mjSchema}"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('c500eff2-8bc1-41bb-aed5-5f2a4df5543f', '83A06268-2C96-400F-9CC8-21EEEF6654D1' /* Entity: MJ_BizApps_Orders: Payment Lines */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "${mjSchema}"."EntityField" WHERE "EntityID" = '83A06268-2C96-400F-9CC8-21EEEF6654D1'), 'OrderHeaderPaymentSchedule', 'Order Header Payment Schedule', NULL, 'nvarchar', 80, 0, 0, TRUE, NULL, FALSE, FALSE, TRUE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."EntityField" WHERE "ID" = 'd91e42b7-fbd3-4c79-b4f4-5cec9db3085a' OR ("EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3' AND "Name" = 'OrderHeaderPaymentSchedule')) THEN
    INSERT INTO "${mjSchema}"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('d91e42b7-fbd3-4c79-b4f4-5cec9db3085a', '3CE400FF-48BE-43CD-87CB-610E180E24E3' /* Entity: MJ_BizApps_Orders: Instalment Line Billings */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "${mjSchema}"."EntityField" WHERE "EntityID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3'), 'OrderHeaderPaymentSchedule', 'Order Header Payment Schedule', NULL, 'nvarchar', 80, 0, 0, TRUE, NULL, FALSE, FALSE, TRUE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."EntityField" WHERE "ID" = '414dad34-dd8f-44db-9da8-fea1defb9e74' OR ("EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178' AND "Name" = 'AppliesToPaymentSchedule')) THEN
    INSERT INTO "${mjSchema}"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('414dad34-dd8f-44db-9da8-fea1defb9e74', '0E13E45B-0FF1-4B09-8919-CE576829E178' /* Entity: MJ_BizApps_Orders: Order Concessions */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "${mjSchema}"."EntityField" WHERE "EntityID" = '0E13E45B-0FF1-4B09-8919-CE576829E178'), 'AppliesToPaymentSchedule', 'Applies To Payment Schedule', NULL, 'nvarchar', 80, 0, 0, TRUE, NULL, FALSE, FALSE, TRUE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."EntityField" WHERE "ID" = '1e05dcf9-1329-4d02-9ea0-6af1c5cf7a0f' OR ("EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' AND "Name" = 'OrderHeaderPaymentSchedule')) THEN
    INSERT INTO "${mjSchema}"."EntityField" ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "AllowUpdateAPI", "IsVirtual", "IsComputed", "RelatedEntityID", "RelatedEntityFieldName", "IsNameField", "IncludeInUserSearchAPI", "IncludeRelatedEntityNameFieldInBaseView", "DefaultInView", "IsPrimaryKey", "IsUnique", "RelatedEntityDisplayType", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('1e05dcf9-1329-4d02-9ea0-6af1c5cf7a0f', 'A43999B7-1427-4F1A-B366-DF7F7A389ABA' /* Entity: MJ_BizApps_Orders: Instalment Line Allocations */, (SELECT COALESCE(MAX("Sequence"), 0) + 1 FROM "${mjSchema}"."EntityField" WHERE "EntityID" = 'A43999B7-1427-4F1A-B366-DF7F7A389ABA'), 'OrderHeaderPaymentSchedule', 'Order Header Payment Schedule', NULL, 'nvarchar', 80, 0, 0, TRUE, NULL, FALSE, FALSE, TRUE, FALSE, NULL, NULL, FALSE, FALSE, FALSE, FALSE, FALSE, FALSE, 'Search', NOW(), NOW());
  END IF;
END $$;

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = 'D91E42B7-FBD3-4C79-B4F4-5CEC9DB3085A'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '1E05DCF9-1329-4D02-9EA0-6AF1C5CF7A0F'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = 'C03C2F02-4BE7-45C7-87B8-06FD581DDAF8' AND "AutoUpdateIsNameField" = TRUE;
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '2CEE7A5E-F99D-4A0F-B40D-B2ED7B500FA3'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Allocations.OrderHeaderPaymentSchedule */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Instalment', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1E05DCF9-1329-4D02-9EA0-6AF1C5CF7A0F';

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Invoices.OrderHeaderPaymentSchedule */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Invoice Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '91E07BFB-32BE-484B-8402-4DCA91EEFBA9';

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Billings.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C6CBE13F-8990-4DDE-8D96-6B5EF0CE4958';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Billings.OrderHeaderPaymentSchedule */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Instalment', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'D91E42B7-FBD3-4C79-B4F4-5CEC9DB3085A';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Instalment Line Billings.ChargeType */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Billed Amount', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DA611380-BAEC-4964-95EA-3C745A708107';

/* Set entity icon to fa fa-file-invoice */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-file-invoice', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '3CE400FF-48BE-43CD-87CB-610E180E24E3';

/* Set categories for 4 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Customers.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Customer Mapping', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '0421E11B-407C-4569-ADB9-E80DBCE7EB2A';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Customers.PaymentProvider */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Customer Mapping', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2CEE7A5E-F99D-4A0F-B40D-B2ED7B500FA3';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Customers.BillToOrganization */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Customer Mapping', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '598290D9-9264-49E0-BCD6-61E68E814AB3';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: External Customers.BillToPerson */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Customer Mapping', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1466FD5F-DA1A-451E-9584-4AFB25A35723';

/* Set entity icon to fa fa-users */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-users', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '6F739DCD-46E0-44A1-9A94-51E4E6E849FF';

/* Set categories for 2 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Adjustments.OrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Order Association', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'DA27745A-5E90-445F-8CE7-ABCCDE47F15C';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Adjustments.PromotionCode */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Promotion Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'BC3F252B-5A46-4DB7-9C95-88AB80727D78';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = 'FF1512D4-6396-4ADA-B7CC-D8AD6E200B1C' AND "AutoUpdateIsNameField" = TRUE;
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '93090BF8-04DD-4410-9D9C-9C104426F35B'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '246CCED8-0BB9-492D-A3FA-5FEABC345CBF'
  AND "AutoUpdateDefaultInView" = TRUE;
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '76054AC9-6A3F-4FA2-8FEC-12EF4EB0075D'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Charges.OrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Order Association', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '20A79E63-2F39-44C6-A63B-EB3790B7B2F3';

/* Set categories for 2 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Checkout Answers.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '51ECD776-BF24-485A-909B-C4A5DBC33307';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Checkout Answers.OrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Checkout Answer', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '93090BF8-04DD-4410-9D9C-9C104426F35B';

/* Set entity icon to fa fa-shopping-cart */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-shopping-cart', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '2719A581-1FE7-4728-9649-5B95175AE1F9';

/* Set categories for 3 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Lines.PaymentHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Relationships', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '246CCED8-0BB9-492D-A3FA-5FEABC345CBF';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Lines.OrderHeader */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Relationships', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '76054AC9-6A3F-4FA2-8FEC-12EF4EB0075D';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Lines.OrderHeaderPaymentSchedule */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Relationships', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'C500EFF2-8BC1-41BB-AED5-5F2A4DF5543F';

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Order Concessions.AppliesToPaymentSchedule */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Concession Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '414DAD34-DD8F-44DB-9DA8-FEA1DEFB9E74';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "IsNameField" = TRUE
WHERE
  "ID" = 'C7B2055E-556B-45CB-A2D7-571029515688' AND "AutoUpdateIsNameField" = TRUE;
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '7ECA88CF-09DC-4B95-A216-00D877FE4ED7'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Payment Provider Sync States.PaymentProvider */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Sync State', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7ECA88CF-09DC-4B95-A216-00D877FE4ED7';

/* Set entity icon to fa fa-sync */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-sync', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'CC876FF9-D182-498D-8D34-E109ADF56A0E';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '0342BEB1-51CE-4284-B5CC-E0811D413335'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 1 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Price Tiers.ProductPrice */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Pricing Configuration', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '0342BEB1-51CE-4284-B5CC-E0811D413335';

/* Set field properties for entity */
UPDATE "${mjSchema}"."EntityField" SET "DefaultInView" = TRUE
WHERE
  "ID" = '7CA95512-7A87-452A-ADB2-2E72D9C3BDA2'
  AND "AutoUpdateDefaultInView" = TRUE;

/* Set categories for 2 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Subscription Families.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '1735E65B-9271-4C38-8DB7-2A567F322439';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Subscription Families.Company */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Family Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '7CA95512-7A87-452A-ADB2-2E72D9C3BDA2';

/* Set entity icon to fa fa-tags */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-tags', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = '577D9989-A672-41F5-ABB2-A44B3ACAC74F';

/* Set categories for 2 fields */
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Referral Programs.ID */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'System Metadata', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = '2AA52ADC-724A-42EF-B9EE-9100A9FD41BB';
/* UPDATE Entity Field Category Info MJ_BizApps_Orders: Referral Programs.Company */
UPDATE "${mjSchema}"."EntityField" SET "Category" = 'Program Details', "GeneratedFormSection" = 'Category'
WHERE
  "ID" = 'B5F1E9F6-E643-4B45-A3C7-316CB9ABEB3D';

/* Set entity icon to fa fa-gift */
UPDATE "${mjSchema}"."Entity" SET "Icon" = 'fa fa-gift', "__mj_UpdatedAt" = NOW()
WHERE
  "ID" = 'D5638CEC-F932-4D1F-9DCB-EE747FA0AF4E';

-- EntityField DefaultValue changes from the PostgreSQL field sync (a fresh install does not run it)
-- MJ_BizApps_Orders: External Invoices.UnitScheduleKey
UPDATE ${mjSchema}."EntityField" SET "DefaultValue" = NULL WHERE "ID" = 'ff5f3f80-d1c0-4766-a675-97aa2237b4a5';


-- ===================== Views: return SourceRecordUUID =====================
-- From the baked CodeGen output. PostgreSQL fixes a view's columns when the view is created,
-- so o.* does not pick up SourceRecordUUID until the view is rebuilt. Each $vw_regen$ block
-- drops and re-creates the view and restores its dependent views and functions; the block
-- after it gives back the SELECT grants the view had before (cdp_Developer, cdp_Integration, cdp_UI).

DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "${flyway:defaultSchema}"."vwOrderLinePriceComponents"
AS
SELECT
    o.*,
    MJEntity_SourceEntityID."Name" AS "SourceEntity"
FROM
    "${flyway:defaultSchema}"."OrderLinePriceComponent" AS o
LEFT OUTER JOIN
    "${mjSchema}"."Entity" AS MJEntity_SourceEntityID
  ON
    "o"."SourceEntityID" = MJEntity_SourceEntityID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '${flyway:defaultSchema}'
    AND c.relname = 'vwOrderLinePriceComponents'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '${flyway:defaultSchema}', 'vwOrderLinePriceComponents', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '${flyway:defaultSchema}'
        AND vc.relname = 'vwOrderLinePriceComponents'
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
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '${flyway:defaultSchema}', 'vwOrderLinePriceComponents');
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
      WHERE tn.nspname = '${flyway:defaultSchema}'
        AND tc.relname = 'vwOrderLinePriceComponents'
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
                         WHERE tn.nspname = '${flyway:defaultSchema}'
                           AND tc.relname = 'vwOrderLinePriceComponents'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "${flyway:defaultSchema}"."vwOrderLinePriceComponents" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '${flyway:defaultSchema}', 'vwOrderLinePriceComponents', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '${flyway:defaultSchema}'
        AND vc.relname = 'vwOrderLinePriceComponents'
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
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '${flyway:defaultSchema}', 'vwOrderLinePriceComponents');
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
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "${flyway:defaultSchema}"."vwOrderLinePriceComponents" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "${flyway:defaultSchema}"."vwOrderLinePriceComponents" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "${flyway:defaultSchema}"."vwOrderLinePriceComponents" TO "cdp_UI"';
    END IF;
END $$;

DO $vw_regen$
DECLARE
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW "${flyway:defaultSchema}"."vwOrderLineProgressMeasurements"
AS
SELECT
    o.*,
    MJUser_AttestedByUserID."Name" AS "AttestedByUser",
    MJEntity_SourceEntityID."Name" AS "SourceEntity"
FROM
    "${flyway:defaultSchema}"."OrderLineProgressMeasurement" AS o
LEFT OUTER JOIN
    "${mjSchema}"."User" AS MJUser_AttestedByUserID
  ON
    "o"."AttestedByUserID" = MJUser_AttestedByUserID."ID"
LEFT OUTER JOIN
    "${mjSchema}"."Entity" AS MJEntity_SourceEntityID
  ON
    "o"."SourceEntityID" = MJEntity_SourceEntityID."ID"
$vsql$;
  v_target_reloptions TEXT[];
  v_needs_rls_opts BOOLEAN := FALSE;
  rec RECORD;
BEGIN
  SELECT c.reloptions INTO v_target_reloptions
  FROM pg_catalog.pg_class c
  JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
  WHERE n.nspname = '${flyway:defaultSchema}'
    AND c.relname = 'vwOrderLineProgressMeasurements'
    AND c.relkind = 'v';

  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '${flyway:defaultSchema}', 'vwOrderLineProgressMeasurements', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '${flyway:defaultSchema}'
        AND vc.relname = 'vwOrderLineProgressMeasurements'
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
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '${flyway:defaultSchema}', 'vwOrderLineProgressMeasurements');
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
      WHERE tn.nspname = '${flyway:defaultSchema}'
        AND tc.relname = 'vwOrderLineProgressMeasurements'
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
                         WHERE tn.nspname = '${flyway:defaultSchema}'
                           AND tc.relname = 'vwOrderLineProgressMeasurements'
                           AND tc.relkind IN ('v', 'm')))
        AND (pp.prorettype = c.reltype
             OR EXISTS (SELECT 1 FROM pg_depend d
                        WHERE d.classid = 'pg_proc'::regclass
                          AND d.objid = pp.oid
                          AND d.refobjid = c.oid))
  );

  DROP VIEW IF EXISTS "${flyway:defaultSchema}"."vwOrderLineProgressMeasurements" CASCADE;
  EXECUTE vsql;
  IF v_target_reloptions IS NOT NULL AND array_length(v_target_reloptions, 1) > 0 THEN
    EXECUTE format('ALTER VIEW %I.%I SET (%s)', '${flyway:defaultSchema}', 'vwOrderLineProgressMeasurements', array_to_string(v_target_reloptions, ', '));
  END IF;
  SELECT EXISTS (
    WITH RECURSIVE ref_objs(obj_oid) AS (
      SELECT DISTINCT d.refobjid
      FROM pg_catalog.pg_class vc
      JOIN pg_catalog.pg_namespace vn ON vn.oid = vc.relnamespace
      JOIN pg_catalog.pg_rewrite rw ON rw.ev_class = vc.oid
      JOIN pg_catalog.pg_depend d ON d.objid = rw.oid
      WHERE vn.nspname = '${flyway:defaultSchema}'
        AND vc.relname = 'vwOrderLineProgressMeasurements'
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
    EXECUTE format('ALTER VIEW %I.%I SET (security_invoker = true, security_barrier = true)', '${flyway:defaultSchema}', 'vwOrderLineProgressMeasurements');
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
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Developer') THEN
        EXECUTE 'GRANT SELECT ON "${flyway:defaultSchema}"."vwOrderLineProgressMeasurements" TO "cdp_Developer"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_Integration') THEN
        EXECUTE 'GRANT SELECT ON "${flyway:defaultSchema}"."vwOrderLineProgressMeasurements" TO "cdp_Integration"';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_catalog.pg_roles WHERE rolname = 'cdp_UI') THEN
        EXECUTE 'GRANT SELECT ON "${flyway:defaultSchema}"."vwOrderLineProgressMeasurements" TO "cdp_UI"';
    END IF;
END $$;
