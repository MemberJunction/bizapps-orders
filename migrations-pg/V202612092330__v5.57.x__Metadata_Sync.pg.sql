-- =============================================================================
-- PostgreSQL counterpart of V202612092330__v5.57.x__Metadata_Sync.sql
-- Hand-authored PostgreSQL migration syncing the v5.57.x metadata changes
-- (3 Bill.com deep-link URL pattern ApplicationSetting rows + CreditCard
-- PaymentType.BookProcessingFeeInline = TRUE). Verified on PG 17.
-- =============================================================================

-- Save MJ: Application Settings (BillComInvoiceUrlPattern)
DO $mj$
DECLARE
  p_ID_c6dfecd53f10 UUID;
  p_ApplicationID_c6dfecd53f10 UUID;
  p_Name_c6dfecd53f10 VARCHAR(100);
  p_Value_c6dfecd53f10 TEXT;
  p_Comments_c6dfecd53f10 TEXT;
BEGIN
  p_ID_c6dfecd53f10 := 'C6DFECD5-3F10-4DDE-A101-36D55453B98B';
  p_ApplicationID_c6dfecd53f10 := 'FB80FEB4-5505-49D1-93CE-2E7BD030B478';
  p_Name_c6dfecd53f10 := 'BillComInvoiceUrlPattern';
  p_Value_c6dfecd53f10 := 'https://app02.us.bill.com/neo/invoice/{ref}';
  p_Comments_c6dfecd53f10 := 'The address that opens a Bill.com invoice, with {ref} where the invoice reference goes. The order form''s External invoicing section shows each Bill.com invoice reference as a link built from it, and the invoice-ready task and webhook carry the same address (bc-aidp-next-golive#514). Empty shows the reference as plain text. The address is the production site''s: a provider row that is not in live mode (IsLiveMode off) is never linked. Every provider type has its own setting, named <PaymentProviderType.Code>InvoiceUrlPattern; a type with no setting has no link.';
  -- Lookups resolve on this database by Name, the pinned ID first.
  p_ApplicationID_c6dfecd53f10 := COALESCE((SELECT "ID" FROM "${mjSchema}"."Application" WHERE "Name" = '__mj_BizAppsOrders' ORDER BY CASE WHEN "ID" = p_ApplicationID_c6dfecd53f10 THEN 0 ELSE 1 END LIMIT 1), p_ApplicationID_c6dfecd53f10);
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."ApplicationSetting"
                 WHERE "ID" = p_ID_c6dfecd53f10
                    OR ("ApplicationID" = p_ApplicationID_c6dfecd53f10 AND "Name" = p_Name_c6dfecd53f10)) THEN
    IF EXISTS (
      SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
       WHERE n.nspname = '${mjSchema}' AND p.proname = 'spCreateApplicationSetting'
         AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
    ) THEN
      PERFORM "${mjSchema}"."spCreateApplicationSetting"(p_data := jsonb_build_object(
        'ID', p_ID_c6dfecd53f10,
        'ApplicationID', p_ApplicationID_c6dfecd53f10,
        'Name', p_Name_c6dfecd53f10,
        'Value', p_Value_c6dfecd53f10,
        'Comments', p_Comments_c6dfecd53f10
      ));
    ELSE
      PERFORM "${mjSchema}"."spCreateApplicationSetting"(
        p_ID := p_ID_c6dfecd53f10,
        p_ApplicationID := p_ApplicationID_c6dfecd53f10,
        p_Name := p_Name_c6dfecd53f10,
        p_Value := p_Value_c6dfecd53f10,
        p_Comments := p_Comments_c6dfecd53f10
      );
    END IF;
  END IF;
END $mj$;

-- Save MJ: Application Settings (BillComPaymentUrlPattern)
DO $mj$
DECLARE
  p_ID_bc550651351e UUID;
  p_ApplicationID_bc550651351e UUID;
  p_Name_bc550651351e VARCHAR(100);
  p_Value_bc550651351e TEXT;
  p_Comments_bc550651351e TEXT;
BEGIN
  p_ID_bc550651351e := 'BC550651-351E-4E78-BE6D-F0B5E82BA707';
  p_ApplicationID_bc550651351e := 'FB80FEB4-5505-49D1-93CE-2E7BD030B478';
  p_Name_bc550651351e := 'BillComPaymentUrlPattern';
  p_Value_bc550651351e := 'https://app02.us.bill.com/neo/advanced-payments-in/{ref}';
  p_Comments_bc550651351e := 'The address that opens a received payment in Bill.com, with {ref} where the payment reference goes. When set, a payment''s side panel on Receivables > External invoicing > Payments shows its reference as a link built from it (bc-aidp-next-golive#514). Empty shows no link. The address is the production site''s: a provider row that is not in live mode (IsLiveMode off) is never linked. Every provider type has its own setting, named <PaymentProviderType.Code>PaymentUrlPattern.';
  -- Lookups resolve on this database by Name, the pinned ID first.
  p_ApplicationID_bc550651351e := COALESCE((SELECT "ID" FROM "${mjSchema}"."Application" WHERE "Name" = '__mj_BizAppsOrders' ORDER BY CASE WHEN "ID" = p_ApplicationID_bc550651351e THEN 0 ELSE 1 END LIMIT 1), p_ApplicationID_bc550651351e);
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."ApplicationSetting"
                 WHERE "ID" = p_ID_bc550651351e
                    OR ("ApplicationID" = p_ApplicationID_bc550651351e AND "Name" = p_Name_bc550651351e)) THEN
    IF EXISTS (
      SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
       WHERE n.nspname = '${mjSchema}' AND p.proname = 'spCreateApplicationSetting'
         AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
    ) THEN
      PERFORM "${mjSchema}"."spCreateApplicationSetting"(p_data := jsonb_build_object(
        'ID', p_ID_bc550651351e,
        'ApplicationID', p_ApplicationID_bc550651351e,
        'Name', p_Name_bc550651351e,
        'Value', p_Value_bc550651351e,
        'Comments', p_Comments_bc550651351e
      ));
    ELSE
      PERFORM "${mjSchema}"."spCreateApplicationSetting"(
        p_ID := p_ID_bc550651351e,
        p_ApplicationID := p_ApplicationID_bc550651351e,
        p_Name := p_Name_bc550651351e,
        p_Value := p_Value_bc550651351e,
        p_Comments := p_Comments_bc550651351e
      );
    END IF;
  END IF;
END $mj$;

-- Save MJ: Application Settings (BillComCustomerUrlPattern)
DO $mj$
DECLARE
  p_ID_1f41dd90a2b4 UUID;
  p_ApplicationID_1f41dd90a2b4 UUID;
  p_Name_1f41dd90a2b4 VARCHAR(100);
  p_Value_1f41dd90a2b4 TEXT;
  p_Comments_1f41dd90a2b4 TEXT;
BEGIN
  p_ID_1f41dd90a2b4 := '1F41DD90-A2B4-4E13-9072-24231F7B611C';
  p_ApplicationID_1f41dd90a2b4 := 'FB80FEB4-5505-49D1-93CE-2E7BD030B478';
  p_Name_1f41dd90a2b4 := 'BillComCustomerUrlPattern';
  p_Value_1f41dd90a2b4 := 'https://app02.us.bill.com/neo/frame/customers/{ref}';
  p_Comments_1f41dd90a2b4 := 'The address that opens a customer in Bill.com, with {ref} where the customer reference goes. The order form''s External invoicing section shows the bill-to party''s Bill.com customer as a link built from it, and so does the customer reference in a payment''s side panel on Receivables > Invoicing queue (bc-aidp-next-golive#514). Empty shows the reference as plain text. The address is the production site''s: a provider row that is not in live mode (IsLiveMode off) is never linked. Every provider type has its own setting, named <PaymentProviderType.Code>CustomerUrlPattern.';
  -- Lookups resolve on this database by Name, the pinned ID first.
  p_ApplicationID_1f41dd90a2b4 := COALESCE((SELECT "ID" FROM "${mjSchema}"."Application" WHERE "Name" = '__mj_BizAppsOrders' ORDER BY CASE WHEN "ID" = p_ApplicationID_1f41dd90a2b4 THEN 0 ELSE 1 END LIMIT 1), p_ApplicationID_1f41dd90a2b4);
  IF NOT EXISTS (SELECT 1 FROM "${mjSchema}"."ApplicationSetting"
                 WHERE "ID" = p_ID_1f41dd90a2b4
                    OR ("ApplicationID" = p_ApplicationID_1f41dd90a2b4 AND "Name" = p_Name_1f41dd90a2b4)) THEN
    IF EXISTS (
      SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
       WHERE n.nspname = '${mjSchema}' AND p.proname = 'spCreateApplicationSetting'
         AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
    ) THEN
      PERFORM "${mjSchema}"."spCreateApplicationSetting"(p_data := jsonb_build_object(
        'ID', p_ID_1f41dd90a2b4,
        'ApplicationID', p_ApplicationID_1f41dd90a2b4,
        'Name', p_Name_1f41dd90a2b4,
        'Value', p_Value_1f41dd90a2b4,
        'Comments', p_Comments_1f41dd90a2b4
      ));
    ELSE
      PERFORM "${mjSchema}"."spCreateApplicationSetting"(
        p_ID := p_ID_1f41dd90a2b4,
        p_ApplicationID := p_ApplicationID_1f41dd90a2b4,
        p_Name := p_Name_1f41dd90a2b4,
        p_Value := p_Value_1f41dd90a2b4,
        p_Comments := p_Comments_1f41dd90a2b4
      );
    END IF;
  END IF;
END $mj$;

-- Update MJ_BizApps_Orders: Payment Types (CreditCard: BookProcessingFeeInline FALSE -> TRUE)
DO $mj$
DECLARE
  p_ID_2f1a6d300c41 UUID;
BEGIN
  p_ID_2f1a6d300c41 := '2F1A6D30-0C41-4E7B-9E51-0A1B7C2D3E01';
  p_ID_2f1a6d300c41 := COALESCE((SELECT "ID" FROM "${flyway:defaultSchema}"."PaymentType" WHERE "Code" = 'CreditCard' ORDER BY CASE WHEN "ID" = p_ID_2f1a6d300c41 THEN 0 ELSE 1 END LIMIT 1), p_ID_2f1a6d300c41);
  IF EXISTS (SELECT 1 FROM "${flyway:defaultSchema}"."PaymentType"
             WHERE "ID" = p_ID_2f1a6d300c41 AND "BookProcessingFeeInline" = FALSE) THEN
    IF EXISTS (
      SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
       WHERE n.nspname = '${flyway:defaultSchema}' AND p.proname = 'spUpdatePaymentType'
         AND p.pronargs = 1 AND p.proargtypes[0] = 'jsonb'::regtype
    ) THEN
      PERFORM "${flyway:defaultSchema}"."spUpdatePaymentType"(p_data := jsonb_build_object(
        'ID', p_ID_2f1a6d300c41,
        'BookProcessingFeeInline', TRUE
      ));
    ELSE
      PERFORM "${flyway:defaultSchema}"."spUpdatePaymentType"(
        p_id := p_ID_2f1a6d300c41,
        p_bookprocessingfeeinline := TRUE
      );
    END IF;
  END IF;
END $mj$;
