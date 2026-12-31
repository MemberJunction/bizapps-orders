-- =============================================================================
-- PostgreSQL counterpart of V202612311400__v7.3.x__Standing_Orders.sql
-- =============================================================================

ALTER TABLE __mj_BizAppsOrders."Product"
    ADD COLUMN "EditionNumber" INTEGER NULL CONSTRAINT "CK_Product_EditionNumber" CHECK ("EditionNumber" IS NULL OR "EditionNumber" > 0);
CREATE INDEX IF NOT EXISTS "IX_Product_SuccessorProductID" ON __mj_BizAppsOrders."Product"("SuccessorProductID") WHERE "SuccessorProductID" IS NOT NULL;

CREATE TABLE __mj_BizAppsOrders."StandingOrder" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "StandingOrderNumber" VARCHAR(40) NOT NULL,
    "CompanyID" UUID NOT NULL,
    "BillToPersonID" UUID NULL,
    "BillToOrganizationID" UUID NULL,
    "ShipToPersonID" UUID NULL,
    "ShipToOrganizationID" UUID NULL,
    "ShipToAddressID" UUID NULL,
    "BillToAddressID" UUID NULL,
    "IsFreeOrder" BOOLEAN NOT NULL DEFAULT FALSE,
    "FreeOrderReason" VARCHAR(500) NULL,
    "CustomerPaymentMethodID" UUID NULL,
    "PaymentTermsTypeID" UUID NULL,
    "MaxEditions" INTEGER NULL,
    "StartDate" DATE NOT NULL,
    "EndDate" DATE NULL,
    "Status" VARCHAR(20) NOT NULL DEFAULT 'Active',
    "PauseReason" VARCHAR(500) NULL,
    "PauseSource" VARCHAR(20) NULL,
    "PausedAt" TIMESTAMPTZ NULL,
    "PausedByUserID" UUID NULL,
    "EndedAt" TIMESTAMPTZ NULL,
    "EndReason" VARCHAR(500) NULL,
    "OwnerUserID" UUID NULL,
    "SalesRepUserID" UUID NULL,
    "LastRunAt" TIMESTAMPTZ NULL,
    "Notes" TEXT NULL,
    CONSTRAINT "PK_StandingOrder" PRIMARY KEY ("ID"),
    CONSTRAINT "UQ_StandingOrder_Number" UNIQUE ("StandingOrderNumber"),
    CONSTRAINT "FK_StandingOrder_Company" FOREIGN KEY ("CompanyID") REFERENCES __mj."Company"("ID"),
    CONSTRAINT "FK_StandingOrder_BillToPerson" FOREIGN KEY ("BillToPersonID") REFERENCES __mj_BizAppsCommon."Person"("ID"),
    CONSTRAINT "FK_StandingOrder_BillToOrg" FOREIGN KEY ("BillToOrganizationID") REFERENCES __mj_BizAppsCommon."Organization"("ID"),
    CONSTRAINT "FK_StandingOrder_ShipToPerson" FOREIGN KEY ("ShipToPersonID") REFERENCES __mj_BizAppsCommon."Person"("ID"),
    CONSTRAINT "FK_StandingOrder_ShipToOrg" FOREIGN KEY ("ShipToOrganizationID") REFERENCES __mj_BizAppsCommon."Organization"("ID"),
    CONSTRAINT "FK_StandingOrder_ShipToAddress" FOREIGN KEY ("ShipToAddressID") REFERENCES __mj_BizAppsCommon."Address"("ID"),
    CONSTRAINT "FK_StandingOrder_BillToAddress" FOREIGN KEY ("BillToAddressID") REFERENCES __mj_BizAppsCommon."Address"("ID"),
    CONSTRAINT "FK_StandingOrder_CPM" FOREIGN KEY ("CustomerPaymentMethodID") REFERENCES __mj_BizAppsOrders."CustomerPaymentMethod"("ID"),
    CONSTRAINT "FK_StandingOrder_PaymentTerms" FOREIGN KEY ("PaymentTermsTypeID") REFERENCES __mj_BizAppsOrders."PaymentTermsType"("ID"),
    CONSTRAINT "FK_StandingOrder_PausedBy" FOREIGN KEY ("PausedByUserID") REFERENCES __mj."User"("ID"),
    CONSTRAINT "FK_StandingOrder_Owner" FOREIGN KEY ("OwnerUserID") REFERENCES __mj."User"("ID"),
    CONSTRAINT "FK_StandingOrder_SalesRep" FOREIGN KEY ("SalesRepUserID") REFERENCES __mj."User"("ID"),
    CONSTRAINT "CK_StandingOrder_Status" CHECK ("Status" IN ('Active', 'Paused', 'Ended')),
    CONSTRAINT "CK_StandingOrder_BillTo" CHECK ("BillToPersonID" IS NOT NULL OR "BillToOrganizationID" IS NOT NULL),
    CONSTRAINT "CK_StandingOrder_Dates" CHECK ("EndDate" IS NULL OR "EndDate" >= "StartDate"),
    CONSTRAINT "CK_StandingOrder_MaxEditions" CHECK ("MaxEditions" IS NULL OR "MaxEditions" > 0),
    CONSTRAINT "CK_StandingOrder_PaymentMode" CHECK (("IsFreeOrder" = TRUE AND "FreeOrderReason" IS NOT NULL AND "CustomerPaymentMethodID" IS NULL AND "PaymentTermsTypeID" IS NULL) OR ("IsFreeOrder" = FALSE AND "CustomerPaymentMethodID" IS NOT NULL AND "PaymentTermsTypeID" IS NULL) OR ("IsFreeOrder" = FALSE AND "CustomerPaymentMethodID" IS NULL AND "PaymentTermsTypeID" IS NOT NULL)),
    CONSTRAINT "CK_StandingOrder_Paused" CHECK ("Status" <> 'Paused' OR ("PauseReason" IS NOT NULL AND "PausedAt" IS NOT NULL)),
    CONSTRAINT "CK_StandingOrder_PauseSource" CHECK ("PauseSource" IS NULL OR "PauseSource" IN ('Manual', 'CRMSignal', 'PaymentFailure', 'Customer'))
);

CREATE INDEX IF NOT EXISTS "IX_StandingOrder_Status" ON __mj_BizAppsOrders."StandingOrder"("Status") INCLUDE ("StartDate", "EndDate");
CREATE INDEX IF NOT EXISTS "IX_StandingOrder_BillToOrg" ON __mj_BizAppsOrders."StandingOrder"("BillToOrganizationID");
CREATE INDEX IF NOT EXISTS "IX_StandingOrder_BillToPerson" ON __mj_BizAppsOrders."StandingOrder"("BillToPersonID");
CREATE INDEX IF NOT EXISTS "IX_StandingOrder_CPM" ON __mj_BizAppsOrders."StandingOrder"("CustomerPaymentMethodID");
ALTER TABLE __mj_BizAppsOrders."StandingOrder" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."StandingOrder" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE __mj_BizAppsOrders."StandingOrderLine" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "StandingOrderID" UUID NOT NULL,
    "LineNumber" INTEGER NOT NULL,
    "TrackedProductID" UUID NOT NULL,
    "IncludeCurrentEdition" BOOLEAN NOT NULL DEFAULT FALSE,
    "Quantity" NUMERIC(18,4) NOT NULL,
    "MinQuantity" NUMERIC(18,4) NULL,
    "MaxQuantity" NUMERIC(18,4) NULL,
    "MaxUnitPrice" NUMERIC(19,4) NULL,
    "Status" VARCHAR(20) NULL,
    "PauseReason" VARCHAR(500) NULL,
    "PauseSource" VARCHAR(20) NULL,
    "PausedAt" TIMESTAMPTZ NULL,
    "PausedByUserID" UUID NULL,
    "StartDate" DATE NULL,
    "EndDate" DATE NULL,
    "MaxEditions" INTEGER NULL,
    "Notes" TEXT NULL,
    CONSTRAINT "PK_StandingOrderLine" PRIMARY KEY ("ID"),
    CONSTRAINT "FK_StandingOrderLine_StandingOrder" FOREIGN KEY ("StandingOrderID") REFERENCES __mj_BizAppsOrders."StandingOrder"("ID"),
    CONSTRAINT "FK_StandingOrderLine_Product" FOREIGN KEY ("TrackedProductID") REFERENCES __mj_BizAppsOrders."Product"("ID"),
    CONSTRAINT "FK_SOL_PausedBy" FOREIGN KEY ("PausedByUserID") REFERENCES __mj."User"("ID"),
    CONSTRAINT "UQ_StandingOrderLine_Order_LineNumber" UNIQUE ("StandingOrderID", "LineNumber"),
    CONSTRAINT "CK_StandingOrderLine_Quantity" CHECK ("Quantity" > 0),
    CONSTRAINT "CK_StandingOrderLine_Bounds" CHECK (("MinQuantity" IS NULL OR ("MinQuantity" > 0 AND "MinQuantity" <= "Quantity")) AND ("MaxQuantity" IS NULL OR "MaxQuantity" >= "Quantity")),
    CONSTRAINT "CK_StandingOrderLine_MaxPrice" CHECK ("MaxUnitPrice" IS NULL OR "MaxUnitPrice" >= 0),
    CONSTRAINT "CK_SOL_Status" CHECK ("Status" IS NULL OR "Status" IN ('Active', 'Paused', 'Ended')),
    CONSTRAINT "CK_SOL_Paused" CHECK ("Status" IS NULL OR "Status" <> 'Paused' OR ("PauseReason" IS NOT NULL AND "PausedAt" IS NOT NULL)),
    CONSTRAINT "CK_SOL_PauseSource" CHECK ("PauseSource" IS NULL OR "PauseSource" IN ('Manual', 'CRMSignal', 'PaymentFailure', 'Customer')),
    CONSTRAINT "CK_SOL_Dates" CHECK ("EndDate" IS NULL OR "StartDate" IS NULL OR "EndDate" >= "StartDate"),
    CONSTRAINT "CK_SOL_MaxEditions" CHECK ("MaxEditions" IS NULL OR "MaxEditions" > 0)
);

CREATE INDEX IF NOT EXISTS "IX_StandingOrderLine_TrackedProductID" ON __mj_BizAppsOrders."StandingOrderLine"("TrackedProductID");
ALTER TABLE __mj_BizAppsOrders."StandingOrderLine" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."StandingOrderLine" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();

CREATE TABLE __mj_BizAppsOrders."StandingOrderFulfillment" (
    "ID" UUID NOT NULL DEFAULT gen_random_uuid(),
    "StandingOrderLineID" UUID NOT NULL,
    "FulfilledProductID" UUID NOT NULL,
    "EditionNumber" INTEGER NULL,
    "Status" VARCHAR(20) NOT NULL,
    "HoldReason" VARCHAR(30) NULL,
    "SkipReason" VARCHAR(30) NULL,
    "OrderHeaderID" UUID NULL,
    "OrderLineID" UUID NULL,
    "Quantity" NUMERIC(18,4) NOT NULL,
    "UnitPrice" NUMERIC(19,4) NULL,
    "RunAsOfDate" DATE NOT NULL,
    "ProcessedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    "ResolvedAt" TIMESTAMPTZ NULL,
    "ResolvedByUserID" UUID NULL,
    "Notes" TEXT NULL,
    CONSTRAINT "PK_StandingOrderFulfillment" PRIMARY KEY ("ID"),
    CONSTRAINT "FK_SOF_StandingOrderLine" FOREIGN KEY ("StandingOrderLineID") REFERENCES __mj_BizAppsOrders."StandingOrderLine"("ID"),
    CONSTRAINT "FK_SOF_Product" FOREIGN KEY ("FulfilledProductID") REFERENCES __mj_BizAppsOrders."Product"("ID"),
    CONSTRAINT "FK_SOF_OrderHeader" FOREIGN KEY ("OrderHeaderID") REFERENCES __mj_BizAppsOrders."OrderHeader"("ID"),
    CONSTRAINT "FK_SOF_OrderLine" FOREIGN KEY ("OrderLineID") REFERENCES __mj_BizAppsOrders."OrderLine"("ID"),
    CONSTRAINT "FK_SOF_ResolvedBy" FOREIGN KEY ("ResolvedByUserID") REFERENCES __mj."User"("ID"),
    CONSTRAINT "UQ_StandingOrderFulfillment_Line_Product" UNIQUE ("StandingOrderLineID", "FulfilledProductID"),
    CONSTRAINT "CK_SOF_Status" CHECK ("Status" IN ('Ordered', 'Held', 'Skipped', 'Cancelled')),
    CONSTRAINT "CK_SOF_Ordered" CHECK ("Status" <> 'Ordered' OR ("OrderHeaderID" IS NOT NULL AND "OrderLineID" IS NOT NULL)),
    CONSTRAINT "CK_SOF_Held" CHECK ("Status" <> 'Held' OR "HoldReason" IS NOT NULL),
    CONSTRAINT "CK_SOF_Skipped" CHECK ("Status" <> 'Skipped' OR "SkipReason" IS NOT NULL),
    CONSTRAINT "CK_SOF_Quantity" CHECK ("Quantity" > 0)
);

CREATE INDEX IF NOT EXISTS "IX_SOF_OrderHeaderID" ON __mj_BizAppsOrders."StandingOrderFulfillment"("OrderHeaderID");
CREATE INDEX IF NOT EXISTS "IX_SOF_Held" ON __mj_BizAppsOrders."StandingOrderFulfillment"("Status") WHERE "Status" = 'Held';
ALTER TABLE __mj_BizAppsOrders."StandingOrderFulfillment" ADD COLUMN IF NOT EXISTS "__mj_CreatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();
ALTER TABLE __mj_BizAppsOrders."StandingOrderFulfillment" ADD COLUMN IF NOT EXISTS "__mj_UpdatedAt" TIMESTAMPTZ NOT NULL DEFAULT NOW();


-- Entity metadata: MJ_BizApps_Orders: Standing Orders
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('a1e3a058-b64d-416e-8c7b-8d0aaff11658', 'MJ_BizApps_Orders: Standing Orders', 'Standing Orders', 'Standing commitment to ship future editions of tracked physical product series automatically under one of three mutually exclusive payment modes (Free, Saved Card/ACH, or Invoice Terms).', NULL, 'StandingOrder', 'vwStandingOrders', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'a1e3a058-b64d-416e-8c7b-8d0aaff11658', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a1e3a058-b64d-416e-8c7b-8d0aaff11658', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a1e3a058-b64d-416e-8c7b-8d0aaff11658', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a1e3a058-b64d-416e-8c7b-8d0aaff11658', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('940a8f53-ff25-4db1-8a8e-85dfcca24e7d','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ID','ID','Unique identifier for the standing order.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('d7c380fe-746f-4b30-84a2-d4102191f067','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'StandingOrderNumber','Standing Order Number','Human-readable standing order number (e.g., SO-000123).','nvarchar',80,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,TRUE,TRUE,FALSE,TRUE,FALSE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('d63964cc-0586-4025-8ef1-a47dfefae9a8','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'CompanyID','Company ID','Selling company for generated orders.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'D4238F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('6eb4695b-666a-4929-8848-78768b1e5dc7','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToPersonID','Bill To Person ID','Individual billed for generated orders.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('704e4e8c-c89a-4a24-802b-98f916daf29d','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToOrganizationID','Bill To Organization ID','Organization billed for generated orders.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'C70448F9-9792-41D7-A82C-784B66429D54','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('8abaf68d-a46d-4896-8fba-4e2bbf307052','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToPersonID','Ship To Person ID','Recipient Person when different from Bill-To.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'7A94ADA9-7880-4FAE-97D8-DB0E934C3F5F','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('e466137c-89d5-45ff-8cf5-91ad2f34aed3','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToOrganizationID','Ship To Organization ID','Recipient Organization when different from Bill-To.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'C70448F9-9792-41D7-A82C-784B66429D54','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('95f550ed-09df-4f89-856e-e566cd313cc1','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToAddressID','Ship To Address ID','Optional pinned shipping address; NULL resolves the recipient current default address at run time.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'61B5C6FB-7317-46D1-8E05-F669B7BC6F3E','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('0b4d7ebf-ea65-4a04-82a2-375c31caa555','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToAddressID','Bill To Address ID','Optional pinned billing address; NULL resolves the bill-to current default address at run time.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'61B5C6FB-7317-46D1-8E05-F669B7BC6F3E','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3de15676-e07a-42bf-8152-dc1e5176a45e','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'IsFreeOrder','Is Free Order','Payment Mode 1: generates complimentary free orders (100% giveaway discount, $0 AR).','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3390a6a0-3c23-4fb3-882e-e5b01b0ec98f','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'FreeOrderReason','Free Order Reason','Required reason copied to generated free orders when IsFreeOrder = 1.','nvarchar',1000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('da28a7ee-c1c1-4b7d-86ab-f358b889e31d','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'CustomerPaymentMethodID','Customer Payment Method ID','Payment Mode 2: saved tokenized card or ACH method charged off-session before confirm.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'C96F379A-3E15-4DE5-BA94-4ECC90960C6D','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('6100a671-7da0-47bf-8e7f-920bac8ccff4','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PaymentTermsTypeID','Payment Terms Type ID','Payment Mode 3: invoice terms (e.g., Net 30) booking AR and issuing an invoice at confirm.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'F6B29704-686E-47BF-B01C-61F7B99BDFFD','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('67fbd89d-70a4-4613-8f18-26760a86759b','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'MaxEditions','Max Editions','Optional default cap on ordered editions per line; overridden by StandingOrderLine.MaxEditions.','int',4,10,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('91e3a4c1-0b60-4075-81a1-33d43472b88b','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'StartDate','Start Date','Inclusive date when this standing order becomes eligible to run.','date',3,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('8c73cf84-6527-4570-85b7-0b24914a1e11','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'EndDate','End Date','Optional inclusive end date after which the standing order auto-ends.','date',3,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7ec370e1-8129-4ec5-8660-fc2c161a7c6f','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'Status','Status','Header lifecycle state gating all lines: Active, Paused, or Ended.','nvarchar',40,0,0,FALSE,'(''Active'')',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('9f770c89-5d81-44ed-8d51-acb27fbd5b43','7ec370e1-8129-4ec5-8660-fc2c161a7c6f',1,'Active','Active',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('6d8aa73c-5b48-4b2a-8fe7-fab90a9046aa','7ec370e1-8129-4ec5-8660-fc2c161a7c6f',2,'Paused','Paused',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('53979257-9181-4eb0-8d4b-117d28728f24','7ec370e1-8129-4ec5-8660-fc2c161a7c6f',3,'Ended','Ended',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7f69d380-166b-48a4-8643-c38e7f6d0d25','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PauseReason','Pause Reason','Required explanation when Status is Paused.','nvarchar',1000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fd097c01-299d-42d3-8574-316a04a297dd','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PauseSource','Pause Source','Origin of pause: Manual, CRMSignal, PaymentFailure, or Customer.','nvarchar',40,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('b3db6da1-1401-418c-8c8c-cb303dba9a37','fd097c01-299d-42d3-8574-316a04a297dd',1,'Manual','Manual',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('50575759-722b-492c-8cc2-b5cd2409f4bd','fd097c01-299d-42d3-8574-316a04a297dd',2,'CRMSignal','CRMSignal',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('435c6672-6654-4c88-8e61-326e90602444','fd097c01-299d-42d3-8574-316a04a297dd',3,'PaymentFailure','PaymentFailure',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('4a79d589-1229-46c6-8841-66a355a6f46a','fd097c01-299d-42d3-8574-316a04a297dd',4,'Customer','Customer',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('e1a14bc1-9984-4b76-8b70-6fb56dc91de0','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PausedAt','Paused At','Timestamp when the standing order was paused.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('aa51b1ae-dd2f-4dc1-8c2d-9defd4e9b33e','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PausedByUserID','Paused By User ID','User who paused the standing order.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('06f2e27a-2f8b-4c65-89f8-84750eac00a4','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'EndedAt','Ended At','Timestamp when the standing order ended.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('1194bbe0-3c79-442c-8821-d542db3328d2','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'EndReason','End Reason','Reason the standing order ended.','nvarchar',1000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('82102e27-d35f-4db7-85c0-64537d5fd9b4','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'OwnerUserID','Owner User ID','Account director or owner assigned review Tasks; falls back to StandingOrderReviewRole.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('36a8d667-9703-4aa8-8224-23c34433437b','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'SalesRepUserID','Sales Rep User ID','Sales rep copied to generated OrderHeader.SalesRepUserID.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('07baf2aa-71df-4fa5-8b16-beac54fe3595','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'LastRunAt','Last Run At','Watermark timestamp of the last non-preview run.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f4964859-31ab-4527-804a-ab30f0b7fca5','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'Notes','Notes','Internal notes.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('db621f6a-e0f2-4c34-8263-30ff3d27bcea','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a958f10d-7e50-40ee-8961-3c4f19238885','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f1d31eb9-e1b2-4ec2-86e0-c590df57c3cf','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'Company','Company',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('49a7a1ff-e30e-49b3-8111-063c2507111d','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToPerson','Bill To Person',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('c32bdaa5-5fab-4706-8bcb-20c97a4f2050','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToOrganization','Bill To Organization',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3b99e96e-f01b-4973-82f6-bda8ac028f8c','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToPerson','Ship To Person',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('728d84e8-aa85-42a0-8252-4e4f571348b8','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToOrganization','Ship To Organization',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('5515c2e1-aa50-404f-8ca2-eba603b90556','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'ShipToAddress','Ship To Address',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('c0b76b87-e603-47eb-8dee-ca272135748c','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'BillToAddress','Bill To Address',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('6855ce46-c2ca-4032-8fe4-1c761cdfd271','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'CustomerPaymentMethod','Customer Payment Method',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a82dea39-bad1-4d97-8041-867a92476307','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PaymentTermsType','Payment Terms Type',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('9b09ec00-2683-4958-86ae-81644780a7ca','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'PausedByUser','Paused By User',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('0cf7a76b-7473-4714-86f2-8f2959a2a277','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'OwnerUser','Owner User',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('58b782ca-d8a9-4e07-8b31-7effa3628d04','a1e3a058-b64d-416e-8c7b-8d0aaff11658',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a1e3a058-b64d-416e-8c7b-8d0aaff11658'),'SalesRepUser','Sales Rep User',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwStandingOrders" AS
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
FROM __mj_BizAppsOrders."StandingOrder" AS s
INNER JOIN __mj."Company" AS MJCompany_CompanyID ON s."CompanyID" = MJCompany_CompanyID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Person" AS mjBizAppsCommonPerson_BillToPersonID ON s."BillToPersonID" = mjBizAppsCommonPerson_BillToPersonID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Organization" AS mjBizAppsCommonOrganization_BillToOrganizationID ON s."BillToOrganizationID" = mjBizAppsCommonOrganization_BillToOrganizationID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Person" AS mjBizAppsCommonPerson_ShipToPersonID ON s."ShipToPersonID" = mjBizAppsCommonPerson_ShipToPersonID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Organization" AS mjBizAppsCommonOrganization_ShipToOrganizationID ON s."ShipToOrganizationID" = mjBizAppsCommonOrganization_ShipToOrganizationID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Address" AS mjBizAppsCommonAddress_ShipToAddressID ON s."ShipToAddressID" = mjBizAppsCommonAddress_ShipToAddressID."ID"
LEFT OUTER JOIN __mj_BizAppsCommon."Address" AS mjBizAppsCommonAddress_BillToAddressID ON s."BillToAddressID" = mjBizAppsCommonAddress_BillToAddressID."ID"
LEFT OUTER JOIN __mj_BizAppsOrders."CustomerPaymentMethod" AS mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID ON s."CustomerPaymentMethodID" = mjBizAppsOrdersCustomerPaymentMethod_CustomerPaymentMethodID."ID"
LEFT OUTER JOIN __mj_BizAppsOrders."PaymentTermsType" AS mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID ON s."PaymentTermsTypeID" = mjBizAppsOrdersPaymentTermsType_PaymentTermsTypeID."ID"
LEFT OUTER JOIN __mj."User" AS MJUser_PausedByUserID ON s."PausedByUserID" = MJUser_PausedByUserID."ID"
LEFT OUTER JOIN __mj."User" AS MJUser_OwnerUserID ON s."OwnerUserID" = MJUser_OwnerUserID."ID"
LEFT OUTER JOIN __mj."User" AS MJUser_SalesRepUserID ON s."SalesRepUserID" = MJUser_SalesRepUserID."ID";

-- Entity metadata: MJ_BizApps_Orders: Standing Order Lines
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('a5bee297-f932-4f69-8a03-1ffd72e57e52', 'MJ_BizApps_Orders: Standing Order Lines', 'Standing Order Lines', 'Tracks one product edition series on a standing order with optional nullable line-level overrides (Status, Pause*, StartDate, EndDate, MaxEditions).', NULL, 'StandingOrderLine', 'vwStandingOrderLines', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', 'a5bee297-f932-4f69-8a03-1ffd72e57e52', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a5bee297-f932-4f69-8a03-1ffd72e57e52', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a5bee297-f932-4f69-8a03-1ffd72e57e52', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('a5bee297-f932-4f69-8a03-1ffd72e57e52', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('7f78c314-ec4d-4246-8a0a-d1f32c319448','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'ID','ID','Unique identifier for the standing order line.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a759852d-ac76-4557-8b68-eaaf7613f98b','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'StandingOrderID','Standing Order ID','Parent standing order.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'a1e3a058-b64d-416e-8c7b-8d0aaff11658','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('75cc7e57-ba15-4607-8c0a-bcf33398dae8','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'LineNumber','Line Number','Line position within the standing order.','int',4,10,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('6296e937-12fd-4138-87da-9051268f61b3','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'TrackedProductID','Tracked Product ID','Baseline product edition at signup; editions along its SuccessorProductID chain qualify.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('e950d258-3faa-42ee-8cc5-1df6a78f8dc9','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'IncludeCurrentEdition','Include Current Edition','True when TrackedProductID itself should also ship on the first eligible run.','bit',1,1,0,FALSE,'(0)',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('e3f08d1a-0c13-4eb9-81fa-23168aad795b','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'Quantity','Quantity','Quantity to ship per qualifying edition.','decimal',9,18,4,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('6062cb19-32f3-4c49-8a32-de48d3667288','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'MinQuantity','Min Quantity','Optional lower bound for Quantity edits.','decimal',9,18,4,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f50b7e34-5107-46b0-87c8-0fe620d9812f','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'MaxQuantity','Max Quantity','Optional upper bound for Quantity edits.','decimal',9,18,4,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('04416851-a4a2-4dcb-80fc-b76491e085b6','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'MaxUnitPrice','Max Unit Price','Optional unit price cap; engine price above this holds the line with PriceCapExceeded.','decimal',9,19,4,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('5a4ce57b-e97c-4fa0-8237-f8b0f44f836d','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'Status','Status','Optional line-level status override; NULL inherits from header (header always gates).','nvarchar',40,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('6514ac59-afe2-40df-828e-457b7a952c70','5a4ce57b-e97c-4fa0-8237-f8b0f44f836d',1,'Active','Active',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('7abaebf2-5bc5-4984-8b64-1cb696372804','5a4ce57b-e97c-4fa0-8237-f8b0f44f836d',2,'Paused','Paused',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('b9f5c666-9972-4794-8e00-2599564b4510','5a4ce57b-e97c-4fa0-8237-f8b0f44f836d',3,'Ended','Ended',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fc0017a7-d893-46f4-817d-628e72c5f3dd','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PauseReason','Pause Reason','Required reason when line Status is Paused.','nvarchar',1000,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('3828c901-a4c9-419b-871d-acfb9abb1eb0','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PauseSource','Pause Source','Origin of a line-level pause.','nvarchar',40,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('e7205336-bfbe-4325-8693-9f8ee70dda89','3828c901-a4c9-419b-871d-acfb9abb1eb0',1,'Manual','Manual',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('0646c769-90b5-4398-80aa-049d78eafb15','3828c901-a4c9-419b-871d-acfb9abb1eb0',2,'CRMSignal','CRMSignal',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('0a28b3e0-05b9-4b49-8886-d4137312057e','3828c901-a4c9-419b-871d-acfb9abb1eb0',3,'PaymentFailure','PaymentFailure',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('fdf14ba7-ea45-4ce6-8536-9a9003f40b49','3828c901-a4c9-419b-871d-acfb9abb1eb0',4,'Customer','Customer',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('0c3def88-a6a8-4dc1-829c-0e159b92c3c9','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PausedAt','Paused At','Timestamp when this line was paused.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('c042b320-cee8-43e2-8c67-1e0f4706098b','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PausedByUserID','Paused By User ID','User who paused this line.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('930668d2-9b62-4cf9-8d11-fee519a2edc0','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'StartDate','Start Date','Optional line-level start date narrowing the header StartDate.','date',3,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('63bc7a9f-a601-49e6-8baa-0ff287fe7036','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'EndDate','End Date','Optional line-level end date narrowing the header EndDate.','date',3,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('735913d0-9ec2-4765-8cc6-915f8fa32a26','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'MaxEditions','Max Editions','Optional line-level edition cap overriding StandingOrder.MaxEditions.','int',4,10,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('565e2e8f-23a3-4fd0-85a5-5a88b2993dee','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'Notes','Notes','Internal line notes.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('a4da9ff9-1e8b-4950-810c-dfce679594f8','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('c504c93e-5269-413f-8319-06ea871d6ddd','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('199e6e81-3334-479b-8bf4-4676745ec186','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'StandingOrder','Standing Order',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('1f3edc99-8b94-4b77-832b-804d8d8cda2a','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'TrackedProduct','Tracked Product',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('695d1d91-5c81-467d-85c7-73b5b94826cc','a5bee297-f932-4f69-8a03-1ffd72e57e52',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'a5bee297-f932-4f69-8a03-1ffd72e57e52'),'PausedByUser','Paused By User',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwStandingOrderLines" AS
SELECT
    s.*,
    mjBizAppsOrdersStandingOrder_StandingOrderID."StandingOrderNumber" AS "StandingOrder",
    mjBizAppsOrdersProduct_TrackedProductID."Name" AS "TrackedProduct",
    MJUser_PausedByUserID."Name" AS "PausedByUser"
FROM __mj_BizAppsOrders."StandingOrderLine" AS s
INNER JOIN __mj_BizAppsOrders."StandingOrder" AS mjBizAppsOrdersStandingOrder_StandingOrderID ON s."StandingOrderID" = mjBizAppsOrdersStandingOrder_StandingOrderID."ID"
INNER JOIN __mj_BizAppsOrders."Product" AS mjBizAppsOrdersProduct_TrackedProductID ON s."TrackedProductID" = mjBizAppsOrdersProduct_TrackedProductID."ID"
LEFT OUTER JOIN __mj."User" AS MJUser_PausedByUserID ON s."PausedByUserID" = MJUser_PausedByUserID."ID";

-- Entity metadata: MJ_BizApps_Orders: Standing Order Fulfillments
INSERT INTO __mj."Entity" ("ID", "Name", "DisplayName", "Description", "NameSuffix", "BaseTable", "BaseView", "SchemaName", "IncludeInAPI", "AllowUserSearchAPI", "AllowCaching", "TrackRecordChanges", "AuditRecordAccess", "AuditViewRuns", "AllowAllRowsAPI", "AllowCreateAPI", "AllowUpdateAPI", "AllowDeleteAPI", "UserViewMaxRows", "__mj_CreatedAt", "__mj_UpdatedAt")
VALUES ('7d063663-b23f-451f-8665-8b6c73e7dd56', 'MJ_BizApps_Orders: Standing Order Fulfillments', 'Standing Order Fulfillments', 'Records the single permanent decision (Ordered, Held, Skipped, Cancelled) per (StandingOrderLineID, FulfilledProductID) inside the order-creation transaction so no edition is ever shipped twice.', NULL, 'StandingOrderFulfillment', 'vwStandingOrderFulfillments', '__mj_bizappsorders', TRUE, TRUE, FALSE, TRUE, FALSE, FALSE, FALSE, TRUE, TRUE, TRUE, 1000, NOW(), NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."ApplicationEntity" ("ApplicationID", "EntityID", "Sequence", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('FB80FEB4-5505-49D1-93CE-2E7BD030B478', '7d063663-b23f-451f-8665-8b6c73e7dd56', (SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."ApplicationEntity" WHERE "ApplicationID" = 'FB80FEB4-5505-49D1-93CE-2E7BD030B478'), NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('7d063663-b23f-451f-8665-8b6c73e7dd56', 'E0AFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, FALSE, FALSE, FALSE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('7d063663-b23f-451f-8665-8b6c73e7dd56', 'DEAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityPermission" ("EntityID", "RoleID", "CanRead", "CanCreate", "CanUpdate", "CanDelete", "__mj_CreatedAt", "__mj_UpdatedAt") VALUES ('7d063663-b23f-451f-8665-8b6c73e7dd56', 'DFAFCCEC-6A37-EF11-86D4-000D3A4E707E', TRUE, TRUE, TRUE, TRUE, NOW(), NOW());
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('dce908e2-1254-4b7b-8a92-591edff0c152','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ID','ID','Unique identifier for the standing order fulfillment.','uniqueidentifier',16,0,0,FALSE,'(newsequentialid())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,TRUE,TRUE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('d6e4c70f-a0ff-443f-8a2d-f0408df830e1','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'StandingOrderLineID','Standing Order Line ID','Standing order line being decided.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'a5bee297-f932-4f69-8a03-1ffd72e57e52','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('016ca8ff-5971-46f3-84c4-3ee691be025b','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'FulfilledProductID','Fulfilled Product ID','Specific product edition decided.','uniqueidentifier',16,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('866e78e6-82dd-4574-8e48-4dd848b28641','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'EditionNumber','Edition Number','Product.EditionNumber stamped at write time.','int',4,10,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('0f2a1572-06bd-412b-8e7c-c3d655027ac7','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'Status','Status','Decision state: Ordered, Held, Skipped, or Cancelled.','nvarchar',40,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('82da3a91-de8c-4dda-867e-fd1c9e79b5f3','0f2a1572-06bd-412b-8e7c-c3d655027ac7',1,'Ordered','Ordered',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('c50f1f51-c00d-4ce6-8dce-bc36198d4de2','0f2a1572-06bd-412b-8e7c-c3d655027ac7',2,'Held','Held',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('e3db0603-7d34-4e69-8d97-0b5b9acc21de','0f2a1572-06bd-412b-8e7c-c3d655027ac7',3,'Skipped','Skipped',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('eda8db41-c358-4b82-8ae7-4f939c46c5e9','0f2a1572-06bd-412b-8e7c-c3d655027ac7',4,'Cancelled','Cancelled',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fbb23172-955a-4538-810e-ebb9bfb9ab00','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'HoldReason','Hold Reason','Reason the edition is held for human action.','nvarchar',60,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('04dad63b-9035-402a-8cba-bd385cc75b6e','fbb23172-955a-4538-810e-ebb9bfb9ab00',1,'PriceCapExceeded','PriceCapExceeded',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('9b16657d-1fe0-4b37-87a4-9e05033fd30f','fbb23172-955a-4538-810e-ebb9bfb9ab00',2,'PaymentDeclined','PaymentDeclined',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('45df3b7e-3839-4e11-8dfe-75e99a9c54ae','fbb23172-955a-4538-810e-ebb9bfb9ab00',3,'AuthenticationRequired','AuthenticationRequired',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('7f15ef72-ac7c-48e9-877c-e7989102d549','fbb23172-955a-4538-810e-ebb9bfb9ab00',4,'PaymentOutcomeUnknown','PaymentOutcomeUnknown',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('2c14fd17-0f50-410c-8931-fd67e70c0c50','fbb23172-955a-4538-810e-ebb9bfb9ab00',5,'NoShipToAddress','NoShipToAddress',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('6d34214d-cfb7-4e48-8225-18753794ed83','fbb23172-955a-4538-810e-ebb9bfb9ab00',6,'CardInactive','CardInactive',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('a81c45b2-7d04-4e19-9c31-6f2a8b7d4e01','fbb23172-955a-4538-810e-ebb9bfb9ab00',7,'OrderConfirmFailed','OrderConfirmFailed',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('53e8ea53-4038-46be-8539-57465003b8a0','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'SkipReason','Skip Reason','Reason the edition was permanently skipped.','nvarchar',60,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','List',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('19f054b1-299c-4f94-872e-5646706dbd05','53e8ea53-4038-46be-8539-57465003b8a0',1,'SupersededByNewerEdition','SupersededByNewerEdition',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('e7fc0c1d-87bc-401b-8f45-79c8b1ccfcc1','53e8ea53-4038-46be-8539-57465003b8a0',2,'MaxEditionsReached','MaxEditionsReached',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityFieldValue" ("ID","EntityFieldID","Sequence","Value","Code","__mj_CreatedAt","__mj_UpdatedAt") VALUES ('629c42ec-8f15-4623-8ebf-7fd5d39c8492','53e8ea53-4038-46be-8539-57465003b8a0',3,'ManualSkip','ManualSkip',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f9af7cb4-3d82-4ee4-8396-33450fc68c73','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'OrderHeaderID','Order Header ID','Generated (possibly combined) OrderHeader for Ordered or Draft-Held rows.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'FC529BC8-FF09-44A9-B454-26EAFDAC791B','ID',FALSE,FALSE,TRUE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('aafbc1dd-3c7a-43b1-8a18-2cbea2b0c8b4','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'OrderLineID','Order Line ID','Generated OrderLine.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'66D82C24-9C9F-4CD6-B019-53C20274AB00','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('cc5c8264-5bcc-493f-8aa3-04f5722dac75','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'Quantity','Quantity','Quantity ordered or held.','decimal',9,18,4,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2ccf4861-5d00-4fa8-80b9-fce026add645','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'UnitPrice','Unit Price','Engine unit price observed at run time (evidence for PriceCapExceeded holds).','decimal',9,19,4,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fbd62dfc-fd70-4db5-8084-dc41e33e7146','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'RunAsOfDate','Run As Of Date','Business as-of date of the run that created this row.','date',3,0,0,FALSE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,TRUE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('83973a47-8d8e-4526-83c3-25e61e32d75e','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ProcessedAt','Processed At','Timestamp when this decision row was recorded.','datetimeoffset',10,0,0,FALSE,'(sysdatetimeoffset())',FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('406044fb-5baf-4fdc-888a-13249476e222','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ResolvedAt','Resolved At','Timestamp when a Held row was resolved.','datetimeoffset',10,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('08b48e97-6020-4762-8ffb-c54918c76aa6','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ResolvedByUserID','Resolved By User ID','User who resolved a Held row.','uniqueidentifier',16,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,'E1238F34-2837-EF11-86D4-6045BDEE16E6','ID',FALSE,FALSE,TRUE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('fee9adb6-40c0-49ec-8dc5-27dbd21110d7','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'Notes','Notes','Internal resolution notes.','nvarchar',-1,0,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('e8d92297-4924-48d7-8e09-9beeb3063db0','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'__mj_CreatedAt','Created At','Record creation timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('85ca008b-f1ab-4800-8268-2fb1707675ee','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'__mj_UpdatedAt','Updated At','Record last update timestamp.','datetimeoffset',10,0,0,FALSE,'(getutcdate())',FALSE,FALSE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('2abf5687-1979-452c-872e-91d2050f827c','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'StandingOrderLine','Standing Order Line',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('f9a595ef-c57e-4be4-8793-1964afaa7612','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'FulfilledProduct','Fulfilled Product',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('8f741f7a-c279-4838-898a-3f8fd4b3f86c','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'OrderHeader','Order Header',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('9468271c-8a57-46de-82d3-9467ce6ec3cb','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'OrderLine','Order Line',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
VALUES ('c2b3ae21-bbef-48e1-85e1-fc562d394842','7d063663-b23f-451f-8665-8b6c73e7dd56',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = '7d063663-b23f-451f-8665-8b6c73e7dd56'),'ResolvedByUser','Resolved By User',NULL,'nvarchar',400,0,0,TRUE,NULL,FALSE,FALSE,TRUE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW()) ON CONFLICT ("ID") DO NOTHING;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwStandingOrderFulfillments" AS
SELECT
    s.*,
    mjBizAppsOrdersStandingOrderLine_StandingOrderLineID."ID" AS "StandingOrderLine",
    mjBizAppsOrdersProduct_FulfilledProductID."Name" AS "FulfilledProduct",
    mjBizAppsOrdersOrderHeader_OrderHeaderID."OrderNumber" AS "OrderHeader",
    mjBizAppsOrdersOrderLine_OrderLineID."Description" AS "OrderLine",
    MJUser_ResolvedByUserID."Name" AS "ResolvedByUser"
FROM __mj_BizAppsOrders."StandingOrderFulfillment" AS s
INNER JOIN __mj_BizAppsOrders."StandingOrderLine" AS mjBizAppsOrdersStandingOrderLine_StandingOrderLineID ON s."StandingOrderLineID" = mjBizAppsOrdersStandingOrderLine_StandingOrderLineID."ID"
INNER JOIN __mj_BizAppsOrders."Product" AS mjBizAppsOrdersProduct_FulfilledProductID ON s."FulfilledProductID" = mjBizAppsOrdersProduct_FulfilledProductID."ID"
LEFT OUTER JOIN __mj_BizAppsOrders."OrderHeader" AS mjBizAppsOrdersOrderHeader_OrderHeaderID ON s."OrderHeaderID" = mjBizAppsOrdersOrderHeader_OrderHeaderID."ID"
LEFT OUTER JOIN __mj_BizAppsOrders."OrderLine" AS mjBizAppsOrdersOrderLine_OrderLineID ON s."OrderLineID" = mjBizAppsOrdersOrderLine_OrderLineID."ID"
LEFT OUTER JOIN __mj."User" AS MJUser_ResolvedByUserID ON s."ResolvedByUserID" = MJUser_ResolvedByUserID."ID";

INSERT INTO __mj."EntityField" ("ID","EntityID","Sequence","Name","DisplayName","Description","Type","Length","Precision","Scale","AllowsNull","DefaultValue","AutoIncrement","AllowUpdateAPI","IsVirtual","IsComputed","RelatedEntityID","RelatedEntityFieldName","IsNameField","IncludeInUserSearchAPI","IncludeRelatedEntityNameFieldInBaseView","DefaultInView","IsPrimaryKey","IsUnique","RelatedEntityDisplayType","ValueListType","__mj_CreatedAt","__mj_UpdatedAt")
SELECT '45872510-638d-4bd5-89ad-2eae5bff5905','B35DD5C3-9A6B-42D1-9049-297EE45ED2D5',(SELECT COALESCE(MAX("Sequence"),0)+1 FROM __mj."EntityField" WHERE "EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5'),'EditionNumber','Edition Number','Ordinal edition number within a physical product SuccessorProductID series (strictly increasing along the chain).','int',4,10,0,TRUE,NULL,FALSE,TRUE,FALSE,FALSE,NULL,NULL,FALSE,FALSE,FALSE,FALSE,FALSE,FALSE,'Search','None',NOW(),NOW() WHERE NOT EXISTS (SELECT 1 FROM __mj."EntityField" WHERE "ID" = '45872510-638d-4bd5-89ad-2eae5bff5905' OR ("EntityID" = 'B35DD5C3-9A6B-42D1-9049-297EE45ED2D5' AND "Name" = 'EditionNumber'));
DO $do$
DECLARE
  v_target_schema CONSTANT TEXT := '__mj_bizappsorders';
  v_target_name CONSTANT TEXT := 'vwProducts';
  vsql CONSTANT TEXT := $vsql$CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwProducts" AS
SELECT
    p.*,
    mjBizAppsOrdersProductType_ProductTypeID."Name" AS "ProductType",
    mjBizAppsOrdersProductCategory_ProductCategoryID."Name" AS "ProductCategory",
    MJCompany_CompanyID."Name" AS "Company",
    mjBizAppsOrdersProduct_SuccessorProductID."Name" AS "SuccessorProduct",
    mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID."Name" AS "RevenueRecognitionType",
    mjBizAppsOrdersSubscriptionType_SubscriptionTypeID."Name" AS "SubscriptionType",
    mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID."Name" AS "SubscriptionFamily"
FROM __mj_BizAppsOrders."Product" AS p
INNER JOIN __mj_BizAppsOrders."ProductType" AS mjBizAppsOrdersProductType_ProductTypeID ON p."ProductTypeID" = mjBizAppsOrdersProductType_ProductTypeID."ID"
INNER JOIN __mj_BizAppsOrders."ProductCategory" AS mjBizAppsOrdersProductCategory_ProductCategoryID ON p."ProductCategoryID" = mjBizAppsOrdersProductCategory_ProductCategoryID."ID"
INNER JOIN __mj."Company" AS MJCompany_CompanyID ON p."CompanyID" = MJCompany_CompanyID."ID"
LEFT OUTER JOIN __mj_BizAppsOrders."Product" AS mjBizAppsOrdersProduct_SuccessorProductID ON p."SuccessorProductID" = mjBizAppsOrdersProduct_SuccessorProductID."ID"
INNER JOIN __mj_BizAppsOrders."RevenueRecognitionType" AS mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID ON p."RevenueRecognitionTypeID" = mjBizAppsOrdersRevenueRecognitionType_RevenueRecognitionTypeID."ID"
LEFT OUTER JOIN __mj_BizAppsOrders."SubscriptionType" AS mjBizAppsOrdersSubscriptionType_SubscriptionTypeID ON p."SubscriptionTypeID" = mjBizAppsOrdersSubscriptionType_SubscriptionTypeID."ID"
LEFT OUTER JOIN __mj_BizAppsOrders."SubscriptionFamily" AS mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID ON p."SubscriptionFamilyID" = mjBizAppsOrdersSubscriptionFamily_SubscriptionFamilyID."ID"$vsql$;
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
DO $$ BEGIN GRANT SELECT ON __mj_BizAppsOrders."vwProducts" TO "cdp_UI", "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

-- =============================================================================
-- PostgreSQL Triggers & CRUD Functions (MJ 6.3 parity)
-- =============================================================================
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateStandingOrder_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateStandingOrder" ON __mj_BizAppsOrders."StandingOrder";
CREATE TRIGGER "trgUpdateStandingOrder"
    BEFORE UPDATE ON __mj_BizAppsOrders."StandingOrder"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateStandingOrder_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateStandingOrderLine_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateStandingOrderLine" ON __mj_BizAppsOrders."StandingOrderLine";
CREATE TRIGGER "trgUpdateStandingOrderLine"
    BEFORE UPDATE ON __mj_BizAppsOrders."StandingOrderLine"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateStandingOrderLine_func"();

CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."trgUpdateStandingOrderFulfillment_func"()
RETURNS TRIGGER AS $$
BEGIN
    NEW."__mj_UpdatedAt" = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS "trgUpdateStandingOrderFulfillment" ON __mj_BizAppsOrders."StandingOrderFulfillment";
CREATE TRIGGER "trgUpdateStandingOrderFulfillment"
    BEFORE UPDATE ON __mj_BizAppsOrders."StandingOrderFulfillment"
    FOR EACH ROW
    EXECUTE FUNCTION __mj_BizAppsOrders."trgUpdateStandingOrderFulfillment_func"();

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateStandingOrder'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateStandingOrder"(
    IN p_ID UUID DEFAULT NULL,
    IN p_StandingOrderNumber VARCHAR(40) DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_BillToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToPersonID UUID DEFAULT NULL,
    IN p_BillToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_BillToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressID UUID DEFAULT NULL,
    IN p_IsFreeOrder_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsFreeOrder BOOLEAN DEFAULT NULL,
    IN p_FreeOrderReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_FreeOrderReason VARCHAR(500) DEFAULT NULL,
    IN p_CustomerPaymentMethodID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CustomerPaymentMethodID UUID DEFAULT NULL,
    IN p_PaymentTermsTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PaymentTermsTypeID UUID DEFAULT NULL,
    IN p_MaxEditions_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxEditions INTEGER DEFAULT NULL,
    IN p_StartDate DATE DEFAULT NULL,
    IN p_EndDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndDate DATE DEFAULT NULL,
    IN p_Status_Clear BOOLEAN DEFAULT FALSE,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_PauseReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_PauseReason VARCHAR(500) DEFAULT NULL,
    IN p_PauseSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_PauseSource VARCHAR(20) DEFAULT NULL,
    IN p_PausedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PausedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PausedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PausedByUserID UUID DEFAULT NULL,
    IN p_EndedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndReason VARCHAR(500) DEFAULT NULL,
    IN p_OwnerUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OwnerUserID UUID DEFAULT NULL,
    IN p_SalesRepUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SalesRepUserID UUID DEFAULT NULL,
    IN p_LastRunAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastRunAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwStandingOrders" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."StandingOrder"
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
                "Notes"
            )
        VALUES
            (
                p_ID,
                p_StandingOrderNumber,
                p_CompanyID,
                CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE p_BillToPersonID END,
                CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE p_BillToOrganizationID END,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE p_ShipToPersonID END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE p_ShipToOrganizationID END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE p_ShipToAddressID END,
                CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE p_BillToAddressID END,
                CASE WHEN p_IsFreeOrder_Clear = TRUE THEN NULL ELSE COALESCE(p_IsFreeOrder, FALSE) END,
                CASE WHEN p_FreeOrderReason_Clear = TRUE THEN NULL ELSE p_FreeOrderReason END,
                CASE WHEN p_CustomerPaymentMethodID_Clear = TRUE THEN NULL ELSE p_CustomerPaymentMethodID END,
                CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE p_PaymentTermsTypeID END,
                CASE WHEN p_MaxEditions_Clear = TRUE THEN NULL ELSE p_MaxEditions END,
                p_StartDate,
                CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE p_EndDate END,
                CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE COALESCE(p_Status, 'Active') END,
                CASE WHEN p_PauseReason_Clear = TRUE THEN NULL ELSE p_PauseReason END,
                CASE WHEN p_PauseSource_Clear = TRUE THEN NULL ELSE p_PauseSource END,
                CASE WHEN p_PausedAt_Clear = TRUE THEN NULL ELSE p_PausedAt END,
                CASE WHEN p_PausedByUserID_Clear = TRUE THEN NULL ELSE p_PausedByUserID END,
                CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE p_EndedAt END,
                CASE WHEN p_EndReason_Clear = TRUE THEN NULL ELSE p_EndReason END,
                CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE p_OwnerUserID END,
                CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE p_SalesRepUserID END,
                CASE WHEN p_LastRunAt_Clear = TRUE THEN NULL ELSE p_LastRunAt END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE p_Notes END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."StandingOrder"
            (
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
                "Notes"
            )
        VALUES
            (
                p_StandingOrderNumber,
                p_CompanyID,
                CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE p_BillToPersonID END,
                CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE p_BillToOrganizationID END,
                CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE p_ShipToPersonID END,
                CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE p_ShipToOrganizationID END,
                CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE p_ShipToAddressID END,
                CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE p_BillToAddressID END,
                CASE WHEN p_IsFreeOrder_Clear = TRUE THEN NULL ELSE COALESCE(p_IsFreeOrder, FALSE) END,
                CASE WHEN p_FreeOrderReason_Clear = TRUE THEN NULL ELSE p_FreeOrderReason END,
                CASE WHEN p_CustomerPaymentMethodID_Clear = TRUE THEN NULL ELSE p_CustomerPaymentMethodID END,
                CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE p_PaymentTermsTypeID END,
                CASE WHEN p_MaxEditions_Clear = TRUE THEN NULL ELSE p_MaxEditions END,
                p_StartDate,
                CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE p_EndDate END,
                CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE COALESCE(p_Status, 'Active') END,
                CASE WHEN p_PauseReason_Clear = TRUE THEN NULL ELSE p_PauseReason END,
                CASE WHEN p_PauseSource_Clear = TRUE THEN NULL ELSE p_PauseSource END,
                CASE WHEN p_PausedAt_Clear = TRUE THEN NULL ELSE p_PausedAt END,
                CASE WHEN p_PausedByUserID_Clear = TRUE THEN NULL ELSE p_PausedByUserID END,
                CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE p_EndedAt END,
                CASE WHEN p_EndReason_Clear = TRUE THEN NULL ELSE p_EndReason END,
                CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE p_OwnerUserID END,
                CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE p_SalesRepUserID END,
                CASE WHEN p_LastRunAt_Clear = TRUE THEN NULL ELSE p_LastRunAt END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE p_Notes END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwStandingOrders" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateStandingOrder" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateStandingOrder'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateStandingOrder"(
    IN p_ID UUID,
    IN p_StandingOrderNumber VARCHAR(40) DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_BillToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToPersonID UUID DEFAULT NULL,
    IN p_BillToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToPersonID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToPersonID UUID DEFAULT NULL,
    IN p_ShipToOrganizationID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToOrganizationID UUID DEFAULT NULL,
    IN p_ShipToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ShipToAddressID UUID DEFAULT NULL,
    IN p_BillToAddressID_Clear BOOLEAN DEFAULT FALSE,
    IN p_BillToAddressID UUID DEFAULT NULL,
    IN p_IsFreeOrder BOOLEAN DEFAULT NULL,
    IN p_FreeOrderReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_FreeOrderReason VARCHAR(500) DEFAULT NULL,
    IN p_CustomerPaymentMethodID_Clear BOOLEAN DEFAULT FALSE,
    IN p_CustomerPaymentMethodID UUID DEFAULT NULL,
    IN p_PaymentTermsTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PaymentTermsTypeID UUID DEFAULT NULL,
    IN p_MaxEditions_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxEditions INTEGER DEFAULT NULL,
    IN p_StartDate DATE DEFAULT NULL,
    IN p_EndDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndDate DATE DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_PauseReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_PauseReason VARCHAR(500) DEFAULT NULL,
    IN p_PauseSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_PauseSource VARCHAR(20) DEFAULT NULL,
    IN p_PausedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PausedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PausedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PausedByUserID UUID DEFAULT NULL,
    IN p_EndedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_EndReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndReason VARCHAR(500) DEFAULT NULL,
    IN p_OwnerUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OwnerUserID UUID DEFAULT NULL,
    IN p_SalesRepUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SalesRepUserID UUID DEFAULT NULL,
    IN p_LastRunAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_LastRunAt TIMESTAMPTZ DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwStandingOrders" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."StandingOrder"
    SET
        "StandingOrderNumber" = COALESCE(p_StandingOrderNumber, "StandingOrderNumber"),
        "CompanyID" = COALESCE(p_CompanyID, "CompanyID"),
        "BillToPersonID" = CASE WHEN p_BillToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToPersonID, "BillToPersonID") END,
        "BillToOrganizationID" = CASE WHEN p_BillToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToOrganizationID, "BillToOrganizationID") END,
        "ShipToPersonID" = CASE WHEN p_ShipToPersonID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToPersonID, "ShipToPersonID") END,
        "ShipToOrganizationID" = CASE WHEN p_ShipToOrganizationID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToOrganizationID, "ShipToOrganizationID") END,
        "ShipToAddressID" = CASE WHEN p_ShipToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_ShipToAddressID, "ShipToAddressID") END,
        "BillToAddressID" = CASE WHEN p_BillToAddressID_Clear = TRUE THEN NULL ELSE COALESCE(p_BillToAddressID, "BillToAddressID") END,
        "IsFreeOrder" = COALESCE(p_IsFreeOrder, "IsFreeOrder"),
        "FreeOrderReason" = CASE WHEN p_FreeOrderReason_Clear = TRUE THEN NULL ELSE COALESCE(p_FreeOrderReason, "FreeOrderReason") END,
        "CustomerPaymentMethodID" = CASE WHEN p_CustomerPaymentMethodID_Clear = TRUE THEN NULL ELSE COALESCE(p_CustomerPaymentMethodID, "CustomerPaymentMethodID") END,
        "PaymentTermsTypeID" = CASE WHEN p_PaymentTermsTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_PaymentTermsTypeID, "PaymentTermsTypeID") END,
        "MaxEditions" = CASE WHEN p_MaxEditions_Clear = TRUE THEN NULL ELSE COALESCE(p_MaxEditions, "MaxEditions") END,
        "StartDate" = COALESCE(p_StartDate, "StartDate"),
        "EndDate" = CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE COALESCE(p_EndDate, "EndDate") END,
        "Status" = COALESCE(p_Status, "Status"),
        "PauseReason" = CASE WHEN p_PauseReason_Clear = TRUE THEN NULL ELSE COALESCE(p_PauseReason, "PauseReason") END,
        "PauseSource" = CASE WHEN p_PauseSource_Clear = TRUE THEN NULL ELSE COALESCE(p_PauseSource, "PauseSource") END,
        "PausedAt" = CASE WHEN p_PausedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PausedAt, "PausedAt") END,
        "PausedByUserID" = CASE WHEN p_PausedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PausedByUserID, "PausedByUserID") END,
        "EndedAt" = CASE WHEN p_EndedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_EndedAt, "EndedAt") END,
        "EndReason" = CASE WHEN p_EndReason_Clear = TRUE THEN NULL ELSE COALESCE(p_EndReason, "EndReason") END,
        "OwnerUserID" = CASE WHEN p_OwnerUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_OwnerUserID, "OwnerUserID") END,
        "SalesRepUserID" = CASE WHEN p_SalesRepUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_SalesRepUserID, "SalesRepUserID") END,
        "LastRunAt" = CASE WHEN p_LastRunAt_Clear = TRUE THEN NULL ELSE COALESCE(p_LastRunAt, "LastRunAt") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwStandingOrders" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateStandingOrder" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteStandingOrder'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteStandingOrder"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."StandingOrder" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteStandingOrder" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateStandingOrderLine'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateStandingOrderLine"(
    IN p_ID UUID DEFAULT NULL,
    IN p_StandingOrderID UUID DEFAULT NULL,
    IN p_LineNumber INTEGER DEFAULT NULL,
    IN p_TrackedProductID UUID DEFAULT NULL,
    IN p_IncludeCurrentEdition_Clear BOOLEAN DEFAULT FALSE,
    IN p_IncludeCurrentEdition BOOLEAN DEFAULT NULL,
    IN p_Quantity NUMERIC(18,4) DEFAULT NULL,
    IN p_MinQuantity_Clear BOOLEAN DEFAULT FALSE,
    IN p_MinQuantity NUMERIC(18,4) DEFAULT NULL,
    IN p_MaxQuantity_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxQuantity NUMERIC(18,4) DEFAULT NULL,
    IN p_MaxUnitPrice_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxUnitPrice NUMERIC(19,4) DEFAULT NULL,
    IN p_Status_Clear BOOLEAN DEFAULT FALSE,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_PauseReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_PauseReason VARCHAR(500) DEFAULT NULL,
    IN p_PauseSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_PauseSource VARCHAR(20) DEFAULT NULL,
    IN p_PausedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PausedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PausedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PausedByUserID UUID DEFAULT NULL,
    IN p_StartDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_StartDate DATE DEFAULT NULL,
    IN p_EndDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndDate DATE DEFAULT NULL,
    IN p_MaxEditions_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxEditions INTEGER DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwStandingOrderLines" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."StandingOrderLine"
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
                "Notes"
            )
        VALUES
            (
                p_ID,
                p_StandingOrderID,
                p_LineNumber,
                p_TrackedProductID,
                CASE WHEN p_IncludeCurrentEdition_Clear = TRUE THEN NULL ELSE COALESCE(p_IncludeCurrentEdition, FALSE) END,
                p_Quantity,
                CASE WHEN p_MinQuantity_Clear = TRUE THEN NULL ELSE p_MinQuantity END,
                CASE WHEN p_MaxQuantity_Clear = TRUE THEN NULL ELSE p_MaxQuantity END,
                CASE WHEN p_MaxUnitPrice_Clear = TRUE THEN NULL ELSE p_MaxUnitPrice END,
                CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE p_Status END,
                CASE WHEN p_PauseReason_Clear = TRUE THEN NULL ELSE p_PauseReason END,
                CASE WHEN p_PauseSource_Clear = TRUE THEN NULL ELSE p_PauseSource END,
                CASE WHEN p_PausedAt_Clear = TRUE THEN NULL ELSE p_PausedAt END,
                CASE WHEN p_PausedByUserID_Clear = TRUE THEN NULL ELSE p_PausedByUserID END,
                CASE WHEN p_StartDate_Clear = TRUE THEN NULL ELSE p_StartDate END,
                CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE p_EndDate END,
                CASE WHEN p_MaxEditions_Clear = TRUE THEN NULL ELSE p_MaxEditions END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE p_Notes END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."StandingOrderLine"
            (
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
                "Notes"
            )
        VALUES
            (
                p_StandingOrderID,
                p_LineNumber,
                p_TrackedProductID,
                CASE WHEN p_IncludeCurrentEdition_Clear = TRUE THEN NULL ELSE COALESCE(p_IncludeCurrentEdition, FALSE) END,
                p_Quantity,
                CASE WHEN p_MinQuantity_Clear = TRUE THEN NULL ELSE p_MinQuantity END,
                CASE WHEN p_MaxQuantity_Clear = TRUE THEN NULL ELSE p_MaxQuantity END,
                CASE WHEN p_MaxUnitPrice_Clear = TRUE THEN NULL ELSE p_MaxUnitPrice END,
                CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE p_Status END,
                CASE WHEN p_PauseReason_Clear = TRUE THEN NULL ELSE p_PauseReason END,
                CASE WHEN p_PauseSource_Clear = TRUE THEN NULL ELSE p_PauseSource END,
                CASE WHEN p_PausedAt_Clear = TRUE THEN NULL ELSE p_PausedAt END,
                CASE WHEN p_PausedByUserID_Clear = TRUE THEN NULL ELSE p_PausedByUserID END,
                CASE WHEN p_StartDate_Clear = TRUE THEN NULL ELSE p_StartDate END,
                CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE p_EndDate END,
                CASE WHEN p_MaxEditions_Clear = TRUE THEN NULL ELSE p_MaxEditions END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE p_Notes END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwStandingOrderLines" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateStandingOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateStandingOrderLine'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateStandingOrderLine"(
    IN p_ID UUID,
    IN p_StandingOrderID UUID DEFAULT NULL,
    IN p_LineNumber INTEGER DEFAULT NULL,
    IN p_TrackedProductID UUID DEFAULT NULL,
    IN p_IncludeCurrentEdition BOOLEAN DEFAULT NULL,
    IN p_Quantity NUMERIC(18,4) DEFAULT NULL,
    IN p_MinQuantity_Clear BOOLEAN DEFAULT FALSE,
    IN p_MinQuantity NUMERIC(18,4) DEFAULT NULL,
    IN p_MaxQuantity_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxQuantity NUMERIC(18,4) DEFAULT NULL,
    IN p_MaxUnitPrice_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxUnitPrice NUMERIC(19,4) DEFAULT NULL,
    IN p_Status_Clear BOOLEAN DEFAULT FALSE,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_PauseReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_PauseReason VARCHAR(500) DEFAULT NULL,
    IN p_PauseSource_Clear BOOLEAN DEFAULT FALSE,
    IN p_PauseSource VARCHAR(20) DEFAULT NULL,
    IN p_PausedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_PausedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_PausedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_PausedByUserID UUID DEFAULT NULL,
    IN p_StartDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_StartDate DATE DEFAULT NULL,
    IN p_EndDate_Clear BOOLEAN DEFAULT FALSE,
    IN p_EndDate DATE DEFAULT NULL,
    IN p_MaxEditions_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxEditions INTEGER DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwStandingOrderLines" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."StandingOrderLine"
    SET
        "StandingOrderID" = COALESCE(p_StandingOrderID, "StandingOrderID"),
        "LineNumber" = COALESCE(p_LineNumber, "LineNumber"),
        "TrackedProductID" = COALESCE(p_TrackedProductID, "TrackedProductID"),
        "IncludeCurrentEdition" = COALESCE(p_IncludeCurrentEdition, "IncludeCurrentEdition"),
        "Quantity" = COALESCE(p_Quantity, "Quantity"),
        "MinQuantity" = CASE WHEN p_MinQuantity_Clear = TRUE THEN NULL ELSE COALESCE(p_MinQuantity, "MinQuantity") END,
        "MaxQuantity" = CASE WHEN p_MaxQuantity_Clear = TRUE THEN NULL ELSE COALESCE(p_MaxQuantity, "MaxQuantity") END,
        "MaxUnitPrice" = CASE WHEN p_MaxUnitPrice_Clear = TRUE THEN NULL ELSE COALESCE(p_MaxUnitPrice, "MaxUnitPrice") END,
        "Status" = CASE WHEN p_Status_Clear = TRUE THEN NULL ELSE COALESCE(p_Status, "Status") END,
        "PauseReason" = CASE WHEN p_PauseReason_Clear = TRUE THEN NULL ELSE COALESCE(p_PauseReason, "PauseReason") END,
        "PauseSource" = CASE WHEN p_PauseSource_Clear = TRUE THEN NULL ELSE COALESCE(p_PauseSource, "PauseSource") END,
        "PausedAt" = CASE WHEN p_PausedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_PausedAt, "PausedAt") END,
        "PausedByUserID" = CASE WHEN p_PausedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_PausedByUserID, "PausedByUserID") END,
        "StartDate" = CASE WHEN p_StartDate_Clear = TRUE THEN NULL ELSE COALESCE(p_StartDate, "StartDate") END,
        "EndDate" = CASE WHEN p_EndDate_Clear = TRUE THEN NULL ELSE COALESCE(p_EndDate, "EndDate") END,
        "MaxEditions" = CASE WHEN p_MaxEditions_Clear = TRUE THEN NULL ELSE COALESCE(p_MaxEditions, "MaxEditions") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwStandingOrderLines" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateStandingOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteStandingOrderLine'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteStandingOrderLine"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."StandingOrderLine" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteStandingOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateStandingOrderFulfillment'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateStandingOrderFulfillment"(
    IN p_ID UUID DEFAULT NULL,
    IN p_StandingOrderLineID UUID DEFAULT NULL,
    IN p_FulfilledProductID UUID DEFAULT NULL,
    IN p_EditionNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_EditionNumber INTEGER DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_HoldReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_HoldReason VARCHAR(30) DEFAULT NULL,
    IN p_SkipReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_SkipReason VARCHAR(30) DEFAULT NULL,
    IN p_OrderHeaderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_OrderLineID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrderLineID UUID DEFAULT NULL,
    IN p_Quantity NUMERIC(18,4) DEFAULT NULL,
    IN p_UnitPrice_Clear BOOLEAN DEFAULT FALSE,
    IN p_UnitPrice NUMERIC(19,4) DEFAULT NULL,
    IN p_RunAsOfDate DATE DEFAULT NULL,
    IN p_ProcessedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ProcessedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ResolvedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ResolvedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ResolvedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ResolvedByUserID UUID DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwStandingOrderFulfillments" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."StandingOrderFulfillment"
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
                p_ID,
                p_StandingOrderLineID,
                p_FulfilledProductID,
                CASE WHEN p_EditionNumber_Clear = TRUE THEN NULL ELSE p_EditionNumber END,
                p_Status,
                CASE WHEN p_HoldReason_Clear = TRUE THEN NULL ELSE p_HoldReason END,
                CASE WHEN p_SkipReason_Clear = TRUE THEN NULL ELSE p_SkipReason END,
                CASE WHEN p_OrderHeaderID_Clear = TRUE THEN NULL ELSE p_OrderHeaderID END,
                CASE WHEN p_OrderLineID_Clear = TRUE THEN NULL ELSE p_OrderLineID END,
                p_Quantity,
                CASE WHEN p_UnitPrice_Clear = TRUE THEN NULL ELSE p_UnitPrice END,
                p_RunAsOfDate,
                CASE WHEN p_ProcessedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ProcessedAt, (sysdatetimeoffset())) END,
                CASE WHEN p_ResolvedAt_Clear = TRUE THEN NULL ELSE p_ResolvedAt END,
                CASE WHEN p_ResolvedByUserID_Clear = TRUE THEN NULL ELSE p_ResolvedByUserID END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE p_Notes END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."StandingOrderFulfillment"
            (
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
                p_StandingOrderLineID,
                p_FulfilledProductID,
                CASE WHEN p_EditionNumber_Clear = TRUE THEN NULL ELSE p_EditionNumber END,
                p_Status,
                CASE WHEN p_HoldReason_Clear = TRUE THEN NULL ELSE p_HoldReason END,
                CASE WHEN p_SkipReason_Clear = TRUE THEN NULL ELSE p_SkipReason END,
                CASE WHEN p_OrderHeaderID_Clear = TRUE THEN NULL ELSE p_OrderHeaderID END,
                CASE WHEN p_OrderLineID_Clear = TRUE THEN NULL ELSE p_OrderLineID END,
                p_Quantity,
                CASE WHEN p_UnitPrice_Clear = TRUE THEN NULL ELSE p_UnitPrice END,
                p_RunAsOfDate,
                CASE WHEN p_ProcessedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ProcessedAt, (sysdatetimeoffset())) END,
                CASE WHEN p_ResolvedAt_Clear = TRUE THEN NULL ELSE p_ResolvedAt END,
                CASE WHEN p_ResolvedByUserID_Clear = TRUE THEN NULL ELSE p_ResolvedByUserID END,
                CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE p_Notes END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwStandingOrderFulfillments" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateStandingOrderFulfillment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateStandingOrderFulfillment'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateStandingOrderFulfillment"(
    IN p_ID UUID,
    IN p_StandingOrderLineID UUID DEFAULT NULL,
    IN p_FulfilledProductID UUID DEFAULT NULL,
    IN p_EditionNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_EditionNumber INTEGER DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_HoldReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_HoldReason VARCHAR(30) DEFAULT NULL,
    IN p_SkipReason_Clear BOOLEAN DEFAULT FALSE,
    IN p_SkipReason VARCHAR(30) DEFAULT NULL,
    IN p_OrderHeaderID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrderHeaderID UUID DEFAULT NULL,
    IN p_OrderLineID_Clear BOOLEAN DEFAULT FALSE,
    IN p_OrderLineID UUID DEFAULT NULL,
    IN p_Quantity NUMERIC(18,4) DEFAULT NULL,
    IN p_UnitPrice_Clear BOOLEAN DEFAULT FALSE,
    IN p_UnitPrice NUMERIC(19,4) DEFAULT NULL,
    IN p_RunAsOfDate DATE DEFAULT NULL,
    IN p_ProcessedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ResolvedAt_Clear BOOLEAN DEFAULT FALSE,
    IN p_ResolvedAt TIMESTAMPTZ DEFAULT NULL,
    IN p_ResolvedByUserID_Clear BOOLEAN DEFAULT FALSE,
    IN p_ResolvedByUserID UUID DEFAULT NULL,
    IN p_Notes_Clear BOOLEAN DEFAULT FALSE,
    IN p_Notes TEXT DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwStandingOrderFulfillments" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."StandingOrderFulfillment"
    SET
        "StandingOrderLineID" = COALESCE(p_StandingOrderLineID, "StandingOrderLineID"),
        "FulfilledProductID" = COALESCE(p_FulfilledProductID, "FulfilledProductID"),
        "EditionNumber" = CASE WHEN p_EditionNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_EditionNumber, "EditionNumber") END,
        "Status" = COALESCE(p_Status, "Status"),
        "HoldReason" = CASE WHEN p_HoldReason_Clear = TRUE THEN NULL ELSE COALESCE(p_HoldReason, "HoldReason") END,
        "SkipReason" = CASE WHEN p_SkipReason_Clear = TRUE THEN NULL ELSE COALESCE(p_SkipReason, "SkipReason") END,
        "OrderHeaderID" = CASE WHEN p_OrderHeaderID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrderHeaderID, "OrderHeaderID") END,
        "OrderLineID" = CASE WHEN p_OrderLineID_Clear = TRUE THEN NULL ELSE COALESCE(p_OrderLineID, "OrderLineID") END,
        "Quantity" = COALESCE(p_Quantity, "Quantity"),
        "UnitPrice" = CASE WHEN p_UnitPrice_Clear = TRUE THEN NULL ELSE COALESCE(p_UnitPrice, "UnitPrice") END,
        "RunAsOfDate" = COALESCE(p_RunAsOfDate, "RunAsOfDate"),
        "ProcessedAt" = COALESCE(p_ProcessedAt, "ProcessedAt"),
        "ResolvedAt" = CASE WHEN p_ResolvedAt_Clear = TRUE THEN NULL ELSE COALESCE(p_ResolvedAt, "ResolvedAt") END,
        "ResolvedByUserID" = CASE WHEN p_ResolvedByUserID_Clear = TRUE THEN NULL ELSE COALESCE(p_ResolvedByUserID, "ResolvedByUserID") END,
        "Notes" = CASE WHEN p_Notes_Clear = TRUE THEN NULL ELSE COALESCE(p_Notes, "Notes") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwStandingOrderFulfillments" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateStandingOrderFulfillment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spDeleteStandingOrderFulfillment'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spDeleteStandingOrderFulfillment"(
    IN p_ID UUID
)
RETURNS TABLE("_result_id" UUID) AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    DELETE FROM __mj_BizAppsOrders."StandingOrderFulfillment" WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN QUERY SELECT NULL::UUID AS "_result_id";
    ELSE
        RETURN QUERY SELECT p_ID::UUID AS "_result_id";
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spDeleteStandingOrderFulfillment" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spCreateProduct'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spCreateProduct"(
    IN p_ID UUID DEFAULT NULL,
    IN p_Name VARCHAR(200) DEFAULT NULL,
    IN p_SKU_Clear BOOLEAN DEFAULT FALSE,
    IN p_SKU VARCHAR(80) DEFAULT NULL,
    IN p_ProductTypeID UUID DEFAULT NULL,
    IN p_ProductCategoryID UUID DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_SuccessorProductID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SuccessorProductID UUID DEFAULT NULL,
    IN p_AvailableFrom_Clear BOOLEAN DEFAULT FALSE,
    IN p_AvailableFrom DATE DEFAULT NULL,
    IN p_AvailableTo_Clear BOOLEAN DEFAULT FALSE,
    IN p_AvailableTo DATE DEFAULT NULL,
    IN p_RevenueRecognitionTypeID UUID DEFAULT NULL,
    IN p_StandaloneSellingPrice_Clear BOOLEAN DEFAULT FALSE,
    IN p_StandaloneSellingPrice NUMERIC(19,4) DEFAULT NULL,
    IN p_SubscriptionTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubscriptionTypeID UUID DEFAULT NULL,
    IN p_IsTaxable_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsTaxable BOOLEAN DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_TaxCategory_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaxCategory VARCHAR(50) DEFAULT NULL,
    IN p_EntitlementGrantTiming_Clear BOOLEAN DEFAULT FALSE,
    IN p_EntitlementGrantTiming VARCHAR(20) DEFAULT NULL,
    IN p_EntitlementQuantityMode_Clear BOOLEAN DEFAULT FALSE,
    IN p_EntitlementQuantityMode VARCHAR(20) DEFAULT NULL,
    IN p_EntitlementValidityMode_Clear BOOLEAN DEFAULT FALSE,
    IN p_EntitlementValidityMode VARCHAR(20) DEFAULT NULL,
    IN p_PricingDriverClass_Clear BOOLEAN DEFAULT FALSE,
    IN p_PricingDriverClass VARCHAR(255) DEFAULT NULL,
    IN p_MaxQuantityPerLine_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxQuantityPerLine NUMERIC(18,4) DEFAULT NULL,
    IN p_SubscriptionFamilyID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubscriptionFamilyID UUID DEFAULT NULL,
    IN p_RenewalIncreasePercent_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewalIncreasePercent NUMERIC(7,4) DEFAULT NULL,
    IN p_RequiresSaleApproval_Clear BOOLEAN DEFAULT FALSE,
    IN p_RequiresSaleApproval BOOLEAN DEFAULT NULL,
    IN p_IsSellableNew BOOLEAN DEFAULT NULL,
    IN p_EditionNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_EditionNumber INTEGER DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwProducts" AS
$$
DECLARE
    p___mj_InsertedID UUID;
BEGIN
    IF p_ID IS NOT NULL THEN
        INSERT INTO __mj_BizAppsOrders."Product"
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
                p_ID,
                p_Name,
                CASE WHEN p_SKU_Clear = TRUE THEN NULL ELSE p_SKU END,
                p_ProductTypeID,
                p_ProductCategoryID,
                p_CompanyID,
                COALESCE(p_Status, 'Draft'),
                CASE WHEN p_SuccessorProductID_Clear = TRUE THEN NULL ELSE p_SuccessorProductID END,
                CASE WHEN p_AvailableFrom_Clear = TRUE THEN NULL ELSE p_AvailableFrom END,
                CASE WHEN p_AvailableTo_Clear = TRUE THEN NULL ELSE p_AvailableTo END,
                p_RevenueRecognitionTypeID,
                CASE WHEN p_StandaloneSellingPrice_Clear = TRUE THEN NULL ELSE p_StandaloneSellingPrice END,
                CASE WHEN p_SubscriptionTypeID_Clear = TRUE THEN NULL ELSE p_SubscriptionTypeID END,
                CASE WHEN p_IsTaxable_Clear = TRUE THEN NULL ELSE p_IsTaxable END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE p_Description END,
                CASE WHEN p_TaxCategory_Clear = TRUE THEN NULL ELSE p_TaxCategory END,
                CASE WHEN p_EntitlementGrantTiming_Clear = TRUE THEN NULL ELSE p_EntitlementGrantTiming END,
                CASE WHEN p_EntitlementQuantityMode_Clear = TRUE THEN NULL ELSE p_EntitlementQuantityMode END,
                CASE WHEN p_EntitlementValidityMode_Clear = TRUE THEN NULL ELSE p_EntitlementValidityMode END,
                CASE WHEN p_PricingDriverClass_Clear = TRUE THEN NULL ELSE p_PricingDriverClass END,
                CASE WHEN p_MaxQuantityPerLine_Clear = TRUE THEN NULL ELSE p_MaxQuantityPerLine END,
                CASE WHEN p_SubscriptionFamilyID_Clear = TRUE THEN NULL ELSE p_SubscriptionFamilyID END,
                CASE WHEN p_RenewalIncreasePercent_Clear = TRUE THEN NULL ELSE p_RenewalIncreasePercent END,
                CASE WHEN p_RequiresSaleApproval_Clear = TRUE THEN NULL ELSE p_RequiresSaleApproval END,
                COALESCE(p_IsSellableNew, TRUE),
                CASE WHEN p_EditionNumber_Clear = TRUE THEN NULL ELSE p_EditionNumber END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    ELSE
        INSERT INTO __mj_BizAppsOrders."Product"
            (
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
                p_Name,
                CASE WHEN p_SKU_Clear = TRUE THEN NULL ELSE p_SKU END,
                p_ProductTypeID,
                p_ProductCategoryID,
                p_CompanyID,
                COALESCE(p_Status, 'Draft'),
                CASE WHEN p_SuccessorProductID_Clear = TRUE THEN NULL ELSE p_SuccessorProductID END,
                CASE WHEN p_AvailableFrom_Clear = TRUE THEN NULL ELSE p_AvailableFrom END,
                CASE WHEN p_AvailableTo_Clear = TRUE THEN NULL ELSE p_AvailableTo END,
                p_RevenueRecognitionTypeID,
                CASE WHEN p_StandaloneSellingPrice_Clear = TRUE THEN NULL ELSE p_StandaloneSellingPrice END,
                CASE WHEN p_SubscriptionTypeID_Clear = TRUE THEN NULL ELSE p_SubscriptionTypeID END,
                CASE WHEN p_IsTaxable_Clear = TRUE THEN NULL ELSE p_IsTaxable END,
                CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE p_Description END,
                CASE WHEN p_TaxCategory_Clear = TRUE THEN NULL ELSE p_TaxCategory END,
                CASE WHEN p_EntitlementGrantTiming_Clear = TRUE THEN NULL ELSE p_EntitlementGrantTiming END,
                CASE WHEN p_EntitlementQuantityMode_Clear = TRUE THEN NULL ELSE p_EntitlementQuantityMode END,
                CASE WHEN p_EntitlementValidityMode_Clear = TRUE THEN NULL ELSE p_EntitlementValidityMode END,
                CASE WHEN p_PricingDriverClass_Clear = TRUE THEN NULL ELSE p_PricingDriverClass END,
                CASE WHEN p_MaxQuantityPerLine_Clear = TRUE THEN NULL ELSE p_MaxQuantityPerLine END,
                CASE WHEN p_SubscriptionFamilyID_Clear = TRUE THEN NULL ELSE p_SubscriptionFamilyID END,
                CASE WHEN p_RenewalIncreasePercent_Clear = TRUE THEN NULL ELSE p_RenewalIncreasePercent END,
                CASE WHEN p_RequiresSaleApproval_Clear = TRUE THEN NULL ELSE p_RequiresSaleApproval END,
                COALESCE(p_IsSellableNew, TRUE),
                CASE WHEN p_EditionNumber_Clear = TRUE THEN NULL ELSE p_EditionNumber END
            )
        RETURNING "ID" INTO p___mj_InsertedID;
    END IF;
    RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwProducts" WHERE "ID" = p___mj_InsertedID;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateProduct" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;

DO $$ DECLARE r record;
BEGIN
  FOR r IN SELECT oid::regprocedure AS sig FROM pg_proc
           WHERE proname = 'spUpdateProduct'
             AND pronamespace = '__mj_bizappsorders'::regnamespace
  LOOP EXECUTE 'DROP FUNCTION IF EXISTS ' || r.sig || ' CASCADE';
  END LOOP;
END $$;
CREATE OR REPLACE FUNCTION __mj_BizAppsOrders."spUpdateProduct"(
    IN p_ID UUID,
    IN p_Name VARCHAR(200) DEFAULT NULL,
    IN p_SKU_Clear BOOLEAN DEFAULT FALSE,
    IN p_SKU VARCHAR(80) DEFAULT NULL,
    IN p_ProductTypeID UUID DEFAULT NULL,
    IN p_ProductCategoryID UUID DEFAULT NULL,
    IN p_CompanyID UUID DEFAULT NULL,
    IN p_Status VARCHAR(20) DEFAULT NULL,
    IN p_SuccessorProductID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SuccessorProductID UUID DEFAULT NULL,
    IN p_AvailableFrom_Clear BOOLEAN DEFAULT FALSE,
    IN p_AvailableFrom DATE DEFAULT NULL,
    IN p_AvailableTo_Clear BOOLEAN DEFAULT FALSE,
    IN p_AvailableTo DATE DEFAULT NULL,
    IN p_RevenueRecognitionTypeID UUID DEFAULT NULL,
    IN p_StandaloneSellingPrice_Clear BOOLEAN DEFAULT FALSE,
    IN p_StandaloneSellingPrice NUMERIC(19,4) DEFAULT NULL,
    IN p_SubscriptionTypeID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubscriptionTypeID UUID DEFAULT NULL,
    IN p_IsTaxable_Clear BOOLEAN DEFAULT FALSE,
    IN p_IsTaxable BOOLEAN DEFAULT NULL,
    IN p_Description_Clear BOOLEAN DEFAULT FALSE,
    IN p_Description TEXT DEFAULT NULL,
    IN p_TaxCategory_Clear BOOLEAN DEFAULT FALSE,
    IN p_TaxCategory VARCHAR(50) DEFAULT NULL,
    IN p_EntitlementGrantTiming_Clear BOOLEAN DEFAULT FALSE,
    IN p_EntitlementGrantTiming VARCHAR(20) DEFAULT NULL,
    IN p_EntitlementQuantityMode_Clear BOOLEAN DEFAULT FALSE,
    IN p_EntitlementQuantityMode VARCHAR(20) DEFAULT NULL,
    IN p_EntitlementValidityMode_Clear BOOLEAN DEFAULT FALSE,
    IN p_EntitlementValidityMode VARCHAR(20) DEFAULT NULL,
    IN p_PricingDriverClass_Clear BOOLEAN DEFAULT FALSE,
    IN p_PricingDriverClass VARCHAR(255) DEFAULT NULL,
    IN p_MaxQuantityPerLine_Clear BOOLEAN DEFAULT FALSE,
    IN p_MaxQuantityPerLine NUMERIC(18,4) DEFAULT NULL,
    IN p_SubscriptionFamilyID_Clear BOOLEAN DEFAULT FALSE,
    IN p_SubscriptionFamilyID UUID DEFAULT NULL,
    IN p_RenewalIncreasePercent_Clear BOOLEAN DEFAULT FALSE,
    IN p_RenewalIncreasePercent NUMERIC(7,4) DEFAULT NULL,
    IN p_RequiresSaleApproval_Clear BOOLEAN DEFAULT FALSE,
    IN p_RequiresSaleApproval BOOLEAN DEFAULT NULL,
    IN p_IsSellableNew BOOLEAN DEFAULT NULL,
    IN p_EditionNumber_Clear BOOLEAN DEFAULT FALSE,
    IN p_EditionNumber INTEGER DEFAULT NULL
)
RETURNS SETOF __mj_BizAppsOrders."vwProducts" AS
$$
DECLARE
    _v_row_count INTEGER;
BEGIN
    UPDATE __mj_BizAppsOrders."Product"
    SET
        "Name" = COALESCE(p_Name, "Name"),
        "SKU" = CASE WHEN p_SKU_Clear = TRUE THEN NULL ELSE COALESCE(p_SKU, "SKU") END,
        "ProductTypeID" = COALESCE(p_ProductTypeID, "ProductTypeID"),
        "ProductCategoryID" = COALESCE(p_ProductCategoryID, "ProductCategoryID"),
        "CompanyID" = COALESCE(p_CompanyID, "CompanyID"),
        "Status" = COALESCE(p_Status, "Status"),
        "SuccessorProductID" = CASE WHEN p_SuccessorProductID_Clear = TRUE THEN NULL ELSE COALESCE(p_SuccessorProductID, "SuccessorProductID") END,
        "AvailableFrom" = CASE WHEN p_AvailableFrom_Clear = TRUE THEN NULL ELSE COALESCE(p_AvailableFrom, "AvailableFrom") END,
        "AvailableTo" = CASE WHEN p_AvailableTo_Clear = TRUE THEN NULL ELSE COALESCE(p_AvailableTo, "AvailableTo") END,
        "RevenueRecognitionTypeID" = COALESCE(p_RevenueRecognitionTypeID, "RevenueRecognitionTypeID"),
        "StandaloneSellingPrice" = CASE WHEN p_StandaloneSellingPrice_Clear = TRUE THEN NULL ELSE COALESCE(p_StandaloneSellingPrice, "StandaloneSellingPrice") END,
        "SubscriptionTypeID" = CASE WHEN p_SubscriptionTypeID_Clear = TRUE THEN NULL ELSE COALESCE(p_SubscriptionTypeID, "SubscriptionTypeID") END,
        "IsTaxable" = CASE WHEN p_IsTaxable_Clear = TRUE THEN NULL ELSE COALESCE(p_IsTaxable, "IsTaxable") END,
        "Description" = CASE WHEN p_Description_Clear = TRUE THEN NULL ELSE COALESCE(p_Description, "Description") END,
        "TaxCategory" = CASE WHEN p_TaxCategory_Clear = TRUE THEN NULL ELSE COALESCE(p_TaxCategory, "TaxCategory") END,
        "EntitlementGrantTiming" = CASE WHEN p_EntitlementGrantTiming_Clear = TRUE THEN NULL ELSE COALESCE(p_EntitlementGrantTiming, "EntitlementGrantTiming") END,
        "EntitlementQuantityMode" = CASE WHEN p_EntitlementQuantityMode_Clear = TRUE THEN NULL ELSE COALESCE(p_EntitlementQuantityMode, "EntitlementQuantityMode") END,
        "EntitlementValidityMode" = CASE WHEN p_EntitlementValidityMode_Clear = TRUE THEN NULL ELSE COALESCE(p_EntitlementValidityMode, "EntitlementValidityMode") END,
        "PricingDriverClass" = CASE WHEN p_PricingDriverClass_Clear = TRUE THEN NULL ELSE COALESCE(p_PricingDriverClass, "PricingDriverClass") END,
        "MaxQuantityPerLine" = CASE WHEN p_MaxQuantityPerLine_Clear = TRUE THEN NULL ELSE COALESCE(p_MaxQuantityPerLine, "MaxQuantityPerLine") END,
        "SubscriptionFamilyID" = CASE WHEN p_SubscriptionFamilyID_Clear = TRUE THEN NULL ELSE COALESCE(p_SubscriptionFamilyID, "SubscriptionFamilyID") END,
        "RenewalIncreasePercent" = CASE WHEN p_RenewalIncreasePercent_Clear = TRUE THEN NULL ELSE COALESCE(p_RenewalIncreasePercent, "RenewalIncreasePercent") END,
        "RequiresSaleApproval" = CASE WHEN p_RequiresSaleApproval_Clear = TRUE THEN NULL ELSE COALESCE(p_RequiresSaleApproval, "RequiresSaleApproval") END,
        "IsSellableNew" = COALESCE(p_IsSellableNew, "IsSellableNew"),
        "EditionNumber" = CASE WHEN p_EditionNumber_Clear = TRUE THEN NULL ELSE COALESCE(p_EditionNumber, "EditionNumber") END,
        "__mj_UpdatedAt" = NOW()
    WHERE "ID" = p_ID;
    GET DIAGNOSTICS _v_row_count = ROW_COUNT;
    IF _v_row_count = 0 THEN
        RETURN;
    ELSE
        RETURN QUERY SELECT * FROM __mj_BizAppsOrders."vwProducts" WHERE "ID" = p_ID;
    END IF;
END;
$$ LANGUAGE plpgsql;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateProduct" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
