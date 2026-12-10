---
"@mj-biz-apps/orders-entities": minor
---

Fix SQL Server `Msg 10609` filtered-index creation failure in `V202612081400__v6.3.x__RecordAccess_Slice7_Orders` (and its PostgreSQL twin) by filtering on `SourceEntityID` instead of the persisted computed `SourceRecordUUID` column, and rename Orders' `ORDERS_ORDER_REVIEW` task type (`5BFCAA2B-F32E-4657-ABA4-D5C126211454`) to `Order Confirm Review` via forward migration `V202612091200` + metadata so fresh installs of `bizapps-sales` after `bizapps-orders` no longer collide on `UQ_TaskType_Name` (#962).
