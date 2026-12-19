---
"@mj-biz-apps/orders-core-entities-server": patch
"@mj-biz-apps/orders-entities": patch
"@mj-biz-apps/orders-ng": patch
---

Allow combining a picked revenue band with a negotiated price override when the bill-to organization has no revenue on record (golive #509). The band stays on `ProductPriceID` as the list-price baseline so confirm can evaluate the override through the normal concession and review checks, and lines already saved with a typed price and no band prompt for a band on the order screen. Switching to another band keeps the negotiated price and its reason, and the picker's first row puts the line back on the band's price. A subscription sold at a price typed against a picked band renews, with the band's price as its prior list price. The picker always shows what the line is charged, including after the buyer's revenue becomes known or the band is repriced, and its band prompt says whether picking a band keeps or replaces the price.
