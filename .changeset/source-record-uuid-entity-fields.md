---
"@mj-biz-apps/orders-entities": minor
---

Saving an Order Line Price Component or an Order Line Progress Measurement no longer fails with "Column name or number of supplied values does not match table definition" (#1226). The v7 Record Access migration added the persisted computed `SourceRecordUUID` column to both tables without registering it as an entity field; a new migration registers both fields (read-only), and the entity, GraphQL and form code is regenerated with the pinned MJ 6.3.0-edge.4 CodeGen.
