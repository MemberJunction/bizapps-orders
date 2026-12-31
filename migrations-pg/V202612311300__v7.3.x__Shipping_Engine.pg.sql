-- =============================================================================
-- PostgreSQL counterpart of V202612311300__v7.3.x__Shipping_Engine.sql
-- =============================================================================

CREATE TABLE __mj_BizAppsOrders."ShippingProvider" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "Code" VARCHAR(40) NOT NULL,
    "Name" VARCHAR(100) NOT NULL,
    "Description" TEXT NULL,
    "CredentialTypeID" UUID NULL,
    "IsAggregator" BOOLEAN NOT NULL DEFAULT FALSE,
    "SupportsLabels" BOOLEAN NOT NULL DEFAULT TRUE,
    "SupportsVoid" BOOLEAN NOT NULL DEFAULT TRUE,
    "SupportsWebhooks" BOOLEAN NOT NULL DEFAULT FALSE,
    "SupportsAddressValidation" BOOLEAN NOT NULL DEFAULT FALSE,
    "TrackingUrlTemplate" VARCHAR(500) NULL,
    "Sequence" INTEGER NOT NULL DEFAULT 0,
    "IsActive" BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT "PK_ShippingProvider" PRIMARY KEY ("ID"),
    CONSTRAINT "UQ_ShippingProvider_Code" UNIQUE ("Code"),
    CONSTRAINT "FK_ShippingProvider_CredentialType" FOREIGN KEY ("CredentialTypeID") REFERENCES __mj."CredentialType"("ID")
);

ALTER TABLE __mj_BizAppsOrders."ShippingProvider" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."ShippingProvider" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE __mj_BizAppsOrders."ShippingProviderAccount" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "ShippingProviderID" UUID NOT NULL,
    "CompanyID" UUID NOT NULL,
    "Name" VARCHAR(200) NOT NULL,
    "CredentialID" UUID NULL,
    "CarrierAccountNumber" VARCHAR(50) NULL,
    "IsLiveMode" BOOLEAN NOT NULL DEFAULT FALSE,
    "Status" VARCHAR(20) NOT NULL DEFAULT 'Pending',
    "Priority" INTEGER NOT NULL DEFAULT 100,
    "StartsAt" TIMESTAMPTZ NULL,
    "EndsAt" TIMESTAMPTZ NULL,
    "IsDefault" BOOLEAN NOT NULL DEFAULT FALSE,
    "WeeklyLabelLimit" INTEGER NULL,
    "ShipFromAddressID" UUID NULL,
    "DefaultServiceLevel" VARCHAR(60) NULL,
    "LabelFormat" VARCHAR(10) NOT NULL DEFAULT 'PDF',
    "ConfigJSON" TEXT NULL,
    "Comments" TEXT NULL,
    CONSTRAINT "PK_ShippingProviderAccount" PRIMARY KEY ("ID"),
    CONSTRAINT "FK_SPA_ShippingProvider" FOREIGN KEY ("ShippingProviderID") REFERENCES __mj_BizAppsOrders."ShippingProvider"("ID"),
    CONSTRAINT "FK_SPA_Company" FOREIGN KEY ("CompanyID") REFERENCES __mj."Company"("ID"),
    CONSTRAINT "FK_SPA_Credential" FOREIGN KEY ("CredentialID") REFERENCES __mj."Credential"("ID"),
    CONSTRAINT "FK_SPA_ShipFromAddress" FOREIGN KEY ("ShipFromAddressID") REFERENCES __mj_BizAppsCommon."Address"("ID"),
    CONSTRAINT "UQ_SPA_Company_Name" UNIQUE ("CompanyID", "Name"),
    CONSTRAINT "CK_SPA_Status" CHECK ("Status" IN ('Active', 'Pending', 'Inactive')),
    CONSTRAINT "CK_SPA_Window" CHECK ("EndsAt" IS NULL OR "StartsAt" IS NULL OR "EndsAt" > "StartsAt"),
    CONSTRAINT "CK_SPA_LabelFormat" CHECK ("LabelFormat" IN ('PDF', 'PNG', 'ZPL')),
    CONSTRAINT "CK_SPA_WeeklyLimit" CHECK ("WeeklyLabelLimit" IS NULL OR "WeeklyLabelLimit" >= 0),
    CONSTRAINT "CK_SPA_ConfigJSON" CHECK ("ConfigJSON" IS NULL OR "ConfigJSON"::jsonb IS NOT NULL),
    CONSTRAINT "CK_SPA_DefaultActive" CHECK ("IsDefault" = FALSE OR "Status" = 'Active')
);

CREATE UNIQUE INDEX IF NOT EXISTS "UQ_SPA_Company_Default" ON __mj_BizAppsOrders."ShippingProviderAccount"("CompanyID") WHERE "IsDefault" = TRUE;
CREATE INDEX IF NOT EXISTS "IX_SPA_Company_Provider" ON __mj_BizAppsOrders."ShippingProviderAccount"("CompanyID", "ShippingProviderID", "Priority");
ALTER TABLE __mj_BizAppsOrders."ShippingProviderAccount" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."ShippingProviderAccount" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE __mj_BizAppsOrders."OrderShipment" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "OrderHeaderID" UUID NOT NULL,
    "ShippingProviderAccountID" UUID NOT NULL,
    "CarrierCode" VARCHAR(40) NULL,
    "PackageSequence" INTEGER NOT NULL,
    "ServiceLevel" VARCHAR(60) NULL,
    "Status" VARCHAR(20) NOT NULL DEFAULT 'Pending',
    "IdempotencyKey" VARCHAR(100) NOT NULL,
    "LabelAttempt" INTEGER NOT NULL DEFAULT 0,
    "TrackingNumber" VARCHAR(60) NULL,
    "MasterTrackingNumber" VARCHAR(60) NULL,
    "CarrierShipmentRef" VARCHAR(100) NULL,
    "LabelFormat" VARCHAR(10) NULL,
    "LabelURL" VARCHAR(1000) NULL,
    "LabelFileID" UUID NULL,
    "PackingSlipFileID" UUID NULL,
    "WeightValue" NUMERIC(10,3) NULL,
    "WeightUnit" VARCHAR(4) NULL,
    "DimensionsJSON" TEXT NULL,
    "CarrierChargeAmount" NUMERIC(18,2) NULL,
    "ShipToAddressID" UUID NULL,
    "ShipToAddressSnapshot" TEXT NOT NULL,
    "ShipToPersonID" UUID NULL,
    "ShipToOrganizationID" UUID NULL,
    "LabelCreatedAt" TIMESTAMPTZ NULL,
    "CarrierAcceptedAt" TIMESTAMPTZ NULL,
    "ShippedAt" TIMESTAMPTZ NULL,
    "EstimatedDeliveryAt" TIMESTAMPTZ NULL,
    "DeliveredAt" TIMESTAMPTZ NULL,
    "SignedBy" VARCHAR(200) NULL,
    "CancelledAt" TIMESTAMPTZ NULL,
    "CancelReason" VARCHAR(500) NULL,
    "Attempts" INTEGER NOT NULL DEFAULT 0,
    "NextAttemptAt" TIMESTAMPTZ NULL,
    "LeaseUntil" TIMESTAMPTZ NULL,
    "LastAttemptAt" TIMESTAMPTZ NULL,
    "LastErrorCode" VARCHAR(60) NULL,
    "LastError" VARCHAR(2000) NULL,
    "LastTrackedAt" TIMESTAMPTZ NULL,
    "Notes" TEXT NULL,
    CONSTRAINT "PK_OrderShipment" PRIMARY KEY ("ID"),
    CONSTRAINT "FK_OrderShipment_OrderHeader" FOREIGN KEY ("OrderHeaderID") REFERENCES __mj_BizAppsOrders."OrderHeader"("ID"),
    CONSTRAINT "FK_OrderShipment_ShippingProviderAccount" FOREIGN KEY ("ShippingProviderAccountID") REFERENCES __mj_BizAppsOrders."ShippingProviderAccount"("ID"),
    CONSTRAINT "FK_OrderShipment_ShipToAddress" FOREIGN KEY ("ShipToAddressID") REFERENCES __mj_BizAppsCommon."Address"("ID"),
    CONSTRAINT "FK_OrderShipment_ShipToPerson" FOREIGN KEY ("ShipToPersonID") REFERENCES __mj_BizAppsCommon."Person"("ID"),
    CONSTRAINT "FK_OrderShipment_ShipToOrg" FOREIGN KEY ("ShipToOrganizationID") REFERENCES __mj_BizAppsCommon."Organization"("ID"),
    CONSTRAINT "FK_OrderShipment_LabelFile" FOREIGN KEY ("LabelFileID") REFERENCES __mj."File"("ID"),
    CONSTRAINT "FK_OrderShipment_PackingSlipFile" FOREIGN KEY ("PackingSlipFileID") REFERENCES __mj."File"("ID"),
    CONSTRAINT "UQ_OrderShipment_IdempotencyKey" UNIQUE ("IdempotencyKey"),
    CONSTRAINT "UQ_OrderShipment_Order_Package" UNIQUE ("OrderHeaderID", "PackageSequence"),
    CONSTRAINT "CK_OrderShipment_Status" CHECK ("Status" IN ('Pending', 'LabelRequested', 'LabelFailed', 'LabelCreated', 'InTransit', 'OutForDelivery', 'Delivered', 'Exception', 'CancelRequested', 'Cancelled', 'Returned')),
    CONSTRAINT "CK_OrderShipment_LabelFormat" CHECK ("LabelFormat" IS NULL OR "LabelFormat" IN ('PDF', 'PNG', 'ZPL')),
    CONSTRAINT "CK_OrderShipment_WeightUnit" CHECK ("WeightUnit" IS NULL OR "WeightUnit" IN ('LB', 'KG')),
    CONSTRAINT "CK_OrderShipment_Snapshot" CHECK ("ShipToAddressSnapshot"::jsonb IS NOT NULL),
    CONSTRAINT "CK_OrderShipment_Dimensions" CHECK ("DimensionsJSON" IS NULL OR "DimensionsJSON"::jsonb IS NOT NULL),
    CONSTRAINT "CK_OrderShipment_Attempts" CHECK ("Attempts" >= 0 AND "LabelAttempt" >= 0),
    CONSTRAINT "CK_OrderShipment_Tracked" CHECK ("Status" IN ('Pending', 'LabelRequested', 'LabelFailed', 'Cancelled', 'CancelRequested') OR "TrackingNumber" IS NOT NULL),
    CONSTRAINT "CK_OrderShipment_Delivered" CHECK ("Status" <> 'Delivered' OR "DeliveredAt" IS NOT NULL)
);

CREATE UNIQUE INDEX IF NOT EXISTS "UQ_OrderShipment_Account_Tracking" ON __mj_BizAppsOrders."OrderShipment"("ShippingProviderAccountID", "TrackingNumber") WHERE "TrackingNumber" IS NOT NULL;
CREATE INDEX IF NOT EXISTS "IX_OrderShipment_OrderHeaderID" ON __mj_BizAppsOrders."OrderShipment"("OrderHeaderID");
CREATE INDEX IF NOT EXISTS "IX_OrderShipment_Due" ON __mj_BizAppsOrders."OrderShipment"("Status", "NextAttemptAt");
CREATE INDEX IF NOT EXISTS "IX_OrderShipment_Open_Track" ON __mj_BizAppsOrders."OrderShipment"("ShippingProviderAccountID", "LastTrackedAt") WHERE "Status" IN ('LabelCreated', 'InTransit', 'OutForDelivery', 'Exception');
CREATE INDEX IF NOT EXISTS "IX_OrderShipment_LabelCreatedAt" ON __mj_BizAppsOrders."OrderShipment"("ShippingProviderAccountID", "LabelCreatedAt");
ALTER TABLE __mj_BizAppsOrders."OrderShipment" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."OrderShipment" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE __mj_BizAppsOrders."OrderShipmentLine" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "OrderShipmentID" UUID NOT NULL,
    "OrderLineID" UUID NOT NULL,
    "Quantity" NUMERIC(18,4) NOT NULL,
    CONSTRAINT "PK_OrderShipmentLine" PRIMARY KEY ("ID"),
    CONSTRAINT "FK_OrderShipmentLine_OrderShipment" FOREIGN KEY ("OrderShipmentID") REFERENCES __mj_BizAppsOrders."OrderShipment"("ID"),
    CONSTRAINT "FK_OrderShipmentLine_OrderLine" FOREIGN KEY ("OrderLineID") REFERENCES __mj_BizAppsOrders."OrderLine"("ID"),
    CONSTRAINT "UQ_OrderShipmentLine_Shipment_Line" UNIQUE ("OrderShipmentID", "OrderLineID"),
    CONSTRAINT "CK_OrderShipmentLine_Quantity" CHECK ("Quantity" > 0)
);

CREATE INDEX IF NOT EXISTS "IX_OrderShipmentLine_OrderLineID" ON __mj_BizAppsOrders."OrderShipmentLine"("OrderLineID");
ALTER TABLE __mj_BizAppsOrders."OrderShipmentLine" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."OrderShipmentLine" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE __mj_BizAppsOrders."ShipmentEventType" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "Code" VARCHAR(40) NOT NULL,
    "Name" VARCHAR(100) NOT NULL,
    "Description" TEXT NULL,
    "Sequence" INTEGER NOT NULL,
    "ResultingStatus" VARCHAR(20) NOT NULL,
    "IsCarrierPossession" BOOLEAN NOT NULL DEFAULT FALSE,
    "IsTerminal" BOOLEAN NOT NULL DEFAULT FALSE,
    "IsException" BOOLEAN NOT NULL DEFAULT FALSE,
    "RaisesOutboundEvent" BOOLEAN NOT NULL DEFAULT TRUE,
    "IsActive" BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT "PK_ShipmentEventType" PRIMARY KEY ("ID"),
    CONSTRAINT "UQ_ShipmentEventType_Code" UNIQUE ("Code"),
    CONSTRAINT "CK_ShipmentEventType_ResultingStatus" CHECK ("ResultingStatus" IN ('LabelCreated', 'InTransit', 'OutForDelivery', 'Delivered', 'Exception', 'Cancelled', 'Returned'))
);

ALTER TABLE __mj_BizAppsOrders."ShipmentEventType" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."ShipmentEventType" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE __mj_BizAppsOrders."OrderShipmentEvent" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "OrderShipmentID" UUID NOT NULL,
    "ShipmentEventTypeID" UUID NOT NULL,
    "EventAt" TIMESTAMPTZ NOT NULL,
    "ReceivedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    "Source" VARCHAR(20) NOT NULL,
    "CarrierEventKey" VARCHAR(200) NOT NULL,
    "CarrierEventCode" VARCHAR(60) NULL,
    "CarrierDescription" VARCHAR(500) NULL,
    "LocationCity" VARCHAR(100) NULL,
    "LocationStateProvince" VARCHAR(100) NULL,
    "LocationPostalCode" VARCHAR(20) NULL,
    "LocationCountry" VARCHAR(2) NULL,
    "SignedBy" VARCHAR(200) NULL,
    "RawPayloadJSON" TEXT NULL,
    "RecordedByUserID" UUID NULL,
    CONSTRAINT "PK_OrderShipmentEvent" PRIMARY KEY ("ID"),
    CONSTRAINT "FK_OrderShipmentEvent_OrderShipment" FOREIGN KEY ("OrderShipmentID") REFERENCES __mj_BizAppsOrders."OrderShipment"("ID"),
    CONSTRAINT "FK_OrderShipmentEvent_EventType" FOREIGN KEY ("ShipmentEventTypeID") REFERENCES __mj_BizAppsOrders."ShipmentEventType"("ID"),
    CONSTRAINT "FK_OrderShipmentEvent_RecordedBy" FOREIGN KEY ("RecordedByUserID") REFERENCES __mj."User"("ID"),
    CONSTRAINT "UQ_OrderShipmentEvent_Dedup" UNIQUE ("OrderShipmentID", "CarrierEventKey"),
    CONSTRAINT "CK_OrderShipmentEvent_Source" CHECK ("Source" IN ('Webhook', 'Poll', 'Manual', 'System')),
    CONSTRAINT "CK_OrderShipmentEvent_Payload" CHECK ("RawPayloadJSON" IS NULL OR "RawPayloadJSON"::jsonb IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS "IX_OrderShipmentEvent_Shipment_EventAt" ON __mj_BizAppsOrders."OrderShipmentEvent"("OrderShipmentID", "EventAt");
ALTER TABLE __mj_BizAppsOrders."OrderShipmentEvent" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."OrderShipmentEvent" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();

-- Widen OutboundEvent for ShipmentStatusChanged
ALTER TABLE __mj_BizAppsOrders."OutboundEvent" ADD COLUMN "OrderShipmentID" UUID NULL
    CONSTRAINT "FK_OutboundEvent_OrderShipment" REFERENCES __mj_BizAppsOrders."OrderShipment"("ID");
ALTER TABLE __mj_BizAppsOrders."OutboundEvent" DROP CONSTRAINT "CK_OutboundEvent_EventType";
ALTER TABLE __mj_BizAppsOrders."OutboundEvent" ADD CONSTRAINT "CK_OutboundEvent_EventType"
    CHECK ("EventType" IN ('OrderConfirmed', 'GrantStatusChanged', 'ShipmentStatusChanged'));
ALTER TABLE __mj_BizAppsOrders."OutboundEvent" DROP CONSTRAINT "CK_OutboundEvent_Subject";
ALTER TABLE __mj_BizAppsOrders."OutboundEvent" ADD CONSTRAINT "CK_OutboundEvent_Subject" CHECK (
     ("EventType" = 'OrderConfirmed'        AND "OrderHeaderID" IS NOT NULL)
  OR ("EventType" = 'GrantStatusChanged'    AND "EntitlementGrantID" IS NOT NULL)
  OR ("EventType" = 'ShipmentStatusChanged' AND "OrderShipmentID" IS NOT NULL AND "OrderHeaderID" IS NOT NULL));
CREATE INDEX IF NOT EXISTS "IX_OutboundEvent_OrderShipmentID" ON __mj_BizAppsOrders."OutboundEvent"("OrderShipmentID") WHERE "OrderShipmentID" IS NOT NULL;

-- Entity metadata: MJ_BizApps_Orders: Shipping Providers
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('a27b912a-865a-4a94-8659-47a0a4fac2db', 'MJ_BizApps_Orders: Shipping Providers', 'Shipping Providers', 'Catalog of supported shipping carrier drivers (FedEx, UPS, USPS, DHL Express, EasyPost, Manual) and their capabilities.', NULL, 'ShippingProvider', 'vwShippingProviders', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'a27b912a-865a-4a94-8659-47a0a4fac2db', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a27b912a-865a-4a94-8659-47a0a4fac2db', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a27b912a-865a-4a94-8659-47a0a4fac2db', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a27b912a-865a-4a94-8659-47a0a4fac2db', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('db28f403-da96-4180-8efc-4e935f61c8eb','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'ID','ID','Unique identifier for the shipping provider.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a44da4ac-834f-4342-8e9a-073cb9db46a5','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'Code','Code','Stable driver registration code (@RegisterClass(BaseShippingProvider, Code)): FedEx, UPS, USPS, DHLExpress, EasyPost, Manual.','nvarchar',80,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('559884dc-3ed0-46f4-83e8-fa69b6913a45','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'Name','Name','Human-readable display name of the shipping carrier or aggregator.','nvarchar',200,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('74a3d264-b5bd-4578-8cc7-cfcd9f182476','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'Description','Description','Description of the shipping carrier integration and its notes.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('398aab3f-ad73-4d8b-8dbd-af49e5d8ebf0','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'CredentialTypeID','Credential Type ID','MJ Credential Type that accounts for this carrier must reference; NULL for Manual.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'D512FF2E-A140-45A2-979A-20657AB77137','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a87f02bf-ae8d-4e39-808a-e3e0e1e39fa0','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'IsAggregator','Is Aggregator','True when this provider is a multi-carrier aggregator (such as EasyPost).','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('28b9aa91-492e-4887-8a01-94e72f6c896c','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'SupportsLabels','Supports Labels','True when the driver can generate shipping labels via API.','bit',1,1,0,FALSE,'(1)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('007c5936-2466-4916-8df6-a6678025b38b','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'SupportsVoid','Supports Void','True when the driver supports voiding or refunding untendered labels.','bit',1,1,0,FALSE,'(1)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a2e3dc46-1b24-4a5b-85c8-f3b2c94afced','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'SupportsWebhooks','Supports Webhooks','True when the carrier supports inbound tracking webhook pushes.','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7ab3cfb0-a0f1-4cf9-813c-b6ee431d6f43','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'SupportsAddressValidation','Supports Address Validation','True when the carrier exposes an address validation or serviceability endpoint.','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('68dfdc9b-53d9-4eb2-8d42-f3d91143b16b','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'TrackingUrlTemplate','Tracking URL Template','URL template containing {TrackingNumber} for customer-facing tracking links.','nvarchar',1000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('318d26c0-9d85-4d6b-8bff-ad42da1fd323','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'Sequence','Sequence','Display sort order in carrier pickers.','int',4,10,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('23204caf-df5d-4a36-8234-da473e792335','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'IsActive','Is Active','True when this carrier catalog entry is active and available for new accounts.','bit',1,1,0,FALSE,'(1)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3c371e2b-6ab0-4143-8146-8be1ae05990c','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('270dda83-6daa-4804-8cfe-0d3a341fc7c3','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2219c423-b08d-4d7b-88ff-825b3cd27f43','a27b912a-865a-4a94-8659-47a0a4fac2db',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a27b912a-865a-4a94-8659-47a0a4fac2db'),'CredentialType','Credential Type',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwShippingProviders" AS
SELECT
    s.*,
    MJCredentialType_CredentialTypeID."Name" AS "CredentialType"
FROM __mj_BizAppsOrders."ShippingProvider" AS s
LEFT OUTER JOIN __mj."CredentialType" AS MJCredentialType_CredentialTypeID ON s."CredentialTypeID" = MJCredentialType_CredentialTypeID."ID";

-- Entity metadata: MJ_BizApps_Orders: Shipping Provider Accounts
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('c77b0926-26a9-4452-8ed4-d72f96a66729', 'MJ_BizApps_Orders: Shipping Provider Accounts', 'Shipping Provider Accounts', 'A company account with a shipping carrier or aggregator. References MJ: Credentials for secrets and supports effective date windows, priority routing, and weekly label throttles.', NULL, 'ShippingProviderAccount', 'vwShippingProviderAccounts', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'c77b0926-26a9-4452-8ed4-d72f96a66729', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('c77b0926-26a9-4452-8ed4-d72f96a66729', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('c77b0926-26a9-4452-8ed4-d72f96a66729', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('c77b0926-26a9-4452-8ed4-d72f96a66729', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('5c427828-1e53-4896-832a-48a0f717f6e5','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ID','ID','Unique identifier for the shipping provider account.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('62c09e0b-3207-4f89-85a3-ca62d9ec3dff','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ShippingProviderID','Shipping Provider ID','Carrier catalog entry this account uses.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'a27b912a-865a-4a94-8659-47a0a4fac2db','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('b61b8e10-cb1e-4ecb-84c2-609b5c1a78bc','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'CompanyID','Company ID','Selling/shipping company that owns this carrier account.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'D4238F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('ed847347-30df-4068-89e3-e3b649ec69cd','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Name','Name','Descriptive name for this carrier account (e.g., ICF FedEx - Madison warehouse).','nvarchar',400,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('c43da495-d2f1-4fd3-8cb6-fe85888e4e52','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'CredentialID','Credential ID','Pointer to an MJ: Credentials row holding encrypted carrier secrets; NULL for Manual.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'7E023DDF-82C6-4B0C-9650-8D35699B9FD0','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('ce5a961b-9e0b-49df-8b6c-0e8e4555e5d7','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'CarrierAccountNumber','Carrier Account Number','Non-secret carrier account number printed on labels and bills of lading.','nvarchar',100,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('64e7de3e-2e6d-4caa-8191-5e1ad3d55407','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'IsLiveMode','Is Live Mode','True when this account talks to production carrier APIs; false for sandbox/test.','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f08cb325-97e8-4c7d-8e15-901135bedc6b','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Status','Status','Lifecycle state: Active, Pending, or Inactive.','nvarchar',40,0,0,FALSE,'(''Pending'')',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('5322cae3-e7ae-4f16-8195-0af0657fb514','f08cb325-97e8-4c7d-8e15-901135bedc6b',1,'Active','Active',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('095cfbf2-496b-4a06-81a7-81820b62dcee','f08cb325-97e8-4c7d-8e15-901135bedc6b',2,'Pending','Pending',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('84369e9c-89ef-4833-8efb-511a5cf854a4','f08cb325-97e8-4c7d-8e15-901135bedc6b',3,'Inactive','Inactive',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('881bd189-d661-40e9-893d-9e80ea26f11b','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Priority','Priority','Selection priority among eligible accounts (lower number wins).','int',4,10,0,FALSE,'(100)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('769f5e5a-8f71-4d37-8968-ae6a88d9e41d','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'StartsAt','Starts At','Optional inclusive start timestamp when this account becomes eligible.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('45bd5336-c94a-4aa9-8e13-dff1bb03fca8','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'EndsAt','Ends At','Optional exclusive end timestamp after which this account stops being eligible.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('49fb5b7c-cc2a-4c30-80fb-6596fa30e216','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'IsDefault','Is Default','True when this is the default shipping account for the company (at most one active default per company).','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('db992ebb-9dd1-44cd-8804-ec55c48a4359','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'WeeklyLabelLimit','Weekly Label Limit','Optional per-account weekly label batch throttle overriding OrdersSettings.ShippingWeeklyLabelLimit.','int',4,10,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fd811a00-35bd-4675-863b-d0c98fd957ae','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ShipFromAddressID','Ship From Address ID','Default origin warehouse address for labels created on this account.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'61B5C6FB-7317-46D1-8E05-F669B7BC6F3E','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('662d665a-4f94-4c20-882c-cdabc38531b7','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'DefaultServiceLevel','Default Service Level','Default carrier service level code (e.g., FEDEX_GROUND, PRIORITY_MAIL).','nvarchar',120,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('ff564e77-8608-4d61-8965-ee37e1368d24','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'LabelFormat','Label Format','Default label output format: PDF, PNG, or ZPL.','nvarchar',20,0,0,FALSE,'(''PDF'')',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('277044c0-1876-46f8-828a-302aea8828ab','ff564e77-8608-4d61-8965-ee37e1368d24',1,'PDF','PDF',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('6ad4046c-ca5e-4941-8726-7e8046abe6ff','ff564e77-8608-4d61-8965-ee37e1368d24',2,'PNG','PNG',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('3c3e3f4b-68e4-4a78-8ede-912428125924','ff564e77-8608-4d61-8965-ee37e1368d24',3,'ZPL','ZPL',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('0ec4e764-9e17-4853-8ca9-f659bb9dd961','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ConfigJSON','Config JSON','Non-secret driver settings only (package defaults, poll cadence, webhook subscription id).','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('92e3542e-8ab8-4d73-8107-379268676228','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Comments','Comments','Internal administrative notes for this carrier account.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f5651dfc-dc03-4da2-8552-872dea2e0d66','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('9b2cbd7a-b131-4fd8-8ba9-9bdc796577cf','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f7a75e3e-a639-40b6-8079-778d86d9bf0d','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ShippingProvider','Shipping Provider',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('17b5b810-9668-4df5-8a3f-5a8f45684f09','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Company','Company',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('ab34ad27-3cf2-4ab1-838d-b4e6d122dfa3','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'Credential','Credential',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a52e53be-2405-4a35-8e07-86417f309beb','c77b0926-26a9-4452-8ed4-d72f96a66729',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'c77b0926-26a9-4452-8ed4-d72f96a66729'),'ShipFromAddress','Ship From Address',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwShippingProviderAccounts" AS
SELECT
    s.*,
    mjBizAppsOrdersShippingProvider_ShippingProviderID."Name" AS "ShippingProvider",
    MJCompany_CompanyID."Name" AS "Company",
    MJCredential_CredentialID."Name" AS "Credential",
    mjBizAppsCommonAddress_ShipFromAddressID."DisplayName" AS "ShipFromAddress"
FROM __mj_BizAppsOrders."ShippingProviderAccount" AS s
INNER JOIN __mj_BizAppsOrders."ShippingProvider" AS mjBizAppsOrdersShippingProvider_ShippingProviderID ON s."ShippingProviderID" = mjBizAppsOrdersShippingProvider_ShippingProviderID."ID"
INNER JOIN __mj."Company" AS MJCompany_CompanyID ON s."CompanyID" = MJCompany_CompanyID."ID"
LEFT OUTER JOIN __mj."Credential" AS MJCredential_CredentialID ON s."CredentialID" = MJCredential_CredentialID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Address" AS mjBizAppsCommonAddress_ShipFromAddressID ON s."ShipFromAddressID" = mjBizAppsCommonAddress_ShipFromAddressID."ID";

-- Entity metadata: MJ_BizApps_Orders: Order Shipments
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('40557c86-4cef-4635-8dd1-ece9b9da36c3', 'MJ_BizApps_Orders: Order Shipments', 'Order Shipments', 'A single physical package with one tracking number fulfilling one or more lines of a confirmed order. CarrierChargeAmount is informational only (zero accounting JEs).', NULL, 'OrderShipment', 'vwOrderShipments', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '40557c86-4cef-4635-8dd1-ece9b9da36c3', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('40557c86-4cef-4635-8dd1-ece9b9da36c3', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('40557c86-4cef-4635-8dd1-ece9b9da36c3', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('40557c86-4cef-4635-8dd1-ece9b9da36c3', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fcec901a-b430-49a0-8904-4a658d8a101a','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ID','ID','Unique identifier for the order shipment.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('375a97d3-76ae-4c32-8966-f1b03469d576','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'OrderHeaderID','Order Header ID','Confirmed order this package ships for.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'FC529BC8-FF09-44A9-B454-26EAFDAC791B','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a40e74d7-0ebe-4aed-889a-d2f76338bc37','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShippingProviderAccountID','Shipping Provider Account ID','Company shipping provider account creating and tracking this shipment.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'c77b0926-26a9-4452-8ed4-d72f96a66729','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('392310a3-1bd2-456a-8f61-2c761e33f062','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CarrierCode','Carrier Code','Actual physical carrier code that moves the box (important when using an aggregator like EasyPost).','nvarchar',80,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fbb47afb-a7e3-4fa2-8171-c9ee1f7ca9ed','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'PackageSequence','Package Sequence','Stable 1-based box number within the order, printed on packing slips.','int',4,10,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fb797d2d-198e-4be7-8b5b-bf680d2eff0d','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ServiceLevel','Service Level','Carrier service code requested for this shipment.','nvarchar',120,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('99d33a32-40d7-44a5-8d70-073483b0f0b2','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'Status','Status','Current shipment lifecycle status.','nvarchar',40,0,0,FALSE,'(''Pending'')',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('70666dd6-5db8-4285-8e8e-e80f73df7c64','99d33a32-40d7-44a5-8d70-073483b0f0b2',1,'Pending','Pending',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('6c307023-ba21-4cb9-87cf-f5bf285e6006','99d33a32-40d7-44a5-8d70-073483b0f0b2',2,'LabelRequested','LabelRequested',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('bc96e0b1-abe9-4542-8a2e-e1ebb9d85bdc','99d33a32-40d7-44a5-8d70-073483b0f0b2',3,'LabelFailed','LabelFailed',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('fb75d33d-d6c9-43ac-873e-81a644ba7e70','99d33a32-40d7-44a5-8d70-073483b0f0b2',4,'LabelCreated','LabelCreated',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('55c0779b-312f-46c1-861c-57a8ecc25364','99d33a32-40d7-44a5-8d70-073483b0f0b2',5,'InTransit','InTransit',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('a1ea55b3-fc49-449d-862c-368f6bdbfa51','99d33a32-40d7-44a5-8d70-073483b0f0b2',6,'OutForDelivery','OutForDelivery',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('9021c115-db9b-4120-853b-a0a3e0e64074','99d33a32-40d7-44a5-8d70-073483b0f0b2',7,'Delivered','Delivered',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('c99ddb96-69d2-484e-8698-82fbdb4ae19b','99d33a32-40d7-44a5-8d70-073483b0f0b2',8,'Exception','Exception',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('9e0f8320-09b8-47fb-8c4d-630ea0316b30','99d33a32-40d7-44a5-8d70-073483b0f0b2',9,'CancelRequested','CancelRequested',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('2c0d3121-9242-4d80-8872-5bad6cb8dd5d','99d33a32-40d7-44a5-8d70-073483b0f0b2',10,'Cancelled','Cancelled',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('52f6f483-103a-432a-87fd-8ad3fa383f25','99d33a32-40d7-44a5-8d70-073483b0f0b2',11,'Returned','Returned',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('705e46ab-d0f6-4362-83b9-6735d5dbb63f','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'IdempotencyKey','Idempotency Key','Unique idempotency key (shp:<ID>:<LabelAttempt>) sent to carriers to prevent duplicate labels.','nvarchar',200,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('71353fcd-0249-4609-8144-57101a667d69','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelAttempt','Label Attempt','Increments after a definite carrier refusal so the next attempt uses a new idempotency key.','int',4,10,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('10b984b1-d3c8-43fc-856c-5352369ee555','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'TrackingNumber','Tracking Number','Carrier tracking number assigned when the label is created.','nvarchar',120,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('d55a4df7-80bc-47fe-8b58-ebfa5afb253b','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'MasterTrackingNumber','Master Tracking Number','Master tracking number for carrier multi-piece shipments (MPS).','nvarchar',120,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('d4acef1f-8521-406a-81f0-dd5df851712b','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CarrierShipmentRef','Carrier Shipment Ref','Carrier-assigned shipment identifier used by CancelLabel / refund APIs.','nvarchar',200,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelFormat','Label Format','Format of the generated label: PDF, PNG, or ZPL.','nvarchar',20,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('e391dd30-403a-4fa2-85a4-eeb9263d7865','db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2',1,'PDF','PDF',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('238cb0cc-a7c3-40d6-8431-f1cbebb0ffef','db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2',2,'PNG','PNG',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('d484cf75-b0d2-4513-807e-c61d9872d28c','db2ccb5e-5dfe-41b3-80c0-9bf8027ea2b2',3,'ZPL','ZPL',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('88dc9083-f1ad-4a48-89b5-66aebb622db5','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelURL','Label URL','Carrier-hosted label download URL when returned by the carrier.','nvarchar',2000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f50ec604-5fc3-4000-849e-c5194cd7a53f','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelFileID','Label File ID','MJ: Files record holding the durable stored copy of the shipping label.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'29248F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('512153da-023e-46a5-8eb7-c0afb39ef7ce','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'PackingSlipFileID','Packing Slip File ID','MJ: Files record holding the rendered packing slip.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'29248F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('ff260e3d-bea5-40fc-894f-9083ce9f5d79','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'WeightValue','Weight Value','Package weight value.','decimal',9,10,3,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('368110a2-3847-4589-81c7-c69e39c03b03','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'WeightUnit','Weight Unit','Unit of measure for WeightValue: LB or KG.','nvarchar',8,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('5afdac68-2bb0-4f5f-8f07-c1b134d46e35','368110a2-3847-4589-81c7-c69e39c03b03',1,'LB','LB',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('0103cd7f-be1f-4185-8e11-df5c2e608c65','368110a2-3847-4589-81c7-c69e39c03b03',2,'KG','KG',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fc573a4e-ca04-442c-8ef6-6fc38577bc3b','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'DimensionsJSON','Dimensions JSON','JSON package dimensions {"L":..,"W":..,"H":..,"Unit":"IN"|"CM"}.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('436514ea-56c8-4c68-8000-78c044c0d212','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CarrierChargeAmount','Carrier Charge Amount','Informational carrier-quoted postage charge; never booked to accounting (per D15).','decimal',9,18,2,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2cc2da67-ccdd-41da-8e02-91a4806ec71c','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToAddressID','Ship To Address ID','Common Address resolved for this shipment.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'61B5C6FB-7317-46D1-8E05-F669B7BC6F3E','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('b060f3ff-8678-4c7d-8c46-5a6941a5da24','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToAddressSnapshot','Ship To Address Snapshot','Frozen JSON snapshot of the destination address and recipient details; immutable once LabelCreated.','nvarchar',-1,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('d2c528e0-a4c5-4295-8bdb-2e378f4a10b3','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToPersonID','Ship To Person ID','Destination recipient Person.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3bc94464-84b8-4fa7-8a62-77aad6be43b2','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToOrganizationID','Ship To Organization ID','Destination recipient Organization.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'C70448F9-9792-41D7-A82C-784B66429D54','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7e5da9f4-2e27-4aee-8b0e-1e2c74b45239','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelCreatedAt','Label Created At','Timestamp when the shipping label was created.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2a79087a-0f21-4856-82dc-08b791e2ed68','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CarrierAcceptedAt','Carrier Accepted At','First carrier-possession scan timestamp; triggers Orders.FulfillOrderLines.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('ae9659c7-ee24-4c22-846d-9862f28f1028','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShippedAt','Shipped At','Shipment departure timestamp (CarrierAcceptedAt for carriers, hand-entered for Manual).','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('43f5320e-3d9d-428a-83ab-a8dd3dac3430','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'EstimatedDeliveryAt','Estimated Delivery At','Carrier-estimated delivery timestamp.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('246cfcbe-1ef9-4c62-8608-91e63665571a','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'DeliveredAt','Delivered At','Confirmed delivery timestamp.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('453b8076-60f7-413d-8381-ba04f31886e9','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'SignedBy','Signed By','Name of the person who signed for delivery.','nvarchar',400,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('8e17ec0b-4d4a-4aad-8f00-bd90fcce9751','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CancelledAt','Cancelled At','Timestamp when the shipment was cancelled or voided.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('5a16dae5-5270-4402-8cd0-6b682dc6f641','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'CancelReason','Cancel Reason','Explanation for cancelling this shipment.','nvarchar',1000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('16cbf78c-672d-48de-8ea9-4d1eddebf774','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'Attempts','Attempts','Number of carrier label creation attempts.','int',4,10,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('1052bbdc-da40-44a7-8411-748cedfce74b','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'NextAttemptAt','Next Attempt At','Earliest timestamp for the next automatic retry after a transient carrier error.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2b53f77b-9900-4a43-85d1-28c16eff776c','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LeaseUntil','Lease Until','Short lease preventing concurrent label/cancel passes from calling the carrier twice.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('47593615-988f-4f6c-8fbe-12ad14c5fa79','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LastAttemptAt','Last Attempt At','Timestamp of the most recent carrier API attempt.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('b931d047-5038-4128-8b2c-8fb053ab218f','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LastErrorCode','Last Error Code','Stable filterable error code (e.g., AddressInvalid, CarrierUnavailable, AuthFailed).','nvarchar',120,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('528022a4-7af0-447d-83b8-05f8ace745c3','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LastError','Last Error','Secret-free diagnostic message from the last failed attempt.','nvarchar',4000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('446fd0e0-bed5-4766-8648-af2e7f63504c','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LastTrackedAt','Last Tracked At','Poll watermark recording the last time tracking was polled from the carrier.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('43d1326e-19ba-4fdc-83ee-ad6a9fe88531','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'Notes','Notes','Internal shipping notes.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('9662621a-1357-456b-8657-408ba0f1ffa2','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('40bbb63d-6670-48f5-8835-d10faf19dcb0','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fb834b07-d302-4cd1-8996-d573dce62aee','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'OrderHeader','Order Header',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2daf0542-722a-4320-84b6-c5061119902d','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShippingProviderAccount','Shipping Provider Account',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('35da1f83-fa50-4d33-879c-7bc8ae3025b5','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'LabelFile','Label File',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7b4fd031-a40d-44c7-8e36-4e6ebbc501d6','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'PackingSlipFile','Packing Slip File',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('15d72a4f-2d3c-49ed-8a95-c1df6b400dee','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToAddress','Ship To Address',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('70753ea7-4ca6-4de6-886b-1c8d8e0a6111','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToPerson','Ship To Person',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2d541031-ae76-4426-876e-72db58ed2680','40557c86-4cef-4635-8dd1-ece9b9da36c3',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '40557c86-4cef-4635-8dd1-ece9b9da36c3'),'ShipToOrganization','Ship To Organization',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderShipments" AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID."OrderNumber" AS "OrderHeader",
    mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID."Name" AS "ShippingProviderAccount",
    MJFile_LabelFileID."Name" AS "LabelFile",
    MJFile_PackingSlipFileID."Name" AS "PackingSlipFile",
    mjBizAppsCommonAddress_ShipToAddressID."DisplayName" AS "ShipToAddress",
    mjBizAppsCommonPerson_ShipToPersonID."DisplayName" AS "ShipToPerson",
    mjBizAppsCommonOrganization_ShipToOrganizationID."Name" AS "ShipToOrganization"
FROM __mj_BizAppsOrders."OrderShipment" AS o
INNER JOIN __mj_BizAppsOrders."OrderHeader" AS mjBizAppsOrdersOrderHeader_OrderHeaderID ON o."OrderHeaderID" = mjBizAppsOrdersOrderHeader_OrderHeaderID."ID"
INNER JOIN __mj_BizAppsOrders."ShippingProviderAccount" AS mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID ON o."ShippingProviderAccountID" = mjBizAppsOrdersShippingProviderAccount_ShippingProviderAccountID."ID"
LEFT OUTER JOIN __mj."File" AS MJFile_LabelFileID ON o."LabelFileID" = MJFile_LabelFileID."ID"
LEFT OUTER JOIN __mj."File" AS MJFile_PackingSlipFileID ON o."PackingSlipFileID" = MJFile_PackingSlipFileID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Address" AS mjBizAppsCommonAddress_ShipToAddressID ON o."ShipToAddressID" = mjBizAppsCommonAddress_ShipToAddressID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Person" AS mjBizAppsCommonPerson_ShipToPersonID ON o."ShipToPersonID" = mjBizAppsCommonPerson_ShipToPersonID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Organization" AS mjBizAppsCommonOrganization_ShipToOrganizationID ON o."ShipToOrganizationID" = mjBizAppsCommonOrganization_ShipToOrganizationID."ID";

-- Entity metadata: MJ_BizApps_Orders: Order Shipment Lines
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('02dc91ac-f8ff-4c02-8cc9-4f782837accb', 'MJ_BizApps_Orders: Order Shipment Lines', 'Order Shipment Lines', 'Maps quantities of an OrderLine into a specific physical OrderShipment box, supporting multi-box and partial-line fulfillment.', NULL, 'OrderShipmentLine', 'vwOrderShipmentLines', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '02dc91ac-f8ff-4c02-8cc9-4f782837accb', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('02dc91ac-f8ff-4c02-8cc9-4f782837accb', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('02dc91ac-f8ff-4c02-8cc9-4f782837accb', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('02dc91ac-f8ff-4c02-8cc9-4f782837accb', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('67c3e1fc-b8c6-48ca-8842-79cda028e9c4','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'ID','ID','Unique identifier for the shipment line.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('39ea6487-6cec-4054-8cec-799106983242','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'OrderShipmentID','Order Shipment ID','Parent physical package.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'40557c86-4cef-4635-8dd1-ece9b9da36c3','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('c201c06a-797b-4c0b-8a12-007577934bba','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'OrderLineID','Order Line ID','Fulfillable order line packed in this box.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'66D82C24-9C9F-4CD6-B019-53C20274AB00','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('283a2f33-28a9-4aa1-8dd5-5444fa3e488c','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'Quantity','Quantity','Quantity of the order line packed in this shipment box (> 0).','decimal',9,18,4,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('de8caf09-298c-4e84-8a70-fe52a5ec5e30','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3b18ce6b-5017-40a3-87ce-9e7656162c94','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3940dda9-1929-4650-8a13-ef22adceed5d','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'OrderShipment','Order Shipment',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('da259d31-6386-4808-88b6-4cce27f0c2c0','02dc91ac-f8ff-4c02-8cc9-4f782837accb',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '02dc91ac-f8ff-4c02-8cc9-4f782837accb'),'OrderLine','Order Line',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderShipmentLines" AS
SELECT
    o.*,
    mjBizAppsOrdersOrderShipment_OrderShipmentID."TrackingNumber" AS "OrderShipment",
    mjBizAppsOrdersOrderLine_OrderLineID."Description" AS "OrderLine"
FROM __mj_BizAppsOrders."OrderShipmentLine" AS o
INNER JOIN __mj_BizAppsOrders."OrderShipment" AS mjBizAppsOrdersOrderShipment_OrderShipmentID ON o."OrderShipmentID" = mjBizAppsOrdersOrderShipment_OrderShipmentID."ID"
INNER JOIN __mj_BizAppsOrders."OrderLine" AS mjBizAppsOrdersOrderLine_OrderLineID ON o."OrderLineID" = mjBizAppsOrdersOrderLine_OrderLineID."ID";

-- Entity metadata: MJ_BizApps_Orders: Shipment Event Types
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('76c86153-0719-47bf-8257-5030f0a599c4', 'MJ_BizApps_Orders: Shipment Event Types', 'Shipment Event Types', 'Carrier-neutral canonical tracking milestone catalog controlling monotonic status transitions, carrier-possession fulfillment trigger, and outbound event emission.', NULL, 'ShipmentEventType', 'vwShipmentEventTypes', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '76c86153-0719-47bf-8257-5030f0a599c4', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('76c86153-0719-47bf-8257-5030f0a599c4', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('76c86153-0719-47bf-8257-5030f0a599c4', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('76c86153-0719-47bf-8257-5030f0a599c4', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('9399f397-b9e2-47c5-8c1a-6b330cc6eb4f','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'ID','ID','Unique identifier for the shipment event type.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7cd91f1c-fbc0-4780-8a6b-bf29b41eeed8','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'Code','Code','Canonical code: LabelCreated, DroppedOff, InTransit, OutForDelivery, Delivered, Exception, Cancelled, Returned.','nvarchar',80,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2b8dccff-d93c-4837-8547-7be5eee255a8','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'Name','Name','Human-readable event type name.','nvarchar',200,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,TRUE,TRUE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('0134d6fc-b464-4743-895d-77b447393552','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'Description','Description','Description of when this canonical event applies.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('4583cd6a-0e92-4fea-8d79-daf8e6fa266d','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'Sequence','Sequence','Monotonic progress sequence; shipment status does not regress to an earlier sequence.','int',4,10,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('5f675cc0-a55e-481b-8a2b-ba8d2729c43e','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'ResultingStatus','Resulting Status','OrderShipment.Status this event advances the shipment to.','nvarchar',40,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('cae5c7b6-78cc-46f8-8faa-409d3b5409b1','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',1,'LabelCreated','LabelCreated',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('055b5b30-aa3a-4637-8547-f93222176bfe','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',2,'InTransit','InTransit',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('e88675ae-6fd3-4c5f-872c-032713de956b','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',3,'OutForDelivery','OutForDelivery',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('0961a149-d3fc-49b1-8720-b003e35a91a5','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',4,'Delivered','Delivered',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('6837402a-bff9-45a9-8606-87c179af3dce','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',5,'Exception','Exception',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('bce4f1d7-d6e6-4fc6-8eed-bbfd3439194b','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',6,'Cancelled','Cancelled',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('5e1cf689-e3be-45d4-8977-b7738abe2872','5f675cc0-a55e-481b-8a2b-ba8d2729c43e',7,'Returned','Returned',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f7927740-117a-4af3-828e-160c127d94a0','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'IsCarrierPossession','Is Carrier Possession','True when this event proves the carrier has physical possession (triggers Orders.FulfillOrderLines).','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('d4aa5d0a-0302-4d6e-8937-5efc975cd29a','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'IsTerminal','Is Terminal','True for terminal statuses (Delivered, Cancelled, Returned).','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('44d31a8e-9ac8-4353-89d5-97b611d88fec','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'IsException','Is Exception','True for exception or return events.','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('b916861a-a84e-4c39-8547-cff59aad19bf','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'RaisesOutboundEvent','Raises Outbound Event','True when this event emits a ShipmentStatusChanged OutboundEvent.','bit',1,1,0,FALSE,'(1)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('b10b355e-e50f-48cd-8dc6-8ca9be472b12','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'IsActive','Is Active','True when this event type is active.','bit',1,1,0,FALSE,'(1)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('395f4c72-a59e-4dba-87ca-497434883210','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7ae01f6f-c17b-410e-8363-1e456606231c','76c86153-0719-47bf-8257-5030f0a599c4',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '76c86153-0719-47bf-8257-5030f0a599c4'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwShipmentEventTypes" AS
SELECT
    s.*
FROM __mj_BizAppsOrders."ShipmentEventType" AS s;

-- Entity metadata: MJ_BizApps_Orders: Order Shipment Events
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('e1d837af-1af3-4db6-8fb4-a150d98dc72f', 'MJ_BizApps_Orders: Order Shipment Events', 'Order Shipment Events', 'Deduplicated carrier tracking events ingested from webhooks, polling, manual entry, or system actions.', NULL, 'OrderShipmentEvent', 'vwOrderShipmentEvents', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'e1d837af-1af3-4db6-8fb4-a150d98dc72f', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('e1d837af-1af3-4db6-8fb4-a150d98dc72f', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('e1d837af-1af3-4db6-8fb4-a150d98dc72f', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('e1d837af-1af3-4db6-8fb4-a150d98dc72f', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f60d702e-28c2-492b-83fa-46aa5e95704f','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'ID','ID','Unique identifier for the shipment event.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('9e2d437f-f4f3-41d2-8866-e846b237ccf9','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'OrderShipmentID','Order Shipment ID','Shipment this tracking event belongs to.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'40557c86-4cef-4635-8dd1-ece9b9da36c3','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('4d3aa77e-4096-493d-8473-4fd501df75a1','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'ShipmentEventTypeID','Shipment Event Type ID','Canonical shipment event type.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'76c86153-0719-47bf-8257-5030f0a599c4','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f22bffd3-3f60-4ffd-85aa-1b6615ced15f','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'EventAt','Event At','Carrier timestamp of the scan/event.','datetimeoffset',10,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('62d9d17f-ef27-4974-8401-c76a2c6425f4','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'ReceivedAt','Received At','Timestamp when Orders ingested this event.','datetimeoffset',10,0,0,FALSE,'(sysdatetimeoffset())',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7d5af92a-7775-4671-8119-f953777e4080','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'Source','Source','How the event arrived: Webhook, Poll, Manual, or System.','nvarchar',40,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('ab75c2b1-c57f-4998-8f23-295ac69c8ad2','7d5af92a-7775-4671-8119-f953777e4080',1,'Webhook','Webhook',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('47cf2fb5-3d4a-4f05-8e73-070f83bd08d3','7d5af92a-7775-4671-8119-f953777e4080',2,'Poll','Poll',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('b8b31d0a-1f42-48cf-8ad6-df912ee97669','7d5af92a-7775-4671-8119-f953777e4080',3,'Manual','Manual',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('21500835-548e-4509-8507-77352adcfcfb','7d5af92a-7775-4671-8119-f953777e4080',4,'System','System',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2a46a94b-d30b-4c60-802e-9c3eee96f3c9','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'CarrierEventKey','Carrier Event Key','Deterministic deduplication key unique per OrderShipmentID.','nvarchar',400,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,TRUE,TRUE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2eb16ca8-1b11-463c-87fb-809c60457456','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'CarrierEventCode','Carrier Event Code','Raw carrier event code (e.g., FedEx PU, OD, DL, DE).','nvarchar',120,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('cac6deef-d0e5-4cc7-898f-23e68ed4c2a5','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'CarrierDescription','Carrier Description','Carrier human-readable scan description.','nvarchar',1000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('089d8f1c-eebd-49d0-8fe2-00ed00067b21','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'LocationCity','Location City','Scan location city.','nvarchar',200,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('05e12a22-d664-49c7-8eec-a9b65dec6cc0','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'LocationStateProvince','Location State / Province','Scan location state or province.','nvarchar',200,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('60440e7c-d229-405c-843e-487089f278e4','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'LocationPostalCode','Location Postal Code','Scan location postal code.','nvarchar',40,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('210d6b95-be20-4137-87aa-2419610f76d1','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'LocationCountry','Location Country','ISO-2 country code of scan location.','nvarchar',4,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3576a8f0-7502-44ef-8c77-e6a0d0b563ef','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'SignedBy','Signed By','Recipient signature name on delivery scan.','nvarchar',400,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('8f1041fb-66e2-4859-834e-72aa1a86f4e5','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'RawPayloadJSON','Raw Payload JSON','Verbatim secret-free carrier event JSON payload.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('1003b1c1-3675-49cb-8e93-50e07386d118','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'RecordedByUserID','Recorded By User ID','User who recorded a Manual event.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('50c0b37c-9ec9-4ad0-89c5-097d9d661c1c','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fb882efc-e699-42f2-8be9-226be9c7feaa','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('8c317815-3da0-4c41-8465-e50de9dcc58b','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'OrderShipment','Order Shipment',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('c0dd0ede-f34d-418e-8ce7-a140c6265727','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'ShipmentEventType','Shipment Event Type',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('434598bb-6fd3-4c3b-8148-c68e8696b4b1','e1d837af-1af3-4db6-8fb4-a150d98dc72f',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'e1d837af-1af3-4db6-8fb4-a150d98dc72f'),'RecordedByUser','Recorded By User',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOrderShipmentEvents" AS
SELECT
    o.*,
    mjBizAppsOrdersOrderShipment_OrderShipmentID."TrackingNumber" AS "OrderShipment",
    mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID."Name" AS "ShipmentEventType",
    MJUser_RecordedByUserID."Name" AS "RecordedByUser"
FROM __mj_BizAppsOrders."OrderShipmentEvent" AS o
INNER JOIN __mj_BizAppsOrders."OrderShipment" AS mjBizAppsOrdersOrderShipment_OrderShipmentID ON o."OrderShipmentID" = mjBizAppsOrdersOrderShipment_OrderShipmentID."ID"
INNER JOIN __mj_BizAppsOrders."ShipmentEventType" AS mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID ON o."ShipmentEventTypeID" = mjBizAppsOrdersShipmentEventType_ShipmentEventTypeID."ID"
LEFT OUTER JOIN __mj."User" AS MJUser_RecordedByUserID ON o."RecordedByUserID" = MJUser_RecordedByUserID."ID";

INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
SELECT '8eb64802-0045-4bf6-8c01-e5e35db1d2b9','154DCE03-C019-43B0-B293-1E6D93E303A2',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'),'OrderShipmentID','Order Shipment ID','The shipment a ShipmentStatusChanged event is about. NULL for OrderConfirmed and GrantStatusChanged.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'40557c86-4cef-4635-8dd1-ece9b9da36c3','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW() WHERE NOT EXISTS (SELECT 1 FROM __mj."EntityField" WHERE "ID" = '8eb64802-0045-4bf6-8c01-e5e35db1d2b9' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'OrderShipmentID'));
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
SELECT '43caeb61-9fe5-455d-854d-680b4290bcef','154DCE03-C019-43B0-B293-1E6D93E303A2',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2'),'OrderShipment','Order Shipment',NULL,'nvarchar',120,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW() WHERE NOT EXISTS (SELECT 1 FROM __mj."EntityField" WHERE "ID" = '43caeb61-9fe5-455d-854d-680b4290bcef' OR ("EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'OrderShipment'));
DO $$
DECLARE v_ef_id UUID;
BEGIN
  SELECT "ID" INTO v_ef_id FROM __mj."EntityField" WHERE "EntityID" = '154DCE03-C019-43B0-B293-1E6D93E303A2' AND "Name" = 'EventType';
  IF v_ef_id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM __mj."EntityFieldValue" WHERE "EntityFieldID" = v_ef_id AND "Value" = 'ShipmentStatusChanged') THEN
    INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt")
    VALUES ('296d0888-ac0f-4aa4-87e1-9b6e47ceef91', v_ef_id, 3, 'ShipmentStatusChanged', 'ShipmentStatusChanged', NOW(), NOW());
  END IF;
END $$;
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwOutboundEvents';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwOutboundEvents" AS
SELECT
    o.*,
    mjBizAppsOrdersOrderHeader_OrderHeaderID."OrderNumber" AS "OrderHeader",
    mjBizAppsOrdersOrderShipment_OrderShipmentID."TrackingNumber" AS "OrderShipment"
FROM __mj_BizAppsOrders."OutboundEvent" AS o
LEFT OUTER JOIN __mj_BizAppsOrders."OrderHeader" AS mjBizAppsOrdersOrderHeader_OrderHeaderID ON o."OrderHeaderID" = mjBizAppsOrdersOrderHeader_OrderHeaderID."ID"
LEFT OUTER JOIN __mj_BizAppsOrders."OrderShipment" AS mjBizAppsOrdersOrderShipment_OrderShipmentID ON o."OrderShipmentID" = mjBizAppsOrdersOrderShipment_OrderShipmentID."ID"$vsql$;
  v_target_oid OID;
  v_dep RECORD;
  v_captured JSONB[] := ARRAY[]::JSONB[];
  v_n INTEGER;
BEGIN
  EXECUTE vsql;
EXCEPTION WHEN invalid_table_definition THEN
  SELECT c.oid INTO v_target_oid
  FROM pg_class c JOIN pg_namespace n ON c.relnamespace = n.oid
  WHERE n.nspname = v_target_schema AND c.relname = v_target_name AND c.relkind = 'v';
  IF v_target_oid IS NOT NULL THEN
    FOR v_dep IN
      WITH RECURSIVE deps AS (
        SELECT c.oid, c.relname AS name, n.nspname AS schema, 1 AS depth
        FROM pg_rewrite r
        JOIN pg_depend d ON d.objid = r.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE d.refobjid = v_target_oid AND d.deptype = 'n'
          AND c.oid <> v_target_oid AND c.relkind = 'v'
        UNION
        SELECT c.oid, c.relname, n.nspname, p.depth + 1
        FROM deps p
        JOIN pg_rewrite r ON TRUE
        JOIN pg_depend d ON d.objid = r.oid AND d.refobjid = p.oid
        JOIN pg_class c ON c.oid = r.ev_class
        JOIN pg_namespace n ON c.relnamespace = n.oid
        WHERE c.relkind = 'v' AND c.oid <> p.oid
      )
      SELECT oid, name, schema, MAX(depth) AS max_depth,
             pg_catalog.pg_get_viewdef(oid, true) AS viewdef
      FROM deps GROUP BY oid, name, schema
      ORDER BY MAX(depth) ASC
    LOOP
      v_captured := v_captured || jsonb_build_object(
        'schema', v_dep.schema, 'name', v_dep.name, 'def', v_dep.viewdef);
    END LOOP;
  END IF;
  EXECUTE format('DROP VIEW IF EXISTS %I.%I CASCADE', v_target_schema, v_target_name);
  EXECUTE vsql;
  IF v_captured IS NOT NULL AND array_length(v_captured, 1) > 0 THEN
    FOR v_n IN 1..array_length(v_captured, 1) LOOP
      BEGIN
        EXECUTE format('CREATE VIEW %I.%I AS %s',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', v_captured[v_n]->>'def');
      EXCEPTION WHEN others THEN
        RAISE WARNING 'Could not restore dependent view %.%: %',
          v_captured[v_n]->>'schema', v_captured[v_n]->>'name', SQLERRM;
      END;
    END LOOP;
  END IF;
END;
$do$;
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwOutboundEvents" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

-- =============================================================================
-- PostgreSQL Triggers & CRUD Functions (MJ 6.3 parity)
-- =============================================================================
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateShippingProvider_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateShippingProvider" ON __mj_BizAppsOrders."ShippingProvider";
CREATE TRIGGER "trgUpdateShippingProvider"
    BEFORE UPDATE ON __mj_BizAppsOrders."ShippingProvider"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateShippingProvider_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateShippingProviderAccount_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateShippingProviderAccount" ON __mj_BizAppsOrders."ShippingProviderAccount";
CREATE TRIGGER "trgUpdateShippingProviderAccount"
    BEFORE UPDATE ON __mj_BizAppsOrders."ShippingProviderAccount"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateShippingProviderAccount_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateOrderShipment_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateOrderShipment" ON __mj_BizAppsOrders."OrderShipment";
CREATE TRIGGER "trgUpdateOrderShipment"
    BEFORE UPDATE ON __mj_BizAppsOrders."OrderShipment"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateOrderShipment_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateOrderShipmentLine_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateOrderShipmentLine" ON __mj_BizAppsOrders."OrderShipmentLine";
CREATE TRIGGER "trgUpdateOrderShipmentLine"
    BEFORE UPDATE ON __mj_BizAppsOrders."OrderShipmentLine"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateOrderShipmentLine_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateShipmentEventType_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateShipmentEventType" ON __mj_BizAppsOrders."ShipmentEventType";
CREATE TRIGGER "trgUpdateShipmentEventType"
    BEFORE UPDATE ON __mj_BizAppsOrders."ShipmentEventType"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateShipmentEventType_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateOrderShipmentEvent_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateOrderShipmentEvent" ON __mj_BizAppsOrders."OrderShipmentEvent";
CREATE TRIGGER "trgUpdateOrderShipmentEvent"
    BEFORE UPDATE ON __mj_BizAppsOrders."OrderShipmentEvent"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateOrderShipmentEvent_func"();

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateShippingProvider'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateShippingProvider"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Code VARCHAR(40) DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_CredentialTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CredentialTypeID UUID DEFAULT NULL,
    IN p_IsAggregator_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsAggregator BOOLEAN DEFAULT NULL,
    IN p_SupportsLabels_Clear BOOLEAN DEFAULT FALSE,
    IN p_SupportsLabels BOOLEAN DEFAULT NULL,
    IN p_SupportsVoid_Clear BOOLEAN DEFAULT FALSE,
    IN p_SupportsVoid BOOLEAN DEFAULT NULL,
    IN p_SupportsWebhooks_Clear BOOLEAN DEFAULT FALSE,
    IN p_SupportsWebhooks BOOLEAN DEFAULT NULL,
    IN p_SupportsAddressValidation_Clear BOOLEAN DEFAULT FALSE,
    IN p_SupportsAddressValidation BOOLEAN DEFAULT NULL,
    IN p_TrackingUrlTemplate_Clear BOOLEAN DEFAULT FALSE,
    IN p_TrackingUrlTemplate VARCHAR(500) DEFAULT NULL,
    IN p_Sequence_Clear BOOLEAN DEFAULT FALSE,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_IsActive_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsActive BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwShippingProviders" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."ShippingProvider"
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
                p_ID,
                p_Code,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE p_Description END,
                CASE WHEN p_CredentialTypeID_Clear = TRUE THEN NULL ELSE p_CredentialTypeID END,
                CASE WHEN p_IsAggregator_Clear = TRUE THEN NULL ELSE COALESCE(p_IsAggregator, FALSE) END,
                CASE WHEN p_SupportsLabels_Clear = TRUE THEN NULL ELSE COALESCE(p_SupportsLabels, TRUE) END,
                CASE WHEN p_SupportsVoid_Clear = TRUE THEN NULL ELSE COALESCE(p_SupportsVoid, TRUE) END,
                CASE WHEN p_SupportsWebhooks_Clear = TRUE THEN NULL ELSE COALESCE(p_SupportsWebhooks, FALSE) END,
                CASE WHEN p_SupportsAddressValidation_Clear = TRUE THEN NULL ELSE COALESCE(p_SupportsAddressValidation, FALSE) END,
                CASE WHEN p_TrackingUrlTemplate_Clear = TRUE THEN NULL ELSE p_TrackingUrlTemplate END,
                CASE WHEN p_Sequence_Clear = TRUE THEN NULL ELSE COALESCE(p_Sequence, 0) END,
                CASE WHEN p_IsActive_Clear = TRUE THEN NULL ELSE COALESCE(p_IsActive, TRUE) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."ShippingProvider"
            (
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
                p_Code,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE p_Description END,
                CASE WHEN p_CredentialTypeID_Clear = TRUE THEN NULL ELSE p_CredentialTypeID END,
                CASE WHEN p_IsAggregator_Clear = TRUE THEN NULL ELSE COALESCE(p_IsAggregator, FALSE) END,
                CASE WHEN p_SupportsLabels_Clear = TRUE THEN NULL ELSE COALESCE(p_SupportsLabels, TRUE) END,
                CASE WHEN p_SupportsVoid_Clear = TRUE THEN NULL ELSE COALESCE(p_SupportsVoid, TRUE) END,
                CASE WHEN p_SupportsWebhooks_Clear = TRUE THEN NULL ELSE COALESCE(p_SupportsWebhooks, FALSE) END,
                CASE WHEN p_SupportsAddressValidation_Clear = TRUE THEN NULL ELSE COALESCE(p_SupportsAddressValidation, FALSE) END,
                CASE WHEN p_TrackingUrlTemplate_Clear = TRUE THEN NULL ELSE p_TrackingUrlTemplate END,
                CASE WHEN p_Sequence_Clear = TRUE THEN NULL ELSE COALESCE(p_Sequence, 0) END,
                CASE WHEN p_IsActive_Clear = TRUE THEN NULL ELSE COALESCE(p_IsActive, TRUE) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwShippingProviders" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateShippingProvider" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateShippingProvider'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateShippingProvider"(
    IN p_ID UUID,
    IN p_Code VARCHAR(40) DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_CredentialTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CredentialTypeID UUID DEFAULT NULL,
    IN p_IsAggregator BOOLEAN DEFAULT NULL,
    IN p_SupportsLabels BOOLEAN DEFAULT NULL,
    IN p_SupportsVoid BOOLEAN DEFAULT NULL,
    IN p_SupportsWebhooks BOOLEAN DEFAULT NULL,
    IN p_SupportsAddressValidation BOOLEAN DEFAULT NULL,
    IN p_TrackingUrlTemplate_Clear BOOLEAN DEFAULT FALSE,
    IN p_TrackingUrlTemplate VARCHAR(500) DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwShippingProviders" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."ShippingProvider"
    SET
        "Code" = COALESCE(p_Code, "Code"),
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "CredentialTypeID" = CASE WHEN p_CredentialTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_CredentialTypeID, "CredentialTypeID") END,
        "IsAggregator" = COALESCE(p_IsAggregator, "IsAggregator"),
        "SupportsLabels" = COALESCE(p_SupportsLabels, "SupportsLabels"),
        "SupportsVoid" = COALESCE(p_SupportsVoid, "SupportsVoid"),
        "SupportsWebhooks" = COALESCE(p_SupportsWebhooks, "SupportsWebhooks"),
        "SupportsAddressValidation" = COALESCE(p_SupportsAddressValidation, "SupportsAddressValidation"),
        "TrackingUrlTemplate" = CASE WHEN p_TrackingUrlTemplate_Clear = TRUE THEN NULL ELSE COALESCE(p_TrackingUrlTemplate, "TrackingUrlTemplate") END,
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "IsActive" = COALESCE(p_IsActive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwShippingProviders" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateShippingProvider" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteShippingProvider'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteShippingProvider"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."ShippingProvider" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteShippingProvider" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateShippingProviderAccount'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateShippingProviderAccount"(
    IN p_ID UUID DEFAULT NULL,
    IN p_ShippingProviderID UUID DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_Name VARCHAR(200) DEFAULT NULL,
    IN p_CredentialID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CredentialID UUID DEFAULT NULL,
    IN p_CarrierAccountNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierAccountNumber VARCHAR(50) DEFAULT NULL,
    IN p_IsLiveMode_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsLiveMode BOOLEAN DEFAULT NULL,
    IN p_Status_Clear BOOLEAN DEFAULT FALSE,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_Priority_Clear BOOLEAN DEFAULT FALSE,
    IN p_Priority INTEGER DEFAULT NULL,
    IN p_StartsAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_StartsAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndsAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndsAt TIMESTAMPTZ DEFAULT NULL,
    IN p_IsDefault_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsDefault BOOLEAN DEFAULT NULL,
    IN p_WeeklyLabelLimit_Clear BOOLEAN DEFAULT FALSE,
    IN p_WeeklyLabelLimit INTEGER DEFAULT NULL,
    IN p_ShipFromAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipFromAddressID UUID DEFAULT NULL,
    IN p_DefaultServiceLevel_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultServiceLevel VARCHAR(60) DEFAULT NULL,
    IN p_LabelFormat_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelFormat VARCHAR(10) DEFAULT NULL,
    IN p_ConfigJSON_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfigJSON TEXT DEFAULT NULL,
    IN p_Comments_Clear BOOLEAN DEFAULT FALSE,
    IN p_Comments TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwShippingProviderAccounts" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."ShippingProviderAccount"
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
                p_ID,
                p_ShippingProviderID,
                p_CompanyID,
                p_Name,
                CASE WHEN p_CredentialID_Clear = TRUE THEN NULL ELSE p_CredentialID END,
                CASE WHEN p_CarrierAccountNumber_Clear = TRUE THEN NULL ELSE p_CarrierAccountNumber END,
                CASE WHEN p_IsLiveMode_Clear = TRUE THEN NULL ELSE COALESCE(p_IsLiveMode, FALSE) END,
                CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE COALESCE(p_Status, 'Pending') END,
                CASE WHEN p_Priority_Clear = TRUE THEN NULL ELSE COALESCE(p_Priority, 100) END,
                CASE WHEN p_StartsAt_Clear = TRUE THEN NULL ELSE p_StartsAt END,
                CASE WHEN p_EndsAt_Clear = TRUE THEN NULL ELSE p_EndsAt END,
                CASE WHEN p_IsDefault_Clear = TRUE THEN NULL ELSE COALESCE(p_IsDefault, FALSE) END,
                CASE WHEN p_WeeklyLabelLimit_Clear = TRUE THEN NULL ELSE p_WeeklyLabelLimit END,
                CASE WHEN p_ShipFromAddressID_Clear = TRUE THEN NULL ELSE p_ShipFromAddressID END,
                CASE WHEN p_DefaultServiceLevel_Clear = TRUE THEN NULL ELSE p_DefaultServiceLevel END,
                CASE WHEN p_LabelFormat_Clear = TRUE THEN NULL ELSE COALESCE(p_LabelFormat, 'PDF') END,
                CASE WHEN p_ConfigJSON_Clear = TRUE THEN NULL ELSE p_ConfigJSON END,
                CASE WHEN p_Comments_Clear = TRUE THEN NULL ELSE p_Comments END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."ShippingProviderAccount"
            (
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
                p_ShippingProviderID,
                p_CompanyID,
                p_Name,
                CASE WHEN p_CredentialID_Clear = TRUE THEN NULL ELSE p_CredentialID END,
                CASE WHEN p_CarrierAccountNumber_Clear = TRUE THEN NULL ELSE p_CarrierAccountNumber END,
                CASE WHEN p_IsLiveMode_Clear = TRUE THEN NULL ELSE COALESCE(p_IsLiveMode, FALSE) END,
                CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE COALESCE(p_Status, 'Pending') END,
                CASE WHEN p_Priority_Clear = TRUE THEN NULL ELSE COALESCE(p_Priority, 100) END,
                CASE WHEN p_StartsAt_Clear = TRUE THEN NULL ELSE p_StartsAt END,
                CASE WHEN p_EndsAt_Clear = TRUE THEN NULL ELSE p_EndsAt END,
                CASE WHEN p_IsDefault_Clear = TRUE THEN NULL ELSE COALESCE(p_IsDefault, FALSE) END,
                CASE WHEN p_WeeklyLabelLimit_Clear = TRUE THEN NULL ELSE p_WeeklyLabelLimit END,
                CASE WHEN p_ShipFromAddressID_Clear = TRUE THEN NULL ELSE p_ShipFromAddressID END,
                CASE WHEN p_DefaultServiceLevel_Clear = TRUE THEN NULL ELSE p_DefaultServiceLevel END,
                CASE WHEN p_LabelFormat_Clear = TRUE THEN NULL ELSE COALESCE(p_LabelFormat, 'PDF') END,
                CASE WHEN p_ConfigJSON_Clear = TRUE THEN NULL ELSE p_ConfigJSON END,
                CASE WHEN p_Comments_Clear = TRUE THEN NULL ELSE p_Comments END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwShippingProviderAccounts" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateShippingProviderAccount" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateShippingProviderAccount'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateShippingProviderAccount"(
    IN p_ID UUID,
    IN p_ShippingProviderID UUID DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_Name VARCHAR(200) DEFAULT NULL,
    IN p_CredentialID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CredentialID UUID DEFAULT NULL,
    IN p_CarrierAccountNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierAccountNumber VARCHAR(50) DEFAULT NULL,
    IN p_IsLiveMode BOOLEAN DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_Priority INTEGER DEFAULT NULL,
    IN p_StartsAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_StartsAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndsAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndsAt TIMESTAMPTZ DEFAULT NULL,
    IN p_IsDefault BOOLEAN DEFAULT NULL,
    IN p_WeeklyLabelLimit_Clear BOOLEAN DEFAULT FALSE,
    IN p_WeeklyLabelLimit INTEGER DEFAULT NULL,
    IN p_ShipFromAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipFromAddressID UUID DEFAULT NULL,
    IN p_DefaultServiceLevel_Clear BOOLEAN DEFAULT FALSE,
    IN p_DefaultServiceLevel VARCHAR(60) DEFAULT NULL,
    IN p_LabelFormat VARCHAR(10) DEFAULT NULL,
    IN p_ConfigJSON_Clear BOOLEAN DEFAULT FALSE,
    IN p_ConfigJSON TEXT DEFAULT NULL,
    IN p_Comments_Clear BOOLEAN DEFAULT FALSE,
    IN p_Comments TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwShippingProviderAccounts" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."ShippingProviderAccount"
    SET
        "ShippingProviderID" = COALESCE(p_ShippingProviderID, "ShippingProviderID"),
        "CompanyID" = COALESCE(p_CompanyID, "CompanyID"),
        "Name" = COALESCE(p_Name, "Name"),
        "CredentialID" = CASE WHEN p_CredentialID_Clear = TRUE THEN NULL ELSE COALESCE(p_CredentialID, "CredentialID") END,
        "CarrierAccountNumber" = CASE WHEN p_CarrierAccountNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_CarrierAccountNumber, "CarrierAccountNumber") END,
        "IsLiveMode" = COALESCE(p_IsLiveMode, "IsLiveMode"),
        "Status" = COALESCE(p_Status, "Status"),
        "Priority" = COALESCE(p_Priority, "Priority"),
        "StartsAt" = CASE WHEN p_StartsAt_Clear = TRUE THEN NULL ELSE COALESCE(p_StartsAt, "StartsAt") END,
        "EndsAt" = CASE WHEN p_EndsAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EndsAt, "EndsAt") END,
        "IsDefault" = COALESCE(p_IsDefault, "IsDefault"),
        "WeeklyLabelLimit" = CASE WHEN p_WeeklyLabelLimit_Clear = TRUE THEN NULL ELSE COALESCE(p_WeeklyLabelLimit, "WeeklyLabelLimit") END,
        "ShipFromAddressID" = CASE WHEN p_ShipFromAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipFromAddressID, "ShipFromAddressID") END,
        "DefaultServiceLevel" = CASE WHEN p_DefaultServiceLevel_Clear = TRUE THEN NULL ELSE COALESCE(p_DefaultServiceLevel, "DefaultServiceLevel") END,
        "LabelFormat" = COALESCE(p_LabelFormat, "LabelFormat"),
        "ConfigJSON" = CASE WHEN p_ConfigJSON_Clear = TRUE THEN NULL ELSE COALESCE(p_ConfigJSON, "ConfigJSON") END,
        "Comments" = CASE WHEN p_Comments_Clear = TRUE THEN NULL ELSE COALESCE(p_Comments, "Comments") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwShippingProviderAccounts" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateShippingProviderAccount" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteShippingProviderAccount'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteShippingProviderAccount"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."ShippingProviderAccount" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteShippingProviderAccount" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateOrderShipment'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOrderShipment"(
    IN p_ID UUID DEFAULT NULL,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_ShippingProviderAccountID UUID DEFAULT NULL,
    IN p_CarrierCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierCode VARCHAR(40) DEFAULT NULL,
    IN p_PackageSequence INTEGER DEFAULT NULL,
    IN p_ServiceLevel_Clear BOOLEAN DEFAULT FALSE,
    IN p_ServiceLevel VARCHAR(60) DEFAULT NULL,
    IN p_Status_Clear BOOLEAN DEFAULT FALSE,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_IdempotencyKey VARCHAR(100) DEFAULT NULL,
    IN p_LabelAttempt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelAttempt INTEGER DEFAULT NULL,
    IN p_TrackingNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_TrackingNumber VARCHAR(60) DEFAULT NULL,
    IN p_MasterTrackingNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_MasterTrackingNumber VARCHAR(60) DEFAULT NULL,
    IN p_CarrierShipmentRef_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierShipmentRef VARCHAR(100) DEFAULT NULL,
    IN p_LabelFormat_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelFormat VARCHAR(10) DEFAULT NULL,
    IN p_LabelURL_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelURL VARCHAR(1000) DEFAULT NULL,
    IN p_LabelFileID_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelFileID UUID DEFAULT NULL,
    IN p_PackingSlipFileID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PackingSlipFileID UUID DEFAULT NULL,
    IN p_WeightValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_WeightValue NUMERIC(10,3) DEFAULT NULL,
    IN p_WeightUnit_Clear BOOLEAN DEFAULT FALSE,
    IN p_WeightUnit VARCHAR(4) DEFAULT NULL,
    IN p_DimensionsJSON_Clear BOOLEAN DEFAULT FALSE,
    IN p_DimensionsJSON TEXT DEFAULT NULL,
    IN p_CarrierChargeAmount_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierChargeAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_ShipToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_LabelCreatedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelCreatedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_CarrierAcceptedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierAcceptedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ShippedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShippedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EstimatedDeliveryAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_EstimatedDeliveryAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DeliveredAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_DeliveredAt TIMESTAMPTZ DEFAULT NULL,
    IN p_SignedBy_Clear BOOLEAN DEFAULT FALSE,
    IN p_SignedBy VARCHAR(200) DEFAULT NULL,
    IN p_CancelledAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelledAt TIMESTAMPTZ DEFAULT NULL,
    IN p_CancelReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelReason VARCHAR(500) DEFAULT NULL,
    IN p_Attempts_Clear BOOLEAN DEFAULT FALSE,
    IN p_Attempts INTEGER DEFAULT NULL,
    IN p_NextAttemptAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_NextAttemptAt TIMESTAMPTZ DEFAULT NULL,
    IN p_LeaseUntil_Clear BOOLEAN DEFAULT FALSE,
    IN p_LeaseUntil TIMESTAMPTZ DEFAULT NULL,
    IN p_LastAttemptAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastAttemptAt TIMESTAMPTZ DEFAULT NULL,
    IN p_LastErrorCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastErrorCode VARCHAR(60) DEFAULT NULL,
    IN p_LastError_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastError VARCHAR(2000) DEFAULT NULL,
    IN p_LastTrackedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastTrackedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderShipments" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."OrderShipment"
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
                p_ID,
                p_OrderHeaderID,
                p_ShippingProviderAccountID,
                CASE WHEN p_CarrierCode_Clear = TRUE THEN NULL ELSE p_CarrierCode END,
                p_PackageSequence,
                CASE WHEN p_ServiceLevel_Clear = TRUE THEN NULL ELSE p_ServiceLevel END,
                CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE COALESCE(p_Status, 'Pending') END,
                p_IdempotencyKey,
                CASE WHEN p_LabelAttempt_Clear = TRUE THEN NULL ELSE COALESCE(p_LabelAttempt, 0) END,
                CASE WHEN p_TrackingNumber_Clear = TRUE THEN NULL ELSE p_TrackingNumber END,
                CASE WHEN p_MasterTrackingNumber_Clear = TRUE THEN NULL ELSE p_MasterTrackingNumber END,
                CASE WHEN p_CarrierShipmentRef_Clear = TRUE THEN NULL ELSE p_CarrierShipmentRef END,
                CASE WHEN p_LabelFormat_Clear = TRUE THEN NULL ELSE p_LabelFormat END,
                CASE WHEN p_LabelURL_Clear = TRUE THEN NULL ELSE p_LabelURL END,
                CASE WHEN p_LabelFileID_Clear = TRUE THEN NULL ELSE p_LabelFileID END,
                CASE WHEN p_PackingSlipFileID_Clear = TRUE THEN NULL ELSE p_PackingSlipFileID END,
                CASE WHEN p_WeightValue_Clear = TRUE THEN NULL ELSE p_WeightValue END,
                CASE WHEN p_WeightUnit_Clear = TRUE THEN NULL ELSE p_WeightUnit END,
                CASE WHEN p_DimensionsJSON_Clear = TRUE THEN NULL ELSE p_DimensionsJSON END,
                CASE WHEN p_CarrierChargeAmount_Clear = TRUE THEN NULL ELSE p_CarrierChargeAmount END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE p_ShipToAddressID END,
                p_ShipToAddressSnapshot,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE p_ShipToPersonID END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE p_ShipToOrganizationID END,
                CASE WHEN p_LabelCreatedAt_Clear = TRUE THEN NULL ELSE p_LabelCreatedAt END,
                CASE WHEN p_CarrierAcceptedAt_Clear = TRUE THEN NULL ELSE p_CarrierAcceptedAt END,
                CASE WHEN p_ShippedAt_Clear = TRUE THEN NULL ELSE p_ShippedAt END,
                CASE WHEN p_EstimatedDeliveryAt_Clear = TRUE THEN NULL ELSE p_EstimatedDeliveryAt END,
                CASE WHEN p_DeliveredAt_Clear = TRUE THEN NULL ELSE p_DeliveredAt END,
                CASE WHEN p_SignedBy_Clear = TRUE THEN NULL ELSE p_SignedBy END,
                CASE WHEN p_CancelledAt_Clear = TRUE THEN NULL ELSE p_CancelledAt END,
                CASE WHEN p_CancelReason_Clear = TRUE THEN NULL ELSE p_CancelReason END,
                CASE WHEN p_Attempts_Clear = TRUE THEN NULL ELSE COALESCE(p_Attempts, 0) END,
                CASE WHEN p_NextAttemptAt_Clear = TRUE THEN NULL ELSE p_NextAttemptAt END,
                CASE WHEN p_LeaseUntil_Clear = TRUE THEN NULL ELSE p_LeaseUntil END,
                CASE WHEN p_LastAttemptAt_Clear = TRUE THEN NULL ELSE p_LastAttemptAt END,
                CASE WHEN p_LastErrorCode_Clear = TRUE THEN NULL ELSE p_LastErrorCode END,
                CASE WHEN p_LastError_Clear = TRUE THEN NULL ELSE p_LastError END,
                CASE WHEN p_LastTrackedAt_Clear = TRUE THEN NULL ELSE p_LastTrackedAt END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE p_Notes END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."OrderShipment"
            (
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
                p_OrderHeaderID,
                p_ShippingProviderAccountID,
                CASE WHEN p_CarrierCode_Clear = TRUE THEN NULL ELSE p_CarrierCode END,
                p_PackageSequence,
                CASE WHEN p_ServiceLevel_Clear = TRUE THEN NULL ELSE p_ServiceLevel END,
                CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE COALESCE(p_Status, 'Pending') END,
                p_IdempotencyKey,
                CASE WHEN p_LabelAttempt_Clear = TRUE THEN NULL ELSE COALESCE(p_LabelAttempt, 0) END,
                CASE WHEN p_TrackingNumber_Clear = TRUE THEN NULL ELSE p_TrackingNumber END,
                CASE WHEN p_MasterTrackingNumber_Clear = TRUE THEN NULL ELSE p_MasterTrackingNumber END,
                CASE WHEN p_CarrierShipmentRef_Clear = TRUE THEN NULL ELSE p_CarrierShipmentRef END,
                CASE WHEN p_LabelFormat_Clear = TRUE THEN NULL ELSE p_LabelFormat END,
                CASE WHEN p_LabelURL_Clear = TRUE THEN NULL ELSE p_LabelURL END,
                CASE WHEN p_LabelFileID_Clear = TRUE THEN NULL ELSE p_LabelFileID END,
                CASE WHEN p_PackingSlipFileID_Clear = TRUE THEN NULL ELSE p_PackingSlipFileID END,
                CASE WHEN p_WeightValue_Clear = TRUE THEN NULL ELSE p_WeightValue END,
                CASE WHEN p_WeightUnit_Clear = TRUE THEN NULL ELSE p_WeightUnit END,
                CASE WHEN p_DimensionsJSON_Clear = TRUE THEN NULL ELSE p_DimensionsJSON END,
                CASE WHEN p_CarrierChargeAmount_Clear = TRUE THEN NULL ELSE p_CarrierChargeAmount END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE p_ShipToAddressID END,
                p_ShipToAddressSnapshot,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE p_ShipToPersonID END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE p_ShipToOrganizationID END,
                CASE WHEN p_LabelCreatedAt_Clear = TRUE THEN NULL ELSE p_LabelCreatedAt END,
                CASE WHEN p_CarrierAcceptedAt_Clear = TRUE THEN NULL ELSE p_CarrierAcceptedAt END,
                CASE WHEN p_ShippedAt_Clear = TRUE THEN NULL ELSE p_ShippedAt END,
                CASE WHEN p_EstimatedDeliveryAt_Clear = TRUE THEN NULL ELSE p_EstimatedDeliveryAt END,
                CASE WHEN p_DeliveredAt_Clear = TRUE THEN NULL ELSE p_DeliveredAt END,
                CASE WHEN p_SignedBy_Clear = TRUE THEN NULL ELSE p_SignedBy END,
                CASE WHEN p_CancelledAt_Clear = TRUE THEN NULL ELSE p_CancelledAt END,
                CASE WHEN p_CancelReason_Clear = TRUE THEN NULL ELSE p_CancelReason END,
                CASE WHEN p_Attempts_Clear = TRUE THEN NULL ELSE COALESCE(p_Attempts, 0) END,
                CASE WHEN p_NextAttemptAt_Clear = TRUE THEN NULL ELSE p_NextAttemptAt END,
                CASE WHEN p_LeaseUntil_Clear = TRUE THEN NULL ELSE p_LeaseUntil END,
                CASE WHEN p_LastAttemptAt_Clear = TRUE THEN NULL ELSE p_LastAttemptAt END,
                CASE WHEN p_LastErrorCode_Clear = TRUE THEN NULL ELSE p_LastErrorCode END,
                CASE WHEN p_LastError_Clear = TRUE THEN NULL ELSE p_LastError END,
                CASE WHEN p_LastTrackedAt_Clear = TRUE THEN NULL ELSE p_LastTrackedAt END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE p_Notes END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderShipments" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderShipment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOrderShipment'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOrderShipment"(
    IN p_ID UUID,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_ShippingProviderAccountID UUID DEFAULT NULL,
    IN p_CarrierCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierCode VARCHAR(40) DEFAULT NULL,
    IN p_PackageSequence INTEGER DEFAULT NULL,
    IN p_ServiceLevel_Clear BOOLEAN DEFAULT FALSE,
    IN p_ServiceLevel VARCHAR(60) DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_IdempotencyKey VARCHAR(100) DEFAULT NULL,
    IN p_LabelAttempt INTEGER DEFAULT NULL,
    IN p_TrackingNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_TrackingNumber VARCHAR(60) DEFAULT NULL,
    IN p_MasterTrackingNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_MasterTrackingNumber VARCHAR(60) DEFAULT NULL,
    IN p_CarrierShipmentRef_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierShipmentRef VARCHAR(100) DEFAULT NULL,
    IN p_LabelFormat_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelFormat VARCHAR(10) DEFAULT NULL,
    IN p_LabelURL_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelURL VARCHAR(1000) DEFAULT NULL,
    IN p_LabelFileID_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelFileID UUID DEFAULT NULL,
    IN p_PackingSlipFileID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PackingSlipFileID UUID DEFAULT NULL,
    IN p_WeightValue_Clear BOOLEAN DEFAULT FALSE,
    IN p_WeightValue NUMERIC(10,3) DEFAULT NULL,
    IN p_WeightUnit_Clear BOOLEAN DEFAULT FALSE,
    IN p_WeightUnit VARCHAR(4) DEFAULT NULL,
    IN p_DimensionsJSON_Clear BOOLEAN DEFAULT FALSE,
    IN p_DimensionsJSON TEXT DEFAULT NULL,
    IN p_CarrierChargeAmount_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierChargeAmount NUMERIC(18,2) DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_ShipToAddressSnapshot TEXT DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_LabelCreatedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LabelCreatedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_CarrierAcceptedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierAcceptedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ShippedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShippedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EstimatedDeliveryAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_EstimatedDeliveryAt TIMESTAMPTZ DEFAULT NULL,
    IN p_DeliveredAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_DeliveredAt TIMESTAMPTZ DEFAULT NULL,
    IN p_SignedBy_Clear BOOLEAN DEFAULT FALSE,
    IN p_SignedBy VARCHAR(200) DEFAULT NULL,
    IN p_CancelledAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelledAt TIMESTAMPTZ DEFAULT NULL,
    IN p_CancelReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_CancelReason VARCHAR(500) DEFAULT NULL,
    IN p_Attempts INTEGER DEFAULT NULL,
    IN p_NextAttemptAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_NextAttemptAt TIMESTAMPTZ DEFAULT NULL,
    IN p_LeaseUntil_Clear BOOLEAN DEFAULT FALSE,
    IN p_LeaseUntil TIMESTAMPTZ DEFAULT NULL,
    IN p_LastAttemptAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastAttemptAt TIMESTAMPTZ DEFAULT NULL,
    IN p_LastErrorCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastErrorCode VARCHAR(60) DEFAULT NULL,
    IN p_LastError_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastError VARCHAR(2000) DEFAULT NULL,
    IN p_LastTrackedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastTrackedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderShipments" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."OrderShipment"
    SET
        "OrderHeaderID" = COALESCE(p_OrderHeaderID, "OrderHeaderID"),
        "ShippingProviderAccountID" = COALESCE(p_ShippingProviderAccountID, "ShippingProviderAccountID"),
        "CarrierCode" = CASE WHEN p_CarrierCode_Clear = TRUE THEN NULL ELSE COALESCE(p_CarrierCode, "CarrierCode") END,
        "PackageSequence" = COALESCE(p_PackageSequence, "PackageSequence"),
        "ServiceLevel" = CASE WHEN p_ServiceLevel_Clear = TRUE THEN NULL ELSE COALESCE(p_ServiceLevel, "ServiceLevel") END,
        "Status" = COALESCE(p_Status, "Status"),
        "IdempotencyKey" = COALESCE(p_IdempotencyKey, "IdempotencyKey"),
        "LabelAttempt" = COALESCE(p_LabelAttempt, "LabelAttempt"),
        "TrackingNumber" = CASE WHEN p_TrackingNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_TrackingNumber, "TrackingNumber") END,
        "MasterTrackingNumber" = CASE WHEN p_MasterTrackingNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_MasterTrackingNumber, "MasterTrackingNumber") END,
        "CarrierShipmentRef" = CASE WHEN p_CarrierShipmentRef_Clear = TRUE THEN NULL ELSE COALESCE(p_CarrierShipmentRef, "CarrierShipmentRef") END,
        "LabelFormat" = CASE WHEN p_LabelFormat_Clear = TRUE THEN NULL ELSE COALESCE(p_LabelFormat, "LabelFormat") END,
        "LabelURL" = CASE WHEN p_LabelURL_Clear = TRUE THEN NULL ELSE COALESCE(p_LabelURL, "LabelURL") END,
        "LabelFileID" = CASE WHEN p_LabelFileID_Clear = TRUE THEN NULL ELSE COALESCE(p_LabelFileID, "LabelFileID") END,
        "PackingSlipFileID" = CASE WHEN p_PackingSlipFileID_Clear = TRUE THEN NULL ELSE COALESCE(p_PackingSlipFileID, "PackingSlipFileID") END,
        "WeightValue" = CASE WHEN p_WeightValue_Clear = TRUE THEN NULL ELSE COALESCE(p_WeightValue, "WeightValue") END,
        "WeightUnit" = CASE WHEN p_WeightUnit_Clear = TRUE THEN NULL ELSE COALESCE(p_WeightUnit, "WeightUnit") END,
        "DimensionsJSON" = CASE WHEN p_DimensionsJSON_Clear = TRUE THEN NULL ELSE COALESCE(p_DimensionsJSON, "DimensionsJSON") END,
        "CarrierChargeAmount" = CASE WHEN p_CarrierChargeAmount_Clear = TRUE THEN NULL ELSE COALESCE(p_CarrierChargeAmount, "CarrierChargeAmount") END,
        "ShipToAddressID" = CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, "ShipToAddressID") END,
        "ShipToAddressSnapshot" = COALESCE(p_ShipToAddressSnapshot, "ShipToAddressSnapshot"),
        "ShipToPersonID" = CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, "ShipToPersonID") END,
        "ShipToOrganizationID" = CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, "ShipToOrganizationID") END,
        "LabelCreatedAt" = CASE WHEN p_LabelCreatedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LabelCreatedAt, "LabelCreatedAt") END,
        "CarrierAcceptedAt" = CASE WHEN p_CarrierAcceptedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CarrierAcceptedAt, "CarrierAcceptedAt") END,
        "ShippedAt" = CASE WHEN p_ShippedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ShippedAt, "ShippedAt") END,
        "EstimatedDeliveryAt" = CASE WHEN p_EstimatedDeliveryAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EstimatedDeliveryAt, "EstimatedDeliveryAt") END,
        "DeliveredAt" = CASE WHEN p_DeliveredAt_Clear = TRUE THEN NULL ELSE COALESCE(p_DeliveredAt, "DeliveredAt") END,
        "SignedBy" = CASE WHEN p_SignedBy_Clear = TRUE THEN NULL ELSE COALESCE(p_SignedBy, "SignedBy") END,
        "CancelledAt" = CASE WHEN p_CancelledAt_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelledAt, "CancelledAt") END,
        "CancelReason" = CASE WHEN p_CancelReason_Clear = TRUE THEN NULL ELSE COALESCE(p_CancelReason, "CancelReason") END,
        "Attempts" = COALESCE(p_Attempts, "Attempts"),
        "NextAttemptAt" = CASE WHEN p_NextAttemptAt_Clear = TRUE THEN NULL ELSE COALESCE(p_NextAttemptAt, "NextAttemptAt") END,
        "LeaseUntil" = CASE WHEN p_LeaseUntil_Clear = TRUE THEN NULL ELSE COALESCE(p_LeaseUntil, "LeaseUntil") END,
        "LastAttemptAt" = CASE WHEN p_LastAttemptAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LastAttemptAt, "LastAttemptAt") END,
        "LastErrorCode" = CASE WHEN p_LastErrorCode_Clear = TRUE THEN NULL ELSE COALESCE(p_LastErrorCode, "LastErrorCode") END,
        "LastError" = CASE WHEN p_LastError_Clear = TRUE THEN NULL ELSE COALESCE(p_LastError, "LastError") END,
        "LastTrackedAt" = CASE WHEN p_LastTrackedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LastTrackedAt, "LastTrackedAt") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderShipments" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderShipment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteOrderShipment'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteOrderShipment"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."OrderShipment" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderShipment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateOrderShipmentLine'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOrderShipmentLine"(
    IN p_ID UUID DEFAULT NULL,
    IN p_OrderShipmentID UUID DEFAULT NULL,
    IN p_OrderLineID UUID DEFAULT NULL,
    IN p_Quantity NUMERIC(18,4) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderShipmentLines" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."OrderShipmentLine"
            (
                "ID",
                "OrderShipmentID",
                "OrderLineID",
                "Quantity"
            )
        VALUES
            (
                p_ID,
                p_OrderShipmentID,
                p_OrderLineID,
                p_Quantity
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."OrderShipmentLine"
            (
                "OrderShipmentID",
                "OrderLineID",
                "Quantity"
            )
        VALUES
            (
                p_OrderShipmentID,
                p_OrderLineID,
                p_Quantity
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderShipmentLines" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderShipmentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOrderShipmentLine'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOrderShipmentLine"(
    IN p_ID UUID,
    IN p_OrderShipmentID UUID DEFAULT NULL,
    IN p_OrderLineID UUID DEFAULT NULL,
    IN p_Quantity NUMERIC(18,4) DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderShipmentLines" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."OrderShipmentLine"
    SET
        "OrderShipmentID" = COALESCE(p_OrderShipmentID, "OrderShipmentID"),
        "OrderLineID" = COALESCE(p_OrderLineID, "OrderLineID"),
        "Quantity" = COALESCE(p_Quantity, "Quantity"),
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderShipmentLines" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderShipmentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteOrderShipmentLine'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteOrderShipmentLine"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."OrderShipmentLine" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderShipmentLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateShipmentEventType'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateShipmentEventType"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Code VARCHAR(40) DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_ResultingStatus VARCHAR(20) DEFAULT NULL,
    IN p_IsCarrierPossession_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsCarrierPossession BOOLEAN DEFAULT NULL,
    IN p_IsTerminal_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsTerminal BOOLEAN DEFAULT NULL,
    IN p_IsException_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsException BOOLEAN DEFAULT NULL,
    IN p_RaisesOutboundEvent_Clear BOOLEAN DEFAULT FALSE,
    IN p_RaisesOutboundEvent BOOLEAN DEFAULT NULL,
    IN p_IsActive_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsActive BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwShipmentEventTypes" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."ShipmentEventType"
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
                p_ID,
                p_Code,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE p_Description END,
                p_Sequence,
                p_ResultingStatus,
                CASE WHEN p_IsCarrierPossession_Clear = TRUE THEN NULL ELSE COALESCE(p_IsCarrierPossession, FALSE) END,
                CASE WHEN p_IsTerminal_Clear = TRUE THEN NULL ELSE COALESCE(p_IsTerminal, FALSE) END,
                CASE WHEN p_IsException_Clear = TRUE THEN NULL ELSE COALESCE(p_IsException, FALSE) END,
                CASE WHEN p_RaisesOutboundEvent_Clear = TRUE THEN NULL ELSE COALESCE(p_RaisesOutboundEvent, TRUE) END,
                CASE WHEN p_IsActive_Clear = TRUE THEN NULL ELSE COALESCE(p_IsActive, TRUE) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."ShipmentEventType"
            (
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
                p_Code,
                p_Name,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE p_Description END,
                p_Sequence,
                p_ResultingStatus,
                CASE WHEN p_IsCarrierPossession_Clear = TRUE THEN NULL ELSE COALESCE(p_IsCarrierPossession, FALSE) END,
                CASE WHEN p_IsTerminal_Clear = TRUE THEN NULL ELSE COALESCE(p_IsTerminal, FALSE) END,
                CASE WHEN p_IsException_Clear = TRUE THEN NULL ELSE COALESCE(p_IsException, FALSE) END,
                CASE WHEN p_RaisesOutboundEvent_Clear = TRUE THEN NULL ELSE COALESCE(p_RaisesOutboundEvent, TRUE) END,
                CASE WHEN p_IsActive_Clear = TRUE THEN NULL ELSE COALESCE(p_IsActive, TRUE) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwShipmentEventTypes" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateShipmentEventType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateShipmentEventType'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateShipmentEventType"(
    IN p_ID UUID,
    IN p_Code VARCHAR(40) DEFAULT NULL,
    IN p_Name VARCHAR(100) DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_Sequence INTEGER DEFAULT NULL,
    IN p_ResultingStatus VARCHAR(20) DEFAULT NULL,
    IN p_IsCarrierPossession BOOLEAN DEFAULT NULL,
    IN p_IsTerminal BOOLEAN DEFAULT NULL,
    IN p_IsException BOOLEAN DEFAULT NULL,
    IN p_RaisesOutboundEvent BOOLEAN DEFAULT NULL,
    IN p_IsActive BOOLEAN DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwShipmentEventTypes" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."ShipmentEventType"
    SET
        "Code" = COALESCE(p_Code, "Code"),
        "Name" = COALESCE(p_Name, "Name"),
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "Sequence" = COALESCE(p_Sequence, "Sequence"),
        "ResultingStatus" = COALESCE(p_ResultingStatus, "ResultingStatus"),
        "IsCarrierPossession" = COALESCE(p_IsCarrierPossession, "IsCarrierPossession"),
        "IsTerminal" = COALESCE(p_IsTerminal, "IsTerminal"),
        "IsException" = COALESCE(p_IsException, "IsException"),
        "RaisesOutboundEvent" = COALESCE(p_RaisesOutboundEvent, "RaisesOutboundEvent"),
        "IsActive" = COALESCE(p_IsActive, "IsActive"),
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwShipmentEventTypes" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateShipmentEventType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteShipmentEventType'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteShipmentEventType"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."ShipmentEventType" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteShipmentEventType" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateOrderShipmentEvent'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOrderShipmentEvent"(
    IN p_ID UUID DEFAULT NULL,
    IN p_OrderShipmentID UUID DEFAULT NULL,
    IN p_ShipmentEventTypeID UUID DEFAULT NULL,
    IN p_EventAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ReceivedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ReceivedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Source VARCHAR(20) DEFAULT NULL,
    IN p_CarrierEventKey VARCHAR(200) DEFAULT NULL,
    IN p_CarrierEventCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierEventCode VARCHAR(60) DEFAULT NULL,
    IN p_CarrierDescription_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierDescription VARCHAR(500) DEFAULT NULL,
    IN p_LocationCity_Clear BOOLEAN DEFAULT FALSE,
    IN p_LocationCity VARCHAR(100) DEFAULT NULL,
    IN p_LocationStateProvince_Clear BOOLEAN DEFAULT FALSE,
    IN p_LocationStateProvince VARCHAR(100) DEFAULT NULL,
    IN p_LocationPostalCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_LocationPostalCode VARCHAR(20) DEFAULT NULL,
    IN p_LocationCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_LocationCountry VARCHAR(2) DEFAULT NULL,
    IN p_SignedBy_Clear BOOLEAN DEFAULT FALSE,
    IN p_SignedBy VARCHAR(200) DEFAULT NULL,
    IN p_RawPayloadJSON_Clear BOOLEAN DEFAULT FALSE,
    IN p_RawPayloadJSON TEXT DEFAULT NULL,
    IN p_RecordedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_RecordedByUserID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderShipmentEvents" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."OrderShipmentEvent"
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
                p_ID,
                p_OrderShipmentID,
                p_ShipmentEventTypeID,
                p_EventAt,
                CASE WHEN p_ReceivedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ReceivedAt, (sysdatetimeoffset())) END,
                p_Source,
                p_CarrierEventKey,
                CASE WHEN p_CarrierEventCode_Clear = TRUE THEN NULL ELSE p_CarrierEventCode END,
                CASE WHEN p_CarrierDescription_Clear = TRUE THEN NULL ELSE p_CarrierDescription END,
                CASE WHEN p_LocationCity_Clear = TRUE THEN NULL ELSE p_LocationCity END,
                CASE WHEN p_LocationStateProvince_Clear = TRUE THEN NULL ELSE p_LocationStateProvince END,
                CASE WHEN p_LocationPostalCode_Clear = TRUE THEN NULL ELSE p_LocationPostalCode END,
                CASE WHEN p_LocationCountry_Clear = TRUE THEN NULL ELSE p_LocationCountry END,
                CASE WHEN p_SignedBy_Clear = TRUE THEN NULL ELSE p_SignedBy END,
                CASE WHEN p_RawPayloadJSON_Clear = TRUE THEN NULL ELSE p_RawPayloadJSON END,
                CASE WHEN p_RecordedByUserID_Clear = TRUE THEN NULL ELSE p_RecordedByUserID END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."OrderShipmentEvent"
            (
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
                p_OrderShipmentID,
                p_ShipmentEventTypeID,
                p_EventAt,
                CASE WHEN p_ReceivedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ReceivedAt, (sysdatetimeoffset())) END,
                p_Source,
                p_CarrierEventKey,
                CASE WHEN p_CarrierEventCode_Clear = TRUE THEN NULL ELSE p_CarrierEventCode END,
                CASE WHEN p_CarrierDescription_Clear = TRUE THEN NULL ELSE p_CarrierDescription END,
                CASE WHEN p_LocationCity_Clear = TRUE THEN NULL ELSE p_LocationCity END,
                CASE WHEN p_LocationStateProvince_Clear = TRUE THEN NULL ELSE p_LocationStateProvince END,
                CASE WHEN p_LocationPostalCode_Clear = TRUE THEN NULL ELSE p_LocationPostalCode END,
                CASE WHEN p_LocationCountry_Clear = TRUE THEN NULL ELSE p_LocationCountry END,
                CASE WHEN p_SignedBy_Clear = TRUE THEN NULL ELSE p_SignedBy END,
                CASE WHEN p_RawPayloadJSON_Clear = TRUE THEN NULL ELSE p_RawPayloadJSON END,
                CASE WHEN p_RecordedByUserID_Clear = TRUE THEN NULL ELSE p_RecordedByUserID END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderShipmentEvents" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOrderShipmentEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOrderShipmentEvent'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOrderShipmentEvent"(
    IN p_ID UUID,
    IN p_OrderShipmentID UUID DEFAULT NULL,
    IN p_ShipmentEventTypeID UUID DEFAULT NULL,
    IN p_EventAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ReceivedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Source VARCHAR(20) DEFAULT NULL,
    IN p_CarrierEventKey VARCHAR(200) DEFAULT NULL,
    IN p_CarrierEventCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierEventCode VARCHAR(60) DEFAULT NULL,
    IN p_CarrierDescription_Clear BOOLEAN DEFAULT FALSE,
    IN p_CarrierDescription VARCHAR(500) DEFAULT NULL,
    IN p_LocationCity_Clear BOOLEAN DEFAULT FALSE,
    IN p_LocationCity VARCHAR(100) DEFAULT NULL,
    IN p_LocationStateProvince_Clear BOOLEAN DEFAULT FALSE,
    IN p_LocationStateProvince VARCHAR(100) DEFAULT NULL,
    IN p_LocationPostalCode_Clear BOOLEAN DEFAULT FALSE,
    IN p_LocationPostalCode VARCHAR(20) DEFAULT NULL,
    IN p_LocationCountry_Clear BOOLEAN DEFAULT FALSE,
    IN p_LocationCountry VARCHAR(2) DEFAULT NULL,
    IN p_SignedBy_Clear BOOLEAN DEFAULT FALSE,
    IN p_SignedBy VARCHAR(200) DEFAULT NULL,
    IN p_RawPayloadJSON_Clear BOOLEAN DEFAULT FALSE,
    IN p_RawPayloadJSON TEXT DEFAULT NULL,
    IN p_RecordedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_RecordedByUserID UUID DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOrderShipmentEvents" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."OrderShipmentEvent"
    SET
        "OrderShipmentID" = COALESCE(p_OrderShipmentID, "OrderShipmentID"),
        "ShipmentEventTypeID" = COALESCE(p_ShipmentEventTypeID, "ShipmentEventTypeID"),
        "EventAt" = COALESCE(p_EventAt, "EventAt"),
        "ReceivedAt" = COALESCE(p_ReceivedAt, "ReceivedAt"),
        "Source" = COALESCE(p_Source, "Source"),
        "CarrierEventKey" = COALESCE(p_CarrierEventKey, "CarrierEventKey"),
        "CarrierEventCode" = CASE WHEN p_CarrierEventCode_Clear = TRUE THEN NULL ELSE COALESCE(p_CarrierEventCode, "CarrierEventCode") END,
        "CarrierDescription" = CASE WHEN p_CarrierDescription_Clear = TRUE THEN NULL ELSE COALESCE(p_CarrierDescription, "CarrierDescription") END,
        "LocationCity" = CASE WHEN p_LocationCity_Clear = TRUE THEN NULL ELSE COALESCE(p_LocationCity, "LocationCity") END,
        "LocationStateProvince" = CASE WHEN p_LocationStateProvince_Clear = TRUE THEN NULL ELSE COALESCE(p_LocationStateProvince, "LocationStateProvince") END,
        "LocationPostalCode" = CASE WHEN p_LocationPostalCode_Clear = TRUE THEN NULL ELSE COALESCE(p_LocationPostalCode, "LocationPostalCode") END,
        "LocationCountry" = CASE WHEN p_LocationCountry_Clear = TRUE THEN NULL ELSE COALESCE(p_LocationCountry, "LocationCountry") END,
        "SignedBy" = CASE WHEN p_SignedBy_Clear = TRUE THEN NULL ELSE COALESCE(p_SignedBy, "SignedBy") END,
        "RawPayloadJSON" = CASE WHEN p_RawPayloadJSON_Clear = TRUE THEN NULL ELSE COALESCE(p_RawPayloadJSON, "RawPayloadJSON") END,
        "RecordedByUserID" = CASE WHEN p_RecordedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_RecordedByUserID, "RecordedByUserID") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOrderShipmentEvents" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOrderShipmentEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteOrderShipmentEvent'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteOrderShipmentEvent"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."OrderShipmentEvent" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteOrderShipmentEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateOutboundEvent'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateOutboundEvent"(
    IN p_ID UUID DEFAULT NULL,
    IN p_EventType VARCHAR(40) DEFAULT NULL,
    IN p_OrderHeaderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_EntitlementGrantID_Clear BOOLEAN DEFAULT FALSE,
    IN p_EntitlementGrantID UUID DEFAULT NULL,
    IN p_OrderShipmentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrderShipmentID UUID DEFAULT NULL,
    IN p_PayloadJSON TEXT DEFAULT NULL,
    IN p_OccurredAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_OccurredAt TIMESTAMPTZ DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOutboundEvents" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."OutboundEvent"
            (
                "ID",
                "EventType",
                "OrderHeaderID",
                "EntitlementGrantID",
                "OrderShipmentID",
                "PayloadJSON",
                "OccurredAt"
            )
        VALUES
            (
                p_ID,
                p_EventType,
                CASE WHEN p_OrderHeaderID_Clear = TRUE THEN NULL ELSE p_OrderHeaderID END,
                CASE WHEN p_EntitlementGrantID_Clear = TRUE THEN NULL ELSE p_EntitlementGrantID END,
                CASE WHEN p_OrderShipmentID_Clear = TRUE THEN NULL ELSE p_OrderShipmentID END,
                p_PayloadJSON,
                CASE WHEN p_OccurredAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OccurredAt, NOW()) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."OutboundEvent"
            (
                "EventType",
                "OrderHeaderID",
                "EntitlementGrantID",
                "OrderShipmentID",
                "PayloadJSON",
                "OccurredAt"
            )
        VALUES
            (
                p_EventType,
                CASE WHEN p_OrderHeaderID_Clear = TRUE THEN NULL ELSE p_OrderHeaderID END,
                CASE WHEN p_EntitlementGrantID_Clear = TRUE THEN NULL ELSE p_EntitlementGrantID END,
                CASE WHEN p_OrderShipmentID_Clear = TRUE THEN NULL ELSE p_OrderShipmentID END,
                p_PayloadJSON,
                CASE WHEN p_OccurredAt_Clear = TRUE THEN NULL ELSE COALESCE(p_OccurredAt, NOW()) END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOutboundEvents" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateOutboundEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateOutboundEvent'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateOutboundEvent"(
    IN p_ID UUID,
    IN p_EventType VARCHAR(40) DEFAULT NULL,
    IN p_OrderHeaderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_EntitlementGrantID_Clear BOOLEAN DEFAULT FALSE,
    IN p_EntitlementGrantID UUID DEFAULT NULL,
    IN p_OrderShipmentID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrderShipmentID UUID DEFAULT NULL,
    IN p_PayloadJSON TEXT DEFAULT NULL,
    IN p_OccurredAt TIMESTAMPTZ DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwOutboundEvents" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."OutboundEvent"
    SET
        "EventType" = COALESCE(p_EventType, "EventType"),
        "OrderHeaderID" = CASE WHEN p_OrderHeaderID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrderHeaderID, "OrderHeaderID") END,
        "EntitlementGrantID" = CASE WHEN p_EntitlementGrantID_Clear = TRUE THEN NULL ELSE COALESCE(p_EntitlementGrantID, "EntitlementGrantID") END,
        "OrderShipmentID" = CASE WHEN p_OrderShipmentID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrderShipmentID, "OrderShipmentID") END,
        "PayloadJSON" = COALESCE(p_PayloadJSON, "PayloadJSON"),
        "OccurredAt" = COALESCE(p_OccurredAt, "OccurredAt"),
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwOutboundEvents" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateOutboundEvent" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
