# Event Product & Checkout Widget Setup — Host Skeleton Guide

This is the **host-agnostic framework skeleton** for configuring an Event Product and embeddable `<mj-orders-checkout>` registration widget in any MemberJunction host running `@mj-biz-apps/orders-*`.

*For internal architecture details, see [checkout-widget-and-session-architecture.md](checkout-widget-and-session-architecture.md). Host-specific values (domains, CloudFront/API URLs, Stripe env var names, GL account numbers, and CRM/Auth hooks) belong in your host repository's docs.*

---

## 1. Prerequisites in Your Host
- `mj-bizapps-orders` **`v7.2.0+`** (includes `unitLabel`, `allowDifferentBuyer`, and 100% comp promo-code zero-total payment bypass).
- Active **Company**, **Product Category**, **Payment Provider** (e.g. Stripe), and **GL Account Links** (AR, Deferred Revenue, Event/Sales Revenue) in Accounting/Orders.
- Server environment variables for your Stripe secret key, publishable key (which overrides any test fallback key stored in widget metadata), and webhook secret.

---

## 2. Event Product Metadata Skeleton
Create an `MJ_BizApps_Orders: Products` record with `ProductTypeID` = `Event`:

```json
{
  "fields": {
    "Name": "<Event Display Name>",
    "SKU": "<EVENT-SKU>",
    "ProductTypeID": "@lookup:MJ_BizApps_Orders: Product Types.Code=Event",
    "ProductCategoryID": "@lookup:MJ_BizApps_Orders: Product Categories.Name=<Category>",
    "CompanyID": "@lookup:MJ: Companies.Name=<Company>",
    "RevenueRecognitionTypeID": "@lookup:MJ_BizApps_Orders: Revenue Recognition Types.Code=AllBackEnd",
    "Status": "Active",
    "StandaloneSellingPrice": 299,
    "IsTaxable": false,
    "EventStartsAt": "2027-04-20T08:15:00-04:00",
    "EventEndsAt": "2027-04-20T16:00:00-04:00",
    "EventFormat": "In-Person",
    "VenueName": "<Venue Name & Address>",
    "RequiresAttendeeInfo": true
  }
}
```

Also attach:
- **Product Prices** (`Standard` per-unit price and/or tiered group quantity prices).
- **Dimension Defaults** (e.g., `EVENT`, `PRODUCT`, `VENTURE`) and **GL Account Links** if the event uses a dedicated revenue account.

---

## 3. Checkout Widget & Distribution Skeleton
Create an `MJ_BizApps_Orders: Checkout Widgets` record + child `Checkout Widget Distributions` row with a stable `Slug`:

Key `Configuration` JSON fields for event registration:
- `productId` & `allowedProductIds`: UUID of the Event Product.
- `unitMode`: `"perUnit"` | `unitLabel`: `"Attendee"` | `isEvent`: `true`.
- `allowQuantity`: `true` | `maxQuantity`: e.g. `20`.
- `allowCoupons`: `true` (enables 100% comp & discount promo codes; zero-total orders bypass Stripe automatically).
- `allowDifferentBuyer`: `true` (enables "Registering on behalf of someone else" so `OrderHeader.BillToPersonID` and `EventOrderLine.PersonID` can differ).
- `allowedOrigins`: **Explicit list of permitted embed origins** (e.g., `["https://example.org"]`). **Never leave empty** — empty allows any origin.
- `extensionEntityName`: `"MJ_BizApps_Orders: Event Order Lines"` + `extensionFields` (e.g., `firstName`, `lastName`, `email`, `badgeTitle`, `badgeCompany`, `badgeName`, `dietaryPreferences`, `allergies`, `specialRequests`).
- `questions`: Custom checkout questions saved to `OrderCheckoutAnswer` (e.g., emergency contact, cancellation policy acknowledgement, attribution).

---

## 4. Embedding `<mj-orders-checkout>` on Any Web Page

```html
<section id="register" style="max-width: 720px; margin: 48px auto; padding: 0 16px;">
  <script src="https://<your-api-origin>/checkout/element/main.js" defer></script>
  <mj-orders-checkout
    slug="<your-distribution-slug>"
    api-root="https://<your-api-origin>/checkout"
    source="<your-attribution-source>">
  </mj-orders-checkout>
</section>
```

The element dispatches `checkout-complete` (with `productName`, `amount`, `currency`, `coupon`, `orderId`) and `checkout-error` custom events on `document` for analytics/GTM integration.

---

## 5. Host Verification Checklist
1. `GET https://<origin>/checkout/element/main.js` returns `200 OK` (`application/javascript`).
2. `POST https://<origin>/checkout/initialize` returns `403` for a disallowed `Origin` and `Success: true` (with your live `pk_live_...` key on prod) for an allowed `Origin`.
3. End-to-end test registration on staging confirms `OrderHeader` (`Confirmed`, `Origin = Widget`), discrete `EventOrderLine` rows with attendee fields, `OrderCheckoutAnswer` rows, and expected GL journal entries.
