-- Single-query party orders overview bundle for Person and Organization forms (PostgreSQL twin of party-orders-overview.sql).
-- Returns overview KPI figures, 6-month spend trajectory, top 6 recent orders, and top 4 active subscriptions.
-- PartyKind is only used in Nunjucks branches — it never touches SQL text.
-- PartyID is quoted via sqlString.
-- Today comes from the scalar fnBusinessDayOf(now) in a derived table, not FROM fnBusinessToday(),
-- so MJ 6.3's saved-query relation gate permits non-admin runs (#1225).
SELECT
    COALESCE(o."OrderCount", 0)::int AS "OrderCount",
    COALESCE(o."OpenCount", 0)::int AS "OpenCount",
    COALESCE(o."OverdueCount", 0)::int AS "OverdueCount",
    COALESCE(o."LifetimeValue", 0)::numeric AS "LifetimeValue",
    CASE
        WHEN COALESCE(o."OrderCount", 0) > 0 THEN (COALESCE(o."LifetimeValue", 0) / o."OrderCount")::numeric
        ELSE 0::numeric
    END AS "AvgOrderValue",
    o."FirstOrderDate" AS "FirstOrderDate",
    CASE
        WHEN o."FirstOrderDate" IS NULL THEN NULL
        ELSE (EXTRACT(YEAR FROM bt."Today") - EXTRACT(YEAR FROM o."FirstOrderDate"))::int
    END AS "YearsAsCustomer",
    COALESCE(s."ActiveSubCount", 0)::int AS "ActiveSubCount",
    r."RecentOrdersJson",
    sub_agg."ActiveSubscriptionsJson",
    traj."MonthlyTrajectoryJson"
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
) s ON true
LEFT JOIN LATERAL (
    SELECT json_agg(
        json_build_object(
            'ID', h."ID",
            'OrderNumber', h."OrderNumber",
            'OrderDate', h."OrderDate",
            'Status', h."Status",
            'IsOverdue', h."IsOverdue",
            'TotalGross', COALESCE(h."TotalGross", 0),
            'AmountPaid', COALESCE(h."AmountPaid", 0),
            'Balance', COALESCE(h."Balance", 0)
        )
        ORDER BY h."OrderDate" DESC
    )::text AS "RecentOrdersJson"
    FROM (
        SELECT
            h."ID",
            h."OrderNumber",
            h."OrderDate",
            h."Status",
            h."IsOverdue",
            h."TotalGross",
            h."AmountPaid",
            h."Balance"
        FROM __mj_bizappsorders."vwOrderHeaders" h
        WHERE h."Status" <> 'Voided'
          {% if PartyKind == "person" %}
          AND h."BillToPersonID" = {{ PartyID | sqlString }}
          {% else %}
          AND h."BillToOrganizationID" = {{ PartyID | sqlString }}
          {% endif %}
        ORDER BY h."OrderDate" DESC
        LIMIT 6
    ) h
) r ON true
LEFT JOIN LATERAL (
    SELECT json_agg(
        json_build_object(
            'ID', sub."ID",
            'SubscriptionNumber', sub."SubscriptionNumber",
            'Product', sub."Product",
            'SubscriptionType', sub."SubscriptionType",
            'Status', sub."Status",
            'StartDate', sub."StartDate",
            'EndDate', sub."EndDate",
            'AutoRenew', sub."AutoRenew"
        )
        ORDER BY sub."StartDate" DESC
    )::text AS "ActiveSubscriptionsJson"
    FROM (
        SELECT
            sub."ID",
            sub."SubscriptionNumber",
            sub."Product",
            sub."SubscriptionType",
            sub."Status",
            sub."StartDate",
            sub."EndDate",
            sub."AutoRenew"
        FROM __mj_bizappsorders."vwSubscriptions" sub
        WHERE sub."Status" = 'Active'
          {% if PartyKind == "person" %}
          AND sub."BeneficiaryPersonID" = {{ PartyID | sqlString }}
          {% else %}
          AND sub."HolderOrganizationID" = {{ PartyID | sqlString }}
          {% endif %}
        ORDER BY sub."StartDate" DESC
        LIMIT 4
    ) sub
) sub_agg ON true
LEFT JOIN LATERAL (
    SELECT json_agg(
        json_build_object(
            'MonthOffset', m."MonthOffset",
            'MonthLabel', m."MonthLabel",
            'MonthShort', m."MonthShort",
            'Amount', COALESCE(h_agg."Amount", 0)
        )
        ORDER BY m."MonthOffset" DESC
    )::text AS "MonthlyTrajectoryJson"
    FROM (
        SELECT 0 AS "MonthOffset", to_char(date_trunc('month', bt."Today"), 'YYYY-MM') AS "MonthKey", to_char(date_trunc('month', bt."Today"), 'FMMonth YYYY') AS "MonthLabel", to_char(date_trunc('month', bt."Today"), 'Mon') AS "MonthShort"
        UNION ALL SELECT 1, to_char(date_trunc('month', bt."Today") - interval '1 month', 'YYYY-MM'), to_char(date_trunc('month', bt."Today") - interval '1 month', 'FMMonth YYYY'), to_char(date_trunc('month', bt."Today") - interval '1 month', 'Mon')
        UNION ALL SELECT 2, to_char(date_trunc('month', bt."Today") - interval '2 month', 'YYYY-MM'), to_char(date_trunc('month', bt."Today") - interval '2 month', 'FMMonth YYYY'), to_char(date_trunc('month', bt."Today") - interval '2 month', 'Mon')
        UNION ALL SELECT 3, to_char(date_trunc('month', bt."Today") - interval '3 month', 'YYYY-MM'), to_char(date_trunc('month', bt."Today") - interval '3 month', 'FMMonth YYYY'), to_char(date_trunc('month', bt."Today") - interval '3 month', 'Mon')
        UNION ALL SELECT 4, to_char(date_trunc('month', bt."Today") - interval '4 month', 'YYYY-MM'), to_char(date_trunc('month', bt."Today") - interval '4 month', 'FMMonth YYYY'), to_char(date_trunc('month', bt."Today") - interval '4 month', 'Mon')
        UNION ALL SELECT 5, to_char(date_trunc('month', bt."Today") - interval '5 month', 'YYYY-MM'), to_char(date_trunc('month', bt."Today") - interval '5 month', 'FMMonth YYYY'), to_char(date_trunc('month', bt."Today") - interval '5 month', 'Mon')
    ) m
    LEFT JOIN (
        SELECT to_char(h."OrderDate", 'YYYY-MM') AS "MonthKey", SUM(COALESCE(h."TotalGross", 0)) AS "Amount"
        FROM __mj_bizappsorders."vwOrderHeaders" h
        WHERE h."Status" <> 'Voided'
          {% if PartyKind == "person" %}
          AND h."BillToPersonID" = {{ PartyID | sqlString }}
          {% else %}
          AND h."BillToOrganizationID" = {{ PartyID | sqlString }}
          {% endif %}
        GROUP BY to_char(h."OrderDate", 'YYYY-MM')
    ) h_agg ON m."MonthKey" = h_agg."MonthKey"
) traj ON true;
