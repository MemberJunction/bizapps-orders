-- =============================================================================================
-- BizApps Orders v7.0.x -- Metadata_Sync (MJ 6.3 / v7.0.0 release)
-- =============================================================================================
-- Ships all substantive metadata/ changes since v5.57.0 not already written by V202612101200 or
-- V202612170000:
--   1. Application 'Orders' (DefaultForNewUser=0, DefaultSequence=520) +
--      Components 'OrdersRevenuePipeline' and 'OrdersFulfillmentExceptions'.
--   2. Disable schema application '__mj_BizAppsOrders'.
--   3. Chief of Staff AI Skill 'Orders, Billing & Subscriptions', AIAgentSkill link to
--      Chief of Staff, and AISkillAction links (Generate Invoice, Get Records, Get Record).
--   4. Action 'Apply Refund Request Decision' + ActionParam 'TaskID'.
--   5. ApplicationSettings: new 'DelayedStartToleranceDays', updated Comments on
--      'AccessOverrideFallbackApproverRole' and 'RefundApprovalThreshold'.
--   6. EntityField 'MJ_BizApps_Orders: Order Concessions.TimingFacts' form category.
--   7. RemoteOperations: 3 new Refund Request ops + updated OutputTypeDefinition on
--      'Orders.ConfirmReadiness' and 'Orders.GetProgressWorklist'.
--   8. TaskType 'ORDERS_REFUND_APPROVAL' (Refund Approval) in __mj_BizAppsTasks.TaskType.
--   9. TemplateContent 'invoice-standard.html' revised-invoice banner.
--  10. Custom-role EntityPermission rows (4 new Refund Requests role permissions +
--      ReadRLSFilterID bindings on all 14 custom-role EntityPermission records).
--
-- Note: EntityAccessPolicy (74 rows), RowLevelSecurityFilter (59 rows with PG PlatformVariants),
-- and non-admin EntityPermission.ReadRLSFilterID updates are already shipped in
-- V202612170000__v7.0.x__MJ_6_3_Consolidated_Edge.sql, and ORDERS_ORDER_REVIEW rename is in
-- V202612101200__v5.58.x__Orders_OrderReview_TaskType_Distinct_Name.sql.
--
-- All statements are idempotent and safe to re-run.
-- =============================================================================================

-- 1. Update Application 'Orders' defaults
UPDATE [${mjSchema}].[Application]
SET [DefaultForNewUser] = 0,
    [DefaultSequence] = 520
WHERE [ID] = 'D3E6A4C2-8F5B-4C31-9A74-2E3F7C03D501';
GO

-- Upsert Component 'OrdersRevenuePipeline'
IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '9804E300-2425-47A0-B167-D9E42F71F00B')
BEGIN
    UPDATE [${mjSchema}].[Component]
    SET [ApplicationID] = 'D3E6A4C2-8F5B-4C31-9A74-2E3F7C03D501',
        [Name] = N'OrdersRevenuePipeline',
        [Namespace] = N'Orders/Widgets',
        [Version] = N'1.0.0',
        [Title] = N'Orders Revenue Pipeline',
        [Description] = N'Commercial order revenue pipeline across Draft, Quoted, Confirmed, and Overdue stages.',
        [Type] = N'Widget',
        [Status] = N'Published',
        [ApprovalStatus] = N'Approved',
        [ExecutionMode] = N'Compiled',
        [DriverClass] = N'OrdersRevenuePipelineWidget',
        [Icon] = N'fa-solid fa-cart-shopping',
        [Category] = N'Commerce',
        [SupportedSurfaces] = N'home,dashboard,desktop-widget',
        [Specification] = N'{"name":"OrdersRevenuePipeline","namespace":"Orders/Widgets","version":"1.0.0","title":"Orders Revenue Pipeline","description":"Commercial order revenue pipeline across Draft, Quoted, Confirmed, and Overdue stages.","type":"widget","driverClass":"OrdersRevenuePipelineWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","desktop-widget"]}'
    WHERE [ID] = '9804E300-2425-47A0-B167-D9E42F71F00B';
END
ELSE
BEGIN
    INSERT INTO [${mjSchema}].[Component] (
        [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
        [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
        [Category], [SupportedSurfaces], [Specification]
    ) VALUES (
        '9804E300-2425-47A0-B167-D9E42F71F00B', 'D3E6A4C2-8F5B-4C31-9A74-2E3F7C03D501', N'OrdersRevenuePipeline', N'Orders/Widgets', N'1.0.0', N'Orders Revenue Pipeline', N'Commercial order revenue pipeline across Draft, Quoted, Confirmed, and Overdue stages.',
        N'Widget', N'Published', N'Approved', N'Compiled', N'OrdersRevenuePipelineWidget', N'fa-solid fa-cart-shopping',
        N'Commerce', N'home,dashboard,desktop-widget', N'{"name":"OrdersRevenuePipeline","namespace":"Orders/Widgets","version":"1.0.0","title":"Orders Revenue Pipeline","description":"Commercial order revenue pipeline across Draft, Quoted, Confirmed, and Overdue stages.","type":"widget","driverClass":"OrdersRevenuePipelineWidget","defaultColSpan":6,"supportedSurfaces":["home","dashboard","desktop-widget"]}'
    );
END
GO

-- Upsert Component 'OrdersFulfillmentExceptions'
IF EXISTS (SELECT 1 FROM [${mjSchema}].[Component] WHERE [ID] = '02CEDD3D-C388-41E1-96F0-51A8DDA9B006')
BEGIN
    UPDATE [${mjSchema}].[Component]
    SET [ApplicationID] = 'D3E6A4C2-8F5B-4C31-9A74-2E3F7C03D501',
        [Name] = N'OrdersFulfillmentExceptions',
        [Namespace] = N'Orders/Widgets',
        [Version] = N'1.0.0',
        [Title] = N'Fulfillment Exceptions',
        [Description] = N'Physical order lines pending fulfillment, partially fulfilled orders, and overdue shipping exceptions.',
        [Type] = N'Widget',
        [Status] = N'Published',
        [ApprovalStatus] = N'Approved',
        [ExecutionMode] = N'Compiled',
        [DriverClass] = N'OrdersFulfillmentExceptionsWidget',
        [Icon] = N'fa-solid fa-triangle-exclamation',
        [Category] = N'Commerce',
        [SupportedSurfaces] = N'home,dashboard,mobile,tray',
        [Specification] = N'{"name":"OrdersFulfillmentExceptions","namespace":"Orders/Widgets","version":"1.0.0","title":"Fulfillment Exceptions","description":"Physical order lines pending fulfillment, partially fulfilled orders, and overdue shipping exceptions.","type":"widget","driverClass":"OrdersFulfillmentExceptionsWidget","defaultColSpan":4,"supportedSurfaces":["home","dashboard","mobile","tray"]}'
    WHERE [ID] = '02CEDD3D-C388-41E1-96F0-51A8DDA9B006';
END
ELSE
BEGIN
    INSERT INTO [${mjSchema}].[Component] (
        [ID], [ApplicationID], [Name], [Namespace], [Version], [Title], [Description],
        [Type], [Status], [ApprovalStatus], [ExecutionMode], [DriverClass], [Icon],
        [Category], [SupportedSurfaces], [Specification]
    ) VALUES (
        '02CEDD3D-C388-41E1-96F0-51A8DDA9B006', 'D3E6A4C2-8F5B-4C31-9A74-2E3F7C03D501', N'OrdersFulfillmentExceptions', N'Orders/Widgets', N'1.0.0', N'Fulfillment Exceptions', N'Physical order lines pending fulfillment, partially fulfilled orders, and overdue shipping exceptions.',
        N'Widget', N'Published', N'Approved', N'Compiled', N'OrdersFulfillmentExceptionsWidget', N'fa-solid fa-triangle-exclamation',
        N'Commerce', N'home,dashboard,mobile,tray', N'{"name":"OrdersFulfillmentExceptions","namespace":"Orders/Widgets","version":"1.0.0","title":"Fulfillment Exceptions","description":"Physical order lines pending fulfillment, partially fulfilled orders, and overdue shipping exceptions.","type":"widget","driverClass":"OrdersFulfillmentExceptionsWidget","defaultColSpan":4,"supportedSurfaces":["home","dashboard","mobile","tray"]}'
    );
END
GO

-- 2. Disable schema application '__mj_BizAppsOrders'
UPDATE [${mjSchema}].[Application]
SET [Status] = N'Disabled',
    [DefaultForNewUser] = 0
WHERE [Name] = N'__mj_BizAppsOrders';
GO

-- 3. Upsert Chief of Staff AI Skill 'Orders, Billing & Subscriptions' and links
DECLARE @SystemUserID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[User] WHERE [Name] = N'System');
IF @SystemUserID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[AISkill] WHERE [ID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A')
    BEGIN
        UPDATE [${mjSchema}].[AISkill]
        SET [Name] = N'Orders, Billing & Subscriptions',
            [Description] = N'Inspect customer orders, receivables balances, invoices, payments, subscriptions, renewals, entitlements, access overrides, and concessions via RunView and render customer-facing invoices with Generate Invoice. Installed by the BizApps Orders app.',
            [Instructions] = N'# Orders, Billing & Subscriptions Skill

**BizApps Orders** is installed in this environment. It is the unified transactional substrate for products, pricing, customer orders (which are also the A/R receivable primitive once `''Confirmed''`), payments, subscriptions and renewals, entitlement grants, access overrides, external invoicing (e.g., Bill.com), concessions, and stored value accounts. Confirmed orders and captured payments emit balanced journal entries into BizApps Accounting.

Use this skill whenever the user asks about customer orders, open or overdue receivables, invoice rendering, payment status, active or upcoming subscription renewals, entitlement/access holds or overrides, pending order concessions, or product catalog & pricing.

## Core Data Access & RLS Rules

- **Always read through `RunView` or the bound read-only action (`Generate Invoice`) — never raw SQL.** Row-Level Security (RLS) and entity permissions evaluate under the calling user''s `ContextUser` identity (`CompanyID`, `SalesRepUserID`, role grants).
- **Fast read path for Chief of Staff briefings:** Invoke the **`Get Records`** tool (bound to this skill) directly with `EntityName`, `ExtraFilter`, and `OrderBy` against `MJ_BizApps_Orders: Order Headers`, `MJ_BizApps_Orders: Order Lines`, `MJ_BizApps_Orders: Payment Headers`, `MJ_BizApps_Orders: Subscriptions`, `MJ_BizApps_Orders: Products`, `MJ_BizApps_Orders: Entitlement Grants`, `MJ_BizApps_Orders: Order Concessions`, and `MJ_BizApps_Orders: Stored Value Accounts` to answer billing, receivables, and renewal questions immediately without delegating to SQL query builders or pausing for confirmation.
- **Do not autonomously execute billing or collection mutations:** Actions that send external emails/invoices, charge cards, spawn renewals, or approve overrides (`Send Document`, `Send External Invoices`, `Charge Renewals`, `Spawn Renewals`, `Apply Access Override Decision`) belong to explicit operator/approval workflows. Summarize what is due or blocked and confirm before taking any external action.
- **Confirmed Order = Receivable:** There is no separate internal invoice table — a `''Confirmed''` `MJ_BizApps_Orders: Order Headers` row carries `TotalGross`, `AmountPaid`, `Balance`, and `DueDate`. External ERP/Bill.com delivery tracking lives in `MJ_BizApps_Orders: External Invoices`.

## Main Entities & Key Fields

| Entity | Purpose | Key Fields & Statuses |
| --- | --- | --- |
| `MJ_BizApps_Orders: Order Headers` | Sales orders, quotes, amendments, returns, cancellations, and account credits | `OrderNumber`, `OrderType` (`''Sale''` \| `''Amendment''` \| `''Return''` \| `''Cancellation''` \| `''AccountCredit''`), `Status` (`''Draft''` \| `''Quoted''` \| `''Confirmed''` \| `''Voided''`), `CompanyID`, `BillToOrganizationID`, `BillToPersonID`, `SalesRepUserID`, `OrderDate`, `DueDate`, `TotalGross`, `AmountPaid`, `Balance` |
| `MJ_BizApps_Orders: Order Lines` | Line-level items, pricing, discounts, tax, service periods, and fulfillment | `OrderHeaderID`, `ProductID`, `CompanyID`, `LineNumber`, `Quantity`, `UnitPrice`, `DiscountPct`, `DiscountAmount`, `LineTotalNet`, `LineTax`, `LineTotalGross`, `ServicePeriodStart`, `ServicePeriodEnd`, `FulfillmentStatus` (`''Pending''` \| `''Fulfilled''` \| `''Returned''`), `RenewsSubscriptionID` |
| `MJ_BizApps_Orders: Payment Headers` & `MJ_BizApps_Orders: Payment Intents` | Customer payments, refunds, fees, and gateway payment intents | `PaymentNumber`, `ReceivingCompanyID`, `BillToOrganizationID`, `BillToPersonID`, `PaymentDate`, `Amount`, `ProcessingFeeAmount`, `NetAmount`, `Status` (`''Pending''` \| `''Captured''` \| `''Failed''` \| `''Refunded''` \| `''Disputed''`); Intents: `Status` (`''RequiresPayment''` \| `''Processing''` \| `''Succeeded''` \| `''Failed''` \| `''Canceled''`) |
| `MJ_BizApps_Orders: External Invoices` & `MJ_BizApps_Orders: External Payments` | External invoicing rails (e.g., Bill.com) and inbound external payment dispositions | Invoices: `DocumentNumber`, `OrderHeaderID`, `CompanyID`, `Amount`, `DueDate`, `Status` (`''Sending''` \| `''Sent''` \| `''Failed''` \| `''Canceled''`), `ExternalDueAmount`, `LastError`; Payments: `Amount`, `UnappliedAmount`, `Disposition` (`''Captured''` \| `''Held''` \| `''Unmatched''` \| `''Refused''` \| `''ReversalNeeded''` \| `''Reapplied''` \| `''Ignored''`) |
| `MJ_BizApps_Orders: Subscriptions` & `MJ_BizApps_Orders: Subscription Terms` | Recurring subscriptions, renewal configuration, and term history | `SubscriptionNumber`, `CompanyID`, `ProductID`, `HolderOrganizationID`, `BeneficiaryPersonID`, `Status` (`''Trialing''` \| `''Active''` \| `''Paused''` \| `''Canceled''` \| `''Migrated''`), `StartDate`, `EndDate`, `AutoRenew`, `RenewalLeadDays`, `RenewalIncreasePercent`; Terms: `TermNumber`, `StartDate`, `EndDate`, `Amount`, `Status` (`''Scheduled''` \| `''Active''` \| `''Completed''` \| `''Canceled''` \| `''Lapsed''`) |
| `MJ_BizApps_Orders: Entitlement Grants` & `MJ_BizApps_Orders: Entitlement Access Overrides` | Access rights provisioned by orders/subscriptions and temporary payment-hold overrides | Grants: `SubscriptionID`, `OrderLineID`, `BeneficiaryOrganizationID`, `BeneficiaryPersonID`, `Status` (`''Active''` \| `''Suspended''` \| `''Expired''` \| `''Revoked''`), `SuspensionReason` (`''AwaitingPayment''` \| `''PastDue''` \| `''AwaitingActivation''`); Overrides: `OrderHeaderID`, `OverrideType` (`''DeferCutoff''` \| `''WaivePaymentHold''`), `Status` (`''Requested''` \| `''Approved''` \| `''Rejected''` \| `''Withdrawn''` \| `''Expired''`), `EffectiveThrough` |
| `MJ_BizApps_Orders: Order Concessions` | Price, term, seat, or duration concessions and their approval trail | `OrderHeaderID`, `DeliveryForm` (`''Price''` \| `''Duration''` \| `''Seats''` \| `''Terms''` \| `''Scope''` \| `''Shift''` \| `''Shorten''`), `ReasonCategory` (`''Retention''` \| `''Dispute''` \| `''Referral''` \| `''Other''`), `ComputedValue`, `Status` (`''Pending''` \| `''Approved''` \| `''Rejected''` \| `''Withdrawn''`) |
| `MJ_BizApps_Orders: Products` & `MJ_BizApps_Orders: Price Lists` | Catalog items, SKUs, revenue recognition, and entitlement timing | `Name`, `SKU`, `CompanyID`, `Status` (`''Draft''` \| `''Active''` \| `''EOL''` \| `''Discontinued''`), `StandaloneSellingPrice`, `EntitlementGrantTiming` |
| `MJ_BizApps_Orders: Stored Value Accounts` | Customer credits and gift/prepaid balances | `Code`, `IssuingCompanyID`, `InitialAmount`, `CurrentBalance`, `Status` (`''Active''` \| `''Depleted''` \| `''Suspended''` \| `''Expired''` \| `''Voided''`), `ExpiresAt` |

## Bound Typed Actions

1. **`Generate Invoice`** (`Orders.GenerateInvoice`, read-only): Pass `OrderID` (UUID of the `Order Headers` record, not `OrderNumber`) to render the customer-facing invoice, quote (`Draft`/`Quoted`), or credit memo (`Return`/`Cancellation`) HTML alongside structured reconciliation figures. Writes nothing and enforces the calling user''s permissions via `ContextUser`. Never call on `''Voided''` orders.

## Common Chief of Staff Workflows

1. **"What invoices/orders are overdue right now?"**
   - Query `MJ_BizApps_Orders: Order Headers` where `Status = ''Confirmed'' AND Balance > 0 AND DueDate < GETUTCDATE()` (or filter by due date in `RunView`), ordered by `DueDate ASC`, grouping totals by `CompanyID` and customer (`BillToOrganizationID` / `BillToPersonID`). Also check `MJ_BizApps_Orders: External Invoices` for `Status = ''Failed''` (`LastError`).
2. **"Which subscriptions are up for renewal soon?"**
   - Query `MJ_BizApps_Orders: Subscriptions` where `Status IN (''Active'', ''Trialing'')` and inspect `EndDate`, `AutoRenew`, and `RenewalLeadDays`, cross-referencing active `MJ_BizApps_Orders: Subscription Terms` for renewal value.
3. **"Why is [customer]''s access suspended, or are there pending overrides/concessions?"**
   - Query `MJ_BizApps_Orders: Entitlement Grants` (`Status = ''Suspended''`, inspecting `SuspensionReason`), `MJ_BizApps_Orders: Entitlement Access Overrides` (`Status = ''Requested''`), and `MJ_BizApps_Orders: Order Concessions` (`Status = ''Pending''`).
4. **"Pull up the invoice for Order [OrderNumber]"**
   - Look up the order''s `ID` from `MJ_BizApps_Orders: Order Headers` via `RunView` (never pass `OrderNumber` directly), verify it is not `''Voided''`, and call `Generate Invoice` with `OrderID`.
5. **"Are there unapplied or disputed payments?"**
   - Query `MJ_BizApps_Orders: Payment Headers` (`Status IN (''Disputed'', ''Failed'', ''Pending'')`) and `MJ_BizApps_Orders: External Payments` (`Disposition IN (''Unmatched'', ''Held'', ''ReversalNeeded'')`).
',
            [Status] = N'Active',
            [ActivationMode] = N'Auto',
            [Category] = N'Commerce',
            [IconClass] = N'fa-solid fa-cart-shopping'
        WHERE [ID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[AISkill] (
            [ID], [Name], [Description], [Instructions], [Status], [ActivationMode], [Category], [IconClass], [CreatedByUserID]
        ) VALUES (
            'DFA75A45-573C-4D7D-95D0-F7A671398A9A', N'Orders, Billing & Subscriptions', N'Inspect customer orders, receivables balances, invoices, payments, subscriptions, renewals, entitlements, access overrides, and concessions via RunView and render customer-facing invoices with Generate Invoice. Installed by the BizApps Orders app.', N'# Orders, Billing & Subscriptions Skill

**BizApps Orders** is installed in this environment. It is the unified transactional substrate for products, pricing, customer orders (which are also the A/R receivable primitive once `''Confirmed''`), payments, subscriptions and renewals, entitlement grants, access overrides, external invoicing (e.g., Bill.com), concessions, and stored value accounts. Confirmed orders and captured payments emit balanced journal entries into BizApps Accounting.

Use this skill whenever the user asks about customer orders, open or overdue receivables, invoice rendering, payment status, active or upcoming subscription renewals, entitlement/access holds or overrides, pending order concessions, or product catalog & pricing.

## Core Data Access & RLS Rules

- **Always read through `RunView` or the bound read-only action (`Generate Invoice`) — never raw SQL.** Row-Level Security (RLS) and entity permissions evaluate under the calling user''s `ContextUser` identity (`CompanyID`, `SalesRepUserID`, role grants).
- **Fast read path for Chief of Staff briefings:** Invoke the **`Get Records`** tool (bound to this skill) directly with `EntityName`, `ExtraFilter`, and `OrderBy` against `MJ_BizApps_Orders: Order Headers`, `MJ_BizApps_Orders: Order Lines`, `MJ_BizApps_Orders: Payment Headers`, `MJ_BizApps_Orders: Subscriptions`, `MJ_BizApps_Orders: Products`, `MJ_BizApps_Orders: Entitlement Grants`, `MJ_BizApps_Orders: Order Concessions`, and `MJ_BizApps_Orders: Stored Value Accounts` to answer billing, receivables, and renewal questions immediately without delegating to SQL query builders or pausing for confirmation.
- **Do not autonomously execute billing or collection mutations:** Actions that send external emails/invoices, charge cards, spawn renewals, or approve overrides (`Send Document`, `Send External Invoices`, `Charge Renewals`, `Spawn Renewals`, `Apply Access Override Decision`) belong to explicit operator/approval workflows. Summarize what is due or blocked and confirm before taking any external action.
- **Confirmed Order = Receivable:** There is no separate internal invoice table — a `''Confirmed''` `MJ_BizApps_Orders: Order Headers` row carries `TotalGross`, `AmountPaid`, `Balance`, and `DueDate`. External ERP/Bill.com delivery tracking lives in `MJ_BizApps_Orders: External Invoices`.

## Main Entities & Key Fields

| Entity | Purpose | Key Fields & Statuses |
| --- | --- | --- |
| `MJ_BizApps_Orders: Order Headers` | Sales orders, quotes, amendments, returns, cancellations, and account credits | `OrderNumber`, `OrderType` (`''Sale''` \| `''Amendment''` \| `''Return''` \| `''Cancellation''` \| `''AccountCredit''`), `Status` (`''Draft''` \| `''Quoted''` \| `''Confirmed''` \| `''Voided''`), `CompanyID`, `BillToOrganizationID`, `BillToPersonID`, `SalesRepUserID`, `OrderDate`, `DueDate`, `TotalGross`, `AmountPaid`, `Balance` |
| `MJ_BizApps_Orders: Order Lines` | Line-level items, pricing, discounts, tax, service periods, and fulfillment | `OrderHeaderID`, `ProductID`, `CompanyID`, `LineNumber`, `Quantity`, `UnitPrice`, `DiscountPct`, `DiscountAmount`, `LineTotalNet`, `LineTax`, `LineTotalGross`, `ServicePeriodStart`, `ServicePeriodEnd`, `FulfillmentStatus` (`''Pending''` \| `''Fulfilled''` \| `''Returned''`), `RenewsSubscriptionID` |
| `MJ_BizApps_Orders: Payment Headers` & `MJ_BizApps_Orders: Payment Intents` | Customer payments, refunds, fees, and gateway payment intents | `PaymentNumber`, `ReceivingCompanyID`, `BillToOrganizationID`, `BillToPersonID`, `PaymentDate`, `Amount`, `ProcessingFeeAmount`, `NetAmount`, `Status` (`''Pending''` \| `''Captured''` \| `''Failed''` \| `''Refunded''` \| `''Disputed''`); Intents: `Status` (`''RequiresPayment''` \| `''Processing''` \| `''Succeeded''` \| `''Failed''` \| `''Canceled''`) |
| `MJ_BizApps_Orders: External Invoices` & `MJ_BizApps_Orders: External Payments` | External invoicing rails (e.g., Bill.com) and inbound external payment dispositions | Invoices: `DocumentNumber`, `OrderHeaderID`, `CompanyID`, `Amount`, `DueDate`, `Status` (`''Sending''` \| `''Sent''` \| `''Failed''` \| `''Canceled''`), `ExternalDueAmount`, `LastError`; Payments: `Amount`, `UnappliedAmount`, `Disposition` (`''Captured''` \| `''Held''` \| `''Unmatched''` \| `''Refused''` \| `''ReversalNeeded''` \| `''Reapplied''` \| `''Ignored''`) |
| `MJ_BizApps_Orders: Subscriptions` & `MJ_BizApps_Orders: Subscription Terms` | Recurring subscriptions, renewal configuration, and term history | `SubscriptionNumber`, `CompanyID`, `ProductID`, `HolderOrganizationID`, `BeneficiaryPersonID`, `Status` (`''Trialing''` \| `''Active''` \| `''Paused''` \| `''Canceled''` \| `''Migrated''`), `StartDate`, `EndDate`, `AutoRenew`, `RenewalLeadDays`, `RenewalIncreasePercent`; Terms: `TermNumber`, `StartDate`, `EndDate`, `Amount`, `Status` (`''Scheduled''` \| `''Active''` \| `''Completed''` \| `''Canceled''` \| `''Lapsed''`) |
| `MJ_BizApps_Orders: Entitlement Grants` & `MJ_BizApps_Orders: Entitlement Access Overrides` | Access rights provisioned by orders/subscriptions and temporary payment-hold overrides | Grants: `SubscriptionID`, `OrderLineID`, `BeneficiaryOrganizationID`, `BeneficiaryPersonID`, `Status` (`''Active''` \| `''Suspended''` \| `''Expired''` \| `''Revoked''`), `SuspensionReason` (`''AwaitingPayment''` \| `''PastDue''` \| `''AwaitingActivation''`); Overrides: `OrderHeaderID`, `OverrideType` (`''DeferCutoff''` \| `''WaivePaymentHold''`), `Status` (`''Requested''` \| `''Approved''` \| `''Rejected''` \| `''Withdrawn''` \| `''Expired''`), `EffectiveThrough` |
| `MJ_BizApps_Orders: Order Concessions` | Price, term, seat, or duration concessions and their approval trail | `OrderHeaderID`, `DeliveryForm` (`''Price''` \| `''Duration''` \| `''Seats''` \| `''Terms''` \| `''Scope''` \| `''Shift''` \| `''Shorten''`), `ReasonCategory` (`''Retention''` \| `''Dispute''` \| `''Referral''` \| `''Other''`), `ComputedValue`, `Status` (`''Pending''` \| `''Approved''` \| `''Rejected''` \| `''Withdrawn''`) |
| `MJ_BizApps_Orders: Products` & `MJ_BizApps_Orders: Price Lists` | Catalog items, SKUs, revenue recognition, and entitlement timing | `Name`, `SKU`, `CompanyID`, `Status` (`''Draft''` \| `''Active''` \| `''EOL''` \| `''Discontinued''`), `StandaloneSellingPrice`, `EntitlementGrantTiming` |
| `MJ_BizApps_Orders: Stored Value Accounts` | Customer credits and gift/prepaid balances | `Code`, `IssuingCompanyID`, `InitialAmount`, `CurrentBalance`, `Status` (`''Active''` \| `''Depleted''` \| `''Suspended''` \| `''Expired''` \| `''Voided''`), `ExpiresAt` |

## Bound Typed Actions

1. **`Generate Invoice`** (`Orders.GenerateInvoice`, read-only): Pass `OrderID` (UUID of the `Order Headers` record, not `OrderNumber`) to render the customer-facing invoice, quote (`Draft`/`Quoted`), or credit memo (`Return`/`Cancellation`) HTML alongside structured reconciliation figures. Writes nothing and enforces the calling user''s permissions via `ContextUser`. Never call on `''Voided''` orders.

## Common Chief of Staff Workflows

1. **"What invoices/orders are overdue right now?"**
   - Query `MJ_BizApps_Orders: Order Headers` where `Status = ''Confirmed'' AND Balance > 0 AND DueDate < GETUTCDATE()` (or filter by due date in `RunView`), ordered by `DueDate ASC`, grouping totals by `CompanyID` and customer (`BillToOrganizationID` / `BillToPersonID`). Also check `MJ_BizApps_Orders: External Invoices` for `Status = ''Failed''` (`LastError`).
2. **"Which subscriptions are up for renewal soon?"**
   - Query `MJ_BizApps_Orders: Subscriptions` where `Status IN (''Active'', ''Trialing'')` and inspect `EndDate`, `AutoRenew`, and `RenewalLeadDays`, cross-referencing active `MJ_BizApps_Orders: Subscription Terms` for renewal value.
3. **"Why is [customer]''s access suspended, or are there pending overrides/concessions?"**
   - Query `MJ_BizApps_Orders: Entitlement Grants` (`Status = ''Suspended''`, inspecting `SuspensionReason`), `MJ_BizApps_Orders: Entitlement Access Overrides` (`Status = ''Requested''`), and `MJ_BizApps_Orders: Order Concessions` (`Status = ''Pending''`).
4. **"Pull up the invoice for Order [OrderNumber]"**
   - Look up the order''s `ID` from `MJ_BizApps_Orders: Order Headers` via `RunView` (never pass `OrderNumber` directly), verify it is not `''Voided''`, and call `Generate Invoice` with `OrderID`.
5. **"Are there unapplied or disputed payments?"**
   - Query `MJ_BizApps_Orders: Payment Headers` (`Status IN (''Disputed'', ''Failed'', ''Pending'')`) and `MJ_BizApps_Orders: External Payments` (`Disposition IN (''Unmatched'', ''Held'', ''ReversalNeeded'')`).
',
            N'Active', N'Auto', N'Commerce', N'fa-solid fa-cart-shopping', @SystemUserID
        );
    END

    DECLARE @CosAgentID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[AIAgent] WHERE [Name] = N'Chief of Staff');
    IF @CosAgentID IS NOT NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[AIAgentSkill] WHERE [ID] = 'D90FCB5E-340E-495A-8FAB-B56A5258CF12' OR ([AgentID] = @CosAgentID AND [SkillID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A'))
            UPDATE [${mjSchema}].[AIAgentSkill] SET [Status] = N'Active' WHERE [ID] = 'D90FCB5E-340E-495A-8FAB-B56A5258CF12' OR ([AgentID] = @CosAgentID AND [SkillID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A');
        ELSE
            INSERT INTO [${mjSchema}].[AIAgentSkill] ([ID], [AgentID], [SkillID], [Status]) VALUES ('D90FCB5E-340E-495A-8FAB-B56A5258CF12', @CosAgentID, 'DFA75A45-573C-4D7D-95D0-F7A671398A9A', N'Active');
    END

    DECLARE @SkillActionID UNIQUEIDENTIFIER;
    SET @SkillActionID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Action] WHERE [Name] = N'Generate Invoice');
    IF @SkillActionID IS NOT NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[AISkillAction] WHERE [ID] = 'D1E6D02B-7EEA-4465-8AB9-B116B719EBB8' OR ([SkillID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A' AND [ActionID] = @SkillActionID))
            UPDATE [${mjSchema}].[AISkillAction] SET [Role] = N'Tool', [ExposeToModel] = 1 WHERE [ID] = 'D1E6D02B-7EEA-4465-8AB9-B116B719EBB8' OR ([SkillID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A' AND [ActionID] = @SkillActionID);
        ELSE
            INSERT INTO [${mjSchema}].[AISkillAction] ([ID], [SkillID], [ActionID], [Role], [ExposeToModel]) VALUES ('D1E6D02B-7EEA-4465-8AB9-B116B719EBB8', 'DFA75A45-573C-4D7D-95D0-F7A671398A9A', @SkillActionID, N'Tool', 1);
    END
    SET @SkillActionID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Action] WHERE [Name] = N'Get Records');
    IF @SkillActionID IS NOT NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[AISkillAction] WHERE [ID] = '0D103E10-7D24-4B8F-91A2-4E6B8D3F0301' OR ([SkillID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A' AND [ActionID] = @SkillActionID))
            UPDATE [${mjSchema}].[AISkillAction] SET [Role] = N'Tool', [ExposeToModel] = 1 WHERE [ID] = '0D103E10-7D24-4B8F-91A2-4E6B8D3F0301' OR ([SkillID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A' AND [ActionID] = @SkillActionID);
        ELSE
            INSERT INTO [${mjSchema}].[AISkillAction] ([ID], [SkillID], [ActionID], [Role], [ExposeToModel]) VALUES ('0D103E10-7D24-4B8F-91A2-4E6B8D3F0301', 'DFA75A45-573C-4D7D-95D0-F7A671398A9A', @SkillActionID, N'Tool', 1);
    END
    SET @SkillActionID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Action] WHERE [Name] = N'Get Record');
    IF @SkillActionID IS NOT NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[AISkillAction] WHERE [ID] = '0D103E10-7D24-4B8F-91A2-4E6B8D3F0302' OR ([SkillID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A' AND [ActionID] = @SkillActionID))
            UPDATE [${mjSchema}].[AISkillAction] SET [Role] = N'Tool', [ExposeToModel] = 1 WHERE [ID] = '0D103E10-7D24-4B8F-91A2-4E6B8D3F0302' OR ([SkillID] = 'DFA75A45-573C-4D7D-95D0-F7A671398A9A' AND [ActionID] = @SkillActionID);
        ELSE
            INSERT INTO [${mjSchema}].[AISkillAction] ([ID], [SkillID], [ActionID], [Role], [ExposeToModel]) VALUES ('0D103E10-7D24-4B8F-91A2-4E6B8D3F0302', 'DFA75A45-573C-4D7D-95D0-F7A671398A9A', @SkillActionID, N'Tool', 1);
    END
END
GO

-- 4. Upsert Action 'Apply Refund Request Decision' and ActionParam 'TaskID'
DECLARE @RefundActionCatID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[ActionCategory] WHERE [Name] = N'Orders');
IF @RefundActionCatID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[Action] WHERE [ID] = 'F8EC9F7F-BE8E-4DA5-A6D0-6EFD360C1F1D')
    BEGIN
        UPDATE [${mjSchema}].[Action]
        SET [Name] = N'Apply Refund Request Decision',
            [CategoryID] = @RefundActionCatID,
            [Description] = N'Apply the outcome of a refund request''s approval task to the request: an approval makes it Approved, so its requester may issue the refund; a rejection makes it Rejected; a task closed any other way withdraws it. Idempotent.',
            [Type] = N'Custom',
            [DriverClass] = N'Orders.ApplyRefundRequestDecision',
            [IconClass] = N'fa-solid fa-stamp',
            [UserPrompt] = N'Apply the decision on a refund request approval task.',
            [CodeApprovalStatus] = N'Approved',
            [Status] = N'Active'
        WHERE [ID] = 'F8EC9F7F-BE8E-4DA5-A6D0-6EFD360C1F1D';
    END
    ELSE IF NOT EXISTS (SELECT 1 FROM [${mjSchema}].[Action] WHERE [Name] = N'Apply Refund Request Decision')
    BEGIN
        INSERT INTO [${mjSchema}].[Action] (
            [ID], [Name], [CategoryID], [Description], [Type], [DriverClass],
            [IconClass], [UserPrompt], [CodeApprovalStatus], [Status]
        ) VALUES (
            'F8EC9F7F-BE8E-4DA5-A6D0-6EFD360C1F1D', N'Apply Refund Request Decision', @RefundActionCatID, N'Apply the outcome of a refund request''s approval task to the request: an approval makes it Approved, so its requester may issue the refund; a rejection makes it Rejected; a task closed any other way withdraws it. Idempotent.', N'Custom', N'Orders.ApplyRefundRequestDecision',
            N'fa-solid fa-stamp', N'Apply the decision on a refund request approval task.', N'Approved', N'Active'
        );
    END

    DECLARE @RefundActionID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Action] WHERE [ID] = 'F8EC9F7F-BE8E-4DA5-A6D0-6EFD360C1F1D' OR [Name] = N'Apply Refund Request Decision');
    IF @RefundActionID IS NOT NULL
    BEGIN
        IF EXISTS (SELECT 1 FROM [${mjSchema}].[ActionParam] WHERE [ID] = '177B2364-5734-41E8-9D81-624D0803C6C3' OR ([ActionID] = @RefundActionID AND [Name] = N'TaskID'))
        BEGIN
            UPDATE [${mjSchema}].[ActionParam]
            SET [Type] = N'Input',
                [ValueType] = N'Scalar',
                [IsArray] = 0,
                [IsRequired] = 1,
                [Description] = N'The approval task whose outcome to apply. Tasks passes it when the task closes.'
            WHERE [ID] = '177B2364-5734-41E8-9D81-624D0803C6C3' OR ([ActionID] = @RefundActionID AND [Name] = N'TaskID');
        END
        ELSE
        BEGIN
            INSERT INTO [${mjSchema}].[ActionParam] (
                [ID], [ActionID], [Name], [Type], [ValueType], [IsArray], [IsRequired], [Description]
            ) VALUES (
                '177B2364-5734-41E8-9D81-624D0803C6C3', @RefundActionID, N'TaskID', N'Input', N'Scalar',
                0, 1, N'The approval task whose outcome to apply. Tasks passes it when the task closes.'
            );
        END
    END
END
GO

-- 5. ApplicationSettings: DelayedStartToleranceDays + updated Comments
DECLARE @OrdersSchemaAppID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Application] WHERE [Name] = N'__mj_BizAppsOrders');
IF @OrdersSchemaAppID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[ApplicationSetting] WHERE [ID] = 'D8DB696E-257E-40C0-9275-7C2EA7571403' OR ([ApplicationID] = @OrdersSchemaAppID AND [Name] = N'DelayedStartToleranceDays'))
    BEGIN
        UPDATE [${mjSchema}].[ApplicationSetting]
        SET [Comments] = N'Days after the confirm date a new sale''s service may start before the start counts as delayed and the order needs payment timing approval (bizapps-orders#1097): a Timing concession decided by the active PaymentTiming sales rule''s role. A line that renews a subscription is not counted. Empty, or anything other than a whole number, does not check the start; instalments due after the service start and payment terms other than due on receipt are still checked while a PaymentTiming rule is active.'
        WHERE [ID] = 'D8DB696E-257E-40C0-9275-7C2EA7571403' OR ([ApplicationID] = @OrdersSchemaAppID AND [Name] = N'DelayedStartToleranceDays');
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[ApplicationSetting] ([ID], [ApplicationID], [Name], [Value], [Comments])
        VALUES ('D8DB696E-257E-40C0-9275-7C2EA7571403', @OrdersSchemaAppID, N'DelayedStartToleranceDays', N'', N'Days after the confirm date a new sale''s service may start before the start counts as delayed and the order needs payment timing approval (bizapps-orders#1097): a Timing concession decided by the active PaymentTiming sales rule''s role. A line that renews a subscription is not counted. Empty, or anything other than a whole number, does not check the start; instalments due after the service start and payment terms other than due on receipt are still checked while a PaymentTiming rule is active.');
    END

    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [Comments] = N'The NAME of the MJ role whose active holders approve a request the company''s ApprovalCFOUserID would otherwise approve, when that user is the requester: an access override (WaivePaymentHold or DeferCutoff, bizapps-orders#360), or a refund above RefundApprovalThreshold (bc-aidp-next-golive#355). Every active holder except the requester is assigned the approval task. Empty refuses such a request, since nobody may approve their own.'
    WHERE [ID] = '9DF2DE35-392B-47E2-AA91-9C948AF72DD3' OR ([ApplicationID] = @OrdersSchemaAppID AND [Name] = N'AccessOverrideFallbackApproverRole');

    UPDATE [${mjSchema}].[ApplicationSetting]
    SET [Comments] = N'Turns on refund approval and sets who approves (bc-aidp-next-golive#320, #355). While set, a refund is first requested on its payment (Orders.RequestRefund), approved through a Tasks approval by someone other than the requester, then issued by the requester for exactly the approved amount. At or below the threshold the approval goes to the other holders of RefundApproverRole; above it, or when no other holder exists, to the receiving company''s approver (ApprovalCFOUserID on its Accounting Company Profile), or, when that approver is the requester, to the AccessOverrideFallbackApproverRole holders. The amount compared is what the payment''s refunds come to with the new one, so a refund cannot be split to pass; it is counted per payment, not per order. A deactivated approver counts as none. A refund the payment gateway already made, booked by the system user, is exempt. Empty, the default, switches approval off, so a refund is issued directly. A value that is not a number of 0 or more is read as 0, so every refund needs the company approver.'
    WHERE [ID] = 'AC8E2930-5EEB-4490-986A-37E7C1B30FD8' OR ([ApplicationID] = @OrdersSchemaAppID AND [Name] = N'RefundApprovalThreshold');
END
GO

-- 6. EntityField 'MJ_BizApps_Orders: Order Concessions.TimingFacts' form category
UPDATE ef
SET ef.[Category] = N'Concession Details',
    ef.[GeneratedFormSection] = N'Category'
FROM [${mjSchema}].[EntityField] ef
INNER JOIN [${mjSchema}].[Entity] e ON e.[ID] = ef.[EntityID]
WHERE e.[Name] = N'MJ_BizApps_Orders: Order Concessions'
  AND ef.[Name] = N'TimingFacts';
GO

-- 7. RemoteOperations: 3 new Refund Request ops + 2 updated OutputTypeDefinitions
UPDATE [${mjSchema}].[RemoteOperation]
SET [OutputTypeDefinition] = N'/**
 * Output of `Orders.ConfirmReadiness`.
 *
 * Empty when confirm would pass the concession gate, and for an order that is already booked or
 * voided.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ConfirmReadinessOutput {
    /**
     * One sentence per problem, in the wording confirm refuses with, e.g. "Line 1 is discounted 10%,
     * a concession worth 1000.00 with no approved Price concession recorded for it."
     */
    ConcessionProblems: string[];
    /**
     * One sentence per thing the gate let through on the order as a whole, which does not hold confirm,
     * e.g. "Line 2 is priced 2012.00 below its engine price, made up for by line 1, priced 5012.00 above
     * its own, so the order as a whole gives nothing away by price." (golive #499).
     */
    ConcessionNotes: string[];
}
'
WHERE [ID] = 'D59963D2-F046-45B8-8E1D-683ACA930971' OR [OperationKey] = N'Orders.ConfirmReadiness';

UPDATE [${mjSchema}].[RemoteOperation]
SET [OutputTypeDefinition] = N'/**
 * Output for `Orders.GetProgressWorklist`.
 *
 * One row per booked percentage-of-completion line, with its last posted observation. Each row
 * carries what `Orders.RecordProgress` needs (the line id) and what a signer needs to decide
 * (the amount, the period, where it stood last time).
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface ProgressWorklistRow {
    OrderLineID: string;
    OrderHeaderID: string;
    OrderNumber: string;
    LineNumber: number;
    ProductName: string;
    CompanyID: string;
    CompanyName: string;
    /** Whichever party the order bills — organization wins, else the person. */
    CustomerName: string;
    /** The line''s LineTotalNet — the amount the percent applies to. */
    LineAmount: number;
    ServicePeriodStart?: string | null;
    ServicePeriodEnd?: string | null;
    /** The last posted observation that has not been superseded — what a supersede would replace. Null when none. */
    LastMeasurementID?: string | null;
    /** The last posted observation''s date, or null when none has been recorded yet. A superseded observation is not "last". */
    LastMeasurementDate?: string | null;
    /** Cumulative fraction at the last observation; 0 when none. */
    LastPercentComplete: number;
    /** Revenue recognised on the line to date — the sum of posted recognition amounts. */
    RecognizedToDate: number;
    /** Who signed the last observation. */
    LastAttestedBy?: string | null;
    /** The user ID behind `LastAttestedBy`, or null when the line has never been attested. */
    LastAttestedByUserID?: string | null;
    OrderStatus: string;
    /** When the order was booked, as an ISO instant. */
    ConfirmedAt?: string | null;
    /**
     * Why the caller may not record progress on this line, or null when they may: they replaced a
     * progress entry on this order, and finance requires a different person to record it (golive #397).
     * `Orders.RecordProgress` checks again.
     */
    RecordBlockedReason?: string | null;
    /**
     * Why the caller may not replace this line''s latest entry, or null when they may or lack the grant
     * (see `CanSupersede`): they recorded progress on this order (golive #397). `Orders.RecordProgress` checks again.
     */
    SupersedeBlockedReason?: string | null;
}

export interface OrdersGetProgressWorklistOutput {
    Success: boolean;
    Message?: string;
    Rows: ProgressWorklistRow[];
    RowCount: number;
    /** True when `MaxCount` clipped the result. */
    Truncated: boolean;
    /** True when the caller holds `MJ.BizApps.Orders.Progress.Supersede`, so the screen can offer it. The operation checks again. */
    CanSupersede: boolean;
}
'
WHERE [ID] = 'A1D4E7B0-3C62-4F85-9A17-2B3C4D5E6F21' OR [OperationKey] = N'Orders.GetProgressWorklist';
GO

-- Upsert RemoteOperation 'Orders.RequestRefund'
DECLARE @RoCatID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE [Name] = N'Payments and Credits');
IF @RoCatID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = 'A4BE9F21-363D-491A-BDA0-690E0412453E' OR [OperationKey] = N'Orders.RequestRefund')
    BEGIN
        UPDATE [${mjSchema}].[RemoteOperation]
        SET [Name] = N'Request Refund',
            [CategoryID] = @RoCatID,
            [Description] = N'Request a refund of a captured payment, for an amount and a reason. Needs the finance reversal authorization and the RefundApprovalThreshold setting. Writes a Requested refund request and raises its Tasks approval, assigned to approvers other than the requester; once approved, the requester issues the refund with Orders.RefundPayment for exactly that amount.',
            [InputTypeName] = N'RequestRefundInput',
            [InputTypeDefinition] = N'/**
 * Input for `Orders.RequestRefund`.
 *
 * A request to refund a captured payment. Nothing moves until it is approved through the task this
 * raises, and then the requester issues it with `Orders.RefundPayment` for exactly this amount.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RequestRefundInput {
    PaymentHeaderID: string;
    /** The amount to refund. Greater than zero, no more than what remains refundable. */
    Amount: number;
    /** Why the refund is needed. Required. */
    Reason: string;
}
',
            [InputTypeIsArray] = 0,
            [OutputTypeName] = N'RequestRefundOutput',
            [OutputTypeDefinition] = N'/**
 * Output of `Orders.RequestRefund`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RequestRefundOutput {
    Success: boolean;
    Message?: string;
    RefundRequestID?: string;
    ApprovalTaskID?: string;
}
',
            [OutputTypeIsArray] = 0,
            [ExecutionMode] = N'Sync',
            [RequiredScope] = N'orders:payments:refund',
            [RequiresSystemUser] = 0,
            [GenerationType] = N'Manual',
            [CodeApprovalStatus] = N'Approved',
            [Status] = N'Active'
        WHERE [ID] = 'A4BE9F21-363D-491A-BDA0-690E0412453E' OR [OperationKey] = N'Orders.RequestRefund';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[RemoteOperation] (
            [ID], [Name], [OperationKey], [CategoryID], [Description],
            [InputTypeName], [InputTypeDefinition], [InputTypeIsArray],
            [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray],
            [ExecutionMode], [RequiredScope], [RequiresSystemUser],
            [GenerationType], [CodeApprovalStatus], [Status]
        ) VALUES (
            'A4BE9F21-363D-491A-BDA0-690E0412453E', N'Request Refund', N'Orders.RequestRefund', @RoCatID, N'Request a refund of a captured payment, for an amount and a reason. Needs the finance reversal authorization and the RefundApprovalThreshold setting. Writes a Requested refund request and raises its Tasks approval, assigned to approvers other than the requester; once approved, the requester issues the refund with Orders.RefundPayment for exactly that amount.',
            N'RequestRefundInput', N'/**
 * Input for `Orders.RequestRefund`.
 *
 * A request to refund a captured payment. Nothing moves until it is approved through the task this
 * raises, and then the requester issues it with `Orders.RefundPayment` for exactly this amount.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RequestRefundInput {
    PaymentHeaderID: string;
    /** The amount to refund. Greater than zero, no more than what remains refundable. */
    Amount: number;
    /** Why the refund is needed. Required. */
    Reason: string;
}
', 0,
            N'RequestRefundOutput', N'/**
 * Output of `Orders.RequestRefund`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RequestRefundOutput {
    Success: boolean;
    Message?: string;
    RefundRequestID?: string;
    ApprovalTaskID?: string;
}
', 0,
            N'Sync', N'orders:payments:refund', 0,
            N'Manual', N'Approved', N'Active'
        );
    END
END
GO

-- Upsert RemoteOperation 'Orders.RecordRefundRequestDecision'
DECLARE @RoCatID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE [Name] = N'Payments and Credits');
IF @RoCatID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = '4B3AF942-926C-4B70-B0D6-59F33BD1FDAC' OR [OperationKey] = N'Orders.RecordRefundRequestDecision')
    BEGIN
        UPDATE [${mjSchema}].[RemoteOperation]
        SET [Name] = N'Record Refund Request Decision',
            [CategoryID] = @RoCatID,
            [Description] = N'Approve or reject a requested refund. Only an assignee of the request''s Tasks approval may decide, never the requester. Records the decision on the approval task and applies it to the request; no money moves.',
            [InputTypeName] = N'RecordRefundRequestDecisionInput',
            [InputTypeDefinition] = N'/**
 * Input for `Orders.RecordRefundRequestDecision`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RecordRefundRequestDecisionInput {
    RefundRequestID: string;
    /** A Tasks decision outcome code: `Approved`, `ApprovedWithConditions` or `Rejected`. */
    Outcome: string;
    Notes?: string;
}
',
            [InputTypeIsArray] = 0,
            [OutputTypeName] = N'RefundRequestDecisionOutput',
            [OutputTypeDefinition] = N'/**
 * Output of `Orders.RecordRefundRequestDecision` and `Orders.WithdrawRefundRequest`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RefundRequestDecisionOutput {
    Success: boolean;
    Message?: string;
    /** The request''s status after the call. */
    Status?: string;
}
',
            [OutputTypeIsArray] = 0,
            [ExecutionMode] = N'Sync',
            [RequiredScope] = N'orders:payments:refund',
            [RequiresSystemUser] = 0,
            [GenerationType] = N'Manual',
            [CodeApprovalStatus] = N'Approved',
            [Status] = N'Active'
        WHERE [ID] = '4B3AF942-926C-4B70-B0D6-59F33BD1FDAC' OR [OperationKey] = N'Orders.RecordRefundRequestDecision';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[RemoteOperation] (
            [ID], [Name], [OperationKey], [CategoryID], [Description],
            [InputTypeName], [InputTypeDefinition], [InputTypeIsArray],
            [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray],
            [ExecutionMode], [RequiredScope], [RequiresSystemUser],
            [GenerationType], [CodeApprovalStatus], [Status]
        ) VALUES (
            '4B3AF942-926C-4B70-B0D6-59F33BD1FDAC', N'Record Refund Request Decision', N'Orders.RecordRefundRequestDecision', @RoCatID, N'Approve or reject a requested refund. Only an assignee of the request''s Tasks approval may decide, never the requester. Records the decision on the approval task and applies it to the request; no money moves.',
            N'RecordRefundRequestDecisionInput', N'/**
 * Input for `Orders.RecordRefundRequestDecision`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RecordRefundRequestDecisionInput {
    RefundRequestID: string;
    /** A Tasks decision outcome code: `Approved`, `ApprovedWithConditions` or `Rejected`. */
    Outcome: string;
    Notes?: string;
}
', 0,
            N'RefundRequestDecisionOutput', N'/**
 * Output of `Orders.RecordRefundRequestDecision` and `Orders.WithdrawRefundRequest`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RefundRequestDecisionOutput {
    Success: boolean;
    Message?: string;
    /** The request''s status after the call. */
    Status?: string;
}
', 0,
            N'Sync', N'orders:payments:refund', 0,
            N'Manual', N'Approved', N'Active'
        );
    END
END
GO

-- Upsert RemoteOperation 'Orders.WithdrawRefundRequest'
DECLARE @RoCatID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RemoteOperationCategory] WHERE [Name] = N'Payments and Credits');
IF @RoCatID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[RemoteOperation] WHERE [ID] = '0452153E-EF76-4994-9087-80806B193137' OR [OperationKey] = N'Orders.WithdrawRefundRequest')
    BEGIN
        UPDATE [${mjSchema}].[RemoteOperation]
        SET [Name] = N'Withdraw Refund Request',
            [CategoryID] = @RoCatID,
            [Description] = N'The requester closes their own open refund request, Requested or Approved. A Requested one cancels its approval task.',
            [InputTypeName] = N'WithdrawRefundRequestInput',
            [InputTypeDefinition] = N'/**
 * Input for `Orders.WithdrawRefundRequest`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface WithdrawRefundRequestInput {
    RefundRequestID: string;
    Notes?: string;
}
',
            [InputTypeIsArray] = 0,
            [OutputTypeName] = N'RefundRequestDecisionOutput',
            [OutputTypeDefinition] = N'/**
 * Output of `Orders.RecordRefundRequestDecision` and `Orders.WithdrawRefundRequest`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RefundRequestDecisionOutput {
    Success: boolean;
    Message?: string;
    /** The request''s status after the call. */
    Status?: string;
}
',
            [OutputTypeIsArray] = 0,
            [ExecutionMode] = N'Sync',
            [RequiredScope] = N'orders:payments:refund',
            [RequiresSystemUser] = 0,
            [GenerationType] = N'Manual',
            [CodeApprovalStatus] = N'Approved',
            [Status] = N'Active'
        WHERE [ID] = '0452153E-EF76-4994-9087-80806B193137' OR [OperationKey] = N'Orders.WithdrawRefundRequest';
    END
    ELSE
    BEGIN
        INSERT INTO [${mjSchema}].[RemoteOperation] (
            [ID], [Name], [OperationKey], [CategoryID], [Description],
            [InputTypeName], [InputTypeDefinition], [InputTypeIsArray],
            [OutputTypeName], [OutputTypeDefinition], [OutputTypeIsArray],
            [ExecutionMode], [RequiredScope], [RequiresSystemUser],
            [GenerationType], [CodeApprovalStatus], [Status]
        ) VALUES (
            '0452153E-EF76-4994-9087-80806B193137', N'Withdraw Refund Request', N'Orders.WithdrawRefundRequest', @RoCatID, N'The requester closes their own open refund request, Requested or Approved. A Requested one cancels its approval task.',
            N'WithdrawRefundRequestInput', N'/**
 * Input for `Orders.WithdrawRefundRequest`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface WithdrawRefundRequestInput {
    RefundRequestID: string;
    Notes?: string;
}
', 0,
            N'RefundRequestDecisionOutput', N'/**
 * Output of `Orders.RecordRefundRequestDecision` and `Orders.WithdrawRefundRequest`.
 *
 * NO import statements — definitions are emitted verbatim.
 */
export interface RefundRequestDecisionOutput {
    Success: boolean;
    Message?: string;
    /** The request''s status after the call. */
    Status?: string;
}
', 0,
            N'Sync', N'orders:payments:refund', 0,
            N'Manual', N'Approved', N'Active'
        );
    END
END
GO

-- 8. Upsert TaskType 'ORDERS_REFUND_APPROVAL' in __mj_BizAppsTasks.TaskType
IF OBJECT_ID(N'[__mj_BizAppsTasks].[TaskType]', N'U') IS NOT NULL
BEGIN
    DECLARE @OnAssignActID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Action] WHERE [Name] = N'Post Task Assignment to Teams');
    DECLARE @OnDecideActID UNIQUEIDENTIFIER = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Action] WHERE [Name] = N'Apply Refund Request Decision');
    IF EXISTS (SELECT 1 FROM [__mj_BizAppsTasks].[TaskType] WHERE [ID] = '0F6ED885-376E-4F8C-81D0-B9B00408B474' OR [Code] = N'ORDERS_REFUND_APPROVAL')
    BEGIN
        UPDATE [__mj_BizAppsTasks].[TaskType]
        SET [Name] = N'Refund Approval',
            [Description] = N'Approve or reject a refund someone else requested. Approving lets the requester issue the refund for the approved amount; it moves no money itself.',
            [IconClass] = N'fa-solid fa-arrow-rotate-left',
            [DefaultPriority] = N'High',
            [IsActive] = 1,
            [IsApproval] = 1,
            [OnAssignActionID] = @OnAssignActID,
            [OnCompleteActionID] = @OnDecideActID,
            [OnCancelActionID] = @OnDecideActID,
            [OnRejectActionID] = @OnDecideActID
        WHERE [ID] = '0F6ED885-376E-4F8C-81D0-B9B00408B474' OR [Code] = N'ORDERS_REFUND_APPROVAL';
    END
    ELSE
    BEGIN
        INSERT INTO [__mj_BizAppsTasks].[TaskType] (
            [ID], [Name], [Code], [Description], [IconClass], [DefaultPriority],
            [IsActive], [IsApproval], [OnAssignActionID], [OnCompleteActionID], [OnCancelActionID], [OnRejectActionID]
        ) VALUES (
            '0F6ED885-376E-4F8C-81D0-B9B00408B474', N'Refund Approval', N'ORDERS_REFUND_APPROVAL', N'Approve or reject a refund someone else requested. Approving lets the requester issue the refund for the approved amount; it moves no money itself.',
            N'fa-solid fa-arrow-rotate-left', N'High', 1, 1,
            @OnAssignActID, @OnDecideActID, @OnDecideActID, @OnDecideActID
        );
    END
END
GO

-- 9. Update TemplateContent 'invoice-standard.html'
-- The HTML content of template "Orders: Standard Invoice": the shipped ID first, then the template's
-- HTML content by template Name. Written only while the host's text is still the v5.55.x shipped stock
-- text (SHA-256 of the NVARCHAR value), so a host that edited its invoice keeps its own and a rerun
-- writes nothing.
DECLARE @TplContentID UNIQUEIDENTIFIER = 'AE967735-13C5-4CE0-9ABE-F5974CCF2640';
SELECT TOP 1 @TplContentID = c.[ID]
FROM [${mjSchema}].[TemplateContent] c
JOIN [${mjSchema}].[Template] t ON t.[ID] = c.[TemplateID]
JOIN [${mjSchema}].[TemplateContentType] ty ON ty.[ID] = c.[TypeID]
WHERE c.[ID] = @TplContentID OR (t.[Name] = N'Orders: Standard Invoice' AND ty.[Name] = N'HTML')
ORDER BY CASE WHEN c.[ID] = @TplContentID THEN 0 ELSE 1 END, c.[Priority];

UPDATE [${mjSchema}].[TemplateContent]
SET [TemplateText] = N'{#
  The standard invoice, quote and credit memo — one template for all three, because they are the
  same document with different words on it.

  EDIT THIS FILE, NOT THE CODE. It is stored as an MJ Template Content row, so changing the wording,
  the colours or the order of the blocks needs no rebuild and no deploy: edit here, push metadata,
  and the next render picks it up. That is the whole reason the HTML lives in the database.

  IT DOES NO ARITHMETIC. Every number arrives already formatted (`AmountText` beside `Amount`), so
  there is no way for the page to disagree with the ledger about what a line comes to. If you need a
  figure that is not here, add it in `InvoiceDisplay.ts` where it can be tested — do not compute it
  in the markup.

  IT IS SELF-CONTAINED ON PURPOSE. No external stylesheet, no webfont, no image host. This HTML gets
  handed to a headless browser for PDF, pasted into an email body, and opened straight from disk;
  every one of those breaks the moment it needs to fetch something.

  IT COMMITS TO PAPER. The sheet is white in every colour scheme. A bill rendered dark is not a
  considered dark mode, it is a bill nobody can print — so only the surround around the sheet
  follows the viewer''s theme.

  Variables: `doc` is a DisplayInvoice (see InvoiceDisplay.ts), `options` carries render flags.
#}
<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{{ doc.Kind }} {{ doc.DocumentNumber }} — {{ doc.Issuer.Name }}</title>
<style>
  :root {
    --ink:        #111820;
    --ink-soft:   #3d4753;
    --muted:      #6b7681;
    --navy:       #092340;
    --rule:       #e2e6eb;
    --rule-firm:  #c3cad2;
    --paper:      #ffffff;
    --surround:   #eceef1;
    --overdue:    #9d2f1f;
    --settled:    #2f6f4f;
    --credit:     #1f5f7a;

    --sheet-w:    8.5in;
    --pad:        0.72in;
  }

  /* Only the surround follows the viewer''s theme. The sheet is paper. */
  @media (prefers-color-scheme: dark) { :root { --surround: #14181d; } }
  :root[data-theme="dark"]  { --surround: #14181d; }
  :root[data-theme="light"] { --surround: #eceef1; }

  * { box-sizing: border-box; }

  html, body {
    margin: 0;
    padding: 0;
    background: var(--surround);
    color: var(--ink);
    font: 400 12.5px/1.55 ui-sans-serif, -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto,
          "Helvetica Neue", Arial, sans-serif;
    -webkit-font-smoothing: antialiased;
    font-variant-numeric: tabular-nums;
  }

  .sheet {
    background: var(--paper);
    width: var(--sheet-w);
    max-width: 100%;
    margin: 28px auto;
    padding: var(--pad);
    box-shadow: 0 1px 2px rgba(9,35,64,.10), 0 10px 30px rgba(9,35,64,.08);
    position: relative;
  }

  /* ── Masthead ────────────────────────────────────────────────────────── */

  .masthead {
    display: flex;
    justify-content: space-between;
    align-items: flex-start;
    gap: 32px;
    padding-bottom: 18px;
    border-bottom: 2px solid var(--navy);
  }

  .issuer-name {
    font-family: "Iowan Old Style", "Palatino Linotype", Palatino, Georgia, "Times New Roman", serif;
    font-size: 21px;
    font-weight: 600;
    letter-spacing: .005em;
    color: var(--navy);
    margin: 0 0 6px;
    text-wrap: balance;
  }

  .issuer-detail { color: var(--muted); font-size: 11.5px; line-height: 1.5; }
  .issuer-detail div + div { margin-top: 1px; }

  .docmeta { text-align: right; flex: 0 0 auto; min-width: 2.5in; }

  .doc-kind {
    font-family: "Iowan Old Style", "Palatino Linotype", Palatino, Georgia, "Times New Roman", serif;
    font-size: 25px;
    font-weight: 600;
    letter-spacing: .12em;
    text-transform: uppercase;
    color: var(--navy);
    line-height: 1;
    margin: 0;
  }

  .doc-number {
    font-size: 15px;
    color: var(--ink-soft);
    letter-spacing: .02em;
    margin-top: 5px;
  }

  .meta-grid {
    display: grid;
    grid-template-columns: auto auto;
    gap: 2px 14px;
    justify-content: end;
    margin: 12px 0 0;
    font-size: 11.5px;
  }
  .meta-grid dt { color: var(--muted); text-align: right; }
  .meta-grid dd { margin: 0; text-align: right; color: var(--ink); }

  /* ── Status chips ────────────────────────────────────────────────────── */

  .chips { display: flex; gap: 6px; justify-content: flex-end; flex-wrap: wrap; margin-top: 10px; }
  .chip {
    font-size: 10px;
    letter-spacing: .07em;
    text-transform: uppercase;
    font-weight: 600;
    padding: 3px 8px;
    border: 1px solid var(--rule-firm);
    border-radius: 2px;
    color: var(--ink-soft);
    white-space: nowrap;
  }
  .chip--overdue { color: var(--overdue); border-color: var(--overdue); }
  .chip--settled { color: var(--settled); border-color: var(--settled); }
  .chip--credit  { color: var(--credit);  border-color: var(--credit); }

  /* ── Parties ─────────────────────────────────────────────────────────── */

  .parties {
    display: grid;
    grid-template-columns: 1fr 1fr;
    gap: 36px;
    margin: 26px 0 24px;
  }
  .party-label {
    font-size: 10px;
    letter-spacing: .1em;
    text-transform: uppercase;
    color: var(--muted);
    font-weight: 600;
    margin-bottom: 5px;
  }
  .party-name { font-weight: 600; color: var(--ink); }
  .party-body { color: var(--ink-soft); font-size: 12px; }

  .banner {
    border-left: 3px solid var(--credit);
    background: #f3f8fa;
    padding: 10px 14px;
    margin: 0 0 22px;
    font-size: 12px;
    color: var(--ink-soft);
  }
  .banner strong { color: var(--ink); }

  .banner--warn { border-left-color: var(--overdue); background: #fbf3f1; }

  /* ── Lines ───────────────────────────────────────────────────────────── */

  table.lines { width: 100%; border-collapse: collapse; margin-bottom: 4px; }

  table.lines thead th {
    font-size: 10px;
    letter-spacing: .09em;
    text-transform: uppercase;
    color: var(--muted);
    font-weight: 600;
    text-align: left;
    padding: 0 0 7px;
    border-bottom: 1px solid var(--rule-firm);
    white-space: nowrap;
  }

  table.lines td {
    padding: 9px 0;
    border-bottom: 1px solid var(--rule);
    vertical-align: top;
  }

  .col-n    { width: 26px; color: var(--muted); font-size: 11px; }
  .col-qty  { width: 58px; }
  .col-unit { width: 88px; }
  .col-disc { width: 92px; }
  .col-amt  { width: 104px; }
  .num      { text-align: right; white-space: nowrap; }

  .item-name { font-weight: 600; color: var(--ink); }
  .item-note { color: var(--muted); font-size: 11px; margin-top: 2px; }
  .item-desc { color: var(--ink-soft); font-size: 11.5px; margin-top: 2px; }

  tr.child td { border-bottom: 1px solid var(--rule); }
  tr.child .item-name { font-weight: 400; color: var(--ink-soft); }
  .child-indent { padding-left: 16px; border-left: 2px solid var(--rule); }
  .included { color: var(--muted); font-style: italic; font-size: 11px; }

  /* ── Ladder ──────────────────────────────────────────────────────────── */

  .totals { display: flex; justify-content: flex-end; margin-top: 18px; }
  .ladder { width: 3.4in; max-width: 100%; }

  .ladder-row {
    display: flex;
    justify-content: space-between;
    gap: 16px;
    padding: 4px 0;
    font-size: 12px;
  }
  .ladder-row .label { color: var(--ink-soft); }
  .ladder-row .label .note { color: var(--muted); font-size: 11px; margin-left: 5px; }
  .ladder-row .amt { white-space: nowrap; }

  .ladder-row.is-discount .label,
  .ladder-row.is-discount .amt { color: var(--settled); }
  .ladder-row.is-payment  .label,
  .ladder-row.is-payment  .amt { color: var(--settled); }

  .ladder-row.is-total {
    border-top: 1px solid var(--rule-firm);
    margin-top: 6px;
    padding-top: 8px;
    font-weight: 600;
    color: var(--ink);
  }

  .due-block {
    border-top: 2px solid var(--navy);
    margin-top: 10px;
    padding-top: 12px;
    display: flex;
    justify-content: space-between;
    align-items: baseline;
    gap: 16px;
  }
  .due-label {
    font-size: 10.5px;
    letter-spacing: .1em;
    text-transform: uppercase;
    color: var(--muted);
    font-weight: 600;
  }
  .due-amount {
    font-size: 23px;
    font-weight: 600;
    color: var(--navy);
    letter-spacing: -.01em;
  }
  .due-amount.is-overdue { color: var(--overdue); }
  .due-amount.is-credit  { color: var(--credit); }
  .due-when { text-align: right; font-size: 11px; color: var(--muted); margin-top: 4px; }
  .due-when.is-overdue { color: var(--overdue); font-weight: 600; }

  /* ── Footer ──────────────────────────────────────────────────────────── */

  .foot {
    margin-top: 34px;
    padding-top: 16px;
    border-top: 1px solid var(--rule);
    font-size: 11.5px;
    color: var(--ink-soft);
  }
  .foot strong { color: var(--ink); }
  .foot p { margin: 0 0 9px; }

  .colophon {
    display: flex;
    gap: 26px;
    flex-wrap: wrap;
    margin-top: 14px;
    color: var(--muted);
    font-size: 10.5px;
  }

  .diagnostics {
    margin-top: 22px;
    border: 1px dashed var(--overdue);
    padding: 10px 14px;
    font-size: 11px;
    color: var(--overdue);
  }
  .diagnostics ul { margin: 6px 0 0; padding-left: 18px; }

  /* ── Stamp ───────────────────────────────────────────────────────────── */

  .stamp {
    position: absolute;
    top: 1.7in;
    right: 0.9in;
    font-family: "Iowan Old Style", "Palatino Linotype", Palatino, Georgia, serif;
    font-size: 40px;
    font-weight: 600;
    letter-spacing: .16em;
    text-transform: uppercase;
    color: var(--settled);
    border: 3px solid var(--settled);
    border-radius: 4px;
    padding: 6px 18px 8px;
    opacity: .22;
    transform: rotate(-11deg);
    pointer-events: none;
  }

  /* ── Print ───────────────────────────────────────────────────────────── */

  @page { size: Letter; margin: 0.55in; }

  @media print {
    html, body { background: #fff; }
    .sheet {
      width: auto;
      margin: 0;
      padding: 0;
      box-shadow: none;
    }
    /* Repeat the column headings on every page — a second page of unlabelled
       numbers is where a reader loses track of which column is which. */
    thead { display: table-header-group; }
    tr, .ladder, .due-block, .foot { break-inside: avoid; }
    .masthead { break-after: avoid; }
    .stamp { opacity: .3; }
  }

  @media (max-width: 700px) {
    .sheet { padding: 22px; margin: 0; box-shadow: none; }
    .masthead, .parties { grid-template-columns: 1fr; flex-direction: column; }
    .docmeta, .meta-grid, .chips { text-align: left; justify-content: flex-start; }
    .meta-grid { justify-content: start; }
    .meta-grid dt, .meta-grid dd { text-align: left; }
    .ladder { width: 100%; }
  }
</style>
</head>
<body>

{% macro lineRow(row, isChild) %}
<tr class="{{ ''child'' if isChild else ''top'' }}">
  <td class="col-n">{{ '''' if isChild else row.LineNumber }}</td>
  <td>
    <div class="{{ ''child-indent'' if isChild }}">
      {# Invoice text on the line is printed alone, exactly as written, in place of the name, SKU,
         description and service period. #}
      {% if row.InvoiceText %}
      <div class="item-name">{{ row.InvoiceText }}</div>
      {% else %}
      <div class="item-name">{{ row.ProductName }}</div>
      {% if row.ProductSKU %}<div class="item-note">{{ row.ProductSKU }}</div>{% endif %}
      {% if row.Description %}<div class="item-desc">{{ row.Description }}</div>{% endif %}
      {% if row.ServicePeriodText %}<div class="item-note">Service period {{ row.ServicePeriodText }}</div>{% endif %}
      {% endif %}
      {% if row.ReversesOrderLineID %}<div class="item-note">Returned against the original sale</div>{% endif %}
    </div>
  </td>
  <td class="num col-qty">{{ row.QuantityText }}</td>
  <td class="num col-unit">{{ row.UnitPriceText }}</td>
  <td class="num col-disc">{{ row.DiscountText }}</td>
  <td class="num col-amt">
    {% if row.IncludedInParent %}<span class="included">included</span>{% else %}{{ row.AmountText }}{% endif %}
  </td>
</tr>
{% for child in row.Children %}{{ lineRow(child, true) }}{% endfor %}
{% endmacro %}

<div class="sheet">

  {% if doc.IsSettled %}<div class="stamp">Paid</div>{% endif %}

  <header class="masthead">
    <div>
      <h1 class="issuer-name">{{ doc.Issuer.Name }}</h1>
      <div class="issuer-detail">
        {% for line in doc.Issuer.AddressLines %}<div>{{ line }}</div>{% endfor %}
        {% if doc.Issuer.Email %}<div>{{ doc.Issuer.Email }}</div>{% endif %}
        {% if doc.Issuer.Phone %}<div>{{ doc.Issuer.Phone }}</div>{% endif %}
        {% if doc.Issuer.Website %}<div>{{ doc.Issuer.Website }}</div>{% endif %}
        {% if doc.Issuer.TaxID %}<div>Tax ID {{ doc.Issuer.TaxID }}</div>{% endif %}
      </div>
    </div>

    <div class="docmeta">
      <div class="doc-kind">{{ doc.Kind }}</div>
      <div class="doc-number">{{ doc.DocumentNumber }}</div>

      <dl class="meta-grid">
        <dt>{{ ''Issued'' if doc.Kind == ''Credit Memo'' else ''Date'' }}</dt><dd>{{ doc.OrderDateText }}</dd>
        {% if doc.DueDateText and doc.Kind == ''Invoice'' %}<dt>Due</dt><dd>{{ doc.DueDateText }}</dd>{% endif %}
        <dt>Terms</dt><dd>{{ doc.TermsLabel }}</dd>
        {% if doc.ExternalDocumentNumber %}<dt>Your ref</dt><dd>{{ doc.ExternalDocumentNumber }}</dd>{% endif %}
        {% if doc.ReversesOrderNumber %}<dt>Against</dt><dd>{{ doc.ReversesOrderNumber }}</dd>{% endif %}
        {% if doc.DocumentNumber != doc.OrderNumber %}<dt>Order</dt><dd>{{ doc.OrderNumber }}</dd>{% endif %}
        {% if doc.RevisedOnText %}<dt>Revised</dt><dd>{{ doc.RevisedOnText }}</dd>{% endif %}
      </dl>

      <div class="chips">
        {% if doc.Kind == ''Credit Memo'' %}<span class="chip chip--credit">Credit</span>
        {% elif doc.IsSettled %}<span class="chip chip--settled">Paid in full</span>
        {% elif doc.IsOverdue %}<span class="chip chip--overdue">{{ doc.DuePhrase }}</span>
        {% else %}<span class="chip">{{ doc.PaymentStatusLabel }}</span>{% endif %}
        {% if doc.CurrencyCode %}<span class="chip">{{ doc.CurrencyCode }}</span>{% endif %}
      </div>
    </div>
  </header>

  <div class="parties">
    <div>
      <div class="party-label">{{ ''Credit to'' if doc.Kind == ''Credit Memo'' else ''Bill to'' }}</div>
      <div class="party-body">
        {% if doc.BillTo.Name %}<div class="party-name">{{ doc.BillTo.Name }}</div>{% endif %}
        {% if doc.BillTo.AttentionOf %}<div>Attn: {{ doc.BillTo.AttentionOf }}</div>{% endif %}
        {% for line in doc.BillTo.AddressLines %}<div>{{ line }}</div>{% endfor %}
        {% if doc.BillTo.Email %}<div>{{ doc.BillTo.Email }}</div>{% endif %}
      </div>
    </div>
    {% if doc.ShipTo %}
    <div>
      <div class="party-label">Ship to</div>
      <div class="party-body">
        {% if doc.ShipTo.Name %}<div class="party-name">{{ doc.ShipTo.Name }}</div>{% endif %}
        {% for line in doc.ShipTo.AddressLines %}<div>{{ line }}</div>{% endfor %}
      </div>
    </div>
    {% endif %}
  </div>

  {% if doc.Revisions and doc.Revisions.length %}
  <div class="banner">
    <strong>Revised {{ doc.Kind | lower }}. The amount due has not changed.</strong>
    {% for r in doc.Revisions %}<div>{{ r.DateText }}: {{ r.Text }}</div>{% endfor %}
  </div>
  {% endif %}

  {% if doc.ReversesOrderNumber %}
  <div class="banner">
    <strong>This credit memo reverses {{ doc.ReversesOrderNumber }}.</strong>
    {{ doc.ReversalReason if doc.ReversalReason else '''' }}
  </div>
  {% endif %}

  {% if doc.Description %}
  <div class="banner">{{ doc.Description }}</div>
  {% endif %}

  <table class="lines">
    <thead>
      <tr>
        <th class="col-n">#</th>
        <th>Description</th>
        <th class="num col-qty">Qty</th>
        <th class="num col-unit">Unit</th>
        <th class="num col-disc">Discount</th>
        <th class="num col-amt">Amount</th>
      </tr>
    </thead>
    <tbody>
      {% for row in doc.Rows %}{{ lineRow(row, false) }}{% endfor %}
      {% if doc.Rows.length == 0 %}
      <tr><td colspan="6" class="item-note" style="padding:16px 0">This {{ doc.Kind|lower }} has no lines.</td></tr>
      {% endif %}
    </tbody>
  </table>

  <div class="totals">
    <div class="ladder">
      {# The ladder''s own Due row is skipped here: the headline block below is the same figure, and
         an email client that strips the stylesheet would otherwise show ''Amount due'' twice. The
         test is INSIDE the loop on purpose — Nunjucks has no Jinja-style `for x in y if cond`, and
         writing one parses cleanly while filtering nothing. #}
      {% for entry in doc.Ladder %}
      {% if entry.Kind != ''Due'' %}
      <div class="ladder-row is-{{ entry.Kind|lower }}">
        <span class="label">{{ entry.Label }}{% if entry.Note %}<span class="note">{{ entry.Note }}</span>{% endif %}</span>
        <span class="amt">{{ entry.AmountText }}</span>
      </div>
      {% endif %}
      {% endfor %}

      <div class="due-block">
        <span class="due-label">{{ doc.DueLabel }}</span>
        <span class="due-amount {{ ''is-overdue'' if doc.IsOverdue }}{{ ''is-credit'' if doc.Kind == ''Credit Memo'' }}">{{ doc.AmountDueText }}</span>
      </div>
      {% if doc.DuePhrase %}
      <div class="due-when {{ ''is-overdue'' if doc.IsOverdue }}">{{ doc.DuePhrase }}{% if doc.DueDateText %} — {{ doc.DueDateText }}{% endif %}</div>
      {% endif %}
    </div>
  </div>

  <div class="foot">
    {% if doc.Kind == ''Credit Memo'' %}
      <p><strong>How to use this credit.</strong> Apply it against another invoice from
      {{ doc.Issuer.Name }}, or ask us to refund it to the original payment method. It does not expire.</p>
    {% elif doc.Kind == ''Quote'' %}
      <p><strong>This is a quote, not a bill.</strong> Nothing is owed and nothing has been charged.
      Prices and availability are as at {{ doc.OrderDateText }}.</p>
    {% elif doc.IsSettled %}
      <p><strong>Paid in full — thank you.</strong> Nothing further is due on this invoice.</p>
    {% else %}
      <p><strong>How to pay.</strong> Please reference <strong>{{ doc.DocumentNumber }}</strong> on your remittance so we
      can match it to your account.{% if doc.Issuer.AddressLines.length %} Cheques payable to {{ doc.Issuer.Name }} at the
      address above.{% endif %} For bank transfer or card, reply to this invoice and we will send details.</p>
    {% endif %}

    {% if doc.Payments.length %}
    <p>Received against this {{ doc.Kind|lower }}:
      {% for payment in doc.Payments %}{{ payment.PaymentNumber }} ({{ payment.PaymentDateText }}) {{ payment.AmountText }}{{ ''; '' if not loop.last }}{% endfor %}.</p>
    {% endif %}

    <p>Questions? Reply with <strong>{{ doc.DocumentNumber }}</strong> in the subject.</p>

    <div class="colophon">
      <span>{{ doc.DocumentNumber }}</span>
      <span>{{ doc.Issuer.Name }}</span>
      <span>Generated {{ doc.GeneratedOnText }}</span>
    </div>
  </div>

  {#
    Never shown to a customer. `Notes` is where the builder records money it had to place by
    judgement rather than by allocation, and a ladder that failed to reach its own total. Turn it on
    with ShowDiagnostics when you are checking a document, not when you are sending one.
  #}
  {% if options and options.ShowDiagnostics and doc.Notes.length %}
  <div class="diagnostics">
    <strong>Diagnostics — not for the customer</strong>
    <ul>{% for issue in doc.Notes %}<li>{{ issue }}</li>{% endfor %}</ul>
  </div>
  {% endif %}

</div>
</body>
</html>
'
WHERE [ID] = @TplContentID
  AND HASHBYTES('SHA2_256', [TemplateText]) = 0xF125728C128F41F10990429A044DB4F6783E6A2D7010DF112E8225A729FD3F92;
GO

-- 10. Upsert custom-role EntityPermission rows and ReadRLSFilterID bindings (14 rows)
DECLARE @EpEntityID UNIQUEIDENTIFIER, @EpRoleID UNIQUEIDENTIFIER, @EpRlsID UNIQUEIDENTIFIER;

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Order Line Progress Measurements');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Engagement Lead');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Order Line Progress Measurements - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'C0B68E6D-5088-4853-B3C1-06238739E7DD' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = 'C0B68E6D-5088-4853-B3C1-06238739E7DD' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('C0B68E6D-5088-4853-B3C1-06238739E7DD', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Order Headers');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Engagement Lead');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Order Headers - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '2E4096AE-0173-4CFE-8235-DC1478487F5D' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = '2E4096AE-0173-4CFE-8235-DC1478487F5D' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('2E4096AE-0173-4CFE-8235-DC1478487F5D', @EpEntityID, @EpRoleID, 0, 1, 0, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Order Lines');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Engagement Lead');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Order Lines - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '4948AFC8-966D-4317-873A-C500071C283E' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = '4948AFC8-966D-4317-873A-C500071C283E' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('4948AFC8-966D-4317-873A-C500071C283E', @EpEntityID, @EpRoleID, 0, 1, 0, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Checkout Session Steps');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Checkout Operator');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Checkout Session Steps - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '73B18A83-D7D1-49FD-AE75-6C6CB30F8D4F' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = '73B18A83-D7D1-49FD-AE75-6C6CB30F8D4F' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('73B18A83-D7D1-49FD-AE75-6C6CB30F8D4F', @EpEntityID, @EpRoleID, 0, 1, 0, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Checkout Sessions');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Checkout Operator');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Checkout Sessions - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '6A33CC29-93C1-4266-9F62-0392B3F2161D' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = '6A33CC29-93C1-4266-9F62-0392B3F2161D' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('6A33CC29-93C1-4266-9F62-0392B3F2161D', @EpEntityID, @EpRoleID, 0, 1, 0, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Entitlement Access Overrides');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Account Director');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Entitlement Access Overrides - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0001' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0001' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('A4098F01-3B5C-489E-9A41-19A0880E0001', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Entitlement Access Overrides');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Finance');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Entitlement Access Overrides - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0002' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0002' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('A4098F01-3B5C-489E-9A41-19A0880E0002', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Entitlement Access Overrides');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Senior Finance (AR)');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Entitlement Access Overrides - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0003' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0003' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('A4098F01-3B5C-489E-9A41-19A0880E0003', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Entitlement Access Overrides');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'CFO');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Entitlement Access Overrides - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0004' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0004' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('A4098F01-3B5C-489E-9A41-19A0880E0004', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Entitlement Access Overrides');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'CEO Approver');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Entitlement Access Overrides - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0005' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = 'A4098F01-3B5C-489E-9A41-19A0880E0005' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('A4098F01-3B5C-489E-9A41-19A0880E0005', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Refund Requests');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Finance');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Refund Requests - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '5B5CF084-84C8-4F24-9F8F-A59CFA7F0001' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = '5B5CF084-84C8-4F24-9F8F-A59CFA7F0001' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('5B5CF084-84C8-4F24-9F8F-A59CFA7F0001', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Refund Requests');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'Senior Finance (AR)');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Refund Requests - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '5B5CF084-84C8-4F24-9F8F-A59CFA7F0002' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = '5B5CF084-84C8-4F24-9F8F-A59CFA7F0002' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('5B5CF084-84C8-4F24-9F8F-A59CFA7F0002', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Refund Requests');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'CFO');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Refund Requests - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '5B5CF084-84C8-4F24-9F8F-A59CFA7F0003' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = '5B5CF084-84C8-4F24-9F8F-A59CFA7F0003' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('5B5CF084-84C8-4F24-9F8F-A59CFA7F0003', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

SET @EpEntityID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Entity] WHERE [Name] = N'MJ_BizApps_Orders: Refund Requests');
SET @EpRoleID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[Role] WHERE [Name] = N'CEO Approver');
SET @EpRlsID = (SELECT TOP 1 [ID] FROM [${mjSchema}].[RowLevelSecurityFilter] WHERE [Name] = N'Record Access: Refund Requests - Readable Rows');
IF @EpEntityID IS NOT NULL AND @EpRoleID IS NOT NULL
BEGIN
    IF EXISTS (SELECT 1 FROM [${mjSchema}].[EntityPermission] WHERE [ID] = '5B5CF084-84C8-4F24-9F8F-A59CFA7F0004' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID))
        UPDATE [${mjSchema}].[EntityPermission]
        SET [ReadRLSFilterID] = COALESCE(@EpRlsID, [ReadRLSFilterID])
        WHERE [ID] = '5B5CF084-84C8-4F24-9F8F-A59CFA7F0004' OR ([EntityID] = @EpEntityID AND [RoleID] = @EpRoleID);
    ELSE
        INSERT INTO [${mjSchema}].[EntityPermission] ([ID], [EntityID], [RoleID], [CanCreate], [CanRead], [CanUpdate], [CanDelete], [ReadRLSFilterID])
        VALUES ('5B5CF084-84C8-4F24-9F8F-A59CFA7F0004', @EpEntityID, @EpRoleID, 1, 1, 1, 0, @EpRlsID);
END

GO
