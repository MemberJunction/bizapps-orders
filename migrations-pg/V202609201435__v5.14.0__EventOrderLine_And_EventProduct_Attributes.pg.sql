-- =============================================================================
-- PostgreSQL counterpart of V202609201435__v5.14.0__EventOrderLine_And_EventProduct_Attributes.sql
-- Converted from T-SQL via MJ SQL conversion pipeline; 22 PL/pgSQL DO block(s)
-- hand-finished for PG 17 parity.
-- =============================================================================

-- ===================== DDL: Tables, PKs, Indexes =====================

-- =============================================================================
-- BizAppsOrders: EventOrderLine and EventProduct Operational Attributes
-- Expands EventProduct with EventFormat and VirtualMeetingUrl.
-- Expands EventOrderLine with AttendanceStatus, Badge tracking/overrides,
-- TicketTier, TableAssignment, SpecialRequests, and CheckInNotes.
-- =============================================================================

---------------------------------------------------------------------------
-- 1. Hand DDL: EventProduct Extensions
-- -------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."EventProduct"
 ADD COLUMN IF NOT EXISTS "EventFormat" VARCHAR(20) NOT NULL DEFAULT 'In-Person',
 ADD COLUMN IF NOT EXISTS "VirtualMeetingUrl" VARCHAR(1000) NULL;

---------------------------------------------------------------------------
-- 2. Hand DDL: EventOrderLine Extensions
-- -------------------------------------------------------------------------
ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
 ADD COLUMN IF NOT EXISTS "AttendanceStatus" VARCHAR(20) NOT NULL DEFAULT 'Registered',
 ADD COLUMN IF NOT EXISTS "BadgePrintedAt" TIMESTAMPTZ NULL,
 ADD COLUMN IF NOT EXISTS "BadgeName" VARCHAR(200) NULL,
 ADD COLUMN IF NOT EXISTS "BadgeCompany" VARCHAR(200) NULL,
 ADD COLUMN IF NOT EXISTS "BadgeTitle" VARCHAR(200) NULL,
 ADD COLUMN IF NOT EXISTS "TicketTier" VARCHAR(50) NULL,
 ADD COLUMN IF NOT EXISTS "TableAssignment" VARCHAR(100) NULL,
 ADD COLUMN IF NOT EXISTS "SpecialRequests" VARCHAR(2000) NULL,
 ADD COLUMN IF NOT EXISTS "CheckInNotes" VARCHAR(2000) NULL;


-- ===================== Data (INSERT/UPDATE/DELETE) =====================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651' AND "Name" = 'EventFormat'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('7CE7EF27-614C-49E0-A853-B4D809DA8DA8', 'B090A662-A97A-4748-B109-2FA716C14651', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651') + 1,
        'EventFormat', 'Event Format', 'Event delivery format: In-Person, Virtual, or Hybrid.', 'TEXT', 20, 0, 0, FALSE, 'In-Person', FALSE, FALSE, FALSE, TRUE, 'List');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651' AND "Name" = 'VirtualMeetingUrl'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('ADCB7B7A-EE6B-46ED-B1A8-251DD1B75C9F', 'B090A662-A97A-4748-B109-2FA716C14651', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = 'B090A662-A97A-4748-B109-2FA716C14651') + 1,
        'VirtualMeetingUrl', 'Virtual Meeting URL', 'Meeting/broadcast URL for virtual or hybrid event sessions.', 'TEXT', 1000, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'AttendanceStatus'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('5214C1CF-7583-469C-AA86-D1699063A784', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'AttendanceStatus', 'Attendance Status', 'Attendee operational lifecycle status: Registered, Attended, No Show, or Cancelled.', 'TEXT', 20, 0, 0, FALSE, 'Registered', FALSE, FALSE, FALSE, TRUE, 'List');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'BadgePrintedAt'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('C9D3AE18-4B44-4922-B9FE-FC0AE1CAD64F', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'BadgePrintedAt', 'Badge Printed At', 'Timestamp when attendee credential badge was printed.', 'TIMESTAMPTZ', 10, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'BadgeName'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('5FB43DE9-CF79-4EE7-B748-F6E9B4C955D6', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'BadgeName', 'Badge Name', 'Preferred attendee name override for badge printing.', 'TEXT', 200, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'BadgeCompany'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('CF34C03B-6BA3-4E4B-BD78-3F543D61A1BD', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'BadgeCompany', 'Badge Company', 'Organization or company name to display on the badge.', 'TEXT', 200, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'BadgeTitle'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('4CC43868-1C9C-4FB0-88FC-6D86EDF9F757', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'BadgeTitle', 'Badge Title', 'Job title to display on attendee credential badge.', 'TEXT', 200, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'TicketTier'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('07C0E921-33B3-4E09-BA90-024EDBD735E9', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'TicketTier', 'Ticket Tier', 'Ticket or registration tier: General, VIP, Speaker, Sponsor, Exhibitor, Staff, Student.', 'TEXT', 50, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'TableAssignment'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('6BA040BB-AF6A-44D0-9E02-67F4EEE08C8B', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'TableAssignment', 'Table Assignment', 'Table or seating assignment for seated meals, banquets, or breakout tracks.', 'TEXT', 100, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'SpecialRequests'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('41857F61-7B32-4818-A8BC-15550ED6175A', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'SpecialRequests', 'Special Requests', 'Accessibility and accommodation requests (wheelchair seating, ASL interpretation, etc.).', 'TEXT', 2000, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6' AND "Name" = 'CheckInNotes'
    ) THEN
        INSERT INTO __mj."EntityField"
        ("ID", "EntityID", "Sequence", "Name", "DisplayName", "Description", "Type", "Length", "Precision", "Scale", "AllowsNull", "DefaultValue", "AutoIncrement", "IsPrimaryKey", "IsUnique", "IncludeInGeneratedForm", "ValueListType")
        VALUES
        ('2DBF3F35-FC36-4DDD-B39E-E560770EAAF7', '90A1060F-35D6-44A7-9076-A9053BBF60E6', (SELECT COALESCE(MAX("Sequence"), 0) FROM __mj."EntityField" WHERE "EntityID" = '90A1060F-35D6-44A7-9076-A9053BBF60E6') + 1,
        'CheckInNotes', 'Check-In Notes', 'Staff notes taken during check-in or on-site event operations.', 'TEXT', 2000, 0, 0, TRUE, NULL, FALSE, FALSE, FALSE, TRUE, 'None');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityFieldValue" WHERE "EntityFieldID" = '7CE7EF27-614C-49E0-A853-B4D809DA8DA8' AND "Value" = 'In-Person'
    ) THEN
        INSERT INTO __mj."EntityFieldValue" ("ID", "EntityFieldID", "Sequence", "Value", "Code")
        VALUES ('89A2C186-2F24-49FB-9B44-B0D393FC8D02', '7CE7EF27-614C-49E0-A853-B4D809DA8DA8', 1, 'In-Person', 'In-Person');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityFieldValue" WHERE "EntityFieldID" = '7CE7EF27-614C-49E0-A853-B4D809DA8DA8' AND "Value" = 'Virtual'
    ) THEN
        INSERT INTO __mj."EntityFieldValue" ("ID", "EntityFieldID", "Sequence", "Value", "Code")
        VALUES ('E0C691D7-876D-463C-89F5-460BC533911B', '7CE7EF27-614C-49E0-A853-B4D809DA8DA8', 2, 'Virtual', 'Virtual');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityFieldValue" WHERE "EntityFieldID" = '7CE7EF27-614C-49E0-A853-B4D809DA8DA8' AND "Value" = 'Hybrid'
    ) THEN
        INSERT INTO __mj."EntityFieldValue" ("ID", "EntityFieldID", "Sequence", "Value", "Code")
        VALUES ('9F13F050-8186-4E3E-8FF5-137439A028B7', '7CE7EF27-614C-49E0-A853-B4D809DA8DA8', 3, 'Hybrid', 'Hybrid');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityFieldValue" WHERE "EntityFieldID" = '5214C1CF-7583-469C-AA86-D1699063A784' AND "Value" = 'Registered'
    ) THEN
        INSERT INTO __mj."EntityFieldValue" ("ID", "EntityFieldID", "Sequence", "Value", "Code")
        VALUES ('4552341E-F7AD-4C47-BE41-AD38A1EDAA6D', '5214C1CF-7583-469C-AA86-D1699063A784', 1, 'Registered', 'Registered');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityFieldValue" WHERE "EntityFieldID" = '5214C1CF-7583-469C-AA86-D1699063A784' AND "Value" = 'Attended'
    ) THEN
        INSERT INTO __mj."EntityFieldValue" ("ID", "EntityFieldID", "Sequence", "Value", "Code")
        VALUES (gen_random_uuid(), '5214C1CF-7583-469C-AA86-D1699063A784', 2, 'Attended', 'Attended');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityFieldValue" WHERE "EntityFieldID" = '5214C1CF-7583-469C-AA86-D1699063A784' AND "Value" = 'No Show'
    ) THEN
        INSERT INTO __mj."EntityFieldValue" ("ID", "EntityFieldID", "Sequence", "Value", "Code")
        VALUES (gen_random_uuid(), '5214C1CF-7583-469C-AA86-D1699063A784', 3, 'No Show', 'No Show');
    END IF;
END $$;

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM __mj."EntityFieldValue" WHERE "EntityFieldID" = '5214C1CF-7583-469C-AA86-D1699063A784' AND "Value" = 'Cancelled'
    ) THEN
        INSERT INTO __mj."EntityFieldValue" ("ID", "EntityFieldID", "Sequence", "Value", "Code")
        VALUES (gen_random_uuid(), '5214C1CF-7583-469C-AA86-D1699063A784', 4, 'Cancelled', 'Cancelled');
    END IF;
END $$;


-- ===================== FK & CHECK Constraints =====================


-- Flush any pending deferred trigger events from prior DML so DDL below can proceed.
SET CONSTRAINTS ALL IMMEDIATE;

ALTER TABLE __mj_BizAppsOrders."EventProduct"
 ADD CONSTRAINT "CK_EventProduct_EventFormat"
        CHECK ("EventFormat" IN ('In-Person', 'Virtual', 'Hybrid')) NOT VALID;

ALTER TABLE __mj_BizAppsOrders."EventOrderLine"
 ADD CONSTRAINT "CK_EventOrderLine_AttendanceStatus"
        CHECK ("AttendanceStatus" IN ('Registered', 'Attended', 'No Show', 'Cancelled')) NOT VALID;


-- ===================== Grants =====================

DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEventProduct" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEventProduct" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spCreateEventOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
DO $$ BEGIN GRANT EXECUTE ON FUNCTION __mj_BizAppsOrders."spUpdateEventOrderLine" TO "cdp_Developer", "cdp_Integration"; EXCEPTION WHEN others THEN NULL; END $$;
-- ===================== Comments =====================

COMMENT ON COLUMN __mj_BizAppsOrders."EventProduct"."EventFormat" IS 'Event delivery format: In-Person, Virtual, or Hybrid.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventProduct"."VirtualMeetingUrl" IS 'Meeting/broadcast URL for virtual or hybrid event sessions (Zoom, Teams, etc.).';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."AttendanceStatus" IS 'Attendee operational lifecycle status: Registered, Attended, No Show, or Cancelled.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."BadgePrintedAt" IS 'Timestamp when the attendee credential badge was printed at registration desk or kiosk.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."BadgeName" IS 'Preferred attendee name override for badge printing (e.g. nickname or chosen name).';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."BadgeCompany" IS 'Organization or company name to display on the badge if different from primary organization.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."BadgeTitle" IS 'Job title to display on attendee credential badge.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."TicketTier" IS 'Ticket or registration tier: General, VIP, Speaker, Sponsor, Exhibitor, Staff, Student.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."TableAssignment" IS 'Table or seating assignment for seated meals, banquets, or breakout tracks.';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."SpecialRequests" IS 'Accessibility and accommodation requests (wheelchair seating, ASL interpretation, etc.).';

COMMENT ON COLUMN __mj_BizAppsOrders."EventOrderLine"."CheckInNotes" IS 'Staff notes taken during check-in or on-site event operations.';


-- ===================== Other =====================

-- NOTE: unrecognized batch type (UNKNOWN) — passed through as-is
-- =============================================================================
-- GENERATED BY MemberJunction CodeGen — DO NOT EDIT BY HAND
-- =============================================================================

---------------------------------------------------------------------------
-- 3. Base Views Rebuild
-- -------------------------------------------------------------------------
DROP VIEW IF EXISTS __mj_BizAppsOrders."vwEventProducts" CASCADE;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwEventProducts"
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
    mjBizAppsCommonAddress_VenueAddressID."Line1" AS "VenueAddress"
FROM
    __mj_BizAppsOrders."EventProduct" AS e
INNER JOIN
    __mj_BizAppsOrders."Product" AS __mj_isa_p1
  ON
    "e"."ID" = __mj_isa_p1."ID"
LEFT OUTER JOIN
    __mj_BizAppsCommon."Address" AS mjBizAppsCommonAddress_VenueAddressID
  ON
    "e"."VenueAddressID" = mjBizAppsCommonAddress_VenueAddressID."ID";

-- NOTE: unrecognized batch type (UNKNOWN) — passed through as-is
DROP VIEW IF EXISTS __mj_BizAppsOrders."vwEventOrderLines" CASCADE;
CREATE OR REPLACE VIEW __mj_BizAppsOrders."vwEventOrderLines"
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
    mjBizAppsCommonPerson_PersonID."DisplayName" AS "Person"
FROM
    __mj_BizAppsOrders."EventOrderLine" AS e
INNER JOIN
    __mj_BizAppsOrders."OrderLine" AS __mj_isa_p1
  ON
    "e"."ID" = __mj_isa_p1."ID"
INNER JOIN
    __mj_BizAppsCommon."Person" AS mjBizAppsCommonPerson_PersonID
  ON
    "e"."PersonID" = mjBizAppsCommonPerson_PersonID."ID";

-- NOTE: unrecognized batch type (UNKNOWN) — passed through as-is
---------------------------------------------------------------------------
-- 4. Stored Procedures: EventProduct
-- -------------------------------------------------------------------------
-- SKIPPED: CodeGen CRUD procedures (regenerated natively by mj codegen on PostgreSQL)
