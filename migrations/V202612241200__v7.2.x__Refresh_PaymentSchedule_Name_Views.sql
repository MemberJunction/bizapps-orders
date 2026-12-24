-- =============================================================================
-- BizApps Orders v7.2.x — Refresh four payment-schedule name views (#1235)
-- =============================================================================
-- SQL Server already refreshed vwExternalInvoices, vwInstalmentLineBillings,
-- vwOrderConcessions, and vwPaymentLines in V202612170200. This migration pairs
-- with migrations-pg/V202612241200__v7.2.x__Refresh_PaymentSchedule_Name_Views.pg.sql
-- (which rebuilds the four views on PostgreSQL) and refreshes their SQL Server
-- metadata so both platforms stay at the same migration version.
-- =============================================================================

EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwExternalInvoices]';
EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwInstalmentLineBillings]';
EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwOrderConcessions]';
EXEC sp_refreshview N'[${flyway:defaultSchema}].[vwPaymentLines]';
GO
