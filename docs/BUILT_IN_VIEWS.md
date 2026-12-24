# BizApps Orders — Built-In Data Explorer Views

**BizApps Orders** ships five Layer 2 built-in `MJ: User Views` out of the box covering end-to-end order-to-cash operations: Master-Detail order and receivables inspection, dual-axis monthly bookings & average ticket analytics, quarterly revenue × order-type heatmaps, visual product catalog browsing, and recurring subscription lifecycle tracking.

These views live in `metadata/user-views/.builtin-views.json` with 1:1 `UI`-role view grants in `metadata/resource-permissions/.builtin-views-permissions.json`, owned by the platform `System` user (`not.set@nowhere.com`), marked `IsShared = true`, `IsDefault = false`, and `ApprovalStatus = "Approved"`.

> **3-Layer Architecture & Authoring Standard:** See [`guides/BUILT_IN_VIEWS_GUIDE.md`](https://github.com/MemberJunction/MJ/blob/next/guides/BUILT_IN_VIEWS_GUIDE.md) in `MemberJunction/MJ` for the platform-wide Layer 1 / Layer 2 / Layer 3 placement rules, schema validation contract, and security model.

---

## Domain Workflows Covered

1. **Order-as-Receivable Master Console (`Grid` 3-Tier Master-Detail)**: Monitor non-voided orders with sticky `TotalGross`, `AmountPaid`, and `Balance` (Open AR) totals and overdue alerts; expand any row into `Order Lines → Price Breakdown`, `Payment Allocations`, `Payment Schedules`, and live `External Invoices` / `Access Overrides` form panels.
2. **Executive Revenue Trends (`Chart` Combo)**: Track monthly confirmed `Sale` bookings (bars) alongside average order value (line) on a dual-axis combo chart with click-to-drill-down into the underlying orders.
3. **Multi-Entity Bookings & Open AR Matrix (`Pivot` Heatmap)**: Cross-tabulate `Company → OrderType × Quarter` across gross bookings, open AR, and order counts with `cool-blue` heatmap shading and subtotals.
4. **Visual Product Catalog (`Cards` Grouped Masonry)**: Browse active products grouped by `ProductCategory` with SSP currency metrics, `ProductType` badges, and instant switch to a Master-Detail Grid exposing live `Pricing` and `Accounting` form panels, `Price Schedule`, and `Entitlements`.
5. **Subscription Lifecycle & Renewals (`Kanban` + `Grid` Master-Detail)**: Track `Trialing`, `Active`, `Paused`, `Migrated`, and `Canceled` subscriptions in `Company` swimlanes sorted by renewal date, or switch to Grid to inspect live `Overview`, `Terms`, and `Revenue Recognition` form panels alongside a chronological `Lifecycle Events` timeline and `Entitlement Grants`.

---

## Built-In Views Catalog

| # | View Name | Entity | Modality | Features Enabled | Business Question Answered | Stable View ID |
|---|---|---|---|---|---|---|
| 1 | **Orders — Order-to-Cash Master Console** | `MJ_BizApps_Orders: Order Headers` | `Grid` | Non-voided filter, sticky Gross/Paid/Open AR totals, status/overdue badges, 3-tier Tabbed Master-Detail (`Order Summary`, `Order Lines → Price Breakdown`, `Payment Allocations`, `Payment Schedules`, Form Contributions `External Invoices` & `Access Overrides`) | What is the full billing, payment allocation, installment schedule, and AR balance status of each active order? | `7F046BB9-4EDA-429B-AF2F-378B4531ECFF` |
| 2 | **Orders — Monthly Revenue & Average Ticket** | `MJ_BizApps_Orders: Order Headers` | `Chart` | Confirmed Sale filter, dual-axis `combo` Bar (Total Gross USD) + Line (Avg Order Value) bucketed by month, curated drill-down `GridState` | How are monthly confirmed bookings and average order size trending over time? | `C482FBB0-FF1A-48E4-B6FD-71FE8BA969B1` |
| 3 | **Orders — Revenue Matrix by Type & Quarter** | `MJ_BizApps_Orders: Order Headers` | `Pivot` | Non-voided filter, `Company → OrderType × OrderDate (quarter)` Pivot with `cool-blue` heatmap, `dots` icons, subtotals, grand totals, and drill-down `GridState` | How do gross bookings, open receivables, and order volumes break down by legal entity, order type, and quarter? | `65424165-7024-46F8-A5E6-33086479F2DE` |
| 4 | **Products — Visual Catalog & Pricing Explorer** | `MJ_BizApps_Orders: Products` | `Cards` | Active filter, category-grouped masonry cards with `StandaloneSellingPrice` metric and `ProductType` badge, plus `Grid` Master-Detail (`Pricing`, `Accounting`, `Price Schedule`, `Entitlements`) | What active products are available by category, how are they priced, and what revenue recognition or entitlement rules apply? | `66D7BF94-D886-44F1-8087-6FA24C1352F7` |
| 5 | **Subscriptions — Lifecycle & Renewal Board** | `MJ_BizApps_Orders: Subscriptions` | `Kanban` | `Status` columns (`Trialing → Active → Paused → Migrated → Canceled`) across `Company` swimlanes sorted by `EndDate`, plus `Grid` Master-Detail (`Overview`, `Terms`, `Revenue Recognition`, `Lifecycle Events` Timeline, `Entitlement Grants`) | Which recurring subscriptions are active, trialing, paused, or approaching renewal across each company? | `2BB1DF32-618D-44B5-B2EB-967D9599C428` |

### Stable Deep-Link Pattern

Every view carries a deterministic uppercase UUID for bookmarkable deep links in Data Explorer, dashboards, and runbooks:

```text
/app/data-explorer/Data?entity=MJ_BizApps_Orders%3A%20Order%20Headers&viewId=7F046BB9-4EDA-429B-AF2F-378B4531ECFF
/app/data-explorer/Data?entity=MJ_BizApps_Orders%3A%20Order%20Headers&viewId=C482FBB0-FF1A-48E4-B6FD-71FE8BA969B1
/app/data-explorer/Data?entity=MJ_BizApps_Orders%3A%20Order%20Headers&viewId=65424165-7024-46F8-A5E6-33086479F2DE
/app/data-explorer/Data?entity=MJ_BizApps_Orders%3A%20Products&viewId=66D7BF94-D886-44F1-8087-6FA24C1352F7
/app/data-explorer/Data?entity=MJ_BizApps_Orders%3A%20Subscriptions&viewId=2BB1DF32-618D-44B5-B2EB-967D9599C428
```

---

## Security & Administrator Governance

Sharing built-in views with the `UI` role (`PermissionLevel = View`) **never** bypasses Entity Permissions, Row-Level Security (RLS), or Field-Level Security (FLS). Viewers see only the companies, orders, payments, and subscriptions their security policies permit, and any Master-Detail panel referencing an entity they cannot read fails closed cleanly.

Administrators (`User.Type = 'Owner'`) manage built-in views directly inside MJ Explorer:

- **Turn Off Globally:** Open **Data Explorer → Configure View → Properties** (or edit the `MJ: User Views` record) and set **`IsShared = false`** to hide a view immediately for all non-owner users without deleting its record.
- **Restrict to Specific Roles:** Open **Configure View → Sharing** (`MJ: Resource Permissions`), remove the `UI` role `View` grant, and grant `View` only to specific roles (such as Billing Operations or Finance).
- **Customize Safely (`Save As`):** Open a built-in view and click **Save As** to save a team-owned variant with custom filters, columns, or Master-Detail tabs, then optionally set `IsShared = false` on the built-in original.
