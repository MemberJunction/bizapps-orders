-- =============================================================================================
-- BizApps Orders v7.1.x -- Metadata_Sync
-- =============================================================================================
-- Ships the substantive metadata/ changes since v7.0.0 that no migration writes:
--   1. Queries 'Party Order Lifetime' (8FCC8439-03ED-4426-A289-C9B8973D6560) and 'Party Orders
--      Overview' (4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23): new SQL reading the business day from the
--      scalar fnBusinessDayOf(SYSDATETIMEOFFSET()) (#1225), their regenerated Query Fields and Query
--      Parameters, and a Query Permission each for the Developer and Integration roles.
--   2. EntityField.Configuration Hierarchy.IsHierarchy=false on the six self-referencing FKs that
--      are reversal or succession pointers, not trees (#1226): Order Lines.ReversesOrderLineID,
--      Order Headers.ReversesOrderHeaderID, Payment Headers.ReversesPaymentHeaderID,
--      Products.SuccessorProductID, Subscriptions.MigratesFromSubscriptionID and
--      Subscriptions.MigratesToSubscriptionID.
--   3. ApplicationSetting 'RefundApproverRole' (495299D2-D154-4F0B-9C9B-A4A3D7CDE526): the Comments
--      text #355 rewrote, which the v7.0.x seed did not carry.
--
-- Generated, not hand-written: a database built from migrations alone (MJ core v6.3.0-edge.4,
-- bizapps-common, -tasks, -accounting, then this app through V202612170200), then `mj sync push`
-- of metadata/ with SQL logging on. Edits to the log: core references [__mj] are written as
-- [${mjSchema}]; the logger's banners are dropped; and two saves are left out, of Components
-- 'OrdersRevenuePipeline' and 'OrdersFulfillmentExceptions', whose Specification differs from what
-- V202612170100 wrote only in whitespace. The __mj_BizApps* names below are inside saved-query SQL.
-- One GO is added before the first Queries save. Without it, MJ's PostgreSQL converter
-- (`mj migrate convert --split`) wrote 38 of this file's 48 saves; with it, all 48. Which saves
-- it drops depends on the file's layout, not its statements.
--
-- Creates are guarded by ID (create, else update), as the logger writes them.
-- =============================================================================================

-- Save MJ: Application Settings (core SP call only)
DECLARE @Comments_8317e35cda86 NVARCHAR(MAX),
@ID_8317e35cda86 UNIQUEIDENTIFIER
SET
  @Comments_8317e35cda86 = N'The NAME of the MJ role whose holders approve a refund at or below RefundApprovalThreshold (bc-aidp-next-golive#320, #355), never their own. Empty, the company approver approves every refund while the threshold is set. A name that is not a role refuses every refund request that reads it, with a message naming this setting.'
SET
  @ID_8317e35cda86 = '495299D2-D154-4F0B-9C9B-A4A3D7CDE526' EXEC [${mjSchema}].spUpdateApplicationSetting @Comments = @Comments_8317e35cda86,
  @ID = @ID_8317e35cda86;

GO

-- Save MJ: Queries (core SP call only)
DECLARE @SQL_72a06f7b9134 NVARCHAR(MAX),
@ExtractedSQLHash_72a06f7b9134 NVARCHAR(64),
@ExtractionStatus_72a06f7b9134 NVARCHAR(20),
@ID_72a06f7b9134 UNIQUEIDENTIFIER
SET
  @SQL_72a06f7b9134 = N'-- One-row party lifetime for the Person / Organization form header.
-- PartyKind is only used in Nunjucks branches — it never touches SQL text.
-- PartyID is quoted via sqlString.
-- Years are counted to the BUSINESS day, not the UTC one, which turns the year
-- over on Dec 31 evening for anyone west of Greenwich.
-- Today comes from the scalar fnBusinessDayOf(now) in a derived table, not FROM fnBusinessToday():
-- MJ 6.3''s saved-query relation gate lets a non-admin read only registered entities and refuses a
-- table function in FROM, so the run was refused before it read a row (#1225). fnBusinessDayOf
-- reads the zone from fnBusinessToday itself, so the two name the same day.
SELECT
    ISNULL(o.OrderCount, 0) AS OrderCount,
    ISNULL(o.OpenCount, 0) AS OpenCount,
    ISNULL(o.OverdueCount, 0) AS OverdueCount,
    ISNULL(o.LifetimeValue, 0) AS LifetimeValue,
    o.FirstOrderDate,
    CASE
        WHEN o.FirstOrderDate IS NULL THEN NULL
        ELSE DATEDIFF(year, o.FirstOrderDate, bt.Today)
    END AS YearsAsCustomer,
    ISNULL(s.ActiveSubCount, 0) AS ActiveSubCount
FROM (SELECT [__mj_BizAppsCommon].[fnBusinessDayOf](SYSDATETIMEOFFSET()) AS Today) AS bt
OUTER APPLY (
    SELECT
        COUNT(*) AS OrderCount,
        SUM(CASE WHEN ISNULL(h.IsOverdue, 0) = 1 OR ISNULL(h.Balance, 0) > 0 THEN 1 ELSE 0 END) AS OpenCount,
        SUM(CASE WHEN ISNULL(h.IsOverdue, 0) = 1 THEN 1 ELSE 0 END) AS OverdueCount,
        SUM(ISNULL(h.TotalGross, 0)) AS LifetimeValue,
        MIN(h.OrderDate) AS FirstOrderDate
    FROM [__mj_BizAppsOrders].vwOrderHeaders h
    WHERE h.Status <> N''Voided''
      {% if PartyKind == "person" %}
      AND h.BillToPersonID = {{ PartyID | sqlString }}
      {% else %}
      AND h.BillToOrganizationID = {{ PartyID | sqlString }}
      {% endif %}
) o
OUTER APPLY (
    SELECT COUNT(*) AS ActiveSubCount
    FROM [__mj_BizAppsOrders].vwSubscriptions sub
    WHERE sub.Status = N''Active''
      {% if PartyKind == "person" %}
      AND sub.BeneficiaryPersonID = {{ PartyID | sqlString }}
      {% else %}
      AND sub.HolderOrganizationID = {{ PartyID | sqlString }}
      {% endif %}
) s;
'
SET
  @ExtractedSQLHash_72a06f7b9134 = N'f5dfba98492fac575450b5d993b76752641d30b2440d170ed44174446b371e6a'
SET
  @ExtractionStatus_72a06f7b9134 = N'OK'
SET
  @ID_72a06f7b9134 = '8FCC8439-03ED-4426-A289-C9B8973D6560' EXEC [${mjSchema}].spUpdateQuery @SQL = @SQL_72a06f7b9134,
  @ExtractedSQLHash = @ExtractedSQLHash_72a06f7b9134,
  @ExtractionStatus = @ExtractionStatus_72a06f7b9134,
  @ID = @ID_72a06f7b9134;

-- Save MJ: Query Fields (core SP call only)
DECLARE @SQLBaseType_53b3a9696239 NVARCHAR(50),
@SQLFullType_53b3a9696239 NVARCHAR(100),
@ID_53b3a9696239 UNIQUEIDENTIFIER
SET
  @SQLBaseType_53b3a9696239 = N'int'
SET
  @SQLFullType_53b3a9696239 = N'int'
SET
  @ID_53b3a9696239 = 'E6EE8F25-3796-416B-A5F1-19E08D1FB3DF' EXEC [${mjSchema}].spUpdateQueryField @SQLBaseType = @SQLBaseType_53b3a9696239,
  @SQLFullType = @SQLFullType_53b3a9696239,
  @ID = @ID_53b3a9696239;

-- Save MJ: Query Fields (core SP call only)
DECLARE @SQLBaseType_6cae85875cb4 NVARCHAR(50),
@SQLFullType_6cae85875cb4 NVARCHAR(100),
@ID_6cae85875cb4 UNIQUEIDENTIFIER
SET
  @SQLBaseType_6cae85875cb4 = N'int'
SET
  @SQLFullType_6cae85875cb4 = N'int'
SET
  @ID_6cae85875cb4 = 'B2CC8054-8978-4F66-831B-09FCF5A85292' EXEC [${mjSchema}].spUpdateQueryField @SQLBaseType = @SQLBaseType_6cae85875cb4,
  @SQLFullType = @SQLFullType_6cae85875cb4,
  @ID = @ID_6cae85875cb4;

-- Save MJ: Query Fields (core SP call only)
DECLARE @SQLBaseType_3e1ed5266a06 NVARCHAR(50),
@SQLFullType_3e1ed5266a06 NVARCHAR(100),
@ID_3e1ed5266a06 UNIQUEIDENTIFIER
SET
  @SQLBaseType_3e1ed5266a06 = N'int'
SET
  @SQLFullType_3e1ed5266a06 = N'int'
SET
  @ID_3e1ed5266a06 = '2BE22AD8-D5CF-43A9-983E-7E7E5F47AE1F' EXEC [${mjSchema}].spUpdateQueryField @SQLBaseType = @SQLBaseType_3e1ed5266a06,
  @SQLFullType = @SQLFullType_3e1ed5266a06,
  @ID = @ID_3e1ed5266a06;

-- Save MJ: Query Fields (core SP call only)
DECLARE @SQLBaseType_a0feccaa7951 NVARCHAR(50),
@SQLFullType_a0feccaa7951 NVARCHAR(100),
@ID_a0feccaa7951 UNIQUEIDENTIFIER
SET
  @SQLBaseType_a0feccaa7951 = N'decimal'
SET
  @SQLFullType_a0feccaa7951 = N'decimal(38,2)'
SET
  @ID_a0feccaa7951 = 'B0AF2DB4-5C11-42D9-8CD0-E7E0D6B0EF3D' EXEC [${mjSchema}].spUpdateQueryField @SQLBaseType = @SQLBaseType_a0feccaa7951,
  @SQLFullType = @SQLFullType_a0feccaa7951,
  @ID = @ID_a0feccaa7951;

-- Save MJ: Query Fields (core SP call only)
DECLARE @SQLBaseType_a73c9e7ba6d9 NVARCHAR(50),
@SQLFullType_a73c9e7ba6d9 NVARCHAR(100),
@SourceFieldName_a73c9e7ba6d9 NVARCHAR(255),
@IsComputed_a73c9e7ba6d9 BIT,
@IsNullable_a73c9e7ba6d9 BIT,
@ID_a73c9e7ba6d9 UNIQUEIDENTIFIER
SET
  @SQLBaseType_a73c9e7ba6d9 = N'date'
SET
  @SQLFullType_a73c9e7ba6d9 = N'date'
SET
  @IsComputed_a73c9e7ba6d9 = 1
SET
  @IsNullable_a73c9e7ba6d9 = 1
SET
  @ID_a73c9e7ba6d9 = '946E2686-8188-47A5-8756-D86304BBED34' EXEC [${mjSchema}].spUpdateQueryField @SQLBaseType = @SQLBaseType_a73c9e7ba6d9,
  @SQLFullType = @SQLFullType_a73c9e7ba6d9,
  @SourceFieldName = @SourceFieldName_a73c9e7ba6d9,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_a73c9e7ba6d9,
  @IsNullable = @IsNullable_a73c9e7ba6d9,
  @ID = @ID_a73c9e7ba6d9;

-- Save MJ: Query Fields (core SP call only)
DECLARE @SQLBaseType_e06c0875cef1 NVARCHAR(50),
@SQLFullType_e06c0875cef1 NVARCHAR(100),
@IsNullable_e06c0875cef1 BIT,
@ID_e06c0875cef1 UNIQUEIDENTIFIER
SET
  @SQLBaseType_e06c0875cef1 = N'int'
SET
  @SQLFullType_e06c0875cef1 = N'int'
SET
  @IsNullable_e06c0875cef1 = 1
SET
  @ID_e06c0875cef1 = '6E05ED20-ABCB-4F48-833D-BAD0DC0BFBF0' EXEC [${mjSchema}].spUpdateQueryField @SQLBaseType = @SQLBaseType_e06c0875cef1,
  @SQLFullType = @SQLFullType_e06c0875cef1,
  @IsNullable = @IsNullable_e06c0875cef1,
  @ID = @ID_e06c0875cef1;

-- Save MJ: Query Fields (core SP call only)
DECLARE @SQLBaseType_a885e9909a95 NVARCHAR(50),
@SQLFullType_a885e9909a95 NVARCHAR(100),
@ID_a885e9909a95 UNIQUEIDENTIFIER
SET
  @SQLBaseType_a885e9909a95 = N'int'
SET
  @SQLFullType_a885e9909a95 = N'int'
SET
  @ID_a885e9909a95 = 'DC4994F3-11FE-45D2-9949-212CD0F6B99E' EXEC [${mjSchema}].spUpdateQueryField @SQLBaseType = @SQLBaseType_a885e9909a95,
  @SQLFullType = @SQLFullType_a885e9909a95,
  @ID = @ID_a885e9909a95;

-- Save MJ: Query Parameters (core SP call only)
DECLARE @DetectionMethod_3fdf2e93f87a NVARCHAR(50),
@ID_3fdf2e93f87a UNIQUEIDENTIFIER
SET
  @DetectionMethod_3fdf2e93f87a = N'Parser'
SET
  @ID_3fdf2e93f87a = 'F4C53864-B4B1-4E6D-9D60-F359040AD53F' EXEC [${mjSchema}].spUpdateQueryParameter @DetectionMethod = @DetectionMethod_3fdf2e93f87a,
  @ID = @ID_3fdf2e93f87a;

-- Save MJ: Query Parameters (core SP call only)
DECLARE @DetectionMethod_318ead5285ce NVARCHAR(50),
@ID_318ead5285ce UNIQUEIDENTIFIER
SET
  @DetectionMethod_318ead5285ce = N'Parser'
SET
  @ID_318ead5285ce = '232205A9-0ED8-4632-8384-60A24CCC7698' EXEC [${mjSchema}].spUpdateQueryParameter @DetectionMethod = @DetectionMethod_318ead5285ce,
  @ID = @ID_318ead5285ce;

GO

-- Save MJ: Queries (core SP call only)
DECLARE @DefinitionFingerprint_72a06f7b9134 NVARCHAR(100),
@ID_72a06f7b9134 UNIQUEIDENTIFIER
SET
  @DefinitionFingerprint_72a06f7b9134 = N'c4136926d1b2ff2431037758c2a06558f56a9179e1c4e562f5096a229cf62739'
SET
  @ID_72a06f7b9134 = '8FCC8439-03ED-4426-A289-C9B8973D6560' EXEC [${mjSchema}].spUpdateQuery @DefinitionFingerprint = @DefinitionFingerprint_72a06f7b9134,
  @ID = @ID_72a06f7b9134;

-- Save MJ: Query Permissions (core SP call only)
DECLARE @ID_64d32dfae29a UNIQUEIDENTIFIER,
@QueryID_64d32dfae29a UNIQUEIDENTIFIER,
@RoleID_64d32dfae29a UNIQUEIDENTIFIER
SET
  @ID_64d32dfae29a = '0594B5FC-FFD9-46EB-A983-5F27F375DFB9'
SET
  @QueryID_64d32dfae29a = '8FCC8439-03ED-4426-A289-C9B8973D6560'
SET
  @RoleID_64d32dfae29a = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[Role]
    WHERE
      LOWER([Name]) = LOWER(N'Developer')
  ) IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryPermission]
    WHERE
      [ID] = @ID_64d32dfae29a
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryPermission @ID = @ID_64d32dfae29a,
  @QueryID = @QueryID_64d32dfae29a,
  @RoleID = @RoleID_64d32dfae29a
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryPermission @ID = @ID_64d32dfae29a,
  @QueryID = @QueryID_64d32dfae29a,
  @RoleID = @RoleID_64d32dfae29a
END;

-- Save MJ: Query Permissions (core SP call only)
DECLARE @ID_c45532d9f687 UNIQUEIDENTIFIER,
@QueryID_c45532d9f687 UNIQUEIDENTIFIER,
@RoleID_c45532d9f687 UNIQUEIDENTIFIER
SET
  @ID_c45532d9f687 = 'E7563ABB-AACB-48A6-A17A-4A1DD12081A9'
SET
  @QueryID_c45532d9f687 = '8FCC8439-03ED-4426-A289-C9B8973D6560'
SET
  @RoleID_c45532d9f687 = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[Role]
    WHERE
      LOWER([Name]) = LOWER(N'Integration')
  ) IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryPermission]
    WHERE
      [ID] = @ID_c45532d9f687
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryPermission @ID = @ID_c45532d9f687,
  @QueryID = @QueryID_c45532d9f687,
  @RoleID = @RoleID_c45532d9f687
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryPermission @ID = @ID_c45532d9f687,
  @QueryID = @QueryID_c45532d9f687,
  @RoleID = @RoleID_c45532d9f687
END;

-- Save MJ: Queries (core SP call only)
DECLARE @SQL_a2a54cbd9725 NVARCHAR(MAX),
@ExtractedSQLHash_a2a54cbd9725 NVARCHAR(64),
@ExtractionStatus_a2a54cbd9725 NVARCHAR(20),
@ID_a2a54cbd9725 UNIQUEIDENTIFIER
SET
  @SQL_a2a54cbd9725 = N'-- Single-query party orders overview bundle for Person and Organization forms.
-- Returns all overview KPI figures, 6-month spend trajectory, recent orders, and active subscriptions in one shot.
-- PartyKind is only used in Nunjucks branches — it never touches SQL text.
-- PartyID is quoted via sqlString.
-- "Now" is the BUSINESS day, not the UTC clock: the UTC day is already tomorrow
-- for the whole American evening, which moved the six-month window a month ahead on the last
-- evening of every month and turned the customer-years over on Dec 31.
-- Today comes from the scalar fnBusinessDayOf(now) in a derived table, not FROM fnBusinessToday():
-- MJ 6.3''s saved-query relation gate lets a non-admin read only registered entities and refuses a
-- table function in FROM, so the run was refused before it read a row (#1225). fnBusinessDayOf
-- reads the zone from fnBusinessToday itself, so the two name the same day. The month window below reuses
-- bt.Today so the query has one "today".
SELECT
    ISNULL(o.OrderCount, 0) AS OrderCount,
    ISNULL(o.OpenCount, 0) AS OpenCount,
    ISNULL(o.OverdueCount, 0) AS OverdueCount,
    ISNULL(o.LifetimeValue, 0) AS LifetimeValue,
    CASE 
        WHEN ISNULL(o.OrderCount, 0) > 0 THEN ISNULL(o.LifetimeValue, 0) / o.OrderCount
        ELSE 0
    END AS AvgOrderValue,
    o.FirstOrderDate,
    CASE
        WHEN o.FirstOrderDate IS NULL THEN NULL
        ELSE DATEDIFF(year, o.FirstOrderDate, bt.Today)
    END AS YearsAsCustomer,
    ISNULL(s.ActiveSubCount, 0) AS ActiveSubCount,
    r.RecentOrdersJson,
    sub_agg.ActiveSubscriptionsJson,
    traj.MonthlyTrajectoryJson
FROM (SELECT [__mj_BizAppsCommon].[fnBusinessDayOf](SYSDATETIMEOFFSET()) AS Today) AS bt
OUTER APPLY (
    SELECT
        COUNT(*) AS OrderCount,
        SUM(CASE WHEN ISNULL(h.IsOverdue, 0) = 1 OR ISNULL(h.Balance, 0) > 0 THEN 1 ELSE 0 END) AS OpenCount,
        SUM(CASE WHEN ISNULL(h.IsOverdue, 0) = 1 THEN 1 ELSE 0 END) AS OverdueCount,
        SUM(ISNULL(h.TotalGross, 0)) AS LifetimeValue,
        MIN(h.OrderDate) AS FirstOrderDate
    FROM [__mj_BizAppsOrders].vwOrderHeaders h
    WHERE h.Status <> N''Voided''
      {% if PartyKind == "person" %}
      AND h.BillToPersonID = {{ PartyID | sqlString }}
      {% else %}
      AND h.BillToOrganizationID = {{ PartyID | sqlString }}
      {% endif %}
) o
OUTER APPLY (
    SELECT COUNT(*) AS ActiveSubCount
    FROM [__mj_BizAppsOrders].vwSubscriptions sub
    WHERE sub.Status = N''Active''
      {% if PartyKind == "person" %}
      AND sub.BeneficiaryPersonID = {{ PartyID | sqlString }}
      {% else %}
      AND sub.HolderOrganizationID = {{ PartyID | sqlString }}
      {% endif %}
) s
OUTER APPLY (
    SELECT (
        SELECT TOP 6
            h.ID,
            h.OrderNumber,
            h.OrderDate,
            h.Status,
            h.IsOverdue,
            ISNULL(h.TotalGross, 0) AS TotalGross,
            ISNULL(h.AmountPaid, 0) AS AmountPaid,
            ISNULL(h.Balance, 0) AS Balance
        FROM [__mj_BizAppsOrders].vwOrderHeaders h
        WHERE h.Status <> N''Voided''
          {% if PartyKind == "person" %}
          AND h.BillToPersonID = {{ PartyID | sqlString }}
          {% else %}
          AND h.BillToOrganizationID = {{ PartyID | sqlString }}
          {% endif %}
        ORDER BY h.OrderDate DESC
        FOR JSON PATH
    ) AS RecentOrdersJson
) r
OUTER APPLY (
    SELECT (
        SELECT TOP 4
            sub.ID,
            sub.SubscriptionNumber,
            sub.Product,
            sub.SubscriptionType,
            sub.Status,
            sub.StartDate,
            sub.EndDate,
            sub.AutoRenew
        FROM [__mj_BizAppsOrders].vwSubscriptions sub
        WHERE sub.Status = N''Active''
          {% if PartyKind == "person" %}
          AND sub.BeneficiaryPersonID = {{ PartyID | sqlString }}
          {% else %}
          AND sub.HolderOrganizationID = {{ PartyID | sqlString }}
          {% endif %}
        ORDER BY sub.StartDate DESC
        FOR JSON PATH
    ) AS ActiveSubscriptionsJson
) sub_agg
OUTER APPLY (
    SELECT (
        SELECT
            m.MonthOffset,
            m.MonthLabel,
            m.MonthShort,
            ISNULL(SUM(h.TotalGross), 0) AS Amount
        FROM (SELECT bt.Today AS Today) AS mbt
        CROSS APPLY (
            SELECT 0 AS MonthOffset, FORMAT(DATEADD(month, 0, mbt.Today), ''yyyy-MM'') AS MonthKey, FORMAT(DATEADD(month, 0, mbt.Today), ''MMMM yyyy'') AS MonthLabel, FORMAT(DATEADD(month, 0, mbt.Today), ''MMM'') AS MonthShort
            UNION ALL SELECT 1, FORMAT(DATEADD(month, -1, mbt.Today), ''yyyy-MM''), FORMAT(DATEADD(month, -1, mbt.Today), ''MMMM yyyy''), FORMAT(DATEADD(month, -1, mbt.Today), ''MMM'')
            UNION ALL SELECT 2, FORMAT(DATEADD(month, -2, mbt.Today), ''yyyy-MM''), FORMAT(DATEADD(month, -2, mbt.Today), ''MMMM yyyy''), FORMAT(DATEADD(month, -2, mbt.Today), ''MMM'')
            UNION ALL SELECT 3, FORMAT(DATEADD(month, -3, mbt.Today), ''yyyy-MM''), FORMAT(DATEADD(month, -3, mbt.Today), ''MMMM yyyy''), FORMAT(DATEADD(month, -3, mbt.Today), ''MMM'')
            UNION ALL SELECT 4, FORMAT(DATEADD(month, -4, mbt.Today), ''yyyy-MM''), FORMAT(DATEADD(month, -4, mbt.Today), ''MMMM yyyy''), FORMAT(DATEADD(month, -4, mbt.Today), ''MMM'')
            UNION ALL SELECT 5, FORMAT(DATEADD(month, -5, mbt.Today), ''yyyy-MM''), FORMAT(DATEADD(month, -5, mbt.Today), ''MMMM yyyy''), FORMAT(DATEADD(month, -5, mbt.Today), ''MMM'')
        ) m
        LEFT JOIN [__mj_BizAppsOrders].vwOrderHeaders h
          ON FORMAT(h.OrderDate, ''yyyy-MM'') = m.MonthKey
          AND h.Status <> N''Voided''
          {% if PartyKind == "person" %}
          AND h.BillToPersonID = {{ PartyID | sqlString }}
          {% else %}
          AND h.BillToOrganizationID = {{ PartyID | sqlString }}
          {% endif %}
        GROUP BY m.MonthOffset, m.MonthLabel, m.MonthShort
        ORDER BY m.MonthOffset DESC
        FOR JSON PATH
    ) AS MonthlyTrajectoryJson
) traj;
'
SET
  @ExtractedSQLHash_a2a54cbd9725 = N'9609dfc17e96b957fa16b26fce52fdddddefffc2125101a3328503d76078f745'
SET
  @ExtractionStatus_a2a54cbd9725 = N'OK'
SET
  @ID_a2a54cbd9725 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23' EXEC [${mjSchema}].spUpdateQuery @SQL = @SQL_a2a54cbd9725,
  @ExtractedSQLHash = @ExtractedSQLHash_a2a54cbd9725,
  @ExtractionStatus = @ExtractionStatus_a2a54cbd9725,
  @ID = @ID_a2a54cbd9725;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_4da52e0f5d8c UNIQUEIDENTIFIER,
@QueryID_4da52e0f5d8c UNIQUEIDENTIFIER,
@Name_4da52e0f5d8c NVARCHAR(255),
@Description_4da52e0f5d8c NVARCHAR(MAX),
@Sequence_4da52e0f5d8c INT,
@SQLBaseType_4da52e0f5d8c NVARCHAR(50),
@SQLFullType_4da52e0f5d8c NVARCHAR(100),
@SourceEntityID_4da52e0f5d8c UNIQUEIDENTIFIER,
@SourceFieldName_4da52e0f5d8c NVARCHAR(255),
@IsComputed_4da52e0f5d8c BIT,
@ComputationDescription_4da52e0f5d8c NVARCHAR(MAX),
@IsSummary_4da52e0f5d8c BIT,
@SummaryDescription_4da52e0f5d8c NVARCHAR(MAX),
@DetectionMethod_4da52e0f5d8c NVARCHAR(50),
@AutoDetectConfidenceScore_4da52e0f5d8c DECIMAL(3, 2),
@SourceEntityFieldID_4da52e0f5d8c UNIQUEIDENTIFIER,
@IsNullable_4da52e0f5d8c BIT,
@SourceObjectName_4da52e0f5d8c NVARCHAR(500),
@InAllBranchVariants_4da52e0f5d8c BIT
SET
  @ID_4da52e0f5d8c = '0e9fc39e-005a-4e5e-be2f-9ac91027406e'
SET
  @QueryID_4da52e0f5d8c = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_4da52e0f5d8c = N'OrderCount'
SET
  @Sequence_4da52e0f5d8c = 1
SET
  @SQLBaseType_4da52e0f5d8c = N'int'
SET
  @SQLFullType_4da52e0f5d8c = N'int'
SET
  @IsComputed_4da52e0f5d8c = 1
SET
  @IsSummary_4da52e0f5d8c = 0
SET
  @DetectionMethod_4da52e0f5d8c = N'Database'
SET
  @IsNullable_4da52e0f5d8c = 0
SET
  @InAllBranchVariants_4da52e0f5d8c = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_4da52e0f5d8c
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_4da52e0f5d8c,
  @QueryID = @QueryID_4da52e0f5d8c,
  @Name = @Name_4da52e0f5d8c,
  @Description = @Description_4da52e0f5d8c,
  @Description_Clear = 1,
  @Sequence = @Sequence_4da52e0f5d8c,
  @SQLBaseType = @SQLBaseType_4da52e0f5d8c,
  @SQLFullType = @SQLFullType_4da52e0f5d8c,
  @SourceEntityID = @SourceEntityID_4da52e0f5d8c,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_4da52e0f5d8c,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_4da52e0f5d8c,
  @ComputationDescription = @ComputationDescription_4da52e0f5d8c,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_4da52e0f5d8c,
  @SummaryDescription = @SummaryDescription_4da52e0f5d8c,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_4da52e0f5d8c,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_4da52e0f5d8c,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_4da52e0f5d8c,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_4da52e0f5d8c,
  @SourceObjectName = @SourceObjectName_4da52e0f5d8c,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_4da52e0f5d8c
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_4da52e0f5d8c,
  @QueryID = @QueryID_4da52e0f5d8c,
  @Name = @Name_4da52e0f5d8c,
  @Description = @Description_4da52e0f5d8c,
  @Description_Clear = 1,
  @Sequence = @Sequence_4da52e0f5d8c,
  @SQLBaseType = @SQLBaseType_4da52e0f5d8c,
  @SQLFullType = @SQLFullType_4da52e0f5d8c,
  @SourceEntityID = @SourceEntityID_4da52e0f5d8c,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_4da52e0f5d8c,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_4da52e0f5d8c,
  @ComputationDescription = @ComputationDescription_4da52e0f5d8c,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_4da52e0f5d8c,
  @SummaryDescription = @SummaryDescription_4da52e0f5d8c,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_4da52e0f5d8c,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_4da52e0f5d8c,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_4da52e0f5d8c,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_4da52e0f5d8c,
  @SourceObjectName = @SourceObjectName_4da52e0f5d8c,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_4da52e0f5d8c
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_920e98e3efc8 UNIQUEIDENTIFIER,
@QueryID_920e98e3efc8 UNIQUEIDENTIFIER,
@Name_920e98e3efc8 NVARCHAR(255),
@Description_920e98e3efc8 NVARCHAR(MAX),
@Sequence_920e98e3efc8 INT,
@SQLBaseType_920e98e3efc8 NVARCHAR(50),
@SQLFullType_920e98e3efc8 NVARCHAR(100),
@SourceEntityID_920e98e3efc8 UNIQUEIDENTIFIER,
@SourceFieldName_920e98e3efc8 NVARCHAR(255),
@IsComputed_920e98e3efc8 BIT,
@ComputationDescription_920e98e3efc8 NVARCHAR(MAX),
@IsSummary_920e98e3efc8 BIT,
@SummaryDescription_920e98e3efc8 NVARCHAR(MAX),
@DetectionMethod_920e98e3efc8 NVARCHAR(50),
@AutoDetectConfidenceScore_920e98e3efc8 DECIMAL(3, 2),
@SourceEntityFieldID_920e98e3efc8 UNIQUEIDENTIFIER,
@IsNullable_920e98e3efc8 BIT,
@SourceObjectName_920e98e3efc8 NVARCHAR(500),
@InAllBranchVariants_920e98e3efc8 BIT
SET
  @ID_920e98e3efc8 = 'db5fcb5f-5154-42ad-8cf4-c60c87225de7'
SET
  @QueryID_920e98e3efc8 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_920e98e3efc8 = N'OpenCount'
SET
  @Sequence_920e98e3efc8 = 2
SET
  @SQLBaseType_920e98e3efc8 = N'int'
SET
  @SQLFullType_920e98e3efc8 = N'int'
SET
  @IsComputed_920e98e3efc8 = 1
SET
  @IsSummary_920e98e3efc8 = 0
SET
  @DetectionMethod_920e98e3efc8 = N'Database'
SET
  @IsNullable_920e98e3efc8 = 0
SET
  @InAllBranchVariants_920e98e3efc8 = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_920e98e3efc8
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_920e98e3efc8,
  @QueryID = @QueryID_920e98e3efc8,
  @Name = @Name_920e98e3efc8,
  @Description = @Description_920e98e3efc8,
  @Description_Clear = 1,
  @Sequence = @Sequence_920e98e3efc8,
  @SQLBaseType = @SQLBaseType_920e98e3efc8,
  @SQLFullType = @SQLFullType_920e98e3efc8,
  @SourceEntityID = @SourceEntityID_920e98e3efc8,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_920e98e3efc8,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_920e98e3efc8,
  @ComputationDescription = @ComputationDescription_920e98e3efc8,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_920e98e3efc8,
  @SummaryDescription = @SummaryDescription_920e98e3efc8,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_920e98e3efc8,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_920e98e3efc8,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_920e98e3efc8,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_920e98e3efc8,
  @SourceObjectName = @SourceObjectName_920e98e3efc8,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_920e98e3efc8
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_920e98e3efc8,
  @QueryID = @QueryID_920e98e3efc8,
  @Name = @Name_920e98e3efc8,
  @Description = @Description_920e98e3efc8,
  @Description_Clear = 1,
  @Sequence = @Sequence_920e98e3efc8,
  @SQLBaseType = @SQLBaseType_920e98e3efc8,
  @SQLFullType = @SQLFullType_920e98e3efc8,
  @SourceEntityID = @SourceEntityID_920e98e3efc8,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_920e98e3efc8,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_920e98e3efc8,
  @ComputationDescription = @ComputationDescription_920e98e3efc8,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_920e98e3efc8,
  @SummaryDescription = @SummaryDescription_920e98e3efc8,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_920e98e3efc8,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_920e98e3efc8,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_920e98e3efc8,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_920e98e3efc8,
  @SourceObjectName = @SourceObjectName_920e98e3efc8,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_920e98e3efc8
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_9c85077161d0 UNIQUEIDENTIFIER,
@QueryID_9c85077161d0 UNIQUEIDENTIFIER,
@Name_9c85077161d0 NVARCHAR(255),
@Description_9c85077161d0 NVARCHAR(MAX),
@Sequence_9c85077161d0 INT,
@SQLBaseType_9c85077161d0 NVARCHAR(50),
@SQLFullType_9c85077161d0 NVARCHAR(100),
@SourceEntityID_9c85077161d0 UNIQUEIDENTIFIER,
@SourceFieldName_9c85077161d0 NVARCHAR(255),
@IsComputed_9c85077161d0 BIT,
@ComputationDescription_9c85077161d0 NVARCHAR(MAX),
@IsSummary_9c85077161d0 BIT,
@SummaryDescription_9c85077161d0 NVARCHAR(MAX),
@DetectionMethod_9c85077161d0 NVARCHAR(50),
@AutoDetectConfidenceScore_9c85077161d0 DECIMAL(3, 2),
@SourceEntityFieldID_9c85077161d0 UNIQUEIDENTIFIER,
@IsNullable_9c85077161d0 BIT,
@SourceObjectName_9c85077161d0 NVARCHAR(500),
@InAllBranchVariants_9c85077161d0 BIT
SET
  @ID_9c85077161d0 = '6bd6985b-5235-407e-bcbf-a19462a1a194'
SET
  @QueryID_9c85077161d0 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_9c85077161d0 = N'OverdueCount'
SET
  @Sequence_9c85077161d0 = 3
SET
  @SQLBaseType_9c85077161d0 = N'int'
SET
  @SQLFullType_9c85077161d0 = N'int'
SET
  @IsComputed_9c85077161d0 = 1
SET
  @IsSummary_9c85077161d0 = 0
SET
  @DetectionMethod_9c85077161d0 = N'Database'
SET
  @IsNullable_9c85077161d0 = 0
SET
  @InAllBranchVariants_9c85077161d0 = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_9c85077161d0
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_9c85077161d0,
  @QueryID = @QueryID_9c85077161d0,
  @Name = @Name_9c85077161d0,
  @Description = @Description_9c85077161d0,
  @Description_Clear = 1,
  @Sequence = @Sequence_9c85077161d0,
  @SQLBaseType = @SQLBaseType_9c85077161d0,
  @SQLFullType = @SQLFullType_9c85077161d0,
  @SourceEntityID = @SourceEntityID_9c85077161d0,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_9c85077161d0,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_9c85077161d0,
  @ComputationDescription = @ComputationDescription_9c85077161d0,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_9c85077161d0,
  @SummaryDescription = @SummaryDescription_9c85077161d0,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_9c85077161d0,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_9c85077161d0,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_9c85077161d0,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_9c85077161d0,
  @SourceObjectName = @SourceObjectName_9c85077161d0,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_9c85077161d0
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_9c85077161d0,
  @QueryID = @QueryID_9c85077161d0,
  @Name = @Name_9c85077161d0,
  @Description = @Description_9c85077161d0,
  @Description_Clear = 1,
  @Sequence = @Sequence_9c85077161d0,
  @SQLBaseType = @SQLBaseType_9c85077161d0,
  @SQLFullType = @SQLFullType_9c85077161d0,
  @SourceEntityID = @SourceEntityID_9c85077161d0,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_9c85077161d0,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_9c85077161d0,
  @ComputationDescription = @ComputationDescription_9c85077161d0,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_9c85077161d0,
  @SummaryDescription = @SummaryDescription_9c85077161d0,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_9c85077161d0,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_9c85077161d0,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_9c85077161d0,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_9c85077161d0,
  @SourceObjectName = @SourceObjectName_9c85077161d0,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_9c85077161d0
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_8aa01974d165 UNIQUEIDENTIFIER,
@QueryID_8aa01974d165 UNIQUEIDENTIFIER,
@Name_8aa01974d165 NVARCHAR(255),
@Description_8aa01974d165 NVARCHAR(MAX),
@Sequence_8aa01974d165 INT,
@SQLBaseType_8aa01974d165 NVARCHAR(50),
@SQLFullType_8aa01974d165 NVARCHAR(100),
@SourceEntityID_8aa01974d165 UNIQUEIDENTIFIER,
@SourceFieldName_8aa01974d165 NVARCHAR(255),
@IsComputed_8aa01974d165 BIT,
@ComputationDescription_8aa01974d165 NVARCHAR(MAX),
@IsSummary_8aa01974d165 BIT,
@SummaryDescription_8aa01974d165 NVARCHAR(MAX),
@DetectionMethod_8aa01974d165 NVARCHAR(50),
@AutoDetectConfidenceScore_8aa01974d165 DECIMAL(3, 2),
@SourceEntityFieldID_8aa01974d165 UNIQUEIDENTIFIER,
@IsNullable_8aa01974d165 BIT,
@SourceObjectName_8aa01974d165 NVARCHAR(500),
@InAllBranchVariants_8aa01974d165 BIT
SET
  @ID_8aa01974d165 = '2f5a79d8-27dc-4a6c-a1f8-fae960b328e3'
SET
  @QueryID_8aa01974d165 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_8aa01974d165 = N'LifetimeValue'
SET
  @Sequence_8aa01974d165 = 4
SET
  @SQLBaseType_8aa01974d165 = N'decimal'
SET
  @SQLFullType_8aa01974d165 = N'decimal(38,2)'
SET
  @IsComputed_8aa01974d165 = 1
SET
  @IsSummary_8aa01974d165 = 0
SET
  @DetectionMethod_8aa01974d165 = N'Database'
SET
  @IsNullable_8aa01974d165 = 0
SET
  @InAllBranchVariants_8aa01974d165 = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_8aa01974d165
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_8aa01974d165,
  @QueryID = @QueryID_8aa01974d165,
  @Name = @Name_8aa01974d165,
  @Description = @Description_8aa01974d165,
  @Description_Clear = 1,
  @Sequence = @Sequence_8aa01974d165,
  @SQLBaseType = @SQLBaseType_8aa01974d165,
  @SQLFullType = @SQLFullType_8aa01974d165,
  @SourceEntityID = @SourceEntityID_8aa01974d165,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_8aa01974d165,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_8aa01974d165,
  @ComputationDescription = @ComputationDescription_8aa01974d165,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_8aa01974d165,
  @SummaryDescription = @SummaryDescription_8aa01974d165,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_8aa01974d165,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_8aa01974d165,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_8aa01974d165,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_8aa01974d165,
  @SourceObjectName = @SourceObjectName_8aa01974d165,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_8aa01974d165
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_8aa01974d165,
  @QueryID = @QueryID_8aa01974d165,
  @Name = @Name_8aa01974d165,
  @Description = @Description_8aa01974d165,
  @Description_Clear = 1,
  @Sequence = @Sequence_8aa01974d165,
  @SQLBaseType = @SQLBaseType_8aa01974d165,
  @SQLFullType = @SQLFullType_8aa01974d165,
  @SourceEntityID = @SourceEntityID_8aa01974d165,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_8aa01974d165,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_8aa01974d165,
  @ComputationDescription = @ComputationDescription_8aa01974d165,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_8aa01974d165,
  @SummaryDescription = @SummaryDescription_8aa01974d165,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_8aa01974d165,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_8aa01974d165,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_8aa01974d165,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_8aa01974d165,
  @SourceObjectName = @SourceObjectName_8aa01974d165,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_8aa01974d165
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_ba1e3539ef3e UNIQUEIDENTIFIER,
@QueryID_ba1e3539ef3e UNIQUEIDENTIFIER,
@Name_ba1e3539ef3e NVARCHAR(255),
@Description_ba1e3539ef3e NVARCHAR(MAX),
@Sequence_ba1e3539ef3e INT,
@SQLBaseType_ba1e3539ef3e NVARCHAR(50),
@SQLFullType_ba1e3539ef3e NVARCHAR(100),
@SourceEntityID_ba1e3539ef3e UNIQUEIDENTIFIER,
@SourceFieldName_ba1e3539ef3e NVARCHAR(255),
@IsComputed_ba1e3539ef3e BIT,
@ComputationDescription_ba1e3539ef3e NVARCHAR(MAX),
@IsSummary_ba1e3539ef3e BIT,
@SummaryDescription_ba1e3539ef3e NVARCHAR(MAX),
@DetectionMethod_ba1e3539ef3e NVARCHAR(50),
@AutoDetectConfidenceScore_ba1e3539ef3e DECIMAL(3, 2),
@SourceEntityFieldID_ba1e3539ef3e UNIQUEIDENTIFIER,
@IsNullable_ba1e3539ef3e BIT,
@SourceObjectName_ba1e3539ef3e NVARCHAR(500),
@InAllBranchVariants_ba1e3539ef3e BIT
SET
  @ID_ba1e3539ef3e = '09dabdad-4922-4b5c-b12c-1611331ba6dd'
SET
  @QueryID_ba1e3539ef3e = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_ba1e3539ef3e = N'AvgOrderValue'
SET
  @Sequence_ba1e3539ef3e = 5
SET
  @SQLBaseType_ba1e3539ef3e = N'decimal'
SET
  @SQLFullType_ba1e3539ef3e = N'decimal(38,6)'
SET
  @IsComputed_ba1e3539ef3e = 1
SET
  @IsSummary_ba1e3539ef3e = 0
SET
  @DetectionMethod_ba1e3539ef3e = N'Database'
SET
  @IsNullable_ba1e3539ef3e = 1
SET
  @InAllBranchVariants_ba1e3539ef3e = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_ba1e3539ef3e
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_ba1e3539ef3e,
  @QueryID = @QueryID_ba1e3539ef3e,
  @Name = @Name_ba1e3539ef3e,
  @Description = @Description_ba1e3539ef3e,
  @Description_Clear = 1,
  @Sequence = @Sequence_ba1e3539ef3e,
  @SQLBaseType = @SQLBaseType_ba1e3539ef3e,
  @SQLFullType = @SQLFullType_ba1e3539ef3e,
  @SourceEntityID = @SourceEntityID_ba1e3539ef3e,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_ba1e3539ef3e,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_ba1e3539ef3e,
  @ComputationDescription = @ComputationDescription_ba1e3539ef3e,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_ba1e3539ef3e,
  @SummaryDescription = @SummaryDescription_ba1e3539ef3e,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_ba1e3539ef3e,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_ba1e3539ef3e,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_ba1e3539ef3e,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_ba1e3539ef3e,
  @SourceObjectName = @SourceObjectName_ba1e3539ef3e,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_ba1e3539ef3e
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_ba1e3539ef3e,
  @QueryID = @QueryID_ba1e3539ef3e,
  @Name = @Name_ba1e3539ef3e,
  @Description = @Description_ba1e3539ef3e,
  @Description_Clear = 1,
  @Sequence = @Sequence_ba1e3539ef3e,
  @SQLBaseType = @SQLBaseType_ba1e3539ef3e,
  @SQLFullType = @SQLFullType_ba1e3539ef3e,
  @SourceEntityID = @SourceEntityID_ba1e3539ef3e,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_ba1e3539ef3e,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_ba1e3539ef3e,
  @ComputationDescription = @ComputationDescription_ba1e3539ef3e,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_ba1e3539ef3e,
  @SummaryDescription = @SummaryDescription_ba1e3539ef3e,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_ba1e3539ef3e,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_ba1e3539ef3e,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_ba1e3539ef3e,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_ba1e3539ef3e,
  @SourceObjectName = @SourceObjectName_ba1e3539ef3e,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_ba1e3539ef3e
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_9671eacf527b UNIQUEIDENTIFIER,
@QueryID_9671eacf527b UNIQUEIDENTIFIER,
@Name_9671eacf527b NVARCHAR(255),
@Description_9671eacf527b NVARCHAR(MAX),
@Sequence_9671eacf527b INT,
@SQLBaseType_9671eacf527b NVARCHAR(50),
@SQLFullType_9671eacf527b NVARCHAR(100),
@SourceEntityID_9671eacf527b UNIQUEIDENTIFIER,
@SourceFieldName_9671eacf527b NVARCHAR(255),
@IsComputed_9671eacf527b BIT,
@ComputationDescription_9671eacf527b NVARCHAR(MAX),
@IsSummary_9671eacf527b BIT,
@SummaryDescription_9671eacf527b NVARCHAR(MAX),
@DetectionMethod_9671eacf527b NVARCHAR(50),
@AutoDetectConfidenceScore_9671eacf527b DECIMAL(3, 2),
@SourceEntityFieldID_9671eacf527b UNIQUEIDENTIFIER,
@IsNullable_9671eacf527b BIT,
@SourceObjectName_9671eacf527b NVARCHAR(500),
@InAllBranchVariants_9671eacf527b BIT
SET
  @ID_9671eacf527b = 'c4e06612-0c86-4328-9ea2-aa1d745bd3b0'
SET
  @QueryID_9671eacf527b = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_9671eacf527b = N'FirstOrderDate'
SET
  @Sequence_9671eacf527b = 6
SET
  @SQLBaseType_9671eacf527b = N'date'
SET
  @SQLFullType_9671eacf527b = N'date'
SET
  @IsComputed_9671eacf527b = 1
SET
  @IsSummary_9671eacf527b = 0
SET
  @DetectionMethod_9671eacf527b = N'Database'
SET
  @IsNullable_9671eacf527b = 1
SET
  @InAllBranchVariants_9671eacf527b = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_9671eacf527b
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_9671eacf527b,
  @QueryID = @QueryID_9671eacf527b,
  @Name = @Name_9671eacf527b,
  @Description = @Description_9671eacf527b,
  @Description_Clear = 1,
  @Sequence = @Sequence_9671eacf527b,
  @SQLBaseType = @SQLBaseType_9671eacf527b,
  @SQLFullType = @SQLFullType_9671eacf527b,
  @SourceEntityID = @SourceEntityID_9671eacf527b,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_9671eacf527b,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_9671eacf527b,
  @ComputationDescription = @ComputationDescription_9671eacf527b,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_9671eacf527b,
  @SummaryDescription = @SummaryDescription_9671eacf527b,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_9671eacf527b,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_9671eacf527b,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_9671eacf527b,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_9671eacf527b,
  @SourceObjectName = @SourceObjectName_9671eacf527b,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_9671eacf527b
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_9671eacf527b,
  @QueryID = @QueryID_9671eacf527b,
  @Name = @Name_9671eacf527b,
  @Description = @Description_9671eacf527b,
  @Description_Clear = 1,
  @Sequence = @Sequence_9671eacf527b,
  @SQLBaseType = @SQLBaseType_9671eacf527b,
  @SQLFullType = @SQLFullType_9671eacf527b,
  @SourceEntityID = @SourceEntityID_9671eacf527b,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_9671eacf527b,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_9671eacf527b,
  @ComputationDescription = @ComputationDescription_9671eacf527b,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_9671eacf527b,
  @SummaryDescription = @SummaryDescription_9671eacf527b,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_9671eacf527b,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_9671eacf527b,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_9671eacf527b,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_9671eacf527b,
  @SourceObjectName = @SourceObjectName_9671eacf527b,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_9671eacf527b
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_1bc5597a1a88 UNIQUEIDENTIFIER,
@QueryID_1bc5597a1a88 UNIQUEIDENTIFIER,
@Name_1bc5597a1a88 NVARCHAR(255),
@Description_1bc5597a1a88 NVARCHAR(MAX),
@Sequence_1bc5597a1a88 INT,
@SQLBaseType_1bc5597a1a88 NVARCHAR(50),
@SQLFullType_1bc5597a1a88 NVARCHAR(100),
@SourceEntityID_1bc5597a1a88 UNIQUEIDENTIFIER,
@SourceFieldName_1bc5597a1a88 NVARCHAR(255),
@IsComputed_1bc5597a1a88 BIT,
@ComputationDescription_1bc5597a1a88 NVARCHAR(MAX),
@IsSummary_1bc5597a1a88 BIT,
@SummaryDescription_1bc5597a1a88 NVARCHAR(MAX),
@DetectionMethod_1bc5597a1a88 NVARCHAR(50),
@AutoDetectConfidenceScore_1bc5597a1a88 DECIMAL(3, 2),
@SourceEntityFieldID_1bc5597a1a88 UNIQUEIDENTIFIER,
@IsNullable_1bc5597a1a88 BIT,
@SourceObjectName_1bc5597a1a88 NVARCHAR(500),
@InAllBranchVariants_1bc5597a1a88 BIT
SET
  @ID_1bc5597a1a88 = '97e822ae-2aca-49e2-abff-d8e3d2e3987e'
SET
  @QueryID_1bc5597a1a88 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_1bc5597a1a88 = N'YearsAsCustomer'
SET
  @Sequence_1bc5597a1a88 = 7
SET
  @SQLBaseType_1bc5597a1a88 = N'int'
SET
  @SQLFullType_1bc5597a1a88 = N'int'
SET
  @IsComputed_1bc5597a1a88 = 1
SET
  @IsSummary_1bc5597a1a88 = 0
SET
  @DetectionMethod_1bc5597a1a88 = N'Database'
SET
  @IsNullable_1bc5597a1a88 = 1
SET
  @InAllBranchVariants_1bc5597a1a88 = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_1bc5597a1a88
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_1bc5597a1a88,
  @QueryID = @QueryID_1bc5597a1a88,
  @Name = @Name_1bc5597a1a88,
  @Description = @Description_1bc5597a1a88,
  @Description_Clear = 1,
  @Sequence = @Sequence_1bc5597a1a88,
  @SQLBaseType = @SQLBaseType_1bc5597a1a88,
  @SQLFullType = @SQLFullType_1bc5597a1a88,
  @SourceEntityID = @SourceEntityID_1bc5597a1a88,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_1bc5597a1a88,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_1bc5597a1a88,
  @ComputationDescription = @ComputationDescription_1bc5597a1a88,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_1bc5597a1a88,
  @SummaryDescription = @SummaryDescription_1bc5597a1a88,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_1bc5597a1a88,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_1bc5597a1a88,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_1bc5597a1a88,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_1bc5597a1a88,
  @SourceObjectName = @SourceObjectName_1bc5597a1a88,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_1bc5597a1a88
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_1bc5597a1a88,
  @QueryID = @QueryID_1bc5597a1a88,
  @Name = @Name_1bc5597a1a88,
  @Description = @Description_1bc5597a1a88,
  @Description_Clear = 1,
  @Sequence = @Sequence_1bc5597a1a88,
  @SQLBaseType = @SQLBaseType_1bc5597a1a88,
  @SQLFullType = @SQLFullType_1bc5597a1a88,
  @SourceEntityID = @SourceEntityID_1bc5597a1a88,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_1bc5597a1a88,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_1bc5597a1a88,
  @ComputationDescription = @ComputationDescription_1bc5597a1a88,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_1bc5597a1a88,
  @SummaryDescription = @SummaryDescription_1bc5597a1a88,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_1bc5597a1a88,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_1bc5597a1a88,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_1bc5597a1a88,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_1bc5597a1a88,
  @SourceObjectName = @SourceObjectName_1bc5597a1a88,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_1bc5597a1a88
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_678892c3a903 UNIQUEIDENTIFIER,
@QueryID_678892c3a903 UNIQUEIDENTIFIER,
@Name_678892c3a903 NVARCHAR(255),
@Description_678892c3a903 NVARCHAR(MAX),
@Sequence_678892c3a903 INT,
@SQLBaseType_678892c3a903 NVARCHAR(50),
@SQLFullType_678892c3a903 NVARCHAR(100),
@SourceEntityID_678892c3a903 UNIQUEIDENTIFIER,
@SourceFieldName_678892c3a903 NVARCHAR(255),
@IsComputed_678892c3a903 BIT,
@ComputationDescription_678892c3a903 NVARCHAR(MAX),
@IsSummary_678892c3a903 BIT,
@SummaryDescription_678892c3a903 NVARCHAR(MAX),
@DetectionMethod_678892c3a903 NVARCHAR(50),
@AutoDetectConfidenceScore_678892c3a903 DECIMAL(3, 2),
@SourceEntityFieldID_678892c3a903 UNIQUEIDENTIFIER,
@IsNullable_678892c3a903 BIT,
@SourceObjectName_678892c3a903 NVARCHAR(500),
@InAllBranchVariants_678892c3a903 BIT
SET
  @ID_678892c3a903 = '882fdf78-bf1e-4e83-91ba-e4f9c474d1fc'
SET
  @QueryID_678892c3a903 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_678892c3a903 = N'ActiveSubCount'
SET
  @Sequence_678892c3a903 = 8
SET
  @SQLBaseType_678892c3a903 = N'int'
SET
  @SQLFullType_678892c3a903 = N'int'
SET
  @IsComputed_678892c3a903 = 1
SET
  @IsSummary_678892c3a903 = 0
SET
  @DetectionMethod_678892c3a903 = N'Database'
SET
  @IsNullable_678892c3a903 = 0
SET
  @InAllBranchVariants_678892c3a903 = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_678892c3a903
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_678892c3a903,
  @QueryID = @QueryID_678892c3a903,
  @Name = @Name_678892c3a903,
  @Description = @Description_678892c3a903,
  @Description_Clear = 1,
  @Sequence = @Sequence_678892c3a903,
  @SQLBaseType = @SQLBaseType_678892c3a903,
  @SQLFullType = @SQLFullType_678892c3a903,
  @SourceEntityID = @SourceEntityID_678892c3a903,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_678892c3a903,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_678892c3a903,
  @ComputationDescription = @ComputationDescription_678892c3a903,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_678892c3a903,
  @SummaryDescription = @SummaryDescription_678892c3a903,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_678892c3a903,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_678892c3a903,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_678892c3a903,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_678892c3a903,
  @SourceObjectName = @SourceObjectName_678892c3a903,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_678892c3a903
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_678892c3a903,
  @QueryID = @QueryID_678892c3a903,
  @Name = @Name_678892c3a903,
  @Description = @Description_678892c3a903,
  @Description_Clear = 1,
  @Sequence = @Sequence_678892c3a903,
  @SQLBaseType = @SQLBaseType_678892c3a903,
  @SQLFullType = @SQLFullType_678892c3a903,
  @SourceEntityID = @SourceEntityID_678892c3a903,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_678892c3a903,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_678892c3a903,
  @ComputationDescription = @ComputationDescription_678892c3a903,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_678892c3a903,
  @SummaryDescription = @SummaryDescription_678892c3a903,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_678892c3a903,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_678892c3a903,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_678892c3a903,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_678892c3a903,
  @SourceObjectName = @SourceObjectName_678892c3a903,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_678892c3a903
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_c471ee197829 UNIQUEIDENTIFIER,
@QueryID_c471ee197829 UNIQUEIDENTIFIER,
@Name_c471ee197829 NVARCHAR(255),
@Description_c471ee197829 NVARCHAR(MAX),
@Sequence_c471ee197829 INT,
@SQLBaseType_c471ee197829 NVARCHAR(50),
@SQLFullType_c471ee197829 NVARCHAR(100),
@SourceEntityID_c471ee197829 UNIQUEIDENTIFIER,
@SourceFieldName_c471ee197829 NVARCHAR(255),
@IsComputed_c471ee197829 BIT,
@ComputationDescription_c471ee197829 NVARCHAR(MAX),
@IsSummary_c471ee197829 BIT,
@SummaryDescription_c471ee197829 NVARCHAR(MAX),
@DetectionMethod_c471ee197829 NVARCHAR(50),
@AutoDetectConfidenceScore_c471ee197829 DECIMAL(3, 2),
@SourceEntityFieldID_c471ee197829 UNIQUEIDENTIFIER,
@IsNullable_c471ee197829 BIT,
@SourceObjectName_c471ee197829 NVARCHAR(500),
@InAllBranchVariants_c471ee197829 BIT
SET
  @ID_c471ee197829 = '860cf698-ced7-46fe-9f74-453ece5abfb0'
SET
  @QueryID_c471ee197829 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_c471ee197829 = N'RecentOrdersJson'
SET
  @Sequence_c471ee197829 = 9
SET
  @SQLBaseType_c471ee197829 = N'nvarchar'
SET
  @SQLFullType_c471ee197829 = N'nvarchar(max)'
SET
  @IsComputed_c471ee197829 = 1
SET
  @IsSummary_c471ee197829 = 0
SET
  @DetectionMethod_c471ee197829 = N'Database'
SET
  @IsNullable_c471ee197829 = 1
SET
  @InAllBranchVariants_c471ee197829 = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_c471ee197829
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_c471ee197829,
  @QueryID = @QueryID_c471ee197829,
  @Name = @Name_c471ee197829,
  @Description = @Description_c471ee197829,
  @Description_Clear = 1,
  @Sequence = @Sequence_c471ee197829,
  @SQLBaseType = @SQLBaseType_c471ee197829,
  @SQLFullType = @SQLFullType_c471ee197829,
  @SourceEntityID = @SourceEntityID_c471ee197829,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_c471ee197829,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_c471ee197829,
  @ComputationDescription = @ComputationDescription_c471ee197829,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_c471ee197829,
  @SummaryDescription = @SummaryDescription_c471ee197829,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_c471ee197829,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_c471ee197829,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_c471ee197829,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_c471ee197829,
  @SourceObjectName = @SourceObjectName_c471ee197829,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_c471ee197829
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_c471ee197829,
  @QueryID = @QueryID_c471ee197829,
  @Name = @Name_c471ee197829,
  @Description = @Description_c471ee197829,
  @Description_Clear = 1,
  @Sequence = @Sequence_c471ee197829,
  @SQLBaseType = @SQLBaseType_c471ee197829,
  @SQLFullType = @SQLFullType_c471ee197829,
  @SourceEntityID = @SourceEntityID_c471ee197829,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_c471ee197829,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_c471ee197829,
  @ComputationDescription = @ComputationDescription_c471ee197829,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_c471ee197829,
  @SummaryDescription = @SummaryDescription_c471ee197829,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_c471ee197829,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_c471ee197829,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_c471ee197829,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_c471ee197829,
  @SourceObjectName = @SourceObjectName_c471ee197829,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_c471ee197829
END;

GO

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_743eba8a576e UNIQUEIDENTIFIER,
@QueryID_743eba8a576e UNIQUEIDENTIFIER,
@Name_743eba8a576e NVARCHAR(255),
@Description_743eba8a576e NVARCHAR(MAX),
@Sequence_743eba8a576e INT,
@SQLBaseType_743eba8a576e NVARCHAR(50),
@SQLFullType_743eba8a576e NVARCHAR(100),
@SourceEntityID_743eba8a576e UNIQUEIDENTIFIER,
@SourceFieldName_743eba8a576e NVARCHAR(255),
@IsComputed_743eba8a576e BIT,
@ComputationDescription_743eba8a576e NVARCHAR(MAX),
@IsSummary_743eba8a576e BIT,
@SummaryDescription_743eba8a576e NVARCHAR(MAX),
@DetectionMethod_743eba8a576e NVARCHAR(50),
@AutoDetectConfidenceScore_743eba8a576e DECIMAL(3, 2),
@SourceEntityFieldID_743eba8a576e UNIQUEIDENTIFIER,
@IsNullable_743eba8a576e BIT,
@SourceObjectName_743eba8a576e NVARCHAR(500),
@InAllBranchVariants_743eba8a576e BIT
SET
  @ID_743eba8a576e = '2de90ce0-d4aa-4502-8614-c0e67c6986cf'
SET
  @QueryID_743eba8a576e = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_743eba8a576e = N'ActiveSubscriptionsJson'
SET
  @Sequence_743eba8a576e = 10
SET
  @SQLBaseType_743eba8a576e = N'nvarchar'
SET
  @SQLFullType_743eba8a576e = N'nvarchar(max)'
SET
  @IsComputed_743eba8a576e = 1
SET
  @IsSummary_743eba8a576e = 0
SET
  @DetectionMethod_743eba8a576e = N'Database'
SET
  @IsNullable_743eba8a576e = 1
SET
  @InAllBranchVariants_743eba8a576e = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_743eba8a576e
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_743eba8a576e,
  @QueryID = @QueryID_743eba8a576e,
  @Name = @Name_743eba8a576e,
  @Description = @Description_743eba8a576e,
  @Description_Clear = 1,
  @Sequence = @Sequence_743eba8a576e,
  @SQLBaseType = @SQLBaseType_743eba8a576e,
  @SQLFullType = @SQLFullType_743eba8a576e,
  @SourceEntityID = @SourceEntityID_743eba8a576e,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_743eba8a576e,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_743eba8a576e,
  @ComputationDescription = @ComputationDescription_743eba8a576e,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_743eba8a576e,
  @SummaryDescription = @SummaryDescription_743eba8a576e,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_743eba8a576e,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_743eba8a576e,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_743eba8a576e,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_743eba8a576e,
  @SourceObjectName = @SourceObjectName_743eba8a576e,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_743eba8a576e
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_743eba8a576e,
  @QueryID = @QueryID_743eba8a576e,
  @Name = @Name_743eba8a576e,
  @Description = @Description_743eba8a576e,
  @Description_Clear = 1,
  @Sequence = @Sequence_743eba8a576e,
  @SQLBaseType = @SQLBaseType_743eba8a576e,
  @SQLFullType = @SQLFullType_743eba8a576e,
  @SourceEntityID = @SourceEntityID_743eba8a576e,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_743eba8a576e,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_743eba8a576e,
  @ComputationDescription = @ComputationDescription_743eba8a576e,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_743eba8a576e,
  @SummaryDescription = @SummaryDescription_743eba8a576e,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_743eba8a576e,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_743eba8a576e,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_743eba8a576e,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_743eba8a576e,
  @SourceObjectName = @SourceObjectName_743eba8a576e,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_743eba8a576e
END;

-- Save MJ: Query Fields (core SP call only)
DECLARE @ID_6ff963f4752e UNIQUEIDENTIFIER,
@QueryID_6ff963f4752e UNIQUEIDENTIFIER,
@Name_6ff963f4752e NVARCHAR(255),
@Description_6ff963f4752e NVARCHAR(MAX),
@Sequence_6ff963f4752e INT,
@SQLBaseType_6ff963f4752e NVARCHAR(50),
@SQLFullType_6ff963f4752e NVARCHAR(100),
@SourceEntityID_6ff963f4752e UNIQUEIDENTIFIER,
@SourceFieldName_6ff963f4752e NVARCHAR(255),
@IsComputed_6ff963f4752e BIT,
@ComputationDescription_6ff963f4752e NVARCHAR(MAX),
@IsSummary_6ff963f4752e BIT,
@SummaryDescription_6ff963f4752e NVARCHAR(MAX),
@DetectionMethod_6ff963f4752e NVARCHAR(50),
@AutoDetectConfidenceScore_6ff963f4752e DECIMAL(3, 2),
@SourceEntityFieldID_6ff963f4752e UNIQUEIDENTIFIER,
@IsNullable_6ff963f4752e BIT,
@SourceObjectName_6ff963f4752e NVARCHAR(500),
@InAllBranchVariants_6ff963f4752e BIT
SET
  @ID_6ff963f4752e = '6b62a0df-6ff2-48a4-a324-de1e6e741b1e'
SET
  @QueryID_6ff963f4752e = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @Name_6ff963f4752e = N'MonthlyTrajectoryJson'
SET
  @Sequence_6ff963f4752e = 11
SET
  @SQLBaseType_6ff963f4752e = N'nvarchar'
SET
  @SQLFullType_6ff963f4752e = N'nvarchar(max)'
SET
  @IsComputed_6ff963f4752e = 1
SET
  @IsSummary_6ff963f4752e = 0
SET
  @DetectionMethod_6ff963f4752e = N'Database'
SET
  @IsNullable_6ff963f4752e = 1
SET
  @InAllBranchVariants_6ff963f4752e = 1 IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryField]
    WHERE
      [ID] = @ID_6ff963f4752e
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryField @ID = @ID_6ff963f4752e,
  @QueryID = @QueryID_6ff963f4752e,
  @Name = @Name_6ff963f4752e,
  @Description = @Description_6ff963f4752e,
  @Description_Clear = 1,
  @Sequence = @Sequence_6ff963f4752e,
  @SQLBaseType = @SQLBaseType_6ff963f4752e,
  @SQLFullType = @SQLFullType_6ff963f4752e,
  @SourceEntityID = @SourceEntityID_6ff963f4752e,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_6ff963f4752e,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_6ff963f4752e,
  @ComputationDescription = @ComputationDescription_6ff963f4752e,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_6ff963f4752e,
  @SummaryDescription = @SummaryDescription_6ff963f4752e,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_6ff963f4752e,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_6ff963f4752e,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_6ff963f4752e,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_6ff963f4752e,
  @SourceObjectName = @SourceObjectName_6ff963f4752e,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_6ff963f4752e
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryField @ID = @ID_6ff963f4752e,
  @QueryID = @QueryID_6ff963f4752e,
  @Name = @Name_6ff963f4752e,
  @Description = @Description_6ff963f4752e,
  @Description_Clear = 1,
  @Sequence = @Sequence_6ff963f4752e,
  @SQLBaseType = @SQLBaseType_6ff963f4752e,
  @SQLFullType = @SQLFullType_6ff963f4752e,
  @SourceEntityID = @SourceEntityID_6ff963f4752e,
  @SourceEntityID_Clear = 1,
  @SourceFieldName = @SourceFieldName_6ff963f4752e,
  @SourceFieldName_Clear = 1,
  @IsComputed = @IsComputed_6ff963f4752e,
  @ComputationDescription = @ComputationDescription_6ff963f4752e,
  @ComputationDescription_Clear = 1,
  @IsSummary = @IsSummary_6ff963f4752e,
  @SummaryDescription = @SummaryDescription_6ff963f4752e,
  @SummaryDescription_Clear = 1,
  @DetectionMethod = @DetectionMethod_6ff963f4752e,
  @AutoDetectConfidenceScore = @AutoDetectConfidenceScore_6ff963f4752e,
  @AutoDetectConfidenceScore_Clear = 1,
  @SourceEntityFieldID = @SourceEntityFieldID_6ff963f4752e,
  @SourceEntityFieldID_Clear = 1,
  @IsNullable = @IsNullable_6ff963f4752e,
  @SourceObjectName = @SourceObjectName_6ff963f4752e,
  @SourceObjectName_Clear = 1,
  @InAllBranchVariants = @InAllBranchVariants_6ff963f4752e
END;

-- Save MJ: Query Parameters (core SP call only)
DECLARE @DetectionMethod_f486a8ffca59 NVARCHAR(50),
@ID_f486a8ffca59 UNIQUEIDENTIFIER
SET
  @DetectionMethod_f486a8ffca59 = N'Parser'
SET
  @ID_f486a8ffca59 = '78A0DAE3-6430-4B1E-9399-CC0B06E3F273' EXEC [${mjSchema}].spUpdateQueryParameter @DetectionMethod = @DetectionMethod_f486a8ffca59,
  @ID = @ID_f486a8ffca59;

-- Save MJ: Query Parameters (core SP call only)
DECLARE @DetectionMethod_c4ec2fc3522c NVARCHAR(50),
@ID_c4ec2fc3522c UNIQUEIDENTIFIER
SET
  @DetectionMethod_c4ec2fc3522c = N'Parser'
SET
  @ID_c4ec2fc3522c = '799DF645-B687-4D6A-A5AE-05E853D54877' EXEC [${mjSchema}].spUpdateQueryParameter @DetectionMethod = @DetectionMethod_c4ec2fc3522c,
  @ID = @ID_c4ec2fc3522c;

-- Save MJ: Queries (core SP call only)
DECLARE @DefinitionFingerprint_a2a54cbd9725 NVARCHAR(100),
@ID_a2a54cbd9725 UNIQUEIDENTIFIER
SET
  @DefinitionFingerprint_a2a54cbd9725 = N'254d82a1339ab629a1fba78169bc4c965f9d748b3faa59367e63230adde7c26b'
SET
  @ID_a2a54cbd9725 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23' EXEC [${mjSchema}].spUpdateQuery @DefinitionFingerprint = @DefinitionFingerprint_a2a54cbd9725,
  @ID = @ID_a2a54cbd9725;

-- Save MJ: Query Permissions (core SP call only)
DECLARE @ID_91a7f26914a1 UNIQUEIDENTIFIER,
@QueryID_91a7f26914a1 UNIQUEIDENTIFIER,
@RoleID_91a7f26914a1 UNIQUEIDENTIFIER
SET
  @ID_91a7f26914a1 = '6C466207-E7AD-40B8-A2F1-74B414190E2D'
SET
  @QueryID_91a7f26914a1 = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @RoleID_91a7f26914a1 = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[Role]
    WHERE
      LOWER([Name]) = LOWER(N'Developer')
  ) IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryPermission]
    WHERE
      [ID] = @ID_91a7f26914a1
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryPermission @ID = @ID_91a7f26914a1,
  @QueryID = @QueryID_91a7f26914a1,
  @RoleID = @RoleID_91a7f26914a1
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryPermission @ID = @ID_91a7f26914a1,
  @QueryID = @QueryID_91a7f26914a1,
  @RoleID = @RoleID_91a7f26914a1
END;

-- Save MJ: Query Permissions (core SP call only)
DECLARE @ID_88ad805c6c2f UNIQUEIDENTIFIER,
@QueryID_88ad805c6c2f UNIQUEIDENTIFIER,
@RoleID_88ad805c6c2f UNIQUEIDENTIFIER
SET
  @ID_88ad805c6c2f = '940ECA80-EBF3-42F3-8D67-ECE15A6B1FE5'
SET
  @QueryID_88ad805c6c2f = '4D6E8B1A-5F23-4C78-90A1-7B8C9D0E1F23'
SET
  @RoleID_88ad805c6c2f = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[Role]
    WHERE
      LOWER([Name]) = LOWER(N'Integration')
  ) IF NOT EXISTS (
    SELECT
      1
    FROM
      [${mjSchema}].[QueryPermission]
    WHERE
      [ID] = @ID_88ad805c6c2f
  )
BEGIN
EXEC [${mjSchema}].spCreateQueryPermission @ID = @ID_88ad805c6c2f,
  @QueryID = @QueryID_88ad805c6c2f,
  @RoleID = @RoleID_88ad805c6c2f
END ELSE
BEGIN
EXEC [${mjSchema}].spUpdateQueryPermission @ID = @ID_88ad805c6c2f,
  @QueryID = @QueryID_88ad805c6c2f,
  @RoleID = @RoleID_88ad805c6c2f
END;

-- Save MJ: Entity Fields (core SP call only)
DECLARE @Configuration_2f7119de6ca3 NVARCHAR(MAX),
@ID_2f7119de6ca3 UNIQUEIDENTIFIER
SET
  @Configuration_2f7119de6ca3 = N'{
  "Hierarchy": {
    "IsHierarchy": false
  }
}'
SET
  @ID_2f7119de6ca3 = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[EntityField]
    WHERE
      [EntityID] = (
        SELECT
          [ID]
        FROM
          [${mjSchema}].[Entity]
        WHERE
          LOWER([Name]) = LOWER(N'MJ_BizApps_Orders: Order Lines')
      )
      AND LOWER([Name]) = LOWER(N'ReversesOrderLineID')
  )
EXEC [${mjSchema}].spUpdateEntityField @Configuration = @Configuration_2f7119de6ca3,
  @ID = @ID_2f7119de6ca3;

-- Save MJ: Entity Fields (core SP call only)
DECLARE @Configuration_d8f30e485867 NVARCHAR(MAX),
@ID_d8f30e485867 UNIQUEIDENTIFIER
SET
  @Configuration_d8f30e485867 = N'{
  "Hierarchy": {
    "IsHierarchy": false
  }
}'
SET
  @ID_d8f30e485867 = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[EntityField]
    WHERE
      [EntityID] = (
        SELECT
          [ID]
        FROM
          [${mjSchema}].[Entity]
        WHERE
          LOWER([Name]) = LOWER(N'MJ_BizApps_Orders: Order Headers')
      )
      AND LOWER([Name]) = LOWER(N'ReversesOrderHeaderID')
  )
EXEC [${mjSchema}].spUpdateEntityField @Configuration = @Configuration_d8f30e485867,
  @ID = @ID_d8f30e485867;

-- Save MJ: Entity Fields (core SP call only)
DECLARE @Configuration_b57e085e8ba6 NVARCHAR(MAX),
@ID_b57e085e8ba6 UNIQUEIDENTIFIER
SET
  @Configuration_b57e085e8ba6 = N'{
  "Hierarchy": {
    "IsHierarchy": false
  }
}'
SET
  @ID_b57e085e8ba6 = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[EntityField]
    WHERE
      [EntityID] = (
        SELECT
          [ID]
        FROM
          [${mjSchema}].[Entity]
        WHERE
          LOWER([Name]) = LOWER(N'MJ_BizApps_Orders: Payment Headers')
      )
      AND LOWER([Name]) = LOWER(N'ReversesPaymentHeaderID')
  )
EXEC [${mjSchema}].spUpdateEntityField @Configuration = @Configuration_b57e085e8ba6,
  @ID = @ID_b57e085e8ba6;

-- Save MJ: Entity Fields (core SP call only)
DECLARE @Configuration_f0007cc3f517 NVARCHAR(MAX),
@ID_f0007cc3f517 UNIQUEIDENTIFIER
SET
  @Configuration_f0007cc3f517 = N'{
  "Hierarchy": {
    "IsHierarchy": false
  }
}'
SET
  @ID_f0007cc3f517 = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[EntityField]
    WHERE
      [EntityID] = (
        SELECT
          [ID]
        FROM
          [${mjSchema}].[Entity]
        WHERE
          LOWER([Name]) = LOWER(N'MJ_BizApps_Orders: Products')
      )
      AND LOWER([Name]) = LOWER(N'SuccessorProductID')
  )
EXEC [${mjSchema}].spUpdateEntityField @Configuration = @Configuration_f0007cc3f517,
  @ID = @ID_f0007cc3f517;

-- Save MJ: Entity Fields (core SP call only)
DECLARE @Configuration_c071e4c7e280 NVARCHAR(MAX),
@ID_c071e4c7e280 UNIQUEIDENTIFIER
SET
  @Configuration_c071e4c7e280 = N'{
  "Hierarchy": {
    "IsHierarchy": false
  }
}'
SET
  @ID_c071e4c7e280 = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[EntityField]
    WHERE
      [EntityID] = (
        SELECT
          [ID]
        FROM
          [${mjSchema}].[Entity]
        WHERE
          LOWER([Name]) = LOWER(N'MJ_BizApps_Orders: Subscriptions')
      )
      AND LOWER([Name]) = LOWER(N'MigratesFromSubscriptionID')
  )
EXEC [${mjSchema}].spUpdateEntityField @Configuration = @Configuration_c071e4c7e280,
  @ID = @ID_c071e4c7e280;

-- Save MJ: Entity Fields (core SP call only)
DECLARE @Configuration_7a4699ee355f NVARCHAR(MAX),
@ID_7a4699ee355f UNIQUEIDENTIFIER
SET
  @Configuration_7a4699ee355f = N'{
  "Hierarchy": {
    "IsHierarchy": false
  }
}'
SET
  @ID_7a4699ee355f = (
    SELECT
      [ID]
    FROM
      [${mjSchema}].[EntityField]
    WHERE
      [EntityID] = (
        SELECT
          [ID]
        FROM
          [${mjSchema}].[Entity]
        WHERE
          LOWER([Name]) = LOWER(N'MJ_BizApps_Orders: Subscriptions')
      )
      AND LOWER([Name]) = LOWER(N'MigratesToSubscriptionID')
  )
EXEC [${mjSchema}].spUpdateEntityField @Configuration = @Configuration_7a4699ee355f,
  @ID = @ID_7a4699ee355f;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_ba1e3539ef3e NVARCHAR(MAX),
@DetectionMethod_ba1e3539ef3e NVARCHAR(50),
@ID_ba1e3539ef3e UNIQUEIDENTIFIER
SET
  @Description_ba1e3539ef3e = N'Average gross value per non-voided order for the party, or zero if no orders exist.'
SET
  @DetectionMethod_ba1e3539ef3e = N'AI'
SET
  @ID_ba1e3539ef3e = '09DABDAD-4922-4B5C-B12C-1611331BA6DD' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_ba1e3539ef3e,
  @DetectionMethod = @DetectionMethod_ba1e3539ef3e,
  @ID = @ID_ba1e3539ef3e;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_c471ee197829 NVARCHAR(MAX),
@DetectionMethod_c471ee197829 NVARCHAR(50),
@ID_c471ee197829 UNIQUEIDENTIFIER
SET
  @Description_c471ee197829 = N'JSON array of up to the six most recent non-voided orders for the party, including order details, status, overdue flag, and financial amounts.'
SET
  @DetectionMethod_c471ee197829 = N'AI'
SET
  @ID_c471ee197829 = '860CF698-CED7-46FE-9F74-453ECE5ABFB0' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_c471ee197829,
  @DetectionMethod = @DetectionMethod_c471ee197829,
  @ID = @ID_c471ee197829;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_4da52e0f5d8c NVARCHAR(MAX),
@DetectionMethod_4da52e0f5d8c NVARCHAR(50),
@ID_4da52e0f5d8c UNIQUEIDENTIFIER
SET
  @Description_4da52e0f5d8c = N'Total number of non-voided orders placed by the party.'
SET
  @DetectionMethod_4da52e0f5d8c = N'AI'
SET
  @ID_4da52e0f5d8c = '0E9FC39E-005A-4E5E-BE2F-9AC91027406E' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_4da52e0f5d8c,
  @DetectionMethod = @DetectionMethod_4da52e0f5d8c,
  @ID = @ID_4da52e0f5d8c;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_9c85077161d0 NVARCHAR(MAX),
@DetectionMethod_9c85077161d0 NVARCHAR(50),
@ID_9c85077161d0 UNIQUEIDENTIFIER
SET
  @Description_9c85077161d0 = N'Number of non-voided orders for the party that are currently overdue.'
SET
  @DetectionMethod_9c85077161d0 = N'AI'
SET
  @ID_9c85077161d0 = '6BD6985B-5235-407E-BCBF-A19462A1A194' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_9c85077161d0,
  @DetectionMethod = @DetectionMethod_9c85077161d0,
  @ID = @ID_9c85077161d0;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_9671eacf527b NVARCHAR(MAX),
@DetectionMethod_9671eacf527b NVARCHAR(50),
@ID_9671eacf527b UNIQUEIDENTIFIER
SET
  @Description_9671eacf527b = N'Date of the party''s earliest non-voided order, or null if no orders exist.'
SET
  @DetectionMethod_9671eacf527b = N'AI'
SET
  @ID_9671eacf527b = 'C4E06612-0C86-4328-9EA2-AA1D745BD3B0' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_9671eacf527b,
  @DetectionMethod = @DetectionMethod_9671eacf527b,
  @ID = @ID_9671eacf527b;

GO

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_743eba8a576e NVARCHAR(MAX),
@DetectionMethod_743eba8a576e NVARCHAR(50),
@ID_743eba8a576e UNIQUEIDENTIFIER
SET
  @Description_743eba8a576e = N'JSON array of up to the four most recently started active subscriptions for the party.'
SET
  @DetectionMethod_743eba8a576e = N'AI'
SET
  @ID_743eba8a576e = '2DE90CE0-D4AA-4502-8614-C0E67C6986CF' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_743eba8a576e,
  @DetectionMethod = @DetectionMethod_743eba8a576e,
  @ID = @ID_743eba8a576e;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_920e98e3efc8 NVARCHAR(MAX),
@DetectionMethod_920e98e3efc8 NVARCHAR(50),
@ID_920e98e3efc8 UNIQUEIDENTIFIER
SET
  @Description_920e98e3efc8 = N'Number of non-voided orders for the party that are overdue or have an unpaid balance.'
SET
  @DetectionMethod_920e98e3efc8 = N'AI'
SET
  @ID_920e98e3efc8 = 'DB5FCB5F-5154-42AD-8CF4-C60C87225DE7' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_920e98e3efc8,
  @DetectionMethod = @DetectionMethod_920e98e3efc8,
  @ID = @ID_920e98e3efc8;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_1bc5597a1a88 NVARCHAR(MAX),
@DetectionMethod_1bc5597a1a88 NVARCHAR(50),
@ID_1bc5597a1a88 UNIQUEIDENTIFIER
SET
  @Description_1bc5597a1a88 = N'Number of years since the party''s first non-voided order relative to the current business day, or null if no orders exist.'
SET
  @DetectionMethod_1bc5597a1a88 = N'AI'
SET
  @ID_1bc5597a1a88 = '97E822AE-2ACA-49E2-ABFF-D8E3D2E3987E' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_1bc5597a1a88,
  @DetectionMethod = @DetectionMethod_1bc5597a1a88,
  @ID = @ID_1bc5597a1a88;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_6ff963f4752e NVARCHAR(MAX),
@DetectionMethod_6ff963f4752e NVARCHAR(50),
@ID_6ff963f4752e UNIQUEIDENTIFIER
SET
  @Description_6ff963f4752e = N'JSON array of total non-voided order spend for each of the past six months, ordered from oldest to newest.'
SET
  @DetectionMethod_6ff963f4752e = N'AI'
SET
  @ID_6ff963f4752e = '6B62A0DF-6FF2-48A4-A324-DE1E6E741B1E' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_6ff963f4752e,
  @DetectionMethod = @DetectionMethod_6ff963f4752e,
  @ID = @ID_6ff963f4752e;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_678892c3a903 NVARCHAR(MAX),
@DetectionMethod_678892c3a903 NVARCHAR(50),
@ID_678892c3a903 UNIQUEIDENTIFIER
SET
  @Description_678892c3a903 = N'Total number of active subscriptions for the party.'
SET
  @DetectionMethod_678892c3a903 = N'AI'
SET
  @ID_678892c3a903 = '882FDF78-BF1E-4E83-91BA-E4F9C474D1FC' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_678892c3a903,
  @DetectionMethod = @DetectionMethod_678892c3a903,
  @ID = @ID_678892c3a903;

-- Save MJ: Query Fields (core SP call only)
DECLARE @Description_8aa01974d165 NVARCHAR(MAX),
@DetectionMethod_8aa01974d165 NVARCHAR(50),
@ID_8aa01974d165 UNIQUEIDENTIFIER
SET
  @Description_8aa01974d165 = N'Total gross amount across all non-voided orders for the party.'
SET
  @DetectionMethod_8aa01974d165 = N'AI'
SET
  @ID_8aa01974d165 = '2F5A79D8-27DC-4A6C-A1F8-FAE960B328E3' EXEC [${mjSchema}].spUpdateQueryField @Description = @Description_8aa01974d165,
  @DetectionMethod = @DetectionMethod_8aa01974d165,
  @ID = @ID_8aa01974d165;
