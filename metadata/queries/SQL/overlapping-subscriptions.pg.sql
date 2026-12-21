-- Overlapping subscriptions for one holder (PostgreSQL twin of overlapping-subscriptions.sql).
-- Finance exception review, golive #279 type 5.
--
-- Grain: subscription pair ordered by creation so the later subscription is the one that created
-- the overlap. Subscriptions created at the same instant are ordered by SubscriptionNumber, which
-- is assigned in creation order. Coverage is SubscriptionTerm (excluding Canceled and Lapsed terms) over
-- subscriptions that are not Migrated. MatchBasis is SameProduct, SameFamily, or SameCategory.
-- LaterOverlappingTermsAmount is an upper bound: the full amount of each overlapping later term.
-- Optional parameters: CompanyID, PeriodStart, PeriodEnd.
WITH live AS (
    SELECT
        s."ID",
        s."SubscriptionNumber",
        s."CompanyID",
        s."Company",
        s."ProductID",
        s."Product",
        p."ProductCategoryID",
        p."SubscriptionFamilyID",
        s."SubscriptionTypeID",
        s."HolderOrganizationID",
        s."HolderOrganization",
        s."BeneficiaryPersonID",
        s."BeneficiaryPerson",
        s."OrderLineID",
        s."Status",
        s."__mj_CreatedAt"
    FROM __mj_bizappsorders."vwSubscriptions" s
    INNER JOIN __mj_bizappsorders."Product" p
            ON p."ID" = s."ProductID"
    WHERE s."Status" <> 'Migrated'
      {% if CompanyID %}
      AND s."CompanyID" = {{ CompanyID | sqlString }}
      {% endif %}
),
pairs AS (
    SELECT
        a."ID" AS "EarlierID",
        b."ID" AS "LaterID",
        CASE
            WHEN a."ProductID" = b."ProductID" THEN 'SameProduct'
            WHEN a."SubscriptionFamilyID" = b."SubscriptionFamilyID" THEN 'SameFamily'
            ELSE 'SameCategory'
        END AS "MatchBasis"
    FROM live a
    INNER JOIN live b
            ON b."ID" <> a."ID"
           AND (a."__mj_CreatedAt" < b."__mj_CreatedAt"
                OR (a."__mj_CreatedAt" = b."__mj_CreatedAt" AND a."SubscriptionNumber" < b."SubscriptionNumber"))
           AND (   (a."HolderOrganizationID" IS NOT NULL AND a."HolderOrganizationID" = b."HolderOrganizationID"
                    AND (a."BeneficiaryPersonID" IS NULL OR b."BeneficiaryPersonID" IS NULL
                         OR a."BeneficiaryPersonID" = b."BeneficiaryPersonID"))
                OR (a."HolderOrganizationID" IS NULL AND b."HolderOrganizationID" IS NULL
                    AND a."BeneficiaryPersonID" = b."BeneficiaryPersonID"))
           AND (   a."ProductID" = b."ProductID"
                OR a."SubscriptionFamilyID" = b."SubscriptionFamilyID"
                OR (a."ProductCategoryID" = b."ProductCategoryID"
                    AND a."SubscriptionTypeID" = b."SubscriptionTypeID"
                    AND (a."SubscriptionFamilyID" IS NULL OR b."SubscriptionFamilyID" IS NULL)))
),
overlapping_pairs AS (
    SELECT
        pr."EarlierID",
        pr."LaterID",
        pr."MatchBasis",
        MIN(CASE WHEN ta."StartDate" > tb."StartDate" THEN ta."StartDate" ELSE tb."StartDate" END) AS "OverlapStart",
        MAX(CASE WHEN ta."EndDate"   < tb."EndDate"   THEN ta."EndDate"   ELSE tb."EndDate"   END) AS "OverlapEnd"
    FROM pairs pr
    INNER JOIN __mj_bizappsorders."SubscriptionTerm" ta
            ON ta."SubscriptionID" = pr."EarlierID"
           AND ta."Status" NOT IN ('Canceled', 'Lapsed')
    INNER JOIN __mj_bizappsorders."SubscriptionTerm" tb
            ON tb."SubscriptionID" = pr."LaterID"
           AND tb."Status" NOT IN ('Canceled', 'Lapsed')
           AND tb."StartDate" <= ta."EndDate"
           AND ta."StartDate" <= tb."EndDate"
    GROUP BY pr."EarlierID", pr."LaterID", pr."MatchBasis"
)
SELECT
    e."CompanyID",
    e."Company"                       AS "CompanyName",
    ov."MatchBasis",
    e."HolderOrganizationID",
    e."HolderOrganization"            AS "HolderOrganizationName",
    e."BeneficiaryPersonID",
    e."BeneficiaryPerson"             AS "BeneficiaryPersonName",
    ov."OverlapStart",
    ov."OverlapEnd",
    e."ID"                            AS "EarlierSubscriptionID",
    e."SubscriptionNumber"            AS "EarlierSubscriptionNumber",
    e."Product"                       AS "EarlierProductName",
    e."Status"                        AS "EarlierStatus",
    eo."OrderNumber"                  AS "EarlierOrderNumber",
    l."ID"                            AS "LaterSubscriptionID",
    l."SubscriptionNumber"            AS "LaterSubscriptionNumber",
    l."Product"                       AS "LaterProductName",
    l."Status"                        AS "LaterStatus",
    lo."ID"                           AS "LaterOrderHeaderID",
    lo."OrderNumber"                  AS "LaterOrderNumber",
    lo."ConfirmedAt"                  AS "LaterOrderConfirmedAt",
    COALESCE(lol."AcknowledgesCoverageOverlap", false) AS "LaterOverlapAcknowledged",
    lol."CoverageOverlapReason"       AS "LaterOverlapReason",
    amt."LaterOverlappingTermsAmount"
FROM overlapping_pairs ov
INNER JOIN live e ON e."ID" = ov."EarlierID"
INNER JOIN live l ON l."ID" = ov."LaterID"
-- Summed per later term, not per overlapping term pair: a later term that overlaps two earlier
-- terms is counted once.
LEFT JOIN LATERAL (
    SELECT SUM(tb."Amount") AS "LaterOverlappingTermsAmount"
    FROM __mj_bizappsorders."SubscriptionTerm" tb
    WHERE tb."SubscriptionID" = ov."LaterID"
      AND tb."Status" NOT IN ('Canceled', 'Lapsed')
      AND EXISTS (
          SELECT 1
          FROM __mj_bizappsorders."SubscriptionTerm" ta
          WHERE ta."SubscriptionID" = ov."EarlierID"
            AND ta."Status" NOT IN ('Canceled', 'Lapsed')
            AND tb."StartDate" <= ta."EndDate"
            AND ta."StartDate" <= tb."EndDate")
) amt ON true
LEFT JOIN __mj_bizappsorders."OrderLine" eol ON eol."ID" = e."OrderLineID"
LEFT JOIN __mj_bizappsorders."OrderHeader" eo ON eo."ID" = eol."OrderHeaderID"
LEFT JOIN __mj_bizappsorders."OrderLine" lol ON lol."ID" = l."OrderLineID"
LEFT JOIN __mj_bizappsorders."OrderHeader" lo ON lo."ID" = lol."OrderHeaderID"
WHERE 1 = 1
  {% if PeriodStart %}
  AND ov."OverlapEnd" >= CAST({{ PeriodStart | sqlString }} AS DATE)
  {% endif %}
  {% if PeriodEnd %}
  AND ov."OverlapStart" <= CAST({{ PeriodEnd | sqlString }} AS DATE)
  {% endif %}
-- NULLS FIRST matches the SQL Server sort order: a pair with no holder organization lists first.
ORDER BY
    e."Company" NULLS FIRST, e."HolderOrganization" NULLS FIRST, e."BeneficiaryPerson" NULLS FIRST, ov."OverlapStart";
