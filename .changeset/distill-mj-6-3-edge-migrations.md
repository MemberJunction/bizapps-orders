---
'@mj-biz-apps/orders-entities': minor
---

Distill the three MJ 6.3 edge-only migrations (`V202612041855__v5.55.x__RefundRequest`, `V202612041905__v5.55.x__OrderConcession_Timing`, and `V202612081400__v6.3.x__RecordAccess_Slice7_Orders`) into a single consolidated `v7.0.x` edge-only migration pair (`V202612170000__v7.0.x__MJ_6_3_Consolidated_Edge`) stamped +1 week after the latest `lts/6.2` migration, and harden `.github/workflows/changes.yml` with the band-aware migration timestamp watermark.
