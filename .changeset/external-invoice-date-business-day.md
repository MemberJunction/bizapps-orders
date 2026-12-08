---
'@mj-biz-apps/orders-core-entities-server': patch
---

An invoice sent through a rail is dated the business day its unit was issued on. The date was read from the issue time's UTC day, so a unit issued in the business evening went out dated the next day, a day after its billing entry (bc-aidp-next-golive#517).
