/**
 * @fileoverview Configuration JSON Types for BizApps Orders
 *
 * Defines strongly-typed JSON configuration schemas for Product Types, Checkout Widgets,
 * and custom UI pluggability (custom JS lifecycle hooks, scoped CSS, themes, and component overrides).
 *
 * @module @mj-biz-apps/orders-entities/configuration-types
 */

import type { CheckoutChoiceGroup } from './checkout-choices';
import type { CheckoutQuestion } from './checkout-questions';
import type { CheckoutProductOption } from './checkout-options';

export interface CustomUIThemeConfiguration {
    primaryColor?: string;
    accentColor?: string;
    borderRadius?: string;
    fontFamily?: string;
    backgroundColor?: string;
    textColor?: string;
    [key: string]: unknown;
}

export interface CustomUIConfiguration {
    /**
     * Custom JavaScript code string containing lifecycle hooks or UI handlers.
     */
    js?: string;
    /**
     * Custom CSS stylesheet string containing scoped styling rules.
     */
    css?: string;
    /**
     * Theme tokens and color customizations.
     */
    theme?: CustomUIThemeConfiguration;
    /**
     * Registered custom component override key/class name.
     */
    componentOverrideKey?: string;
    /**
     * Additional UI settings and options.
     */
    [key: string]: unknown;
}

export interface FieldOverrideConfiguration {
    label?: string;
    placeholder?: string;
    hidden?: boolean;
    required?: boolean;
    defaultValue?: unknown;
    order?: number;
    options?: Array<{ label: string; value: string | number }>;
    [key: string]: unknown;
}

export interface ProductTypeConfiguration {
    /**
     * Unit mode: 'perUnit' (discrete repeating fieldsets) vs 'perLine' (single fieldset for the line).
     */
    unitMode?: 'perUnit' | 'perLine';
    /**
     * Singular label used for unit cards in self-service checkout (e.g. 'Attendee', 'Ticket', 'Seat').
     * Defaults to 'Attendee' for Event Order Lines and 'Item' otherwise.
     */
    unitLabel?: string;
    /**
     * Maximum quantity allowed per order or line.
     */
    maxQuantity?: number;
    /**
     * Whether quantity selection is permitted in self-service checkout surfaces.
     */
    allowQuantity?: boolean;
    /**
     * Field overrides and customizations for line extension entity fields.
     */
    fieldOverrides?: Record<string, FieldOverrideConfiguration>;
    /**
     * Custom UI section containing JS hooks, scoped CSS, theme tokens, and component overrides.
     */
    customUI?: CustomUIConfiguration;
    /**
     * Extensible custom properties.
     */
    [key: string]: unknown;
}

export interface CheckoutWidgetConfiguration {
    title?: string;
    description?: string;
    productId?: string;
    /**
     * Explicit catalog this widget may sell. The anonymous draft edge rejects any
     * ProductID not in this list (plus `productId` / SKU-resolved id). An empty
     * catalog is a misconfiguration and the draft is refused, unless
     * `allowAnyProduct` is explicitly true.
     */
    allowedProductIds?: string[];
    /**
     * When true, this widget sells any product that shares its CompanyID — an
     * explicit open catalog, not the default. Absence of `productId` /
     * `allowedProductIds` is NOT an open catalog. Requires the widget
     * CompanyID (fail-closed if unset). Server-side only.
     */
    allowAnyProduct?: boolean;
    /** Alternative product resolution by SKU when productId is not set. */
    productSku?: string;
    productName?: string;
    unitPrice?: number;
    currency?: string;
    unitMode?: 'perUnit' | 'perLine';
    /**
     * Singular label used for unit cards in self-service checkout (e.g. 'Attendee', 'Ticket').
     * Inherited from ProductTypeConfiguration when unset; defaults to 'Attendee' for Event Order Lines.
     */
    unitLabel?: string;
    /**
     * When true, offers a "Registering on behalf of someone else" toggle so the billing contact
     * (order BillToPerson / receipt recipient) can differ from Attendee 1.
     */
    allowDifferentBuyer?: boolean;
    allowQuantity?: boolean;
    maxQuantity?: number;
    stripePublishableKey?: string;
    /**
     * Wording of the automatic-renewal agreement the buyer must accept before paying — for a widget
     * selling an auto-renewing subscription. When set, the widget shows a required checkbox with this
     * text, the server refuses to open a payment intent without the buyer's agreement, and the
     * checkout session records this server-side text and the time of agreement. Unset means no
     * checkbox.
     */
    autoRenewConsentText?: string;
    /**
     * What a buyer who already holds a subscription their payment gateway bills (one with a gateway id,
     * `ProviderSubscriptionID`, in this widget's company) is told when they try to buy another
     * subscription. Such a purchase is refused, whatever the plan: Orders would extend or add a term
     * the gateway knows nothing about, and the gateway would still charge at its own renewal, so the
     * buyer would pay twice. A purchase with no subscription product is not refused. `{renewalDate}` is
     * replaced with the last day of that subscription's latest term (the day the gateway charges), in
     * US English. Unset, a neutral default is shown.
     */
    providerBilledSubscriptionMessage?: string;
    /**
     * When true, the widget shows a promotion-code field and the anonymous draft accepts one code
     * (validated, priced and booked server-side by the promotion engine). Absent or false: codes are
     * refused.
     */
    allowCoupons?: boolean;
    successMessage?: string;
    /**
     * What the success screen says about the buyer's access while it is provisioned after the
     * confirm (#325). Shown only when a registered outbound consumer gates access; each has a default.
     */
    accessMessages?: {
        pending?: string;
        ready?: string;
        failed?: string;
    };
    /**
     * Where the public checkout sends the buyer once the order is confirmed. The order number is
     * appended as `order=<number>`, so the landing page knows which order completed.
     */
    redirectUrl?: string;
    /**
     * Ask the payment gateway to send its own receipt to the buyer's e-mail (Stripe:
     * `receipt_email`). Off by default: a host that sends its own receipt would otherwise send two.
     */
    sendReceipt?: boolean;
    extensionEntityName?: string;
    /**
     * Metadata-driven form field specs — auto-discovered from the product type's extension
     * entity when not explicitly authored.
     */
    extensionFields?: Array<{
        name: string;
        label: string;
        type: 'text' | 'textarea' | 'number' | 'date' | 'boolean' | 'select';
        required?: boolean;
        placeholder?: string;
        options?: Array<string | { label: string; value: string | number }>;
        /**
         * True when the field identifies one attendee, so the widget's "Copy primary info to all"
         * leaves it alone; false to copy it. Unset, the widget decides from the field name.
         */
        perPerson?: boolean;
    }>;
    /**
     * Questions the buyer answers before paying, such as "How did you hear about us?". Not
     * columns on any entity: the answers are recorded on the confirmed order as Order Checkout
     * Answers. A required question blocks the payment intent and completion until answered.
     */
    questions?: CheckoutQuestion[];
    /**
     * Groups the buyer chooses from before paying: "choose N of these M options". Each pick is
     * recorded on the order line as an Order Line Choice, and a Product Entitlement with a matching
     * `ChoiceGroupKey` / `ChoiceOptionValue` grants only on a line that carries it. Picks outside
     * `min`..`max`, or options not in the list, block the payment intent and completion. The widget
     * must sell a single line.
     */
    choiceGroups?: CheckoutChoiceGroup[];
    /**
     * The sold product's options (Tier, Size; golive #399), discovered by the server from the
     * product's effective options when it hands the browser its configuration, the way extension
     * fields are. Never authored: anything the Configuration JSON says here is replaced. The buyer's
     * picks go back on the draft line as `OptionPicks` and are judged against the product as it is.
     */
    productOptions?: CheckoutProductOption[];
    /**
     * The PaymentProvider row id used to open payment intents for this widget's sessions.
     * Admin-authored, server-resolved — never accepted from the client. Required before a
     * paid checkout can complete.
     */
    paymentProviderId?: string;
    /**
     * `PaymentType.Code` used when CompleteCheckout books `Orders.CapturePayment`
     * (e.g. `CreditCard`, `ACH`). Server-side only. Defaults to `CreditCard`.
     */
    tenderCode?: string;
    /**
     * Origins (scheme + host [+ port]) allowed to embed and drive this widget through the
     * anonymous checkout edge. When set, requests whose Origin header does not match are
     * refused and receive no CORS grant. When absent, the edge allows any origin (the
     * distribution slug remains the access control).
     */
    allowedOrigins?: string[];
    /**
     * When true, the anonymous checkout edge requires a Cloudflare Turnstile token on
     * session initialization and completion. The edge must be configured with a Turnstile
     * secret and site key (fail-closed when it is not); its 403 names the site key, and the
     * built-in clients answer it by rendering the challenge and retrying.
     */
    requireTurnstile?: boolean;
    /**
     * `@RegisterClass` key of the `BaseCheckoutMemberDiscountResolver` that verifies a host's
     * member token and names the promotion code it earns. Server-side only. A draft that carries a
     * member token is refused when this is unset or names an unregistered class.
     */
    memberDiscountResolver?: string;
    /**
     * Custom UI section containing JS hooks, scoped CSS, theme tokens, and component overrides.
     */
    customUI?: CustomUIConfiguration;
    /**
     * Extensible custom properties.
     */
    [key: string]: unknown;
}
