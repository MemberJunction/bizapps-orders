-- One-row party lifetime for the Person / Organization form header (PostgreSQL twin of party-order-lifetime.sql).
-- PartyKind is only used in Nunjucks branches — it never touches SQL text.
-- PartyID is quoted via sqlString.
-- Today comes from the scalar fnBusinessDayOf(now) in a derived table, not FROM fnBusinessToday(),
-- so MJ 6.3's saved-query relation gate permits non-admin runs (#1225).
SELECT
    COALESCE(o."OrderCount", 0)::int AS "OrderCount",
    COALESCE(o."OpenCount", 0)::int AS "OpenCount",
    COALESCE(o."OverdueCount", 0)::int AS "OverdueCount",
    COALESCE(o."LifetimeValue", 0)::numeric AS "LifetimeValue",
    o."FirstOrderDate" AS "FirstOrderDate",
    CASE
        WHEN o."FirstOrderDate" IS NULL THEN NULL
        ELSE (EXTRACT(YEAR FROM bt."Today") - EXTRACT(YEAR FROM o."FirstOrderDate"))::int
    END AS "YearsAsCustomer",
    COALESCE(s."ActiveSubCount", 0)::int AS "ActiveSubCount"
FROM (SELECT __mj_bizappscommon."fnBusinessDayOf"(NOW()) AS "Today") AS bt
LEFT JOIN LATERAL (
    SELECT
        COUNT(*)::int AS "OrderCount",
        SUM(CASE WHEN COALESCE(h."IsOverdue", 0) = 1 OR COALESCE(h."Balance", 0) > 0 THEN 1 ELSE 0 END)::int AS "OpenCount",
        SUM(CASE WHEN COALESCE(h."IsOverdue", 0) = 1 THEN 1 ELSE 0 END)::int AS "OverdueCount",
        SUM(COALESCE(h."TotalGross", 0))::numeric AS "LifetimeValue",
        MIN(h."OrderDate") AS "FirstOrderDate"
    FROM __mj_bizappsorders."vwOrderHeaders" h
    WHERE h."Status" <> 'Voided'
      {% if PartyKind == "person" %}
      AND h."BillToPersonID" = {{ PartyID | sqlString }}
      {% else %}
      AND h."BillToOrganizationID" = {{ PartyID | sqlString }}
      {% endif %}
) o ON true
LEFT JOIN LATERAL (
    SELECT COUNT(*)::int AS "ActiveSubCount"
    FROM __mj_bizappsorders."vwSubscriptions" sub
    WHERE sub."Status" = 'Active'
      {% if PartyKind == "person" %}
      AND sub."BeneficiaryPersonID" = {{ PartyID | sqlString }}
      {% else %}
      AND sub."HolderOrganizationID" = {{ PartyID | sqlString }}
      {% endif %}
) s ON true;
