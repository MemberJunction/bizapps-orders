-- =============================================================================
-- PostgreSQL counterpart of B202607061431__v0.1.x__Schema_and_Types.sql
-- =============================================================================
-- Creates the __mj_BizAppsOrders schema (unquoted so PostgreSQL folds it to
-- lowercase __mj_bizappsorders, matching all downstream PG migrations) and
-- registers SchemaInfo.
--
-- The T-SQL table type __mj_BizAppsOrders.OrderHeaderIDList has no direct
-- PostgreSQL equivalent; PostgreSQL rollup functions accept UUID[] natively.
-- =============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE SCHEMA IF NOT EXISTS __mj_bizappsorders;

INSERT INTO "__mj"."SchemaInfo" (
  "ID",
  "SchemaName",
  "CanonicalSchemaName",
  "EntityIDMin",
  "EntityIDMax",
  "Comments",
  "Description",
  "EntityNamePrefix",
  "EntityNameSuffix"
)
VALUES (
  'B6E2A4C1-7F03-4E52-9C8A-2D6F1B0E9A47',
  '__mj_bizappsorders',
  '__mj_BizAppsOrders',
  1,
  1000000,
  NULL,
  'MemberJunction: BizApps Orders — product catalog + order lifecycle',
  'MJ_BizApps_Orders: ',
  NULL
)
ON CONFLICT ("ID") DO NOTHING;
