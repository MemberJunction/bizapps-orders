import { z } from "zod";


/**
 * zod schema definition for the entity MJ_BizApps_Orders: Charge Types
 */
export const mjBizAppsOrdersChargeTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    Category: z.union([z.literal('Fee'), z.literal('Handling'), z.literal('Shipping'), z.literal('Surcharge'), z.literal('Tax')]).describe(`
        * * Field Name: Category
        * * Display Name: Category
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Fee
    *   * Handling
    *   * Shipping
    *   * Surcharge
    *   * Tax
        * * Description: Shipping | Handling | Tax | Surcharge | Fee.`),
    Basis: z.union([z.literal('Flat'), z.literal('LineNet'), z.literal('LineNetPlusCharges'), z.literal('OrderNet')]).describe(`
        * * Field Name: Basis
        * * Display Name: Basis
        * * SQL Data Type: nvarchar(30)
        * * Default Value: LineNet
    * * Value List Type: List
    * * Possible Values 
    *   * Flat
    *   * LineNet
    *   * LineNetPlusCharges
    *   * OrderNet
        * * Description: What the charge computes on: LineNet (the discounted line), LineNetPlusCharges (after earlier charges in sequence), OrderNet, or Flat. This is the field that makes tax-on-shipping work, which is jurisdiction-dependent and therefore configuration rather than code.`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Application order. Charges compute in this order and later ones may build on earlier ones via Basis.`),
    AllowsOverride: z.boolean().describe(`
        * * Field Name: AllowsOverride
        * * Display Name: Allows Override
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether a human may override a computed charge of this type.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersChargeTypeEntityType = z.infer<typeof mjBizAppsOrdersChargeTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Checkout Session Steps
 */
export const mjBizAppsOrdersCheckoutSessionStepSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    CheckoutSessionID: z.string().describe(`
        * * Field Name: CheckoutSessionID
        * * Display Name: Checkout Session ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Sessions (vwCheckoutSessions.ID)
        * * Description: The checkout session this step belongs to.`),
    StepName: z.union([z.literal('Capture'), z.literal('Confirm')]).describe(`
        * * Field Name: StepName
        * * Display Name: Step Name
        * * SQL Data Type: nvarchar(50)
    * * Value List Type: List
    * * Possible Values 
    *   * Capture
    *   * Confirm
        * * Description: Which post-payment step. Confirm: the order confirms, booking and creating entitlement grants in one transaction. Capture: the payment is booked against the order.`),
    Status: z.union([z.literal('Failed'), z.literal('Running'), z.literal('Succeeded')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Running
    * * Value List Type: List
    * * Possible Values 
    *   * Failed
    *   * Running
    *   * Succeeded
        * * Description: Running: an attempt started and has not reported back; one left Running long after LastAttemptAt was interrupted. Succeeded: the step is done, and replaying it does nothing. Failed: the last attempt failed; LastError says why.`),
    Attempts: z.number().describe(`
        * * Field Name: Attempts
        * * Display Name: Attempts
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: How many times the step has been attempted, from any source.`),
    LastError: z.string().nullable().describe(`
        * * Field Name: LastError
        * * Display Name: Last Error
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The error from the last failed attempt. Cleared when the step succeeds.`),
    Retryable: z.boolean().nullable().describe(`
        * * Field Name: Retryable
        * * Display Name: Retryable
        * * SQL Data Type: bit
        * * Description: Whether the last failure can succeed on a later attempt without anything changing (1), or needs a fix to the data first (0). NULL when the step has not failed or the step does not classify its failures.`),
    LastAttemptSource: z.union([z.literal('Checkout'), z.literal('Replay'), z.literal('Webhook')]).describe(`
        * * Field Name: LastAttemptSource
        * * Display Name: Last Attempt Source
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Checkout
    *   * Replay
    *   * Webhook
        * * Description: What started the last attempt. Checkout: the buyer's complete call. Webhook: a payment-provider event. Replay: an operator, through Orders.ReplayCheckoutStep.`),
    LastReplayedByUserID: z.string().nullable().describe(`
        * * Field Name: LastReplayedByUserID
        * * Display Name: Last Replayed By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: The operator who last replayed this step. NULL if it was never replayed.`),
    FirstAttemptAt: z.date().describe(`
        * * Field Name: FirstAttemptAt
        * * Display Name: First Attempt At
        * * SQL Data Type: datetimeoffset
        * * Description: When the step was first attempted.`),
    LastAttemptAt: z.date().describe(`
        * * Field Name: LastAttemptAt
        * * Display Name: Last Attempt At
        * * SQL Data Type: datetimeoffset
        * * Description: When the most recent attempt started.`),
    SucceededAt: z.date().nullable().describe(`
        * * Field Name: SucceededAt
        * * Display Name: Succeeded At
        * * SQL Data Type: datetimeoffset
        * * Description: When the step succeeded. NULL until it does.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    CheckoutSession: z.string().nullable().describe(`
        * * Field Name: CheckoutSession
        * * Display Name: Checkout Session
        * * SQL Data Type: nvarchar(100)`),
    LastReplayedByUser: z.string().nullable().describe(`
        * * Field Name: LastReplayedByUser
        * * Display Name: Last Replayed By User
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersCheckoutSessionStepEntityType = z.infer<typeof mjBizAppsOrdersCheckoutSessionStepSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Checkout Sessions
 */
export const mjBizAppsOrdersCheckoutSessionSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    CheckoutWidgetID: z.string().describe(`
        * * Field Name: CheckoutWidgetID
        * * Display Name: Checkout Widget ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Widgets (vwCheckoutWidgets.ID)`),
    DistributionID: z.string().nullable().describe(`
        * * Field Name: DistributionID
        * * Display Name: Distribution ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Widget Distributions (vwCheckoutWidgetDistributions.ID)`),
    ClientSessionKey: z.string().describe(`
        * * Field Name: ClientSessionKey
        * * Display Name: Client Session Key
        * * SQL Data Type: nvarchar(100)`),
    Email: z.string().nullable().describe(`
        * * Field Name: Email
        * * Display Name: Email
        * * SQL Data Type: nvarchar(255)`),
    PersonID: z.string().nullable().describe(`
        * * Field Name: PersonID
        * * Display Name: Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    DraftOrderID: z.string().nullable().describe(`
        * * Field Name: DraftOrderID
        * * Display Name: Draft Order ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    PaymentIntentID: z.string().nullable().describe(`
        * * Field Name: PaymentIntentID
        * * Display Name: Payment Intent ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Intents (vwPaymentIntents.ID)`),
    Status: z.union([z.literal('Abandoned'), z.literal('Confirmed'), z.literal('Expired'), z.literal('Open'), z.literal('Processing')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Open
    * * Value List Type: List
    * * Possible Values 
    *   * Abandoned
    *   * Confirmed
    *   * Expired
    *   * Open
    *   * Processing`),
    ExpiresAt: z.date().describe(`
        * * Field Name: ExpiresAt
        * * Display Name: Expires At
        * * SQL Data Type: datetimeoffset`),
    MetadataJSON: z.string().nullable().describe(`
        * * Field Name: MetadataJSON
        * * Display Name: Metadata
        * * SQL Data Type: nvarchar(MAX)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    AutoRenewConsentAt: z.date().nullable().describe(`
        * * Field Name: AutoRenewConsentAt
        * * Display Name: Auto Renew Consent At
        * * SQL Data Type: datetimeoffset
        * * Description: When the buyer agreed to be charged automatically at renewal. NULL when the widget asked for no such agreement.`),
    AutoRenewConsentText: z.string().nullable().describe(`
        * * Field Name: AutoRenewConsentText
        * * Display Name: Auto Renew Consent Text
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The automatic-renewal wording the buyer agreed to, copied from the widget's server-side configuration (autoRenewConsentText) at the moment of agreement.`),
    CheckoutWidget: z.string().nullable().describe(`
        * * Field Name: CheckoutWidget
        * * Display Name: Checkout Widget
        * * SQL Data Type: nvarchar(100)`),
    Distribution: z.string().nullable().describe(`
        * * Field Name: Distribution
        * * Display Name: Distribution
        * * SQL Data Type: nvarchar(255)`),
    Person: z.string().nullable().describe(`
        * * Field Name: Person
        * * Display Name: Person
        * * SQL Data Type: nvarchar(250)`),
    DraftOrder: z.string().nullable().describe(`
        * * Field Name: DraftOrder
        * * Display Name: Draft Order
        * * SQL Data Type: nvarchar(40)`),
    PaymentIntent: z.string().nullable().describe(`
        * * Field Name: PaymentIntent
        * * Display Name: Payment Intent
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersCheckoutSessionEntityType = z.infer<typeof mjBizAppsOrdersCheckoutSessionSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Checkout Widget Distributions
 */
export const mjBizAppsOrdersCheckoutWidgetDistributionSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    CheckoutWidgetID: z.string().describe(`
        * * Field Name: CheckoutWidgetID
        * * Display Name: Checkout Widget
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Widgets (vwCheckoutWidgets.ID)`),
    Slug: z.string().describe(`
        * * Field Name: Slug
        * * Display Name: Vanity Slug
        * * SQL Data Type: nvarchar(255)`),
    MagicLinkInviteID: z.string().nullable().describe(`
        * * Field Name: MagicLinkInviteID
        * * Display Name: Magic Link Invite
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Magic Link Invites (vwMagicLinkInvites.ID)`),
    Status: z.union([z.literal('Active'), z.literal('Revoked')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Revoked`),
    RevokedAt: z.date().nullable().describe(`
        * * Field Name: RevokedAt
        * * Display Name: Revoked At
        * * SQL Data Type: datetimeoffset`),
    RevocationReason: z.string().nullable().describe(`
        * * Field Name: RevocationReason
        * * Display Name: Revocation Reason
        * * SQL Data Type: nvarchar(500)`),
    EmbedSnippet: z.string().nullable().describe(`
        * * Field Name: EmbedSnippet
        * * Display Name: Embed Snippet
        * * SQL Data Type: nvarchar(MAX)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    CheckoutWidget: z.string().nullable().describe(`
        * * Field Name: CheckoutWidget
        * * Display Name: Checkout Widget Name
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersCheckoutWidgetDistributionEntityType = z.infer<typeof mjBizAppsOrdersCheckoutWidgetDistributionSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Checkout Widgets
 */
export const mjBizAppsOrdersCheckoutWidgetSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(100)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    Status: z.union([z.literal('Active'), z.literal('Disabled'), z.literal('Draft')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Draft
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Disabled
    *   * Draft`),
    Configuration: z.string().nullable().describe(`
        * * Field Name: Configuration
        * * Display Name: Configuration
        * * SQL Data Type: nvarchar(MAX)`),
    CustomCSS: z.string().nullable().describe(`
        * * Field Name: CustomCSS
        * * Display Name: Custom CSS
        * * SQL Data Type: nvarchar(MAX)`),
    CustomJS: z.string().nullable().describe(`
        * * Field Name: CustomJS
        * * Display Name: Custom JavaScript
        * * SQL Data Type: nvarchar(MAX)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
});

export type mjBizAppsOrdersCheckoutWidgetEntityType = z.infer<typeof mjBizAppsOrdersCheckoutWidgetSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Customer Payment Methods
 */
export const mjBizAppsOrdersCustomerPaymentMethodSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OwnerPersonID: z.string().nullable().describe(`
        * * Field Name: OwnerPersonID
        * * Display Name: Owner Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    OwnerOrganizationID: z.string().nullable().describe(`
        * * Field Name: OwnerOrganizationID
        * * Display Name: Owner Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: FK to __mj_BizAppsCommon.Organization — the organization this saved method belongs to (D65). Nullable; CK_CustomerPaymentMethod_Owner requires a person or an organization.`),
    PaymentDetailID: z.string().describe(`
        * * Field Name: PaymentDetailID
        * * Display Name: Payment Detail ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Details (vwPaymentDetails.ID)`),
    Nickname: z.string().nullable().describe(`
        * * Field Name: Nickname
        * * Display Name: Nickname
        * * SQL Data Type: nvarchar(100)`),
    IsDefault: z.boolean().describe(`
        * * Field Name: IsDefault
        * * Display Name: Is Default
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Whether this is the customer's default method for charge-on-file.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether this method is active/usable.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OwnerPerson: z.string().nullable().describe(`
        * * Field Name: OwnerPerson
        * * Display Name: Owner Person Name
        * * SQL Data Type: nvarchar(250)`),
    OwnerOrganization: z.string().nullable().describe(`
        * * Field Name: OwnerOrganization
        * * Display Name: Owner Organization Name
        * * SQL Data Type: nvarchar(255)`),
    PaymentDetail: z.string().nullable().describe(`
        * * Field Name: PaymentDetail
        * * Display Name: Payment Detail
        * * SQL Data Type: char(4)`),
});

export type mjBizAppsOrdersCustomerPaymentMethodEntityType = z.infer<typeof mjBizAppsOrdersCustomerPaymentMethodSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Customer Payment Terms
 */
export const mjBizAppsOrdersCustomerPaymentTermsSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrganizationID: z.string().nullable().describe(`
        * * Field Name: OrganizationID
        * * Display Name: Organization
        * * SQL Data Type: uniqueidentifier`),
    PersonID: z.string().nullable().describe(`
        * * Field Name: PersonID
        * * Display Name: Person
        * * SQL Data Type: uniqueidentifier`),
    PaymentTermsTypeID: z.string().describe(`
        * * Field Name: PaymentTermsTypeID
        * * Display Name: Payment Terms Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)`),
    CompanyID: z.string().nullable().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier`),
    StartedAt: z.date().nullable().describe(`
        * * Field Name: StartedAt
        * * Display Name: Started At
        * * SQL Data Type: datetimeoffset`),
    EndedAt: z.date().nullable().describe(`
        * * Field Name: EndedAt
        * * Display Name: Ended At
        * * SQL Data Type: datetimeoffset`),
    Status: z.union([z.literal('Active'), z.literal('Inactive')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive`),
    Comments: z.string().nullable().describe(`
        * * Field Name: Comments
        * * Display Name: Comments
        * * SQL Data Type: nvarchar(MAX)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PaymentTermsType: z.string().nullable().describe(`
        * * Field Name: PaymentTermsType
        * * Display Name: Payment Terms Type
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersCustomerPaymentTermsEntityType = z.infer<typeof mjBizAppsOrdersCustomerPaymentTermsSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Customer Tax Exemptions
 */
export const mjBizAppsOrdersCustomerTaxExemptionSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrganizationID: z.string().nullable().describe(`
        * * Field Name: OrganizationID
        * * Display Name: Organization ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)`),
    PersonID: z.string().nullable().describe(`
        * * Field Name: PersonID
        * * Display Name: Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    TaxJurisdictionID: z.string().nullable().describe(`
        * * Field Name: TaxJurisdictionID
        * * Display Name: Tax Jurisdiction ID
        * * SQL Data Type: uniqueidentifier`),
    TaxCategory: z.string().nullable().describe(`
        * * Field Name: TaxCategory
        * * Display Name: Tax Category
        * * SQL Data Type: nvarchar(50)`),
    ExemptionType: z.union([z.literal('Educational'), z.literal('Government'), z.literal('NonProfit'), z.literal('Other'), z.literal('Resale')]).describe(`
        * * Field Name: ExemptionType
        * * Display Name: Exemption Type
        * * SQL Data Type: nvarchar(30)
        * * Default Value: Other
    * * Value List Type: List
    * * Possible Values 
    *   * Educational
    *   * Government
    *   * NonProfit
    *   * Other
    *   * Resale`),
    CertificateRef: z.string().nullable().describe(`
        * * Field Name: CertificateRef
        * * Display Name: Certificate Reference
        * * SQL Data Type: nvarchar(200)`),
    CertificateIssuedAt: z.date().nullable().describe(`
        * * Field Name: CertificateIssuedAt
        * * Display Name: Certificate Issued At
        * * SQL Data Type: date`),
    CertificateExpiresAt: z.date().nullable().describe(`
        * * Field Name: CertificateExpiresAt
        * * Display Name: Certificate Expires At
        * * SQL Data Type: date`),
    StartedAt: z.date().nullable().describe(`
        * * Field Name: StartedAt
        * * Display Name: Started At
        * * SQL Data Type: datetimeoffset`),
    EndedAt: z.date().nullable().describe(`
        * * Field Name: EndedAt
        * * Display Name: Ended At
        * * SQL Data Type: datetimeoffset`),
    Status: z.union([z.literal('Active'), z.literal('Inactive')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive`),
    Comments: z.string().nullable().describe(`
        * * Field Name: Comments
        * * Display Name: Comments
        * * SQL Data Type: nvarchar(MAX)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Organization: z.string().nullable().describe(`
        * * Field Name: Organization
        * * Display Name: Organization
        * * SQL Data Type: nvarchar(255)`),
    Person: z.string().nullable().describe(`
        * * Field Name: Person
        * * Display Name: Person
        * * SQL Data Type: nvarchar(250)`),
});

export type mjBizAppsOrdersCustomerTaxExemptionEntityType = z.infer<typeof mjBizAppsOrdersCustomerTaxExemptionSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Dimension Defaults
 */
export const mjBizAppsOrdersDimensionDefaultSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    EntityID: z.string().describe(`
        * * Field Name: EntityID
        * * Display Name: Entity ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Entities (vwEntities.ID)
        * * Description: The kind of record this default hangs off — MJ Entity id for Products, Product Categories, Product Types or Companies.`),
    RecordID: z.string().describe(`
        * * Field Name: RecordID
        * * Display Name: Record ID
        * * SQL Data Type: nvarchar(400)
        * * Description: The record this default hangs off, within EntityID.`),
    DimensionID: z.string().describe(`
        * * Field Name: DimensionID
        * * Display Name: Dimension ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimensions (vwDimensions.ID)
        * * Description: The analysis axis this default supplies, from __mj_BizAppsAccounting.Dimension.`),
    DimensionValueID: z.string().describe(`
        * * Field Name: DimensionValueID
        * * Display Name: Dimension Value ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimension Values (vwDimensionValues.ID)
        * * Description: The value supplied for that axis, from __mj_BizAppsAccounting.DimensionValue.`),
    Status: z.union([z.literal('Active'), z.literal('Disabled'), z.literal('Pending')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Disabled
    *   * Pending
        * * Description: Pending, Active or Disabled. Only Active rows are considered, matching how GL account links are resolved.`),
    StartedAt: z.date().nullable().describe(`
        * * Field Name: StartedAt
        * * Display Name: Started At
        * * SQL Data Type: datetimeoffset
        * * Description: Start of the window this default applies to. NULL is open-ended. Judged against the order date, not today, so a back-dated order resolves what was live when it was placed.`),
    EndedAt: z.date().nullable().describe(`
        * * Field Name: EndedAt
        * * Display Name: Ended At
        * * SQL Data Type: datetimeoffset
        * * Description: End of the window this default applies to. NULL is open-ended.`),
    Comments: z.string().nullable().describe(`
        * * Field Name: Comments
        * * Display Name: Comments
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Free-text note for why this default exists. Not read by anything.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Entity: z.string().nullable().describe(`
        * * Field Name: Entity
        * * Display Name: Entity
        * * SQL Data Type: nvarchar(255)`),
    Dimension: z.string().nullable().describe(`
        * * Field Name: Dimension
        * * Display Name: Dimension
        * * SQL Data Type: nvarchar(100)`),
    DimensionValue: z.string().nullable().describe(`
        * * Field Name: DimensionValue
        * * Display Name: Dimension Value
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersDimensionDefaultEntityType = z.infer<typeof mjBizAppsOrdersDimensionDefaultSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Entitlement Access Overrides
 */
export const mjBizAppsOrdersEntitlementAccessOverrideSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
        * * Description: The order the override applies to. It does not carry to a later renewal or a revised order, which are different orders.`),
    OverrideType: z.union([z.literal('DeferCutoff'), z.literal('WaivePaymentHold')]).describe(`
        * * Field Name: OverrideType
        * * Display Name: Override Type
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * DeferCutoff
    *   * WaivePaymentHold
        * * Description: WaivePaymentHold (lifts AwaitingPayment) or DeferCutoff (lifts PastDue).`),
    Reason: z.string().describe(`
        * * Field Name: Reason
        * * Display Name: Reason
        * * SQL Data Type: nvarchar(1000)
        * * Description: Why the exception is needed. Required.`),
    EffectiveThrough: z.date().describe(`
        * * Field Name: EffectiveThrough
        * * Display Name: Effective Through
        * * SQL Data Type: date
        * * Description: The last day the override holds, inclusive. Required. After it the payment rule decides the grants again.`),
    Status: z.union([z.literal('Approved'), z.literal('Expired'), z.literal('Rejected'), z.literal('Requested'), z.literal('Withdrawn')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Requested
    * * Value List Type: List
    * * Possible Values 
    *   * Approved
    *   * Expired
    *   * Rejected
    *   * Requested
    *   * Withdrawn
        * * Description: Requested (awaiting approval), Approved (in force through EffectiveThrough), Rejected, Withdrawn (the approval task closed without a decision that could be applied), or Expired (EffectiveThrough has passed and the grants have been re-decided).`),
    RequestedByUserID: z.string().describe(`
        * * Field Name: RequestedByUserID
        * * Display Name: Requested By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: The user who requested the override.`),
    RequestedAt: z.date().describe(`
        * * Field Name: RequestedAt
        * * Display Name: Requested At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: When the override was requested.`),
    ApprovalTaskID: z.string().nullable().describe(`
        * * Field Name: ApprovalTaskID
        * * Display Name: Approval Task ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Tasks: Tasks (vwTasks.ID)
        * * Description: The Tasks approval request for this override.`),
    ApprovalTaskRaisedAt: z.date().nullable().describe(`
        * * Field Name: ApprovalTaskRaisedAt
        * * Display Name: Approval Task Raised At
        * * SQL Data Type: datetimeoffset
        * * Description: When the approval task was raised. Set together with ApprovalTaskID.`),
    DecidedByUserID: z.string().nullable().describe(`
        * * Field Name: DecidedByUserID
        * * Display Name: Decided By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: The user whose decision on the approval task approved or rejected the override.`),
    DecidedAt: z.date().nullable().describe(`
        * * Field Name: DecidedAt
        * * Display Name: Decided At
        * * SQL Data Type: datetimeoffset
        * * Description: When the override was approved, rejected or withdrawn.`),
    DecisionNotes: z.string().nullable().describe(`
        * * Field Name: DecisionNotes
        * * Display Name: Decision Notes
        * * SQL Data Type: nvarchar(1000)
        * * Description: The notes recorded with the decision, or why a closed approval task was not applied.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    RequestedByUser: z.string().nullable().describe(`
        * * Field Name: RequestedByUser
        * * Display Name: Requested By User
        * * SQL Data Type: nvarchar(100)`),
    ApprovalTask: z.string().nullable().describe(`
        * * Field Name: ApprovalTask
        * * Display Name: Approval Task
        * * SQL Data Type: nvarchar(255)`),
    DecidedByUser: z.string().nullable().describe(`
        * * Field Name: DecidedByUser
        * * Display Name: Decided By User
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersEntitlementAccessOverrideEntityType = z.infer<typeof mjBizAppsOrdersEntitlementAccessOverrideSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Entitlement Grants
 */
export const mjBizAppsOrdersEntitlementGrantSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    ProductEntitlementID: z.string().describe(`
        * * Field Name: ProductEntitlementID
        * * Display Name: Product Entitlement
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Entitlements (vwProductEntitlements.ID)`),
    OrderLineID: z.string().nullable().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    SubscriptionID: z.string().nullable().describe(`
        * * Field Name: SubscriptionID
        * * Display Name: Subscription
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)`),
    BeneficiaryPersonID: z.string().nullable().describe(`
        * * Field Name: BeneficiaryPersonID
        * * Display Name: Beneficiary Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: FK to __mj_BizAppsCommon.Person — the benefiting person (attendee, recipient, honoree).`),
    BeneficiaryOrganizationID: z.string().nullable().describe(`
        * * Field Name: BeneficiaryOrganizationID
        * * Display Name: Beneficiary Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: FK to __mj_BizAppsCommon.Organization — the benefiting organization.`),
    Quantity: z.number().nullable().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Granted quantity (defaults from the entitlement definition).`),
    ValidFrom: z.date().nullable().describe(`
        * * Field Name: ValidFrom
        * * Display Name: Valid From
        * * SQL Data Type: datetimeoffset
        * * Description: Grant validity start.`),
    ValidTo: z.date().nullable().describe(`
        * * Field Name: ValidTo
        * * Display Name: Valid To
        * * SQL Data Type: datetimeoffset
        * * Description: Grant validity end.`),
    Status: z.union([z.literal('Active'), z.literal('Expired'), z.literal('Revoked'), z.literal('Suspended')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Expired
    *   * Revoked
    *   * Suspended
        * * Description: Active | Suspended | Revoked | Expired.`),
    ProvisionedAt: z.date().nullable().describe(`
        * * Field Name: ProvisionedAt
        * * Display Name: Provisioned At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp downstream provisioning completed (NULL until provisioned).`),
    ValidityModeApplied: z.union([z.literal('EventWindow'), z.literal('FixedDuration'), z.literal('Perpetual'), z.literal('SubscriptionTerm')]).nullable().describe(`
        * * Field Name: ValidityModeApplied
        * * Display Name: Validity Mode
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm`),
    SubscriptionTermID: z.string().nullable().describe(`
        * * Field Name: SubscriptionTermID
        * * Display Name: Subscription Term
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Terms (vwSubscriptionTerms.ID)`),
    RevokedAt: z.date().nullable().describe(`
        * * Field Name: RevokedAt
        * * Display Name: Revoked At
        * * SQL Data Type: datetimeoffset`),
    RevocationReason: z.string().nullable().describe(`
        * * Field Name: RevocationReason
        * * Display Name: Revocation Reason
        * * SQL Data Type: nvarchar(300)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    GrantTimingApplied: z.union([z.literal('OnActivation'), z.literal('OnConfirm'), z.literal('OnFirstPayment'), z.literal('OnPaidInFull')]).nullable().describe(`
        * * Field Name: GrantTimingApplied
        * * Display Name: Grant Timing Applied
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * OnActivation
    *   * OnConfirm
    *   * OnFirstPayment
    *   * OnPaidInFull
        * * Description: The grant timing that produced this grant (OnConfirm, OnPaidInFull, OnFirstPayment, OnActivation), resolved at confirm from product, category and product type. Access is re-decided from this when the order's payments change. NULL on grants written before the column existed.`),
    SuspendedAt: z.date().nullable().describe(`
        * * Field Name: SuspendedAt
        * * Display Name: Suspended At
        * * SQL Data Type: datetimeoffset
        * * Description: When the grant was last suspended. Set together with SuspensionReason and cleared when the grant becomes Active again.`),
    SuspensionReason: z.union([z.literal('AwaitingActivation'), z.literal('AwaitingPayment'), z.literal('PastDue')]).nullable().describe(`
        * * Field Name: SuspensionReason
        * * Display Name: Suspension Reason
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * AwaitingActivation
    *   * AwaitingPayment
    *   * PastDue
        * * Description: Why the grant is suspended: AwaitingPayment (a new purchase whose first payment has not been received), PastDue (a renewal past the configured cutoff), or AwaitingActivation. AwaitingPayment and PastDue are lifted automatically when payment arrives.`),
    ProductEntitlement: z.string().nullable().describe(`
        * * Field Name: ProductEntitlement
        * * Display Name: Product Entitlement Name
        * * SQL Data Type: nvarchar(200)`),
    Subscription: z.string().nullable().describe(`
        * * Field Name: Subscription
        * * Display Name: Subscription
        * * SQL Data Type: nvarchar(40)`),
    BeneficiaryPerson: z.string().nullable().describe(`
        * * Field Name: BeneficiaryPerson
        * * Display Name: Beneficiary Person Name
        * * SQL Data Type: nvarchar(250)`),
    BeneficiaryOrganization: z.string().nullable().describe(`
        * * Field Name: BeneficiaryOrganization
        * * Display Name: Beneficiary Organization Name
        * * SQL Data Type: nvarchar(255)`),
});

export type mjBizAppsOrdersEntitlementGrantEntityType = z.infer<typeof mjBizAppsOrdersEntitlementGrantSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Event Order Lines
 */
export const mjBizAppsOrdersEventOrderLineSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    CheckInAt: z.date().nullable().describe(`
        * * Field Name: CheckInAt
        * * Display Name: Check-In Time
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp the attendee checked in.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PersonID: z.string().describe(`
        * * Field Name: PersonID
        * * Display Name: Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: FK to __mj_BizAppsCommon.Person — the attendee. Required for a new event line; check-in is separate and optional.`),
    DietaryPreferences: z.string().nullable().describe(`
        * * Field Name: DietaryPreferences
        * * Display Name: Dietary Preferences
        * * SQL Data Type: nvarchar(500)
        * * Description: Dietary preferences for the attendee (vegetarian, kosher, etc.). Shown to conference organizers.`),
    Allergies: z.string().nullable().describe(`
        * * Field Name: Allergies
        * * Display Name: Allergies
        * * SQL Data Type: nvarchar(500)
        * * Description: Food or other allergies conference organizers should know about.`),
    Comments: z.string().nullable().describe(`
        * * Field Name: Comments
        * * Display Name: Comments
        * * SQL Data Type: nvarchar(2000)
        * * Description: Free-form notes for conference organizers about this attendee.`),
    AttendanceStatus: z.union([z.literal('Attended'), z.literal('Cancelled'), z.literal('No Show'), z.literal('Registered')]).describe(`
        * * Field Name: AttendanceStatus
        * * Display Name: Attendance Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Registered
    * * Value List Type: List
    * * Possible Values 
    *   * Attended
    *   * Cancelled
    *   * No Show
    *   * Registered
        * * Description: Attendee operational lifecycle status: Registered, Attended, No Show, or Cancelled.`),
    BadgePrintedAt: z.date().nullable().describe(`
        * * Field Name: BadgePrintedAt
        * * Display Name: Badge Printed At
        * * SQL Data Type: datetimeoffset
        * * Description: Timestamp when the attendee credential badge was printed at registration desk or kiosk.`),
    BadgeName: z.string().nullable().describe(`
        * * Field Name: BadgeName
        * * Display Name: Badge Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Preferred attendee name override for badge printing (e.g. nickname or chosen name).`),
    BadgeCompany: z.string().nullable().describe(`
        * * Field Name: BadgeCompany
        * * Display Name: Badge Company
        * * SQL Data Type: nvarchar(200)
        * * Description: Organization or company name to display on the badge if different from primary organization.`),
    BadgeTitle: z.string().nullable().describe(`
        * * Field Name: BadgeTitle
        * * Display Name: Badge Title
        * * SQL Data Type: nvarchar(200)
        * * Description: Job title to display on attendee credential badge.`),
    TicketTier: z.string().nullable().describe(`
        * * Field Name: TicketTier
        * * Display Name: Ticket Tier
        * * SQL Data Type: nvarchar(50)
        * * Description: Ticket or registration tier: General, VIP, Speaker, Sponsor, Exhibitor, Staff, Student.`),
    TableAssignment: z.string().nullable().describe(`
        * * Field Name: TableAssignment
        * * Display Name: Table Assignment
        * * SQL Data Type: nvarchar(100)
        * * Description: Table or seating assignment for seated meals, banquets, or breakout tracks.`),
    SpecialRequests: z.string().nullable().describe(`
        * * Field Name: SpecialRequests
        * * Display Name: Special Requests
        * * SQL Data Type: nvarchar(2000)
        * * Description: Accessibility and accommodation requests (wheelchair seating, ASL interpretation, etc.).`),
    CheckInNotes: z.string().nullable().describe(`
        * * Field Name: CheckInNotes
        * * Display Name: Check-In Notes
        * * SQL Data Type: nvarchar(2000)
        * * Description: Staff notes taken during check-in or on-site event operations.`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    ProductID: z.string().describe(`
        * * Field Name: ProductID
        * * Display Name: Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    LineNumber: z.number().describe(`
        * * Field Name: LineNumber
        * * Display Name: Line Number
        * * SQL Data Type: int`),
    Quantity: z.number().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: decimal(18, 4)`),
    UnitPrice: z.number().describe(`
        * * Field Name: UnitPrice
        * * Display Name: Unit Price
        * * SQL Data Type: decimal(19, 4)`),
    ProductPriceID: z.string().nullable().describe(`
        * * Field Name: ProductPriceID
        * * Display Name: Product Price
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Prices (vwProductPrices.ID)`),
    DiscountPct: z.number().describe(`
        * * Field Name: DiscountPct
        * * Display Name: Discount Percentage
        * * SQL Data Type: decimal(7, 4)`),
    DiscountAmount: z.number().describe(`
        * * Field Name: DiscountAmount
        * * Display Name: Discount Amount
        * * SQL Data Type: decimal(19, 4)`),
    LineTotalNet: z.number().nullable().describe(`
        * * Field Name: LineTotalNet
        * * Display Name: Line Total Net
        * * SQL Data Type: decimal(18, 2)`),
    ChargeAmount: z.number().describe(`
        * * Field Name: ChargeAmount
        * * Display Name: Charge Amount
        * * SQL Data Type: decimal(18, 2)`),
    LineTax: z.number().describe(`
        * * Field Name: LineTax
        * * Display Name: Line Tax
        * * SQL Data Type: decimal(18, 2)`),
    LineTotalGross: z.number().nullable().describe(`
        * * Field Name: LineTotalGross
        * * Display Name: Line Total Gross
        * * SQL Data Type: decimal(18, 2)`),
    ShipToAddressID: z.string().nullable().describe(`
        * * Field Name: ShipToAddressID
        * * Display Name: Ship To Address
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)`),
    ShipToOrganizationID: z.string().nullable().describe(`
        * * Field Name: ShipToOrganizationID
        * * Display Name: Ship To Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)`),
    ShipToPersonID: z.string().nullable().describe(`
        * * Field Name: ShipToPersonID
        * * Display Name: Ship To Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    RenewsSubscriptionID: z.string().nullable().describe(`
        * * Field Name: RenewsSubscriptionID
        * * Display Name: Renews Subscription
        * * SQL Data Type: uniqueidentifier`),
    ServicePeriodStart: z.date().nullable().describe(`
        * * Field Name: ServicePeriodStart
        * * Display Name: Service Period Start
        * * SQL Data Type: date`),
    ServicePeriodEnd: z.date().nullable().describe(`
        * * Field Name: ServicePeriodEnd
        * * Display Name: Service Period End
        * * SQL Data Type: date`),
    FulfillmentStatus: z.string().nullable().describe(`
        * * Field Name: FulfillmentStatus
        * * Display Name: Fulfillment Status
        * * SQL Data Type: nvarchar(20)`),
    ReversesOrderLineID: z.string().nullable().describe(`
        * * Field Name: ReversesOrderLineID
        * * Display Name: Reverses Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    SourceBundleProductID: z.string().nullable().describe(`
        * * Field Name: SourceBundleProductID
        * * Display Name: Source Bundle Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    ParentOrderLineID: z.string().nullable().describe(`
        * * Field Name: ParentOrderLineID
        * * Display Name: Parent Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    IsRollupParent: z.boolean().describe(`
        * * Field Name: IsRollupParent
        * * Display Name: Is Rollup Parent
        * * SQL Data Type: bit`),
    IsQuantityOverridden: z.boolean().describe(`
        * * Field Name: IsQuantityOverridden
        * * Display Name: Is Quantity Overridden
        * * SQL Data Type: bit`),
    SubscriptionID: z.string().nullable().describe(`
        * * Field Name: SubscriptionID
        * * Display Name: Subscription
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(500)`),
    JournalEntryID: z.string().nullable().describe(`
        * * Field Name: JournalEntryID
        * * Display Name: Journal Entry
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Journal Entries (vwJournalEntries.ID)`),
    PriceOverridden: z.boolean().describe(`
        * * Field Name: PriceOverridden
        * * Display Name: Price Overridden
        * * SQL Data Type: bit`),
    PriceOverrideReason: z.string().nullable().describe(`
        * * Field Name: PriceOverrideReason
        * * Display Name: Price Override Reason
        * * SQL Data Type: nvarchar(MAX)`),
    DimensionID: z.string().nullable().describe(`
        * * Field Name: DimensionID
        * * Display Name: Dimension ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimensions (vwDimensions.ID)`),
    DimensionValueID: z.string().nullable().describe(`
        * * Field Name: DimensionValueID
        * * Display Name: Dimension Value ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimension Values (vwDimensionValues.ID)`),
    BilledToDate: z.number().describe(`
        * * Field Name: BilledToDate
        * * Display Name: Billed To Date
        * * SQL Data Type: decimal(18, 2)`),
    RecognizedToDate: z.number().describe(`
        * * Field Name: RecognizedToDate
        * * Display Name: Recognized To Date
        * * SQL Data Type: decimal(18, 2)`),
    ShipToAddressSnapshot: z.string().nullable().describe(`
        * * Field Name: ShipToAddressSnapshot
        * * Display Name: Ship To Address Snapshot
        * * SQL Data Type: nvarchar(MAX)`),
    SubscriptionAction: z.string().nullable().describe(`
        * * Field Name: SubscriptionAction
        * * Display Name: Subscription Action
        * * SQL Data Type: nvarchar(20)`),
    AcknowledgesCoverageOverlap: z.boolean().describe(`
        * * Field Name: AcknowledgesCoverageOverlap
        * * Display Name: Acknowledges Coverage Overlap
        * * SQL Data Type: bit`),
    ExtendedAmount: z.number().nullable().describe(`
        * * Field Name: ExtendedAmount
        * * Display Name: Extended Amount
        * * SQL Data Type: decimal(18, 2)`),
    CoverageOverlapReason: z.string().nullable().describe(`
        * * Field Name: CoverageOverlapReason
        * * Display Name: Coverage Overlap Reason
        * * SQL Data Type: nvarchar(1000)`),
    ScheduleReduction: z.number().nullable().describe(`
        * * Field Name: ScheduleReduction
        * * Display Name: Schedule Reduction
        * * SQL Data Type: decimal(18, 2)`),
    CreditMemoAmount: z.number().nullable().describe(`
        * * Field Name: CreditMemoAmount
        * * Display Name: Credit Memo Amount
        * * SQL Data Type: decimal(18, 2)`),
    InvoiceText: z.string().nullable().describe(`
        * * Field Name: InvoiceText
        * * Display Name: Invoice Text
        * * SQL Data Type: nvarchar(500)`),
    GiftMessage: z.string().nullable().describe(`
        * * Field Name: GiftMessage
        * * Display Name: Gift Message
        * * SQL Data Type: nvarchar(1000)`),
    GiftCardSignature: z.string().nullable().describe(`
        * * Field Name: GiftCardSignature
        * * Display Name: Gift Card Signature
        * * SQL Data Type: nvarchar(250)`),
    Person: z.string().nullable().describe(`
        * * Field Name: Person
        * * Display Name: Person
        * * SQL Data Type: nvarchar(250)`),
});

export type mjBizAppsOrdersEventOrderLineEntityType = z.infer<typeof mjBizAppsOrdersEventOrderLineSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Event Products
 */
export const mjBizAppsOrdersEventProductSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    EventStartsAt: z.date().describe(`
        * * Field Name: EventStartsAt
        * * Display Name: Event Starts At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC start of the event (also the SingleDate recognition date for Deferred event products).`),
    EventEndsAt: z.date().nullable().describe(`
        * * Field Name: EventEndsAt
        * * Display Name: Event Ends At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC end of the event.`),
    VenueName: z.string().nullable().describe(`
        * * Field Name: VenueName
        * * Display Name: Venue Name
        * * SQL Data Type: nvarchar(300)
        * * Description: Venue display name.`),
    VenueAddressID: z.string().nullable().describe(`
        * * Field Name: VenueAddressID
        * * Display Name: Venue Address
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
        * * Description: FK to __mj_BizAppsCommon.Address — the venue address.`),
    Capacity: z.number().nullable().describe(`
        * * Field Name: Capacity
        * * Display Name: Capacity
        * * SQL Data Type: int
        * * Description: Maximum attendee count. NULL = uncapped.`),
    RequiresAttendeeInfo: z.boolean().describe(`
        * * Field Name: RequiresAttendeeInfo
        * * Display Name: Requires Attendee Info
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether order lines for this event require attendee info (EventOrderLine).`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    EventFormat: z.union([z.literal('Hybrid'), z.literal('In-Person'), z.literal('Virtual')]).describe(`
        * * Field Name: EventFormat
        * * Display Name: Event Format
        * * SQL Data Type: nvarchar(20)
        * * Default Value: In-Person
    * * Value List Type: List
    * * Possible Values 
    *   * Hybrid
    *   * In-Person
    *   * Virtual
        * * Description: Event delivery format: In-Person, Virtual, or Hybrid.`),
    VirtualMeetingUrl: z.string().nullable().describe(`
        * * Field Name: VirtualMeetingUrl
        * * Display Name: Virtual Meeting URL
        * * SQL Data Type: nvarchar(1000)
        * * Description: Meeting/broadcast URL for virtual or hybrid event sessions (Zoom, Teams, etc.).`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)`),
    SKU: z.string().nullable().describe(`
        * * Field Name: SKU
        * * Display Name: SKU
        * * SQL Data Type: nvarchar(80)`),
    ProductTypeID: z.string().describe(`
        * * Field Name: ProductTypeID
        * * Display Name: Product Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Types (vwProductTypes.ID)`),
    ProductCategoryID: z.string().describe(`
        * * Field Name: ProductCategoryID
        * * Display Name: Product Category
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    Status: z.string().describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)`),
    SuccessorProductID: z.string().nullable().describe(`
        * * Field Name: SuccessorProductID
        * * Display Name: Successor Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    AvailableFrom: z.date().nullable().describe(`
        * * Field Name: AvailableFrom
        * * Display Name: Available From
        * * SQL Data Type: date`),
    AvailableTo: z.date().nullable().describe(`
        * * Field Name: AvailableTo
        * * Display Name: Available To
        * * SQL Data Type: date`),
    RevenueRecognitionTypeID: z.string().describe(`
        * * Field Name: RevenueRecognitionTypeID
        * * Display Name: Revenue Recognition Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Revenue Recognition Types (vwRevenueRecognitionTypes.ID)`),
    StandaloneSellingPrice: z.number().nullable().describe(`
        * * Field Name: StandaloneSellingPrice
        * * Display Name: Standalone Selling Price
        * * SQL Data Type: decimal(19, 4)`),
    SubscriptionTypeID: z.string().nullable().describe(`
        * * Field Name: SubscriptionTypeID
        * * Display Name: Subscription Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Types (vwSubscriptionTypes.ID)`),
    IsTaxable: z.boolean().nullable().describe(`
        * * Field Name: IsTaxable
        * * Display Name: Is Taxable
        * * SQL Data Type: bit`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    TaxCategory: z.string().nullable().describe(`
        * * Field Name: TaxCategory
        * * Display Name: Tax Category
        * * SQL Data Type: nvarchar(50)`),
    EntitlementGrantTiming: z.string().nullable().describe(`
        * * Field Name: EntitlementGrantTiming
        * * Display Name: Entitlement Grant Timing
        * * SQL Data Type: nvarchar(20)`),
    EntitlementQuantityMode: z.string().nullable().describe(`
        * * Field Name: EntitlementQuantityMode
        * * Display Name: Entitlement Quantity Mode
        * * SQL Data Type: nvarchar(20)`),
    EntitlementValidityMode: z.string().nullable().describe(`
        * * Field Name: EntitlementValidityMode
        * * Display Name: Entitlement Validity Mode
        * * SQL Data Type: nvarchar(20)`),
    PricingDriverClass: z.string().nullable().describe(`
        * * Field Name: PricingDriverClass
        * * Display Name: Pricing Driver Class
        * * SQL Data Type: nvarchar(255)`),
    MaxQuantityPerLine: z.number().nullable().describe(`
        * * Field Name: MaxQuantityPerLine
        * * Display Name: Max Quantity Per Line
        * * SQL Data Type: decimal(18, 4)`),
    SubscriptionFamilyID: z.string().nullable().describe(`
        * * Field Name: SubscriptionFamilyID
        * * Display Name: Subscription Family
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Families (vwSubscriptionFamilies.ID)`),
    RenewalIncreasePercent: z.number().nullable().describe(`
        * * Field Name: RenewalIncreasePercent
        * * Display Name: Renewal Increase Percent
        * * SQL Data Type: decimal(7, 4)`),
    RequiresSaleApproval: z.boolean().nullable().describe(`
        * * Field Name: RequiresSaleApproval
        * * Display Name: Requires Sale Approval
        * * SQL Data Type: bit`),
    IsSellableNew: z.boolean().describe(`
        * * Field Name: IsSellableNew
        * * Display Name: Is Sellable New
        * * SQL Data Type: bit`),
    EditionNumber: z.number().nullable().describe(`
        * * Field Name: EditionNumber
        * * Display Name: Edition Number
        * * SQL Data Type: int`),
    VenueAddress: z.string().nullable().describe(`
        * * Field Name: VenueAddress
        * * Display Name: Venue Address Details
        * * SQL Data Type: nvarchar(400)`),
});

export type mjBizAppsOrdersEventProductEntityType = z.infer<typeof mjBizAppsOrdersEventProductSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: External Customers
 */
export const mjBizAppsOrdersExternalCustomerSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentProviderID: z.string().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
        * * Description: The provider row (rail + company) this customer record belongs to.`),
    BillToOrganizationID: z.string().nullable().describe(`
        * * Field Name: BillToOrganizationID
        * * Display Name: Bill To Organization ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: The organisation this rail customer represents, when the bill-to is an organisation.`),
    BillToPersonID: z.string().nullable().describe(`
        * * Field Name: BillToPersonID
        * * Display Name: Bill To Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: The person this rail customer represents, when the bill-to is a person.`),
    ExternalCustomerRef: z.string().describe(`
        * * Field Name: ExternalCustomerRef
        * * Display Name: External Customer Ref
        * * SQL Data Type: nvarchar(100)
        * * Description: The rail's customer id (Bill.com 0cu…). Our party id is also sent as the rail's account number so the link is recoverable from that side.`),
    LastSyncedAt: z.date().nullable().describe(`
        * * Field Name: LastSyncedAt
        * * Display Name: Last Synced At
        * * SQL Data Type: datetimeoffset
        * * Description: When the rail customer was last created or refreshed from here.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider
        * * SQL Data Type: nvarchar(200)`),
    BillToOrganization: z.string().nullable().describe(`
        * * Field Name: BillToOrganization
        * * Display Name: Bill To Organization
        * * SQL Data Type: nvarchar(255)`),
    BillToPerson: z.string().nullable().describe(`
        * * Field Name: BillToPerson
        * * Display Name: Bill To Person
        * * SQL Data Type: nvarchar(250)`),
});

export type mjBizAppsOrdersExternalCustomerEntityType = z.infer<typeof mjBizAppsOrdersExternalCustomerSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: External Invoices
 */
export const mjBizAppsOrdersExternalInvoiceSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentProviderID: z.string().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
        * * Description: The provider row that names the rail and the company whose Bill.com organisation this invoice lives in.`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
        * * Description: The order this unit bills.`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: The selling company of the DOCUMENT (one per company on a split order), not necessarily the order header's company.`),
    OrderHeaderPaymentScheduleID: z.string().nullable().describe(`
        * * Field Name: OrderHeaderPaymentScheduleID
        * * Display Name: Order Header Payment Schedule ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
        * * Description: The instalment this unit is, when the order is billed on a schedule. NULL for an order billed as a whole.`),
    DocumentNumber: z.string().describe(`
        * * Field Name: DocumentNumber
        * * Display Name: Document Number
        * * SQL Data Type: nvarchar(40)
        * * Description: Our frozen document number, sent as the rail's invoice number: ORD-1234, ORD-1234-2, ORD-1234-B2.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: What the unit bills, which the rail's lines must total to the cent.`),
    DueDate: z.date().nullable().describe(`
        * * Field Name: DueDate
        * * Display Name: Due Date
        * * SQL Data Type: date
        * * Description: Due date sent to the rail; NULL means on receipt.`),
    Status: z.union([z.literal('Canceled'), z.literal('Failed'), z.literal('Sending'), z.literal('Sent')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Sending
    * * Value List Type: List
    * * Possible Values 
    *   * Canceled
    *   * Failed
    *   * Sending
    *   * Sent
        * * Description: Sending (claim written, rail not yet confirmed), Sent (rail holds it), Canceled (archived on the rail), Failed (rail refused or the total did not tie).`),
    ExternalCustomerRef: z.string().nullable().describe(`
        * * Field Name: ExternalCustomerRef
        * * Display Name: External Customer Ref
        * * SQL Data Type: nvarchar(100)
        * * Description: The rail's customer id the invoice was issued to (Bill.com 0cu…).`),
    ExternalInvoiceRef: z.string().nullable().describe(`
        * * Field Name: ExternalInvoiceRef
        * * Display Name: External Invoice Ref
        * * SQL Data Type: nvarchar(100)
        * * Description: The rail's invoice id (Bill.com 00e…). NULL while Sending or Failed.`),
    ExternalTotal: z.number().nullable().describe(`
        * * Field Name: ExternalTotal
        * * Display Name: External Total
        * * SQL Data Type: decimal(18, 2)
        * * Description: The rail's total on read-back after create; must equal Amount or the send is failed and the rail invoice archived.`),
    ExternalDueAmount: z.number().nullable().describe(`
        * * Field Name: ExternalDueAmount
        * * Display Name: External Due Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: The rail's last-seen amount still due, net of applied and scheduled payments.`),
    ExternalStatus: z.string().nullable().describe(`
        * * Field Name: ExternalStatus
        * * Display Name: External Status
        * * SQL Data Type: nvarchar(40)
        * * Description: The rail's last-seen invoice status, verbatim.`),
    SentAt: z.date().nullable().describe(`
        * * Field Name: SentAt
        * * Display Name: Sent At
        * * SQL Data Type: datetimeoffset
        * * Description: When the rail confirmed the invoice. The audit fact: unsent is SentAt IS NULL.`),
    CanceledAt: z.date().nullable().describe(`
        * * Field Name: CanceledAt
        * * Display Name: Canceled At
        * * SQL Data Type: datetimeoffset
        * * Description: When the rail invoice was archived from here.`),
    CancelReason: z.string().nullable().describe(`
        * * Field Name: CancelReason
        * * Display Name: Cancel Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Why it was cancelled, as typed by the person who did it.`),
    LastSyncedAt: z.date().nullable().describe(`
        * * Field Name: LastSyncedAt
        * * Display Name: Last Synced At
        * * SQL Data Type: datetimeoffset
        * * Description: When ExternalTotal/ExternalDueAmount/ExternalStatus were last refreshed from the rail.`),
    LastError: z.string().nullable().describe(`
        * * Field Name: LastError
        * * Display Name: Last Error
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The rail's or our last refusal, for a Failed or stuck Sending row.`),
    IssuedByUserID: z.string().nullable().describe(`
        * * Field Name: IssuedByUserID
        * * Display Name: Issued By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: Who asked for the send (a person, or the scheduler's context user).`),
    UnitScheduleKey: z.string().describe(`
        * * Field Name: UnitScheduleKey
        * * Display Name: Unit Schedule Key
        * * SQL Data Type: uniqueidentifier
        * * Description: Persisted computed: OrderHeaderPaymentScheduleID or the zero GUID, so the live-unit unique index can include a nullable key.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider
        * * SQL Data Type: nvarchar(200)`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
    OrderHeaderPaymentSchedule: z.string().nullable().describe(`
        * * Field Name: OrderHeaderPaymentSchedule
        * * Display Name: Order Header Payment Schedule
        * * SQL Data Type: nvarchar(40)`),
    IssuedByUser: z.string().nullable().describe(`
        * * Field Name: IssuedByUser
        * * Display Name: Issued By User
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersExternalInvoiceEntityType = z.infer<typeof mjBizAppsOrdersExternalInvoiceSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: External Payments
 */
export const mjBizAppsOrdersExternalPaymentSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentProviderID: z.string().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
        * * Description: The provider row (rail + company) the payment was read from.`),
    ExternalPaymentRef: z.string().describe(`
        * * Field Name: ExternalPaymentRef
        * * Display Name: External Payment Ref
        * * SQL Data Type: nvarchar(100)
        * * Description: The rail's payment id (Bill.com 0rp…). Unique per provider.`),
    ExternalCustomerRef: z.string().nullable().describe(`
        * * Field Name: ExternalCustomerRef
        * * Display Name: External Customer Ref
        * * SQL Data Type: nvarchar(100)
        * * Description: The rail's customer id the payment came from.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: The payment's gross amount as the rail reports it.`),
    UnappliedAmount: z.number().describe(`
        * * Field Name: UnappliedAmount
        * * Display Name: Unapplied Amount
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: The part the rail has not applied to any invoice (over-payment or unlinked). Stays on the rail as the customer's credit.`),
    PaymentDate: z.date().nullable().describe(`
        * * Field Name: PaymentDate
        * * Display Name: Payment Date
        * * SQL Data Type: date
        * * Description: When the rail says funds moved.`),
    ExternalStatus: z.string().nullable().describe(`
        * * Field Name: ExternalStatus
        * * Display Name: External Status
        * * SQL Data Type: nvarchar(40)
        * * Description: The rail's status string, verbatim, as last seen.`),
    ExternalUpdatedAt: z.date().nullable().describe(`
        * * Field Name: ExternalUpdatedAt
        * * Display Name: External Updated At
        * * SQL Data Type: datetimeoffset
        * * Description: The rail's updatedTime as last seen — the watermark candidate.`),
    Disposition: z.union([z.literal('Captured'), z.literal('Held'), z.literal('Ignored'), z.literal('Reapplied'), z.literal('Refused'), z.literal('ReversalNeeded'), z.literal('Unmatched')]).describe(`
        * * Field Name: Disposition
        * * Display Name: Disposition
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Captured
    *   * Held
    *   * Ignored
    *   * Reapplied
    *   * Refused
    *   * ReversalNeeded
    *   * Unmatched
        * * Description: Captured, Held (pending or unknown status), Unmatched (an invoice we did not issue), Refused (Orders.CapturePayment refused it — a split-company order, an ambiguous payer, a configuration fault), Ignored (nothing to do, or set aside by a person), Reapplied (captured, and the rail has since applied it to different invoices), ReversalNeeded (captured, and the rail now reports it reversed).`),
    DispositionReason: z.string().nullable().describe(`
        * * Field Name: DispositionReason
        * * Display Name: Disposition Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Why, in words a person can act on.`),
    PaymentHeaderID: z.string().nullable().describe(`
        * * Field Name: PaymentHeaderID
        * * Display Name: Payment Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
        * * Description: The Orders payment created for a Captured row.`),
    Payload: z.string().nullable().describe(`
        * * Field Name: Payload
        * * Display Name: Payload
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The rail's record as received, JSON, for the audit trail.`),
    FirstSeenAt: z.date().describe(`
        * * Field Name: FirstSeenAt
        * * Display Name: First Seen At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: First poll that saw this payment.`),
    LastSeenAt: z.date().describe(`
        * * Field Name: LastSeenAt
        * * Display Name: Last Seen At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: Most recent poll that saw this payment.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider
        * * SQL Data Type: nvarchar(200)`),
    PaymentHeader: z.string().nullable().describe(`
        * * Field Name: PaymentHeader
        * * Display Name: Payment Header
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersExternalPaymentEntityType = z.infer<typeof mjBizAppsOrdersExternalPaymentSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Instalment Line Allocations
 */
export const mjBizAppsOrdersInstalmentLineAllocationSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderPaymentScheduleID: z.string().describe(`
        * * Field Name: OrderHeaderPaymentScheduleID
        * * Display Name: Payment Schedule
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
        * * Description: The instalment.`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: The line of the same order that the instalment bills.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: How much of the line the instalment bills, tax and charges included. This is what is invoiced.`),
    Percent: z.number().nullable().describe(`
        * * Field Name: Percent
        * * Display Name: Percent
        * * SQL Data Type: decimal(9, 4)
        * * Description: The percent of the line the user entered, when the allocation was entered as a percent. Shown beside the amount and never used to bill.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    InvoiceText: z.string().nullable().describe(`
        * * Field Name: InvoiceText
        * * Display Name: Invoice Text
        * * SQL Data Type: nvarchar(500)
        * * Description: What the invoice prints for this allocated order line on this instalment, exactly as written, in place of the order line's invoice text or the product name and service period. Empty falls back to OrderLine.InvoiceText, then the product name. Cannot change once the instalment is invoiced.`),
    OrderHeaderPaymentSchedule: z.string().nullable().describe(`
        * * Field Name: OrderHeaderPaymentSchedule
        * * Display Name: Payment Schedule
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersInstalmentLineAllocationEntityType = z.infer<typeof mjBizAppsOrdersInstalmentLineAllocationSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Instalment Line Billings
 */
export const mjBizAppsOrdersInstalmentLineBillingSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderPaymentScheduleID: z.string().describe(`
        * * Field Name: OrderHeaderPaymentScheduleID
        * * Display Name: Order Header Payment Schedule ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
        * * Description: The invoiced instalment.`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: The line the instalment billed.`),
    Part: z.union([z.literal('Charge'), z.literal('Net'), z.literal('Unallocated')]).describe(`
        * * Field Name: Part
        * * Display Name: Part
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Charge
    *   * Net
    *   * Unallocated
        * * Description: Which amount of the line: Net (before tax and charges), Unallocated (tax and charges no charge allocation covers) or Charge (one allocated charge type, named by ChargeTypeID). An instalment has at most one row per line and part.`),
    ChargeTypeID: z.string().nullable().describe(`
        * * Field Name: ChargeTypeID
        * * Display Name: Charge Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Charge Types (vwChargeTypes.ID)
        * * Description: For a Charge part, the charge type billed. NULL for Net and Unallocated.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: What the instalment billed for this part, signed as the line is: negative on a line that reverses another.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderHeaderPaymentSchedule: z.string().nullable().describe(`
        * * Field Name: OrderHeaderPaymentSchedule
        * * Display Name: Order Header Payment Schedule
        * * SQL Data Type: nvarchar(40)`),
    ChargeType: z.string().nullable().describe(`
        * * Field Name: ChargeType
        * * Display Name: Charge Type
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersInstalmentLineBillingEntityType = z.infer<typeof mjBizAppsOrdersInstalmentLineBillingSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Adjustment Allocations
 */
export const mjBizAppsOrdersOrderAdjustmentAllocationSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderAdjustmentID: z.string().describe(`
        * * Field Name: OrderAdjustmentID
        * * Display Name: Order Adjustment
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Adjustments (vwOrderAdjustments.ID)`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(19, 4)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersOrderAdjustmentAllocationEntityType = z.infer<typeof mjBizAppsOrdersOrderAdjustmentAllocationSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Adjustments
 */
export const mjBizAppsOrdersOrderAdjustmentSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    OrderLineID: z.string().nullable().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: The line reduced. NULL means order-level, in which case OrderAdjustmentAllocation distributes it across lines.`),
    PromotionID: z.string().nullable().describe(`
        * * Field Name: PromotionID
        * * Display Name: Promotion
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotions (vwPromotions.ID)
        * * Description: The promotion redeemed. NULL means a manual discount, which then requires a Reason and a SalesAuthority.`),
    PromotionCodeID: z.string().nullable().describe(`
        * * Field Name: PromotionCodeID
        * * Display Name: Promotion Code
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotion Codes (vwPromotionCodes.ID)`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Adjustment Amount
        * * SQL Data Type: decimal(19, 4)
        * * Description: Always POSITIVE - it is a reduction, and the direction is carried by what the pipeline does with it rather than by the stored sign.`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0`),
    Reason: z.string().nullable().describe(`
        * * Field Name: Reason
        * * Display Name: Reason
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Why this discount was given. Required when no promotion is named.`),
    AppliedByUserID: z.string().nullable().describe(`
        * * Field Name: AppliedByUserID
        * * Display Name: Applied By
        * * SQL Data Type: uniqueidentifier`),
    AppliedAt: z.date().describe(`
        * * Field Name: AppliedAt
        * * Display Name: Applied At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()`),
    AuthorizedBySalesAuthorityID: z.string().nullable().describe(`
        * * Field Name: AuthorizedBySalesAuthorityID
        * * Display Name: Authorized By Sales Authority
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Sales Authorities (vwSalesAuthorities.ID)
        * * Description: Which SalesAuthority permitted a manual discount. Stamped so that lowering a rep's limit later does not retroactively make past discounts look unauthorized.`),
    ApprovedByUserID: z.string().nullable().describe(`
        * * Field Name: ApprovedByUserID
        * * Display Name: Approved By
        * * SQL Data Type: uniqueidentifier
        * * Description: Who approved a discount exceeding the applying user's authority. Over-limit discounts ESCALATE rather than being refused - a hard refusal is what pushes people to record the discount as something else.`),
    ApprovedAt: z.date().nullable().describe(`
        * * Field Name: ApprovedAt
        * * Display Name: Approved At
        * * SQL Data Type: datetimeoffset`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    Promotion: z.string().nullable().describe(`
        * * Field Name: Promotion
        * * Display Name: Promotion Name
        * * SQL Data Type: nvarchar(200)`),
    PromotionCode: z.string().nullable().describe(`
        * * Field Name: PromotionCode
        * * Display Name: Promotion Code
        * * SQL Data Type: nvarchar(60)`),
});

export type mjBizAppsOrdersOrderAdjustmentEntityType = z.infer<typeof mjBizAppsOrdersOrderAdjustmentSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Charge Allocations
 */
export const mjBizAppsOrdersOrderChargeAllocationSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderChargeID: z.string().describe(`
        * * Field Name: OrderChargeID
        * * Display Name: Order Charge
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Charges (vwOrderCharges.ID)`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(19, 4)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersOrderChargeAllocationEntityType = z.infer<typeof mjBizAppsOrdersOrderChargeAllocationSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Charges
 */
export const mjBizAppsOrdersOrderChargeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    ChargeTypeID: z.string().describe(`
        * * Field Name: ChargeTypeID
        * * Display Name: Charge Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Charge Types (vwChargeTypes.ID)`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(19, 4)`),
    BasisAmount: z.number().nullable().describe(`
        * * Field Name: BasisAmount
        * * Display Name: Basis Amount
        * * SQL Data Type: decimal(19, 4)
        * * Description: What the charge was computed on, kept so the arithmetic can be reproduced.`),
    Rate: z.number().nullable().describe(`
        * * Field Name: Rate
        * * Display Name: Rate
        * * SQL Data Type: decimal(9, 6)
        * * Description: The rate applied, for rate-driven charges such as tax.`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0`),
    TaxJurisdictionID: z.string().nullable().describe(`
        * * Field Name: TaxJurisdictionID
        * * Display Name: Tax Jurisdiction
        * * SQL Data Type: uniqueidentifier
        * * Description: For tax charges, the accounting TaxJurisdiction this layer came from. A soft reference across schemas.`),
    TaxRateID: z.string().nullable().describe(`
        * * Field Name: TaxRateID
        * * Display Name: Tax Rate
        * * SQL Data Type: uniqueidentifier
        * * Description: For tax charges, the accounting TaxRate that produced the number - provenance, so it can be defended years later.`),
    CalculationSource: z.string().describe(`
        * * Field Name: CalculationSource
        * * Display Name: Calculation Source
        * * SQL Data Type: nvarchar(50)
        * * Default Value: Internal
        * * Description: Internal, or the name of the external provider that returned this amount.`),
    IsOverridden: z.boolean().describe(`
        * * Field Name: IsOverridden
        * * Display Name: Is Overridden
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Whether a human replaced the computed amount. Requires a reason and preserves the computed value.`),
    ComputedAmount: z.number().nullable().describe(`
        * * Field Name: ComputedAmount
        * * Display Name: Computed Amount
        * * SQL Data Type: decimal(19, 4)
        * * Description: What the charge would have been before the override.`),
    OverrideReason: z.string().nullable().describe(`
        * * Field Name: OverrideReason
        * * Display Name: Override Reason
        * * SQL Data Type: nvarchar(MAX)`),
    OverriddenByUserID: z.string().nullable().describe(`
        * * Field Name: OverriddenByUserID
        * * Display Name: Overridden By
        * * SQL Data Type: uniqueidentifier`),
    OverriddenAt: z.date().nullable().describe(`
        * * Field Name: OverriddenAt
        * * Display Name: Overridden At
        * * SQL Data Type: datetimeoffset`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    ChargeType: z.string().nullable().describe(`
        * * Field Name: ChargeType
        * * Display Name: Charge Type Name
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersOrderChargeEntityType = z.infer<typeof mjBizAppsOrdersOrderChargeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Checkout Answers
 */
export const mjBizAppsOrdersOrderCheckoutAnswerSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
        * * Description: The order the checkout confirmed.`),
    QuestionKey: z.string().describe(`
        * * Field Name: QuestionKey
        * * Display Name: Question Key
        * * SQL Data Type: nvarchar(100)
        * * Description: The question's key in the widget's Configuration. Stable across label edits, so answers to the same question can be reported together.`),
    QuestionLabel: z.string().describe(`
        * * Field Name: QuestionLabel
        * * Display Name: Question Label
        * * SQL Data Type: nvarchar(500)
        * * Description: The question as the buyer saw it, copied at order time.`),
    Answer: z.string().describe(`
        * * Field Name: Answer
        * * Display Name: Answer
        * * SQL Data Type: nvarchar(1000)
        * * Description: The answer. For a select question, the value of the option the buyer chose; for a text question, the text entered.`),
    OtherText: z.string().nullable().describe(`
        * * Field Name: OtherText
        * * Display Name: Other Text
        * * SQL Data Type: nvarchar(1000)
        * * Description: The free-text answer the buyer gave after choosing the question's "Other" option. NULL for any other answer.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersOrderCheckoutAnswerEntityType = z.infer<typeof mjBizAppsOrdersOrderCheckoutAnswerSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Company Policies
 */
export const mjBizAppsOrdersOrderCompanyPolicySchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    AllowPromotionStacking: z.boolean().describe(`
        * * Field Name: AllowPromotionStacking
        * * Display Name: Allow Promotion Stacking
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Company-level flip permitting promotions to combine at all. A promotion must ALSO opt in via its own AllowsStacking.`),
    StackingMode: z.union([z.literal('Additive'), z.literal('Sequential')]).describe(`
        * * Field Name: StackingMode
        * * Display Name: Stacking Mode
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Sequential
    * * Value List Type: List
    * * Possible Values 
    *   * Additive
    *   * Sequential
        * * Description: Sequential (each promotion applies to the running total: ten percent then ten percent is nineteen) or Additive (percentages sum: twenty). Per company rather than per promotion, because the mode describes how a SET combines and two promotions disagreeing has no coherent answer. Sequential is the default because it discounts less, so a misconfiguration costs nothing.`),
    RefuseUnpricedLines: z.boolean().describe(`
        * * Field Name: RefuseUnpricedLines
        * * Display Name: Refuse Unpriced Lines
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: When nothing prices a line and no UnitPrice was supplied, refuse it rather than booking zero. A silently-zero price is an invoice for nothing that looks deliberate.`),
    DefaultPriceListID: z.string().nullable().describe(`
        * * Field Name: DefaultPriceListID
        * * Display Name: Default Price List ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Price Lists (vwPriceLists.ID)
        * * Description: Fallback list for customers with no assignment of their own.`),
    DefaultPaymentTermsTypeID: z.string().nullable().describe(`
        * * Field Name: DefaultPaymentTermsTypeID
        * * Display Name: Default Payment Terms
        * * SQL Data Type: uniqueidentifier`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PricingDriverClass: z.string().nullable().describe(`
        * * Field Name: PricingDriverClass
        * * Display Name: Pricing Driver Class
        * * SQL Data Type: nvarchar(255)
        * * Description: ClassFactory key of this company's house BasePriceResolver, or NULL. This is where every plugin registered before this column existed was keyed (Company:<id>), so it is the level that makes those visible to metadata.`),
    RenewalIncreasePercent: z.number().nullable().describe(`
        * * Field Name: RenewalIncreasePercent
        * * Display Name: Renewal Increase Percent
        * * SQL Data Type: decimal(7, 4)
        * * Description: Percent added to a subscription's price when it renews, for every product this company sells. The last step of the inheritance walk: a subscription, its product or its product category overrides it. NULL means no increase. The increase applies from the first day of the renewal term, so every invoice in that term carries the same price.`),
    DefaultRetainPaymentScheduleOnRenewal: z.boolean().describe(`
        * * Field Name: DefaultRetainPaymentScheduleOnRenewal
        * * Display Name: Default Retain Payment Schedule On Renewal
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Default value applied to Subscription.RetainPaymentScheduleOnRenewal for new subscriptions created under this company.`),
    DefaultPriceList: z.string().nullable().describe(`
        * * Field Name: DefaultPriceList
        * * Display Name: Default Price List
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersOrderCompanyPolicyEntityType = z.infer<typeof mjBizAppsOrdersOrderCompanyPolicySchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Concessions
 */
export const mjBizAppsOrdersOrderConcessionSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
        * * Description: The order the concession is granted on. For a term extension, the order whose line bought the term.`),
    OrderLineID: z.string().nullable().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: The line a Price, Scope or Seats concession applies to.`),
    SubscriptionTermID: z.string().nullable().describe(`
        * * Field Name: SubscriptionTermID
        * * Display Name: Subscription Term ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Terms (vwSubscriptionTerms.ID)
        * * Description: The subscription term a Duration concession extends.`),
    DeliveryForm: z.union([z.literal('Duration'), z.literal('Price'), z.literal('Scope'), z.literal('Seats'), z.literal('Shift'), z.literal('Shorten'), z.literal('Terms'), z.literal('Timing')]).describe(`
        * * Field Name: DeliveryForm
        * * Display Name: Delivery Form
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Duration
    *   * Price
    *   * Scope
    *   * Seats
    *   * Shift
    *   * Shorten
    *   * Terms
    *   * Timing
        * * Description: How the value was given: Price (a lower price than the price engine's, or a booked term's amount lowered when NewAmount is set), Duration (a term extended at no charge), Scope (a product added at no charge), Seats (quantity added at no charge), Terms (a confirmed order's payment terms changed), Shift (a booked term's start and end moved by the same number of days), Shorten (a booked term started later or ended earlier), Timing (a new sale's payment timing departs from due on receipt at confirm: a delayed service start, an instalment due after the service starts, or payment terms other than due on receipt).`),
    ReasonCategory: z.union([z.literal('Dispute'), z.literal('Other'), z.literal('Referral'), z.literal('Retention')]).describe(`
        * * Field Name: ReasonCategory
        * * Display Name: Reason Category
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Dispute
    *   * Other
    *   * Referral
    *   * Retention
        * * Description: Why it was granted: Retention, Referral, Dispute (a reduction agreed on a disputed charge) or Other. Each has different economics and is reported separately.`),
    Reason: z.string().describe(`
        * * Field Name: Reason
        * * Display Name: Reason
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The requester's explanation of the concession.`),
    AddedDays: z.number().nullable().describe(`
        * * Field Name: AddedDays
        * * Display Name: Added Days
        * * SQL Data Type: int
        * * Description: Days added to the term at no charge. Required for Duration.`),
    AddedQuantity: z.number().nullable().describe(`
        * * Field Name: AddedQuantity
        * * Display Name: Added Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Quantity added to the line at no charge. Required for Seats.`),
    ComputedValue: z.number().describe(`
        * * Field Name: ComputedValue
        * * Display Name: Computed Value
        * * SQL Data Type: decimal(18, 2)
        * * Description: What the concession is worth, in currency, at the arrangement's own rate. Computed on save from the line or term; never authored.`),
    OrderNetTotal: z.number().nullable().describe(`
        * * Field Name: OrderNetTotal
        * * Display Name: Order Net Total
        * * SQL Data Type: decimal(18, 2)
        * * Description: The order's net total when the concession was recorded, measured again when it is decided: its lines after discounts, before tax and charges, with reversal lines left out. Computed on save; never authored.`),
    CumulativeShare: z.number().nullable().describe(`
        * * Field Name: CumulativeShare
        * * Display Name: Cumulative Share
        * * SQL Data Type: decimal(9, 4)
        * * Description: Every concession on the order that is not Rejected, this one included, as a fraction of OrderNetTotal: measured when it was recorded and again when it is decided. This is what SalesAuthority.MaxConcessionPctOfContract is checked against, and on a decided concession it is the share its approver decided at. NULL when OrderNetTotal is zero. Computed on save; never authored.`),
    Status: z.union([z.literal('Approved'), z.literal('Pending'), z.literal('Rejected'), z.literal('Withdrawn')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Pending
    * * Value List Type: List
    * * Possible Values 
    *   * Approved
    *   * Pending
    *   * Rejected
    *   * Withdrawn
        * * Description: Pending | Approved | Rejected | Withdrawn. Set to Approved on save when the requester's SalesAuthority covers the concession; otherwise decided by a holder of the ConcessionLimit rule's role. Withdrawn: taken back by its requester (or a user who may update concessions) while Pending, or while Approved on an order not yet confirmed and not tied to a booked term; it stays on the order as a record and counts toward nothing.`),
    RequestedByUserID: z.string().describe(`
        * * Field Name: RequestedByUserID
        * * Display Name: Requested By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: The user who recorded the concession. Their SalesAuthority is what it is checked against.`),
    AuthorizedBySalesAuthorityID: z.string().nullable().describe(`
        * * Field Name: AuthorizedBySalesAuthorityID
        * * Display Name: Authorized By Sales Authority ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Sales Authorities (vwSalesAuthorities.ID)
        * * Description: The SalesAuthority that covered the concession when it was approved without escalation. Stamped so a later change to the limit does not change how past concessions read.`),
    SalesRuleID: z.string().nullable().describe(`
        * * Field Name: SalesRuleID
        * * Display Name: Sales Rule ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Sales Rules (vwSalesRules.ID)
        * * Description: The ConcessionLimit rule whose role must decide this concession. Set when it exceeded the requester's authority.`),
    DecidedByUserID: z.string().nullable().describe(`
        * * Field Name: DecidedByUserID
        * * Display Name: Decided By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: Who approved or rejected it. For a concession within the requester's authority, the requester.`),
    DecidedAt: z.date().nullable().describe(`
        * * Field Name: DecidedAt
        * * Display Name: Decided At
        * * SQL Data Type: datetimeoffset
        * * Description: When it was approved or rejected.`),
    DecisionNotes: z.string().nullable().describe(`
        * * Field Name: DecisionNotes
        * * Display Name: Decision Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The approver's note on the decision.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PriorPaymentTermsTypeID: z.string().nullable().describe(`
        * * Field Name: PriorPaymentTermsTypeID
        * * Display Name: Prior Payment Terms Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)
        * * Description: For a Terms concession, the order's payment terms before the change. NULL when the order had none and was due on receipt.`),
    NewPaymentTermsTypeID: z.string().nullable().describe(`
        * * Field Name: NewPaymentTermsTypeID
        * * Display Name: New Payment Terms Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)
        * * Description: For a Terms concession, the payment terms the order moves to when it is approved.`),
    SignedAmendmentReference: z.string().nullable().describe(`
        * * Field Name: SignedAmendmentReference
        * * Display Name: Signed Amendment Reference
        * * SQL Data Type: nvarchar(500)
        * * Description: Where the signed contract amendment for this concession is kept: a document number or a link. Set once the customer has signed; may be set or corrected after the concession is decided. NULL while no signed amendment is on file.`),
    ReferralProgramID: z.string().nullable().describe(`
        * * Field Name: ReferralProgramID
        * * Display Name: Referral Program ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Referral Programs (vwReferralPrograms.ID)
        * * Description: For a Duration concession granted under a referral program, the program. Set by the requester when recording it; the program approves the concession when it is in program (see ReferralProgram.DaysPerReferral).`),
    PriorStartDate: z.date().nullable().describe(`
        * * Field Name: PriorStartDate
        * * Display Name: Prior Start Date
        * * SQL Data Type: date
        * * Description: For a Shift or Shorten concession, the term's start date before the change.`),
    PriorEndDate: z.date().nullable().describe(`
        * * Field Name: PriorEndDate
        * * Display Name: Prior End Date
        * * SQL Data Type: date
        * * Description: For a Shift or Shorten concession, the term's end date before the change.`),
    NewStartDate: z.date().nullable().describe(`
        * * Field Name: NewStartDate
        * * Display Name: New Start Date
        * * SQL Data Type: date
        * * Description: For a Shift or Shorten concession, the term's start date once it is approved and applied.`),
    NewEndDate: z.date().nullable().describe(`
        * * Field Name: NewEndDate
        * * Display Name: New End Date
        * * SQL Data Type: date
        * * Description: For a Shift or Shorten concession, the term's end date once it is approved and applied.`),
    NewAmount: z.number().nullable().describe(`
        * * Field Name: NewAmount
        * * Display Name: New Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: For an amount change, the term's new amount: net of discount, before tax, and lower than its amount when recorded. NULL for every other concession.`),
    AppliesToPaymentScheduleID: z.string().nullable().describe(`
        * * Field Name: AppliesToPaymentScheduleID
        * * Display Name: Applies To Payment Schedule
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
        * * Description: For an amount change about one invoice, the invoiced instalment it is about. NULL spreads the reduction over the instalments not yet invoiced.`),
    ScheduleReduction: z.number().nullable().describe(`
        * * Field Name: ScheduleReduction
        * * Display Name: Schedule Reduction
        * * SQL Data Type: decimal(18, 2)
        * * Description: For an approved amount change, the reduction and its tax taken off the order's instalments not yet invoiced. The order's balance and its schedule check subtract it from the booked lines. Set by the server when the change is applied.`),
    CreditMemoAmount: z.number().nullable().describe(`
        * * Field Name: CreditMemoAmount
        * * Display Name: Credit Memo Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: For an approved amount change, the reduction and its tax credited on a credit memo: the part the instalments not yet invoiced could not absorb. The order's balance subtracts it. Set by the server when the change is approved.`),
    CreditMemoNumber: z.string().nullable().describe(`
        * * Field Name: CreditMemoNumber
        * * Display Name: Credit Memo Number
        * * SQL Data Type: nvarchar(50)
        * * Description: The credit memo's document number: the order number, then CM and the memo's sequence on that order. Set with CreditMemoAmount and never reused.`),
    RefundRequested: z.boolean().describe(`
        * * Field Name: RefundRequested
        * * Display Name: Refund Requested
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: For an amount change about a paid invoice: the customer asked for the credit back rather than off the next instalment. The approval records the credit; finance refunds it from the order's payments.`),
    WithdrawnByUserID: z.string().nullable().describe(`
        * * Field Name: WithdrawnByUserID
        * * Display Name: Withdrawn By User
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: The user who withdrew the concession. Set only when Status is Withdrawn.`),
    WithdrawnAt: z.date().nullable().describe(`
        * * Field Name: WithdrawnAt
        * * Display Name: Withdrawn At
        * * SQL Data Type: datetimeoffset
        * * Description: When the concession was withdrawn. Set only when Status is Withdrawn.`),
    TimingFacts: z.string().nullable().describe(`
        * * Field Name: TimingFacts
        * * Display Name: Timing Facts
        * * SQL Data Type: nvarchar(2000)
        * * Description: For a Timing concession, the order's payment timing when the concession was recorded: the service start of each line that is not a renewal, the payment terms, and each live instalment's due date and amount. An approved Timing concession covers the order at confirm only while the order still has exactly these facts. NULL on every other form.`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    RequestedByUser: z.string().nullable().describe(`
        * * Field Name: RequestedByUser
        * * Display Name: Requested By User
        * * SQL Data Type: nvarchar(100)`),
    SalesRule: z.string().nullable().describe(`
        * * Field Name: SalesRule
        * * Display Name: Sales Rule
        * * SQL Data Type: nvarchar(200)`),
    DecidedByUser: z.string().nullable().describe(`
        * * Field Name: DecidedByUser
        * * Display Name: Decided By User
        * * SQL Data Type: nvarchar(100)`),
    PriorPaymentTermsType: z.string().nullable().describe(`
        * * Field Name: PriorPaymentTermsType
        * * Display Name: Prior Payment Terms Type
        * * SQL Data Type: nvarchar(200)`),
    NewPaymentTermsType: z.string().nullable().describe(`
        * * Field Name: NewPaymentTermsType
        * * Display Name: New Payment Terms Type
        * * SQL Data Type: nvarchar(200)`),
    ReferralProgram: z.string().nullable().describe(`
        * * Field Name: ReferralProgram
        * * Display Name: Referral Program
        * * SQL Data Type: nvarchar(200)`),
    AppliesToPaymentSchedule: z.string().nullable().describe(`
        * * Field Name: AppliesToPaymentSchedule
        * * Display Name: Applies To Payment Schedule
        * * SQL Data Type: nvarchar(40)`),
    WithdrawnByUser: z.string().nullable().describe(`
        * * Field Name: WithdrawnByUser
        * * Display Name: Withdrawn By User Name
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersOrderConcessionEntityType = z.infer<typeof mjBizAppsOrdersOrderConcessionSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Header Payment Schedules
 */
export const mjBizAppsOrdersOrderHeaderPaymentScheduleSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: The selling company this instalment bills for. Stamped server-side from the order's lines (D86), never authored; a multi-company order carries one schedule per company.`),
    InstallmentNumber: z.number().describe(`
        * * Field Name: InstallmentNumber
        * * Display Name: Installment Number
        * * SQL Data Type: int
        * * Description: 1-based position within the order and company. Unique per (order, company). Part of the frozen document number, so it must not be renumbered after invoicing.`),
    DueDate: z.date().describe(`
        * * Field Name: DueDate
        * * Display Name: Due Date
        * * SQL Data Type: date
        * * Description: When this instalment is due. Re-datable while Scheduled; frozen once Invoiced. The earliest unpaid row's DueDate is the order's NextDueDate, which ageing reads.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: The instalment amount. Per (order, company) the non-Canceled rows must sum to that company's LineTotalGross once the order is Confirmed; enforced at confirm and again at invoicing.`),
    Status: z.union([z.literal('Canceled'), z.literal('Invoiced'), z.literal('Paid'), z.literal('Scheduled'), z.literal('WrittenOff')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Scheduled
    * * Value List Type: List
    * * Possible Values 
    *   * Canceled
    *   * Invoiced
    *   * Paid
    *   * Scheduled
    *   * WrittenOff
        * * Description: Scheduled | Invoiced | Paid | Canceled | WrittenOff. Scheduled -> Invoiced is Orders.IssueInstalmentInvoice; Invoiced <-> Paid follows the rollup; WrittenOff and Canceled are explicit and never overwritten.`),
    DocumentNumber: z.string().nullable().describe(`
        * * Field Name: DocumentNumber
        * * Display Name: Document Number
        * * SQL Data Type: nvarchar(40)
        * * Description: The invoice number the customer holds, frozen by Orders.IssueInstalmentInvoice and never recomputed (D87). NULL while Scheduled. Format: ORD-1234-2, or ORD-1234-B2 on a company-split order.`),
    InvoicedAt: z.date().nullable().describe(`
        * * Field Name: InvoicedAt
        * * Display Name: Invoiced At
        * * SQL Data Type: datetimeoffset
        * * Description: When the instalment was invoiced. NULL while Scheduled. Set once, never cleared.`),
    InvoicedByUserID: z.string().nullable().describe(`
        * * Field Name: InvoicedByUserID
        * * Display Name: Invoiced By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: Who issued the instalment invoice.`),
    JournalEntryID: z.string().nullable().describe(`
        * * Field Name: JournalEntryID
        * * Display Name: Journal Entry ID
        * * SQL Data Type: uniqueidentifier
        * * Description: The AR reclass journal entry (Unbilled Receivable -> Accounts Receivable) booked when the instalment was invoiced. Soft reference into accounting. NULL until the reclass entry ships (AIDP-25).`),
    ExternalSystem: z.string().nullable().describe(`
        * * Field Name: ExternalSystem
        * * Display Name: External System
        * * SQL Data Type: nvarchar(40)
        * * Description: The outbound system that holds the invoice (e.g. BillCom). Written by the delivery integration, not by Orders.`),
    ExternalInvoiceRef: z.string().nullable().describe(`
        * * Field Name: ExternalInvoiceRef
        * * Display Name: External Invoice Ref
        * * SQL Data Type: nvarchar(100)
        * * Description: The external system's own invoice id, so "what is this invoice's Bill.com id" is answerable from the database.`),
    SentAt: z.date().nullable().describe(`
        * * Field Name: SentAt
        * * Display Name: Sent At
        * * SQL Data Type: datetimeoffset
        * * Description: When the invoice was delivered to the customer. NULL means unsent — the audit fact behind reversing an unsent invoice.`),
    AmountPaid: z.number().describe(`
        * * Field Name: AmountPaid
        * * Display Name: Amount Paid
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: Trigger-maintained: payments named to this row plus the oldest-due-first share of payments applied to the order as a whole. Never authored.`),
    Balance: z.number().nullable().describe(`
        * * Field Name: Balance
        * * Display Name: Balance
        * * SQL Data Type: decimal(18, 2)
        * * Description: Trigger-maintained: Amount - AmountCredited - AmountPaid, computed in the same statement as AmountPaid. Never authored.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(500)
        * * Description: What this instalment is for (e.g. "Year 2 of 3"), shown on the order and the billing worklist. An internal note: the invoice does not print it. InvoiceText is what the invoice prints.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Free text. Editable at any status.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    AmountCredited: z.number().describe(`
        * * Field Name: AmountCredited
        * * Display Name: Amount Credited
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: What credit memos have credited on this instalment's invoice. Balance is Amount less AmountCredited less AmountPaid.`),
    InvoiceText: z.string().nullable().describe(`
        * * Field Name: InvoiceText
        * * Display Name: Invoice Text
        * * SQL Data Type: nvarchar(500)
        * * Description: What the invoice for this instalment prints in place of the standard "Installment 2 of 4" wording, exactly as written: the label in the totals of our document and the whole text of the line sent to the external invoicing rail when unallocated, or the invoice-level memo when itemized by line allocations. Empty means the standard wording. Not used when the order has a single instalment, which is invoiced line by line. Cannot change once the instalment is invoiced.`),
    ExpectedPaymentDate: z.date().nullable().describe(`
        * * Field Name: ExpectedPaymentDate
        * * Display Name: Expected Payment Date
        * * SQL Data Type: date
        * * Description: Expected cash receipt date recorded for this installment from a customer remittance notice or scheduled payment. Used by cash forecasting without altering DueDate. Cleared automatically when the installment balance reaches zero.`),
    ExpectedPaymentSource: z.union([z.literal('Other'), z.literal('Remittance'), z.literal('ScheduledPayment')]).nullable().describe(`
        * * Field Name: ExpectedPaymentSource
        * * Display Name: Expected Payment Source
        * * SQL Data Type: nvarchar(30)
    * * Value List Type: List
    * * Possible Values 
    *   * Other
    *   * Remittance
    *   * ScheduledPayment
        * * Description: Source of ExpectedPaymentDate for this installment: Remittance, ScheduledPayment, or Other.`),
    ExpectedPaymentNote: z.string().nullable().describe(`
        * * Field Name: ExpectedPaymentNote
        * * Display Name: Expected Payment Note
        * * SQL Data Type: nvarchar(500)
        * * Description: Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
    InvoicedByUser: z.string().nullable().describe(`
        * * Field Name: InvoicedByUser
        * * Display Name: Invoiced By User
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersOrderHeaderPaymentScheduleEntityType = z.infer<typeof mjBizAppsOrdersOrderHeaderPaymentScheduleSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Headers
 */
export const mjBizAppsOrdersOrderHeaderSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderNumber: z.string().describe(`
        * * Field Name: OrderNumber
        * * Display Name: Order Number
        * * SQL Data Type: nvarchar(40)
        * * Description: Human-readable order identifier. Unique.`),
    OrderType: z.union([z.literal('AccountCredit'), z.literal('Amendment'), z.literal('Cancellation'), z.literal('Return'), z.literal('Sale')]).describe(`
        * * Field Name: OrderType
        * * Display Name: Order Type
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Sale
    * * Value List Type: List
    * * Possible Values 
    *   * AccountCredit
    *   * Amendment
    *   * Cancellation
    *   * Return
    *   * Sale
        * * Description: Sale | Return | Cancellation | Amendment | AccountCredit. Non-Sale types are the correction/reversal document family (BO-D9/D15). AccountCredit is a DELIBERATELY ISSUED credit document; an ordinary Sale order can also carry a credit balance simply by being over-paid, and both are spendable through the Account Credit payment type (D68).`),
    OrderDate: z.date().describe(`
        * * Field Name: OrderDate
        * * Display Name: Order Date
        * * SQL Data Type: date
        * * Description: Effective date of the order; used as the journal entry EffectiveDate and the as-of date for GL-account link resolution.`),
    Status: z.union([z.literal('Confirmed'), z.literal('Draft'), z.literal('Quoted'), z.literal('Voided')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Draft
    * * Value List Type: List
    * * Possible Values 
    *   * Confirmed
    *   * Draft
    *   * Quoted
    *   * Voided
        * * Description: Draft | Quoted | Confirmed | Posted | Fulfilled | Voided. Voided is reachable only from Draft/Quoted; the JE fires once on the first Confirmed.`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: The ORIGINATING/owning company (D6): document, visibility, and sales-attribution anchor (pairs with SalesRepUserID). NEVER used for GL resolution — revenue company is per line via the product's company. FK to __mj.Company.`),
    BillToPersonID: z.string().nullable().describe(`
        * * Field Name: BillToPersonID
        * * Display Name: Bill To Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    BillToOrganizationID: z.string().nullable().describe(`
        * * Field Name: BillToOrganizationID
        * * Display Name: Bill To Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: FK to __mj_BizAppsCommon.Organization — the paying organization (D65). Nullable; a personal order names only a person.`),
    SalesRepUserID: z.string().nullable().describe(`
        * * Field Name: SalesRepUserID
        * * Display Name: Sales Rep
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)`),
    BillToAddressID: z.string().nullable().describe(`
        * * Field Name: BillToAddressID
        * * Display Name: Billing Address
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
        * * Description: FK to __mj_BizAppsCommon.Address — the billing address for this order/invoice. Nullable.`),
    ShipToAddressID: z.string().nullable().describe(`
        * * Field Name: ShipToAddressID
        * * Display Name: Shipping Address
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
        * * Description: FK to __mj_BizAppsCommon.Address — the shipping/service address; drives tax jurisdiction when tax lands. Nullable.`),
    ShipToOrganizationID: z.string().nullable().describe(`
        * * Field Name: ShipToOrganizationID
        * * Display Name: Ship To Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)`),
    ShipToPersonID: z.string().nullable().describe(`
        * * Field Name: ShipToPersonID
        * * Display Name: Ship To Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    PaymentTermsTypeID: z.string().nullable().describe(`
        * * Field Name: PaymentTermsTypeID
        * * Display Name: Payment Terms
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)`),
    TotalGross: z.number().nullable().describe(`
        * * Field Name: TotalGross
        * * Display Name: Total Gross
        * * SQL Data Type: decimal(18, 2)
        * * Description: Engine-materialized order total = SUM(OrderLine.LineTotalGross). Never user-entered; frozen after Confirm.`),
    AmountPaid: z.number().describe(`
        * * Field Name: AmountPaid
        * * Display Name: Amount Paid
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: Engine-materialized total cash applied to this order = SUM(posted PaymentLine.Amount). Never user-entered.`),
    Balance: z.number().nullable().describe(`
        * * Field Name: Balance
        * * Display Name: Balance
        * * SQL Data Type: decimal(18, 2)
        * * Description: Engine-materialized open balance = TotalGross - AmountPaid. Negative means a credit memo owed to the customer.`),
    DueDate: z.date().nullable().describe(`
        * * Field Name: DueDate
        * * Display Name: Due Date
        * * SQL Data Type: date
        * * Description: Payment due date, derived at Confirm/Post from PaymentTermsType.NetDays (posting date + net days) when not manually supplied. Editable override.`),
    ExternalDocumentNumber: z.string().nullable().describe(`
        * * Field Name: ExternalDocumentNumber
        * * Display Name: External Document Number
        * * SQL Data Type: nvarchar(80)
        * * Description: External document/invoice number for downstream systems (e.g. bill.com sync, UPD-1). Free-form; may equal OrderNumber. Not unique pending the dual-numbering decision.`),
    InitialPaymentTypeID: z.string().nullable().describe(`
        * * Field Name: InitialPaymentTypeID
        * * Display Name: Initial Payment Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Types (vwPaymentTypes.ID)`),
    InitialPaymentAmount: z.number().describe(`
        * * Field Name: InitialPaymentAmount
        * * Display Name: Initial Payment Amount
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0`),
    InitialPaymentDetailID: z.string().nullable().describe(`
        * * Field Name: InitialPaymentDetailID
        * * Display Name: Initial Payment Detail
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Details (vwPaymentDetails.ID)`),
    PostedAt: z.date().nullable().describe(`
        * * Field Name: PostedAt
        * * Display Name: Posted At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp of the transition to Posted — the issue/tax-point date of the invoice.`),
    PostedByUserID: z.string().nullable().describe(`
        * * Field Name: PostedByUserID
        * * Display Name: Posted By
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)`),
    ReversesOrderHeaderID: z.string().nullable().describe(`
        * * Field Name: ReversesOrderHeaderID
        * * Display Name: Reverses Order
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    ReversalReason: z.string().nullable().describe(`
        * * Field Name: ReversalReason
        * * Display Name: Reversal Reason
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Reason this order reverses another (required by validation when ReversesOrderHeaderID is set).`),
    RequestedDeliveryDate: z.date().nullable().describe(`
        * * Field Name: RequestedDeliveryDate
        * * Display Name: Requested Delivery Date
        * * SQL Data Type: date
        * * Description: Customer-requested delivery/service date. Informational.`),
    ApprovalTaskID: z.string().nullable().describe(`
        * * Field Name: ApprovalTaskID
        * * Display Name: Approval Task
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Tasks: Tasks (vwTasks.ID)
        * * Description: The order's most recent open approval task in the tasks app, raised for a Pending concession. A convenience pointer: Task Links carry the authoritative link between a task and the record it decides.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Optional free-text description / memo for the order.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Internal notes on the order (Description is the customer-facing memo).`),
    ConfirmedAt: z.date().nullable().describe(`
        * * Field Name: ConfirmedAt
        * * Display Name: Confirmed At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp of the first transition to Confirmed.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Origin: z.string().describe(`
        * * Field Name: Origin
        * * Display Name: Origin
        * * SQL Data Type: nvarchar(50)
        * * Default Value: Direct`),
    SourceCheckoutWidgetID: z.string().nullable().describe(`
        * * Field Name: SourceCheckoutWidgetID
        * * Display Name: Source Checkout Widget ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Widgets (vwCheckoutWidgets.ID)`),
    FulfillmentStatus: z.union([z.literal('Fulfilled'), z.literal('NotApplicable'), z.literal('PartiallyFulfilled'), z.literal('Pending'), z.literal('Returned')]).describe(`
        * * Field Name: FulfillmentStatus
        * * Display Name: Fulfillment Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Pending
    * * Value List Type: List
    * * Possible Values 
    *   * Fulfilled
    *   * NotApplicable
    *   * PartiallyFulfilled
    *   * Pending
    *   * Returned
        * * Description: Operational fulfillment progress rolled up across order lines: Pending, PartiallyFulfilled, Fulfilled, NotApplicable (no physical goods), or Returned.`),
    BillToAddressSnapshot: z.string().nullable().describe(`
        * * Field Name: BillToAddressSnapshot
        * * Display Name: Bill To Address Snapshot
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The bill-to address as it was when the order was first confirmed: JSON with AddressID, Line1, Line2, Line3, City, StateProvince, PostalCode and Country. NULL until the order is confirmed. Written once and never changed (trg_OrderHeader_AddressFrozenAfterConfirm, 51015). Reporting and invoicing read this on a confirmed order instead of the live Address row.`),
    ShipToAddressSnapshot: z.string().nullable().describe(`
        * * Field Name: ShipToAddressSnapshot
        * * Display Name: Ship To Address Snapshot
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The ship-to address as it was when the order was first confirmed: JSON with AddressID, Line1, Line2, Line3, City, StateProvince, PostalCode and Country. NULL until the order is confirmed. Written once and never changed (trg_OrderHeader_AddressFrozenAfterConfirm, 51015). Reporting and invoicing read this on a confirmed order instead of the live Address row.`),
    ConfirmedByUserID: z.string().nullable().describe(`
        * * Field Name: ConfirmedByUserID
        * * Display Name: Confirmed By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: The user whose save first confirmed (booked) this order, stamped from that save's context user in the same write as ConfirmedAt. A booking made by an unattended process, such as a renewal job, records the user that process runs as. NULL until the order is confirmed, and NULL on orders confirmed before this column existed, whose confirmer is not known. Never changes once ConfirmedAt is set (trg_OrderHeader_ConfirmedByFrozenAfterBooking, 51017).`),
    IPCountry: z.string().nullable().describe(`
        * * Field Name: IPCountry
        * * Display Name: IP Country
        * * SQL Data Type: char(2)
        * * Description: ISO 3166-1 alpha-2 country of the buyer's IP address at self-serve checkout, read from the country header the proxy or CDN in front of the server sets. VAT location evidence alongside the billing address. The IP address itself is never stored. NULL when the order did not come through self-serve checkout, when no country header is configured, or when the country could not be resolved.`),
    CardIssuingCountry: z.string().nullable().describe(`
        * * Field Name: CardIssuingCountry
        * * Display Name: Card Issuing Country
        * * SQL Data Type: char(2)
        * * Description: ISO 3166-1 alpha-2 country of the issuer of the card that paid at self-serve checkout, as the payment gateway reports it. VAT location evidence alongside the billing address. NULL when the order was not paid by card through self-serve checkout, or when the gateway did not report a country.`),
    InitialPaymentReceivedDate: z.date().nullable().describe(`
        * * Field Name: InitialPaymentReceivedDate
        * * Display Name: Initial Payment Received Date
        * * SQL Data Type: date
        * * Description: The day the initial payment's money arrived, when it differs from the order's date (for example a wire received before the order was entered). The payment created at confirm is dated from this day, and from OrderDate when it is NULL. Read only at confirm; changing it afterwards does not move the payment, whose date finance corrects on the payment itself.`),
    ExpectedPaymentDate: z.date().nullable().describe(`
        * * Field Name: ExpectedPaymentDate
        * * Display Name: Expected Payment Date
        * * SQL Data Type: date
        * * Description: Expected cash receipt date recorded from a customer remittance notice or scheduled payment. Used by cash forecasting in place of standard days-to-pay without altering the invoice due date. Cleared automatically when the order balance reaches zero.`),
    ExpectedPaymentSource: z.union([z.literal('Other'), z.literal('Remittance'), z.literal('ScheduledPayment')]).nullable().describe(`
        * * Field Name: ExpectedPaymentSource
        * * Display Name: Expected Payment Source
        * * SQL Data Type: nvarchar(30)
    * * Value List Type: List
    * * Possible Values 
    *   * Other
    *   * Remittance
    *   * ScheduledPayment
        * * Description: Source of ExpectedPaymentDate: Remittance, ScheduledPayment, or Other.`),
    ExpectedPaymentNote: z.string().nullable().describe(`
        * * Field Name: ExpectedPaymentNote
        * * Display Name: Expected Payment Note
        * * SQL Data Type: nvarchar(500)
        * * Description: Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.`),
    IsFreeOrder: z.boolean().describe(`
        * * Field Name: IsFreeOrder
        * * Display Name: Free Order
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when this order is a free / complimentary order (for example, a CEO welcome box or standing giveaway). Every line keeps its catalog unit price for giveaway value reporting while the billed total, tax, discount, and AR are 0 with no concession approval.`),
    FreeOrderReason: z.string().nullable().describe(`
        * * Field Name: FreeOrderReason
        * * Display Name: Free Order Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Required explanation when IsFreeOrder is true (for example, CEO welcome box or partner giveaway). Recorded for audit and giveaway value reporting.`),
    GiftMessage: z.string().nullable().describe(`
        * * Field Name: GiftMessage
        * * Display Name: Gift Message
        * * SQL Data Type: nvarchar(1000)
        * * Description: Optional order-level default gift message printed on the packing slip or gift card unless overridden on an individual OrderLine.`),
    GiftCardSignature: z.string().nullable().describe(`
        * * Field Name: GiftCardSignature
        * * Display Name: Gift Card Signature
        * * SQL Data Type: nvarchar(250)
        * * Description: Optional order-level default gift card signature (for example, sender name or team) printed on the packing slip or gift card unless overridden on an individual OrderLine.`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company Name
        * * SQL Data Type: nvarchar(50)`),
    BillToPerson: z.string().nullable().describe(`
        * * Field Name: BillToPerson
        * * Display Name: Bill To Person Name
        * * SQL Data Type: nvarchar(250)`),
    BillToOrganization: z.string().nullable().describe(`
        * * Field Name: BillToOrganization
        * * Display Name: Bill To Organization Name
        * * SQL Data Type: nvarchar(255)`),
    SalesRepUser: z.string().nullable().describe(`
        * * Field Name: SalesRepUser
        * * Display Name: Sales Rep Name
        * * SQL Data Type: nvarchar(100)`),
    BillToAddress: z.string().nullable().describe(`
        * * Field Name: BillToAddress
        * * Display Name: Billing Address Details
        * * SQL Data Type: nvarchar(400)`),
    ShipToAddress: z.string().nullable().describe(`
        * * Field Name: ShipToAddress
        * * Display Name: Shipping Address Details
        * * SQL Data Type: nvarchar(400)`),
    ShipToOrganization: z.string().nullable().describe(`
        * * Field Name: ShipToOrganization
        * * Display Name: Ship To Organization Name
        * * SQL Data Type: nvarchar(255)`),
    ShipToPerson: z.string().nullable().describe(`
        * * Field Name: ShipToPerson
        * * Display Name: Ship To Person Name
        * * SQL Data Type: nvarchar(250)`),
    PaymentTermsType: z.string().nullable().describe(`
        * * Field Name: PaymentTermsType
        * * Display Name: Payment Terms Name
        * * SQL Data Type: nvarchar(200)`),
    InitialPaymentType: z.string().nullable().describe(`
        * * Field Name: InitialPaymentType
        * * Display Name: Initial Payment Type Name
        * * SQL Data Type: nvarchar(200)`),
    InitialPaymentDetail: z.string().nullable().describe(`
        * * Field Name: InitialPaymentDetail
        * * Display Name: Initial Payment Detail Info
        * * SQL Data Type: char(4)`),
    PostedByUser: z.string().nullable().describe(`
        * * Field Name: PostedByUser
        * * Display Name: Posted By User Name
        * * SQL Data Type: nvarchar(100)`),
    ReversesOrderHeader: z.string().nullable().describe(`
        * * Field Name: ReversesOrderHeader
        * * Display Name: Reverses Order Name
        * * SQL Data Type: nvarchar(40)`),
    SourceCheckoutWidget: z.string().nullable().describe(`
        * * Field Name: SourceCheckoutWidget
        * * Display Name: Source Checkout Widget
        * * SQL Data Type: nvarchar(100)`),
    ConfirmedByUser: z.string().nullable().describe(`
        * * Field Name: ConfirmedByUser
        * * Display Name: Confirmed By User
        * * SQL Data Type: nvarchar(100)`),
    __mj_Latitude_BillToAddressID: z.number().nullable().describe(`
        * * Field Name: __mj_Latitude_BillToAddressID
        * * Display Name: Billing Address Latitude
        * * SQL Data Type: decimal(9, 6)`),
    __mj_Longitude_BillToAddressID: z.number().nullable().describe(`
        * * Field Name: __mj_Longitude_BillToAddressID
        * * Display Name: Billing Address Longitude
        * * SQL Data Type: decimal(9, 6)`),
    __mj_Latitude_ShipToAddressID: z.number().nullable().describe(`
        * * Field Name: __mj_Latitude_ShipToAddressID
        * * Display Name: Shipping Address Latitude
        * * SQL Data Type: decimal(9, 6)`),
    __mj_Longitude_ShipToAddressID: z.number().nullable().describe(`
        * * Field Name: __mj_Longitude_ShipToAddressID
        * * Display Name: Shipping Address Longitude
        * * SQL Data Type: decimal(9, 6)`),
    NextDueDate: z.date().nullable().describe(`
        * * Field Name: NextDueDate
        * * Display Name: Next Due Date
        * * SQL Data Type: date`),
    IsOverdue: z.number().describe(`
        * * Field Name: IsOverdue
        * * Display Name: Is Overdue
        * * SQL Data Type: int`),
});

export type mjBizAppsOrdersOrderHeaderEntityType = z.infer<typeof mjBizAppsOrdersOrderHeaderSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Line Choices
 */
export const mjBizAppsOrdersOrderLineChoiceSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: The order line the option was chosen for.`),
    GroupKey: z.string().describe(`
        * * Field Name: GroupKey
        * * Display Name: Group Key
        * * SQL Data Type: nvarchar(100)
        * * Description: The choice group's key in the widget's Configuration. Matched by ProductEntitlement.ChoiceGroupKey.`),
    GroupLabel: z.string().describe(`
        * * Field Name: GroupLabel
        * * Display Name: Group Label
        * * SQL Data Type: nvarchar(500)
        * * Description: The choice group as the buyer saw it, copied at order time.`),
    OptionValue: z.string().describe(`
        * * Field Name: OptionValue
        * * Display Name: Option Value
        * * SQL Data Type: nvarchar(100)
        * * Description: The value of the option chosen. Matched by ProductEntitlement.ChoiceOptionValue.`),
    OptionLabel: z.string().describe(`
        * * Field Name: OptionLabel
        * * Display Name: Option Label
        * * SQL Data Type: nvarchar(500)
        * * Description: The option as the buyer saw it, copied at order time.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersOrderLineChoiceEntityType = z.infer<typeof mjBizAppsOrdersOrderLineChoiceSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Line Dimensions
 */
export const mjBizAppsOrdersOrderLineDimensionSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    DimensionID: z.string().describe(`
        * * Field Name: DimensionID
        * * Display Name: Dimension
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimensions (vwDimensions.ID)
        * * Description: FK to __mj_BizAppsAccounting.Dimension.`),
    DimensionValueID: z.string().describe(`
        * * Field Name: DimensionValueID
        * * Display Name: Dimension Value
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimension Values (vwDimensionValues.ID)
        * * Description: FK to __mj_BizAppsAccounting.DimensionValue.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Dimension: z.string().nullable().describe(`
        * * Field Name: Dimension
        * * Display Name: Dimension Name
        * * SQL Data Type: nvarchar(100)`),
    DimensionValue: z.string().nullable().describe(`
        * * Field Name: DimensionValue
        * * Display Name: Dimension Value Name
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersOrderLineDimensionEntityType = z.infer<typeof mjBizAppsOrdersOrderLineDimensionSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Line Price Components
 */
export const mjBizAppsOrdersOrderLinePriceComponentSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int`),
    ComponentType: z.union([z.literal('Adjustment'), z.literal('Base'), z.literal('Charge'), z.literal('Rule'), z.literal('Tax')]).describe(`
        * * Field Name: ComponentType
        * * Display Name: Component Type
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Adjustment
    *   * Base
    *   * Charge
    *   * Rule
    *   * Tax
        * * Description: Base | Rule | Adjustment | Charge | Tax - which pipeline stage produced this component.`),
    Label: z.string().describe(`
        * * Field Name: Label
        * * Display Name: Label
        * * SQL Data Type: nvarchar(200)`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(19, 4)
        * * Description: SIGNED: negative for a discount, positive for a charge.`),
    RunningTotal: z.number().describe(`
        * * Field Name: RunningTotal
        * * Display Name: Running Total
        * * SQL Data Type: decimal(19, 4)
        * * Description: The line total after this component, so the decomposition reads top to bottom.`),
    SourceEntityID: z.string().nullable().describe(`
        * * Field Name: SourceEntityID
        * * Display Name: Source Entity ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Entities (vwEntities.ID)
        * * Description: The MJ Entity of whatever produced this component. Set together with SourceRecordID, or neither.`),
    SourceRecordID: z.string().nullable().describe(`
        * * Field Name: SourceRecordID
        * * Display Name: Source Record ID
        * * SQL Data Type: nvarchar(400)
        * * Description: Primary key of the producing record, as text. A soft reference by nature - it points at whichever table the stage used.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    SourceRecordUUID: z.string().nullable().describe(`
        * * Field Name: SourceRecordUUID
        * * Display Name: Source Record UUID
        * * SQL Data Type: uniqueidentifier`),
    SourceEntity: z.string().nullable().describe(`
        * * Field Name: SourceEntity
        * * Display Name: Source Entity
        * * SQL Data Type: nvarchar(255)`),
});

export type mjBizAppsOrdersOrderLinePriceComponentEntityType = z.infer<typeof mjBizAppsOrdersOrderLinePriceComponentSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Line Progress Measurements
 */
export const mjBizAppsOrdersOrderLineProgressMeasurementSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: The percentage-of-completion order line this observation is about.`),
    MeasurementDate: z.date().describe(`
        * * Field Name: MeasurementDate
        * * Display Name: Measurement Date
        * * SQL Data Type: date
        * * Description: The date this observation governs — the period it belongs to on the close calendar. One observation per line per date among observations that replace nothing (UQ_OLPM_Period, filtered); a superseding observation may carry the date of the one it replaces. It is also the recognition entry's EffectiveDate.`),
    PercentComplete: z.number().describe(`
        * * Field Name: PercentComplete
        * * Display Name: Percent Complete
        * * SQL Data Type: decimal(7, 4)
        * * Description: CUMULATIVE fraction earned to date, 0..1. Not the increment: the entry is target (LineTotalNet × PercentComplete) minus what is already recognised.`),
    MethodCode: z.string().describe(`
        * * Field Name: MethodCode
        * * Display Name: Method Code
        * * SQL Data Type: nvarchar(40)
        * * Description: The ProgressRecognitionDriver that produced the percent — ManualAttestation is the one that ships. Whatever the method, a named person signs the observation and the attestation is what posts.`),
    MeasureNumerator: z.number().nullable().describe(`
        * * Field Name: MeasureNumerator
        * * Display Name: Measure Numerator
        * * SQL Data Type: decimal(18, 4)
        * * Description: Optional quantitative input behind the percent (cost incurred, units delivered), kept for audit. PercentComplete drives the entry regardless.`),
    MeasureDenominator: z.number().nullable().describe(`
        * * Field Name: MeasureDenominator
        * * Display Name: Measure Denominator
        * * SQL Data Type: decimal(18, 4)
        * * Description: Optional quantitative denominator behind the percent (estimated total cost, total units), kept for audit.`),
    AttestedByUserID: z.string().nullable().describe(`
        * * Field Name: AttestedByUserID
        * * Display Name: Attested By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: Who signed this observation. Every recognition entry names the observation and the person who signed it.`),
    SourceEntityID: z.string().nullable().describe(`
        * * Field Name: SourceEntityID
        * * Display Name: Source Entity ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Entities (vwEntities.ID)
        * * Description: Where a derived number came from, when it was derived (entity). NULL for a plain attestation.`),
    SourceRecordID: z.string().nullable().describe(`
        * * Field Name: SourceRecordID
        * * Display Name: Source Record ID
        * * SQL Data Type: nvarchar(400)
        * * Description: Where a derived number came from, when it was derived (record). NULL for a plain attestation.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Free text from the signer.`),
    RecognizedToDateBefore: z.number().nullable().describe(`
        * * Field Name: RecognizedToDateBefore
        * * Display Name: Recognized To Date Before
        * * SQL Data Type: decimal(18, 2)
        * * Description: Revenue recognised on the line before this observation posted, as a magnitude: positive on a reversal (negative-quantity) line too, where the line's own RecognizedToDate is negative. Materialised for the audit chain; agrees with the size of the sum of posted recognition entries for the line.`),
    RecognizedToDateAfter: z.number().nullable().describe(`
        * * Field Name: RecognizedToDateAfter
        * * Display Name: Recognized To Date After
        * * SQL Data Type: decimal(18, 2)
        * * Description: Revenue recognised on the line after this observation posted, as a magnitude: |LineTotalNet| × PercentComplete, rounded to the cent. Positive on a reversal (negative-quantity) line too, where the line's own RecognizedToDate is negative. At 100% it is the line amount's size exactly.`),
    RecognitionAmount: z.number().nullable().describe(`
        * * Field Name: RecognitionAmount
        * * Display Name: Recognition Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: The delta this observation posted: After − Before, on magnitudes. NEGATIVE on a backward slide (the entry is mirrored, Dr Sales / Cr Deferred Revenue), whatever the line's sign; on a reversal line the entry itself carries the line's sign. Zero when the observation moved nothing, in which case no entry was written.`),
    JournalEntryID: z.string().nullable().describe(`
        * * Field Name: JournalEntryID
        * * Display Name: Journal Entry ID
        * * SQL Data Type: uniqueidentifier
        * * Description: The RevenueRecognition journal entry this observation produced. Soft reference into accounting. NULL when the delta was zero.`),
    Status: z.union([z.literal('Draft'), z.literal('Posted')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Draft
    * * Value List Type: List
    * * Possible Values 
    *   * Draft
    *   * Posted
        * * Description: Draft | Posted. Orders.RecordProgress writes Posted rows; a Posted row is immutable (trigger). Draft is reserved for an observation saved before it is posted.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    SupersedesMeasurementID: z.string().nullable().describe(`
        * * Field Name: SupersedesMeasurementID
        * * Display Name: Supersedes Measurement ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Line Progress Measurements (vwOrderLineProgressMeasurements.ID)
        * * Description: The posted observation this row replaces. Set only by Orders.RecordProgress for a user holding MJ.BizApps.Orders.Progress.Supersede. The replaced row is not edited: its recognition is reversed by ReversalJournalEntryID and it stops counting as the line's last observation. At most one row may supersede any observation.`),
    ReversalJournalEntryID: z.string().nullable().describe(`
        * * Field Name: ReversalJournalEntryID
        * * Display Name: Reversal Journal Entry ID
        * * SQL Data Type: uniqueidentifier
        * * Description: Soft reference into accounting: the entry reversing the superseded observation's recognition. Dated on that observation's MeasurementDate, so the revenue it recognised nets to zero on that date, unless that date is on or before the company's AccountingCompanyProfile.BooksClosedThroughDate; then on the first day after it. The Deferred/Unbilled split follows the line's billing at the time of the supersede. NULL when this row supersedes nothing, or when the superseded observation posted no entry.`),
    SourceRecordUUID: z.string().nullable().describe(`
        * * Field Name: SourceRecordUUID
        * * Display Name: Source Record UUID
        * * SQL Data Type: uniqueidentifier`),
    AttestedByUser: z.string().nullable().describe(`
        * * Field Name: AttestedByUser
        * * Display Name: Attested By User
        * * SQL Data Type: nvarchar(100)`),
    SourceEntity: z.string().nullable().describe(`
        * * Field Name: SourceEntity
        * * Display Name: Source Entity
        * * SQL Data Type: nvarchar(255)`),
});

export type mjBizAppsOrdersOrderLineProgressMeasurementEntityType = z.infer<typeof mjBizAppsOrdersOrderLineProgressMeasurementSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Lines
 */
export const mjBizAppsOrdersOrderLineSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    ProductID: z.string().describe(`
        * * Field Name: ProductID
        * * Display Name: Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: Denormalized stamp of the product's company at line save (D6): perf/reporting + temporal integrity — records who owned the product at transaction time. Derived from Product.CompanyID, never authored. FK to __mj.Company.`),
    LineNumber: z.number().describe(`
        * * Field Name: LineNumber
        * * Display Name: Line Number
        * * SQL Data Type: int
        * * Description: Order-scoped line sequence (1..n), unique within the order.`),
    Quantity: z.number().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Quantity ordered (> 0).`),
    UnitPrice: z.number().describe(`
        * * Field Name: UnitPrice
        * * Display Name: Unit Price
        * * SQL Data Type: decimal(19, 4)
        * * Description: Unit price (>= 0). Multiplied by Quantity to get the line amount booked to revenue.`),
    ProductPriceID: z.string().nullable().describe(`
        * * Field Name: ProductPriceID
        * * Display Name: Product Price Rule
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Prices (vwProductPrices.ID)
        * * Description: Which price RULE produced UnitPrice. UnitPrice still stamps; this records why, so a disputed invoice can be traced back to the rule that priced it. NULL when the caller supplied the price directly, which remains valid.`),
    DiscountPct: z.number().describe(`
        * * Field Name: DiscountPct
        * * Display Name: Discount Percentage
        * * SQL Data Type: decimal(7, 4)
        * * Default Value: 0
        * * Description: Line discount as a fraction (0 to 1; e.g. 0.10 = ten percent off). Applied in LineTotalNet = Quantity * UnitPrice * (1 - DiscountPct).`),
    DiscountAmount: z.number().describe(`
        * * Field Name: DiscountAmount
        * * Display Name: Discount Amount
        * * SQL Data Type: decimal(19, 4)
        * * Default Value: 0
        * * Description: Absolute discount on this line, in currency. Separate from DiscountPct because a percentage cannot express an ALLOCATED share exactly - a 50.00 order-level promotion split across a 333.33 line is 0.15000015 as a fraction, and DiscountPct's 4dp scale would round it into a total that no longer sums to the promotion. Promotions and manual discounts land here; DiscountPct stays for a negotiated percentage concession, and a line may carry both.`),
    LineTotalNet: z.number().nullable().describe(`
        * * Field Name: LineTotalNet
        * * Display Name: Line Total Net
        * * SQL Data Type: decimal(18, 2)
        * * Description: Engine-computed stored net line total = (Quantity * UnitPrice * (1 - DiscountPct)) - DiscountAmount, floored at zero. Frozen after Confirm.`),
    ChargeAmount: z.number().describe(`
        * * Field Name: ChargeAmount
        * * Display Name: Charge Amount
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: Non-tax charges allocated to this line - shipping, handling, surcharges (D71). Tax keeps its own LineTax column because tax is reported, remitted and audited separately everywhere, even though both are charges to the engine that computes them.`),
    LineTax: z.number().describe(`
        * * Field Name: LineTax
        * * Display Name: Line Tax
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: Tax amount for this line. 0 until the tax subsystem lands (O4).`),
    LineTotalGross: z.number().nullable().describe(`
        * * Field Name: LineTotalGross
        * * Display Name: Line Total Gross
        * * SQL Data Type: decimal(18, 2)
        * * Description: Engine-computed stored gross line total = LineTotalNet + LineTax + ChargeAmount. Frozen after Confirm.`),
    ShipToAddressID: z.string().nullable().describe(`
        * * Field Name: ShipToAddressID
        * * Display Name: Ship To Address
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)`),
    ShipToOrganizationID: z.string().nullable().describe(`
        * * Field Name: ShipToOrganizationID
        * * Display Name: Ship To Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)`),
    ShipToPersonID: z.string().nullable().describe(`
        * * Field Name: ShipToPersonID
        * * Display Name: Ship To Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    RenewsSubscriptionID: z.string().nullable().describe(`
        * * Field Name: RenewsSubscriptionID
        * * Display Name: Renews Subscription
        * * SQL Data Type: uniqueidentifier`),
    ServicePeriodStart: z.date().nullable().describe(`
        * * Field Name: ServicePeriodStart
        * * Display Name: Service Period Start
        * * SQL Data Type: date
        * * Description: Start of the service period for Deferred products (UPD-2 service-period recognition shape). Nullable.`),
    ServicePeriodEnd: z.date().nullable().describe(`
        * * Field Name: ServicePeriodEnd
        * * Display Name: Service Period End
        * * SQL Data Type: date
        * * Description: End of the service period for Deferred products (>= ServicePeriodStart). Nullable.`),
    FulfillmentStatus: z.union([z.literal('Fulfilled'), z.literal('Pending'), z.literal('Returned')]).nullable().describe(`
        * * Field Name: FulfillmentStatus
        * * Display Name: Fulfillment Status
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Fulfilled
    *   * Pending
    *   * Returned
        * * Description: Pending | Fulfilled | Returned. NULL when the product type does not require fulfillment. The one line column a Fulfiller may change on Confirmed+ orders (trigger carve-out).`),
    ReversesOrderLineID: z.string().nullable().describe(`
        * * Field Name: ReversesOrderLineID
        * * Display Name: Reverses Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    SourceBundleProductID: z.string().nullable().describe(`
        * * Field Name: SourceBundleProductID
        * * Display Name: Source Bundle Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    ParentOrderLineID: z.string().nullable().describe(`
        * * Field Name: ParentOrderLineID
        * * Display Name: Parent Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: The bundle line this component was expanded from (D45). NULL on ordinary lines. Distinct from SourceBundleProductID, which names the bundle PRODUCT and therefore cannot tell two instances of the same bundle apart on one order. One level only: a component may not itself be a parent.`),
    IsRollupParent: z.boolean().describe(`
        * * Field Name: IsRollupParent
        * * Display Name: Is Rollup Parent
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: TRUE on an expanded bundle's parent line. The parent is customer-facing and contributes ZERO to every rollup - subtotal, tax base, charge base, discount base, GL - because the bundle price is allocated down to its children. Set by the expansion path, never authored.`),
    IsQuantityOverridden: z.boolean().describe(`
        * * Field Name: IsQuantityOverridden
        * * Display Name: Is Quantity Overridden
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: TRUE when a child's quantity was hand-edited, detaching it from the parent quantity ripple. Without it, bumping the bundle quantity would silently overwrite a deliberate correction.`),
    SubscriptionID: z.string().nullable().describe(`
        * * Field Name: SubscriptionID
        * * Display Name: Subscription
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(500)
        * * Description: Optional free-text description for the line.`),
    JournalEntryID: z.string().nullable().describe(`
        * * Field Name: JournalEntryID
        * * Display Name: Journal Entry
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Journal Entries (vwJournalEntries.ID)
        * * Description: FK to the __mj_BizAppsAccounting.JournalEntry booked for THIS line at Confirm. NULL until booked; NULL->value once, never cleared or replaced (trigger). The order's journal entry is the aggregate of its lines' JEs.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PriceOverridden: z.boolean().describe(`
        * * Field Name: PriceOverridden
        * * Display Name: Price Overridden
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: 1 when UnitPrice was set by a staff override (named list pick or typed amount) rather than the pricing engine. 0 is the engine price.`),
    PriceOverrideReason: z.string().nullable().describe(`
        * * Field Name: PriceOverrideReason
        * * Display Name: Override Explanation
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Why this line's price was moved off the default. Required when PriceOverridden is set: a save that flags the price as overridden and gives no reason is refused. NULL when the price is the default.`),
    DimensionID: z.string().nullable().describe(`
        * * Field Name: DimensionID
        * * Display Name: Dimension ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimensions (vwDimensions.ID)
        * * Description: The GL dimension this line is tagged on — the analysis axis, from __mj_BizAppsAccounting.Dimension. NULL leaves the line untagged, which books a valid entry that simply cannot be reported on by dimension. Set together with DimensionValueID (CK_OrderLine_DimensionPair).`),
    DimensionValueID: z.string().nullable().describe(`
        * * Field Name: DimensionValueID
        * * Display Name: Dimension Value ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimension Values (vwDimensionValues.ID)
        * * Description: The value of DimensionID this line is tagged with, from __mj_BizAppsAccounting.DimensionValue. Carried with DimensionID onto every journal entry line the order line produces. Set together with DimensionID (CK_OrderLine_DimensionPair).`),
    BilledToDate: z.number().describe(`
        * * Field Name: BilledToDate
        * * Display Name: Billed To Date
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: Cumulative REVENUE of this line invoiced to the customer — its net, what Deferred Revenue or Sales was credited, NOT net plus tax and charges, which credit their own accounts and never touch Deferred. Advanced by each instalment invoice, and by confirm itself for a line with no payment schedule, inside the same transaction that books the entry (D92). Same basis as RecognizedToDate, or the gap between them overstates Deferred by the tax. With RecognizedToDate it gives the line's balance-sheet position: the excess over RecognizedToDate sits in Deferred Revenue. Never derived at read time — the contra account a recognition entry debits depends on what has been billed by then, which is not knowable at confirm. Signed: negative on a reversal line (Quantity < 0), so an origin and its reversals net to zero.`),
    RecognizedToDate: z.number().describe(`
        * * Field Name: RecognizedToDate
        * * Display Name: Recognized To Date
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: Cumulative revenue recognised on this line, advanced by each recognition entry inside the same transaction that books it (D92). Where it exceeds BilledToDate the difference is a contract asset and sits in Unbilled Receivable — service delivered that the contract does not yet allow us to bill. That is what the standard means by a contract asset, and it is distinct from the future instalments the superseded D89 design parked in the same account. ADVANCED FOR UP-FRONT AND ATTESTED LINES ONLY. A deferred driver stages its monthly releases as forward-dated entries at confirm; those credit Sales on their own dates without passing through rule 2, so they leave this total untouched. A subscription line therefore depends on its instalments being invoiced on time for the gap between the two totals to mean anything. Routing the staged releases through rule 2 is orders #241, parked. Signed: negative on a reversal line (Quantity < 0), so an origin and its reversals net to zero.`),
    ShipToAddressSnapshot: z.string().nullable().describe(`
        * * Field Name: ShipToAddressSnapshot
        * * Display Name: Ship To Address Snapshot
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The line's own ship-to address as it was when the order was first confirmed, in the same JSON shape as OrderHeader.ShipToAddressSnapshot. NULL when the line has no ShipToAddressID of its own, or until the order is confirmed. Written once and never changed (trg_OrderLine_AddressFrozenAfterConfirm, 51016).`),
    SubscriptionAction: z.union([z.literal('CreateNew'), z.literal('ExtendExisting')]).nullable().describe(`
        * * Field Name: SubscriptionAction
        * * Display Name: Subscription Action
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * CreateNew
    *   * ExtendExisting
        * * Description: What to do at confirm when the subscriber already holds an active subscription to this product. ExtendExisting adds a term to that subscription, starting the day after its coverage ends. CreateNew starts a separate subscription on this line's service period. NULL follows the subscription type's ConcurrencyMode. A type that rejects duplicates still refuses CreateNew.`),
    AcknowledgesCoverageOverlap: z.boolean().describe(`
        * * Field Name: AcknowledgesCoverageOverlap
        * * Display Name: Acknowledges Coverage Overlap
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when this line is meant to run alongside coverage the holder already has for another band of the same subscription family. Under ExtendExisting, confirm refuses an overlapping line unless this is set. Ignored under AllowMultiple, which permits the overlap, and under RejectDuplicate, which refuses it regardless.`),
    ExtendedAmount: z.number().nullable().describe(`
        * * Field Name: ExtendedAmount
        * * Display Name: Extended Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: The amount the price rule set for this line before any discount, exactly as the rule computed it. A Flat price that does not divide by the quantity cannot be rebuilt from Quantity x UnitPrice (Flat 100.00 at quantity 3 has a unit price of 33.33), so the line total, the invoice and the journal entry read this instead. NULL when no rule priced the line, such as a stated unit price; Quantity x UnitPrice is then the amount.`),
    CoverageOverlapReason: z.string().nullable().describe(`
        * * Field Name: CoverageOverlapReason
        * * Display Name: Coverage Overlap Reason
        * * SQL Data Type: nvarchar(1000)
        * * Description: Why this line is meant to run alongside coverage the holder already has for another band of the same subscription family. Confirm refuses a line with AcknowledgesCoverageOverlap set when this is blank, and the nightly overlap review shows it beside the acknowledged pair.`),
    ScheduleReduction: z.number().nullable().describe(`
        * * Field Name: ScheduleReduction
        * * Display Name: Schedule Reduction
        * * SQL Data Type: decimal(18, 2)
        * * Description: On a returning line whose origin is billed by instalment: the returned units' share of what the origin line's instalments had not yet invoiced, tax included. It is taken off those instalments, and the origin's balance and schedule check subtract it from the origin's lines. Set by the server when the return is confirmed. NULL on every other line.`),
    CreditMemoAmount: z.number().nullable().describe(`
        * * Field Name: CreditMemoAmount
        * * Display Name: Credit Memo Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: On a returning line whose origin is billed by instalment: the credit memo the return booked, the returned units' share of what was invoiced and not yet earned. Zero when nothing was credited. The return order's balance is this, not the value of its lines. Set by the server when the return is confirmed. NULL on every other line.`),
    InvoiceText: z.string().nullable().describe(`
        * * Field Name: InvoiceText
        * * Display Name: Invoice Text
        * * SQL Data Type: nvarchar(500)
        * * Description: What the invoice prints for this line, exactly as written, in place of the product name, SKU, description and service period: on our document and as the text of the line sent to the external invoicing rail. Empty means the standard wording. The components of a bundle still print beneath their parent. Credit memos print the product name.`),
    GiftMessage: z.string().nullable().describe(`
        * * Field Name: GiftMessage
        * * Display Name: Gift Message
        * * SQL Data Type: nvarchar(1000)
        * * Description: Optional per-line gift message override. When NULL or blank, inherits OrderHeader.GiftMessage.`),
    GiftCardSignature: z.string().nullable().describe(`
        * * Field Name: GiftCardSignature
        * * Display Name: Gift Card Signature
        * * SQL Data Type: nvarchar(250)
        * * Description: Optional per-line gift card signature override. When NULL or blank, inherits OrderHeader.GiftCardSignature.`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    Product: z.string().nullable().describe(`
        * * Field Name: Product
        * * Display Name: Product Name
        * * SQL Data Type: nvarchar(200)`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company Name
        * * SQL Data Type: nvarchar(50)`),
    ProductPrice: z.string().nullable().describe(`
        * * Field Name: ProductPrice
        * * Display Name: Product Price
        * * SQL Data Type: nvarchar(100)`),
    ShipToOrganization: z.string().nullable().describe(`
        * * Field Name: ShipToOrganization
        * * Display Name: Ship To Organization Name
        * * SQL Data Type: nvarchar(255)`),
    ShipToPerson: z.string().nullable().describe(`
        * * Field Name: ShipToPerson
        * * Display Name: Ship To Person Name
        * * SQL Data Type: nvarchar(250)`),
    SourceBundleProduct: z.string().nullable().describe(`
        * * Field Name: SourceBundleProduct
        * * Display Name: Source Bundle Product Name
        * * SQL Data Type: nvarchar(200)`),
    Subscription: z.string().nullable().describe(`
        * * Field Name: Subscription
        * * Display Name: Subscription
        * * SQL Data Type: nvarchar(40)`),
    JournalEntry: z.string().nullable().describe(`
        * * Field Name: JournalEntry
        * * Display Name: Journal Entry Reference
        * * SQL Data Type: nvarchar(40)`),
    Dimension: z.string().nullable().describe(`
        * * Field Name: Dimension
        * * Display Name: Dimension
        * * SQL Data Type: nvarchar(100)`),
    DimensionValue: z.string().nullable().describe(`
        * * Field Name: DimensionValue
        * * Display Name: Dimension Value
        * * SQL Data Type: nvarchar(200)`),
    RootParentOrderLineID: z.string().nullable().describe(`
        * * Field Name: RootParentOrderLineID
        * * Display Name: Root Parent Order Line ID
        * * SQL Data Type: uniqueidentifier`),
    ParentOrderLineIDDepth: z.number().nullable().describe(`
        * * Field Name: ParentOrderLineIDDepth
        * * Display Name: Parent Order Line ID Depth
        * * SQL Data Type: int`),
    ParentOrderLineIDPath: z.string().nullable().describe(`
        * * Field Name: ParentOrderLineIDPath
        * * Display Name: Parent Order Line ID Path
        * * SQL Data Type: nvarchar(MAX)`),
    ParentOrderLineIDIsLeaf: z.boolean().nullable().describe(`
        * * Field Name: ParentOrderLineIDIsLeaf
        * * Display Name: Parent Order Line ID Is Leaf
        * * SQL Data Type: bit`),
    ParentOrderLineIDChildCount: z.number().nullable().describe(`
        * * Field Name: ParentOrderLineIDChildCount
        * * Display Name: Parent Order Line ID Child Count
        * * SQL Data Type: int`),
});

export type mjBizAppsOrdersOrderLineEntityType = z.infer<typeof mjBizAppsOrdersOrderLineSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Sequences
 */
export const mjBizAppsOrdersOrderSequenceSchema = z.object({
    ID: z.number().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: int
        * * Default Value: 1`),
    NextSequenceNumber: z.number().describe(`
        * * Field Name: NextSequenceNumber
        * * Display Name: Next Sequence Number
        * * SQL Data Type: int
        * * Default Value: 1
        * * Description: The next order sequence number to assign.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersOrderSequenceEntityType = z.infer<typeof mjBizAppsOrdersOrderSequenceSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Shipment Events
 */
export const mjBizAppsOrdersOrderShipmentEventSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the shipment event.`),
    OrderShipmentID: z.string().describe(`
        * * Field Name: OrderShipmentID
        * * Display Name: Order Shipment ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Shipments (vwOrderShipments.ID)
        * * Description: Shipment this tracking event belongs to.`),
    ShipmentEventTypeID: z.string().describe(`
        * * Field Name: ShipmentEventTypeID
        * * Display Name: Shipment Event Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Shipment Event Types (vwShipmentEventTypes.ID)
        * * Description: Canonical shipment event type.`),
    EventAt: z.date().describe(`
        * * Field Name: EventAt
        * * Display Name: Event At
        * * SQL Data Type: datetimeoffset
        * * Description: Carrier timestamp of the scan/event.`),
    ReceivedAt: z.date().describe(`
        * * Field Name: ReceivedAt
        * * Display Name: Received At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: Timestamp when Orders ingested this event.`),
    Source: z.union([z.literal('Manual'), z.literal('Poll'), z.literal('System'), z.literal('Webhook')]).describe(`
        * * Field Name: Source
        * * Display Name: Source
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Manual
    *   * Poll
    *   * System
    *   * Webhook
        * * Description: How the event arrived: Webhook, Poll, Manual, or System.`),
    CarrierEventKey: z.string().describe(`
        * * Field Name: CarrierEventKey
        * * Display Name: Carrier Event Key
        * * SQL Data Type: nvarchar(200)
        * * Description: Deterministic deduplication key unique per OrderShipmentID.`),
    CarrierEventCode: z.string().nullable().describe(`
        * * Field Name: CarrierEventCode
        * * Display Name: Carrier Event Code
        * * SQL Data Type: nvarchar(60)
        * * Description: Raw carrier event code (e.g., FedEx PU, OD, DL, DE).`),
    CarrierDescription: z.string().nullable().describe(`
        * * Field Name: CarrierDescription
        * * Display Name: Carrier Description
        * * SQL Data Type: nvarchar(500)
        * * Description: Carrier human-readable scan description.`),
    LocationCity: z.string().nullable().describe(`
        * * Field Name: LocationCity
        * * Display Name: Location City
        * * SQL Data Type: nvarchar(100)
        * * Description: Scan location city.`),
    LocationStateProvince: z.string().nullable().describe(`
        * * Field Name: LocationStateProvince
        * * Display Name: Location State / Province
        * * SQL Data Type: nvarchar(100)
        * * Description: Scan location state or province.`),
    LocationPostalCode: z.string().nullable().describe(`
        * * Field Name: LocationPostalCode
        * * Display Name: Location Postal Code
        * * SQL Data Type: nvarchar(20)
        * * Description: Scan location postal code.`),
    LocationCountry: z.string().nullable().describe(`
        * * Field Name: LocationCountry
        * * Display Name: Location Country
        * * SQL Data Type: nvarchar(2)
        * * Description: ISO-2 country code of scan location.`),
    SignedBy: z.string().nullable().describe(`
        * * Field Name: SignedBy
        * * Display Name: Signed By
        * * SQL Data Type: nvarchar(200)
        * * Description: Recipient signature name on delivery scan.`),
    RawPayloadJSON: z.string().nullable().describe(`
        * * Field Name: RawPayloadJSON
        * * Display Name: Raw Payload JSON
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Verbatim secret-free carrier event JSON payload.`),
    RecordedByUserID: z.string().nullable().describe(`
        * * Field Name: RecordedByUserID
        * * Display Name: Recorded By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: User who recorded a Manual event.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderShipment: z.string().nullable().describe(`
        * * Field Name: OrderShipment
        * * Display Name: Order Shipment
        * * SQL Data Type: nvarchar(60)`),
    ShipmentEventType: z.string().nullable().describe(`
        * * Field Name: ShipmentEventType
        * * Display Name: Shipment Event Type
        * * SQL Data Type: nvarchar(100)`),
    RecordedByUser: z.string().nullable().describe(`
        * * Field Name: RecordedByUser
        * * Display Name: Recorded By User
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersOrderShipmentEventEntityType = z.infer<typeof mjBizAppsOrdersOrderShipmentEventSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Shipment Lines
 */
export const mjBizAppsOrdersOrderShipmentLineSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the shipment line.`),
    OrderShipmentID: z.string().describe(`
        * * Field Name: OrderShipmentID
        * * Display Name: Order Shipment ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Shipments (vwOrderShipments.ID)
        * * Description: Parent physical package.`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: Fulfillable order line packed in this box.`),
    Quantity: z.number().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Quantity of the order line packed in this shipment box (> 0).`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderShipment: z.string().nullable().describe(`
        * * Field Name: OrderShipment
        * * Display Name: Order Shipment
        * * SQL Data Type: nvarchar(60)`),
});

export type mjBizAppsOrdersOrderShipmentLineEntityType = z.infer<typeof mjBizAppsOrdersOrderShipmentLineSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Order Shipments
 */
export const mjBizAppsOrdersOrderShipmentSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the order shipment.`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
        * * Description: Confirmed order this package ships for.`),
    ShippingProviderAccountID: z.string().describe(`
        * * Field Name: ShippingProviderAccountID
        * * Display Name: Shipping Provider Account ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Shipping Provider Accounts (vwShippingProviderAccounts.ID)
        * * Description: Company shipping provider account creating and tracking this shipment.`),
    CarrierCode: z.string().nullable().describe(`
        * * Field Name: CarrierCode
        * * Display Name: Carrier Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Actual physical carrier code that moves the box (important when using an aggregator like EasyPost).`),
    PackageSequence: z.number().describe(`
        * * Field Name: PackageSequence
        * * Display Name: Package Sequence
        * * SQL Data Type: int
        * * Description: Stable 1-based box number within the order, printed on packing slips.`),
    ServiceLevel: z.string().nullable().describe(`
        * * Field Name: ServiceLevel
        * * Display Name: Service Level
        * * SQL Data Type: nvarchar(60)
        * * Description: Carrier service code requested for this shipment.`),
    Status: z.union([z.literal('CancelRequested'), z.literal('Cancelled'), z.literal('Delivered'), z.literal('Exception'), z.literal('InTransit'), z.literal('LabelCreated'), z.literal('LabelFailed'), z.literal('LabelRequested'), z.literal('OutForDelivery'), z.literal('Pending'), z.literal('Returned')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Pending
    * * Value List Type: List
    * * Possible Values 
    *   * CancelRequested
    *   * Cancelled
    *   * Delivered
    *   * Exception
    *   * InTransit
    *   * LabelCreated
    *   * LabelFailed
    *   * LabelRequested
    *   * OutForDelivery
    *   * Pending
    *   * Returned
        * * Description: Current shipment lifecycle status.`),
    IdempotencyKey: z.string().describe(`
        * * Field Name: IdempotencyKey
        * * Display Name: Idempotency Key
        * * SQL Data Type: nvarchar(100)
        * * Description: Unique idempotency key (shp:<ID>:<LabelAttempt>) sent to carriers to prevent duplicate labels.`),
    LabelAttempt: z.number().describe(`
        * * Field Name: LabelAttempt
        * * Display Name: Label Attempt
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Increments after a definite carrier refusal so the next attempt uses a new idempotency key.`),
    TrackingNumber: z.string().nullable().describe(`
        * * Field Name: TrackingNumber
        * * Display Name: Tracking Number
        * * SQL Data Type: nvarchar(60)
        * * Description: Carrier tracking number assigned when the label is created.`),
    MasterTrackingNumber: z.string().nullable().describe(`
        * * Field Name: MasterTrackingNumber
        * * Display Name: Master Tracking Number
        * * SQL Data Type: nvarchar(60)
        * * Description: Master tracking number for carrier multi-piece shipments (MPS).`),
    CarrierShipmentRef: z.string().nullable().describe(`
        * * Field Name: CarrierShipmentRef
        * * Display Name: Carrier Shipment Ref
        * * SQL Data Type: nvarchar(100)
        * * Description: Carrier-assigned shipment identifier used by CancelLabel / refund APIs.`),
    LabelFormat: z.union([z.literal('PDF'), z.literal('PNG'), z.literal('ZPL')]).nullable().describe(`
        * * Field Name: LabelFormat
        * * Display Name: Label Format
        * * SQL Data Type: nvarchar(10)
    * * Value List Type: List
    * * Possible Values 
    *   * PDF
    *   * PNG
    *   * ZPL
        * * Description: Format of the generated label: PDF, PNG, or ZPL.`),
    LabelURL: z.string().nullable().describe(`
        * * Field Name: LabelURL
        * * Display Name: Label URL
        * * SQL Data Type: nvarchar(1000)
        * * Description: Carrier-hosted label download URL when returned by the carrier.`),
    LabelFileID: z.string().nullable().describe(`
        * * Field Name: LabelFileID
        * * Display Name: Label File ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Files (vwFiles.ID)
        * * Description: MJ: Files record holding the durable stored copy of the shipping label.`),
    PackingSlipFileID: z.string().nullable().describe(`
        * * Field Name: PackingSlipFileID
        * * Display Name: Packing Slip File ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Files (vwFiles.ID)
        * * Description: MJ: Files record holding the rendered packing slip.`),
    WeightValue: z.number().nullable().describe(`
        * * Field Name: WeightValue
        * * Display Name: Weight Value
        * * SQL Data Type: decimal(10, 3)
        * * Description: Package weight value.`),
    WeightUnit: z.union([z.literal('KG'), z.literal('LB')]).nullable().describe(`
        * * Field Name: WeightUnit
        * * Display Name: Weight Unit
        * * SQL Data Type: nvarchar(4)
    * * Value List Type: List
    * * Possible Values 
    *   * KG
    *   * LB
        * * Description: Unit of measure for WeightValue: LB or KG.`),
    DimensionsJSON: z.string().nullable().describe(`
        * * Field Name: DimensionsJSON
        * * Display Name: Dimensions JSON
        * * SQL Data Type: nvarchar(MAX)
        * * Description: JSON package dimensions {"L":..,"W":..,"H":..,"Unit":"IN"|"CM"}.`),
    CarrierChargeAmount: z.number().nullable().describe(`
        * * Field Name: CarrierChargeAmount
        * * Display Name: Carrier Charge Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: Informational carrier-quoted postage charge; never booked to accounting (per D15).`),
    ShipToAddressID: z.string().nullable().describe(`
        * * Field Name: ShipToAddressID
        * * Display Name: Ship To Address ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
        * * Description: Common Address resolved for this shipment.`),
    ShipToAddressSnapshot: z.string().describe(`
        * * Field Name: ShipToAddressSnapshot
        * * Display Name: Ship To Address Snapshot
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Frozen JSON snapshot of the destination address and recipient details; immutable once LabelCreated.`),
    ShipToPersonID: z.string().nullable().describe(`
        * * Field Name: ShipToPersonID
        * * Display Name: Ship To Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: Destination recipient Person.`),
    ShipToOrganizationID: z.string().nullable().describe(`
        * * Field Name: ShipToOrganizationID
        * * Display Name: Ship To Organization ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: Destination recipient Organization.`),
    LabelCreatedAt: z.date().nullable().describe(`
        * * Field Name: LabelCreatedAt
        * * Display Name: Label Created At
        * * SQL Data Type: datetimeoffset
        * * Description: Timestamp when the shipping label was created.`),
    CarrierAcceptedAt: z.date().nullable().describe(`
        * * Field Name: CarrierAcceptedAt
        * * Display Name: Carrier Accepted At
        * * SQL Data Type: datetimeoffset
        * * Description: First carrier-possession scan timestamp; triggers Orders.FulfillOrderLines.`),
    ShippedAt: z.date().nullable().describe(`
        * * Field Name: ShippedAt
        * * Display Name: Shipped At
        * * SQL Data Type: datetimeoffset
        * * Description: Shipment departure timestamp (CarrierAcceptedAt for carriers, hand-entered for Manual).`),
    EstimatedDeliveryAt: z.date().nullable().describe(`
        * * Field Name: EstimatedDeliveryAt
        * * Display Name: Estimated Delivery At
        * * SQL Data Type: datetimeoffset
        * * Description: Carrier-estimated delivery timestamp.`),
    DeliveredAt: z.date().nullable().describe(`
        * * Field Name: DeliveredAt
        * * Display Name: Delivered At
        * * SQL Data Type: datetimeoffset
        * * Description: Confirmed delivery timestamp.`),
    SignedBy: z.string().nullable().describe(`
        * * Field Name: SignedBy
        * * Display Name: Signed By
        * * SQL Data Type: nvarchar(200)
        * * Description: Name of the person who signed for delivery.`),
    CancelledAt: z.date().nullable().describe(`
        * * Field Name: CancelledAt
        * * Display Name: Cancelled At
        * * SQL Data Type: datetimeoffset
        * * Description: Timestamp when the shipment was cancelled or voided.`),
    CancelReason: z.string().nullable().describe(`
        * * Field Name: CancelReason
        * * Display Name: Cancel Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Explanation for cancelling this shipment.`),
    Attempts: z.number().describe(`
        * * Field Name: Attempts
        * * Display Name: Attempts
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Number of carrier label creation attempts.`),
    NextAttemptAt: z.date().nullable().describe(`
        * * Field Name: NextAttemptAt
        * * Display Name: Next Attempt At
        * * SQL Data Type: datetimeoffset
        * * Description: Earliest timestamp for the next automatic retry after a transient carrier error.`),
    LeaseUntil: z.date().nullable().describe(`
        * * Field Name: LeaseUntil
        * * Display Name: Lease Until
        * * SQL Data Type: datetimeoffset
        * * Description: Short lease preventing concurrent label/cancel passes from calling the carrier twice.`),
    LastAttemptAt: z.date().nullable().describe(`
        * * Field Name: LastAttemptAt
        * * Display Name: Last Attempt At
        * * SQL Data Type: datetimeoffset
        * * Description: Timestamp of the most recent carrier API attempt.`),
    LastErrorCode: z.string().nullable().describe(`
        * * Field Name: LastErrorCode
        * * Display Name: Last Error Code
        * * SQL Data Type: nvarchar(60)
        * * Description: Stable filterable error code (e.g., AddressInvalid, CarrierUnavailable, AuthFailed).`),
    LastError: z.string().nullable().describe(`
        * * Field Name: LastError
        * * Display Name: Last Error
        * * SQL Data Type: nvarchar(2000)
        * * Description: Secret-free diagnostic message from the last failed attempt.`),
    LastTrackedAt: z.date().nullable().describe(`
        * * Field Name: LastTrackedAt
        * * Display Name: Last Tracked At
        * * SQL Data Type: datetimeoffset
        * * Description: Poll watermark recording the last time tracking was polled from the carrier.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Internal shipping notes.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    ShippingProviderAccount: z.string().nullable().describe(`
        * * Field Name: ShippingProviderAccount
        * * Display Name: Shipping Provider Account
        * * SQL Data Type: nvarchar(200)`),
    LabelFile: z.string().nullable().describe(`
        * * Field Name: LabelFile
        * * Display Name: Label File
        * * SQL Data Type: nvarchar(500)`),
    PackingSlipFile: z.string().nullable().describe(`
        * * Field Name: PackingSlipFile
        * * Display Name: Packing Slip File
        * * SQL Data Type: nvarchar(500)`),
    ShipToAddress: z.string().nullable().describe(`
        * * Field Name: ShipToAddress
        * * Display Name: Ship To Address
        * * SQL Data Type: nvarchar(400)`),
    ShipToPerson: z.string().nullable().describe(`
        * * Field Name: ShipToPerson
        * * Display Name: Ship To Person
        * * SQL Data Type: nvarchar(250)`),
    ShipToOrganization: z.string().nullable().describe(`
        * * Field Name: ShipToOrganization
        * * Display Name: Ship To Organization
        * * SQL Data Type: nvarchar(255)`),
});

export type mjBizAppsOrdersOrderShipmentEntityType = z.infer<typeof mjBizAppsOrdersOrderShipmentSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Outbound Deliveries
 */
export const mjBizAppsOrdersOutboundDeliverySchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    OutboundEventID: z.string().describe(`
        * * Field Name: OutboundEventID
        * * Display Name: Outbound Event ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Outbound Events (vwOutboundEvents.ID)
        * * Description: The event being delivered.`),
    ConsumerKey: z.string().describe(`
        * * Field Name: ConsumerKey
        * * Display Name: Consumer Key
        * * SQL Data Type: nvarchar(100)
        * * Description: The registration key of the consumer (an OrdersOutboundConsumer subclass).`),
    GatesAccess: z.boolean().describe(`
        * * Field Name: GatesAccess
        * * Display Name: Gates Access
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when this consumer's delivery decides whether the buyer's access is ready, as declared by the consumer when the event was recorded.`),
    Status: z.union([z.literal('DeadLettered'), z.literal('Delivered'), z.literal('Pending')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Pending
    * * Value List Type: List
    * * Possible Values 
    *   * DeadLettered
    *   * Delivered
    *   * Pending
        * * Description: Pending until the consumer accepts it (Delivered), or until DeadlineAt passes without success (DeadLettered). Setting a DeadLettered row back to Pending sends it again.`),
    Attempts: z.number().describe(`
        * * Field Name: Attempts
        * * Display Name: Attempts
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: How many times delivery has been tried.`),
    NextAttemptAt: z.date().describe(`
        * * Field Name: NextAttemptAt
        * * Display Name: Next Attempt At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: The earliest time the dispatcher tries this row again.`),
    DeadlineAt: z.date().describe(`
        * * Field Name: DeadlineAt
        * * Display Name: Deadline At
        * * SQL Data Type: datetimeoffset
        * * Description: After this time a failed attempt dead-letters the row instead of scheduling another.`),
    LeaseUntil: z.date().nullable().describe(`
        * * Field Name: LeaseUntil
        * * Display Name: Lease Until
        * * SQL Data Type: datetimeoffset
        * * Description: Set while a dispatcher pass holds the row, so another pass does not send it at the same time. A lease that runs out frees the row.`),
    LastAttemptAt: z.date().nullable().describe(`
        * * Field Name: LastAttemptAt
        * * Display Name: Last Attempt At
        * * SQL Data Type: datetimeoffset
        * * Description: When delivery was last tried.`),
    LastError: z.string().nullable().describe(`
        * * Field Name: LastError
        * * Display Name: Last Error
        * * SQL Data Type: nvarchar(2000)
        * * Description: The consumer's error from the last failed attempt.`),
    DeliveredAt: z.date().nullable().describe(`
        * * Field Name: DeliveredAt
        * * Display Name: Delivered At
        * * SQL Data Type: datetimeoffset
        * * Description: When the consumer accepted the event.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersOutboundDeliveryEntityType = z.infer<typeof mjBizAppsOrdersOutboundDeliverySchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Outbound Events
 */
export const mjBizAppsOrdersOutboundEventSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    EventType: z.union([z.literal('GrantStatusChanged'), z.literal('OrderConfirmed'), z.literal('ShipmentStatusChanged')]).describe(`
        * * Field Name: EventType
        * * Display Name: Event Type
        * * SQL Data Type: nvarchar(40)
    * * Value List Type: List
    * * Possible Values 
    *   * GrantStatusChanged
    *   * OrderConfirmed
    *   * ShipmentStatusChanged
        * * Description: OrderConfirmed (first confirmation of an order, renewals included) or GrantStatusChanged (a grant created, or its Status changed).`),
    OrderHeaderID: z.string().nullable().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
        * * Description: The order the event is about. Set on both event types, so deliveries can be read by order.`),
    EntitlementGrantID: z.string().nullable().describe(`
        * * Field Name: EntitlementGrantID
        * * Display Name: Entitlement Grant ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Entitlement Grants (vwEntitlementGrants.ID)
        * * Description: The grant a GrantStatusChanged event is about. NULL for OrderConfirmed.`),
    PayloadJSON: z.string().describe(`
        * * Field Name: PayloadJSON
        * * Display Name: Payload JSON
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The event as consumers receive it, fixed when the event was recorded.`),
    OccurredAt: z.date().describe(`
        * * Field Name: OccurredAt
        * * Display Name: Occurred At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: When the change that caused the event was saved.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderShipmentID: z.string().nullable().describe(`
        * * Field Name: OrderShipmentID
        * * Display Name: Order Shipment ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Shipments (vwOrderShipments.ID)
        * * Description: The shipment a ShipmentStatusChanged event is about. NULL for OrderConfirmed and GrantStatusChanged.`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    OrderShipment: z.string().nullable().describe(`
        * * Field Name: OrderShipment
        * * Display Name: Order Shipment
        * * SQL Data Type: nvarchar(60)`),
});

export type mjBizAppsOrdersOutboundEventEntityType = z.infer<typeof mjBizAppsOrdersOutboundEventSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Details
 */
export const mjBizAppsOrdersPaymentDetailSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    PaymentTypeID: z.string().describe(`
        * * Field Name: PaymentTypeID
        * * Display Name: Payment Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Types (vwPaymentTypes.ID)`),
    PaymentProviderID: z.string().nullable().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)`),
    SourceCustomerPaymentMethodID: z.string().nullable().describe(`
        * * Field Name: SourceCustomerPaymentMethodID
        * * Display Name: Customer Payment Method
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Customer Payment Methods (vwCustomerPaymentMethods.ID)`),
    ProviderCustomerRef: z.string().nullable().describe(`
        * * Field Name: ProviderCustomerRef
        * * Display Name: Provider Customer Reference
        * * SQL Data Type: nvarchar(100)`),
    ProviderInstrumentRef: z.string().nullable().describe(`
        * * Field Name: ProviderInstrumentRef
        * * Display Name: Provider Instrument Reference
        * * SQL Data Type: nvarchar(100)`),
    Brand: z.string().nullable().describe(`
        * * Field Name: Brand
        * * Display Name: Brand
        * * SQL Data Type: nvarchar(40)`),
    Last4: z.string().nullable().describe(`
        * * Field Name: Last4
        * * Display Name: Last 4 Digits
        * * SQL Data Type: char(4)`),
    ExpiryMonth: z.number().nullable().describe(`
        * * Field Name: ExpiryMonth
        * * Display Name: Expiry Month
        * * SQL Data Type: int`),
    ExpiryYear: z.number().nullable().describe(`
        * * Field Name: ExpiryYear
        * * Display Name: Expiry Year
        * * SQL Data Type: int`),
    HolderName: z.string().nullable().describe(`
        * * Field Name: HolderName
        * * Display Name: Holder Name
        * * SQL Data Type: nvarchar(200)`),
    BankName: z.string().nullable().describe(`
        * * Field Name: BankName
        * * Display Name: Bank Name
        * * SQL Data Type: nvarchar(200)`),
    RoutingLast4: z.string().nullable().describe(`
        * * Field Name: RoutingLast4
        * * Display Name: Routing Last 4
        * * SQL Data Type: char(4)`),
    AccountLast4: z.string().nullable().describe(`
        * * Field Name: AccountLast4
        * * Display Name: Account Last 4
        * * SQL Data Type: char(4)`),
    BankAccountType: z.union([z.literal('Checking'), z.literal('Savings')]).nullable().describe(`
        * * Field Name: BankAccountType
        * * Display Name: Bank Account Type
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Checking
    *   * Savings`),
    ReferenceNumber: z.string().nullable().describe(`
        * * Field Name: ReferenceNumber
        * * Display Name: Reference Number
        * * SQL Data Type: nvarchar(100)`),
    InstrumentDate: z.date().nullable().describe(`
        * * Field Name: InstrumentDate
        * * Display Name: Instrument Date
        * * SQL Data Type: date`),
    StoredValueAccountID: z.string().nullable().describe(`
        * * Field Name: StoredValueAccountID
        * * Display Name: Stored Value Account
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Stored Value Accounts (vwStoredValueAccounts.ID)`),
    SourceOrderHeaderID: z.string().nullable().describe(`
        * * Field Name: SourceOrderHeaderID
        * * Display Name: Source Order
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
        * * Description: ACCOUNT CREDIT tender (D68): the order whose NEGATIVE balance this payment draws down. A customer credit is not its own instrument the way a gift card is — it already lives on the over-paid order — so this points at that order rather than duplicating the balance onto a second record. NULL for every other tender type.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company Name
        * * SQL Data Type: nvarchar(50)`),
    PaymentType: z.string().nullable().describe(`
        * * Field Name: PaymentType
        * * Display Name: Payment Type Name
        * * SQL Data Type: nvarchar(200)`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider Name
        * * SQL Data Type: nvarchar(200)`),
    SourceCustomerPaymentMethod: z.string().nullable().describe(`
        * * Field Name: SourceCustomerPaymentMethod
        * * Display Name: Source Customer Payment Method
        * * SQL Data Type: nvarchar(100)`),
    StoredValueAccount: z.string().nullable().describe(`
        * * Field Name: StoredValueAccount
        * * Display Name: Stored Value Account
        * * SQL Data Type: nvarchar(60)`),
    SourceOrderHeader: z.string().nullable().describe(`
        * * Field Name: SourceOrderHeader
        * * Display Name: Source Order Header
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersPaymentDetailEntityType = z.infer<typeof mjBizAppsOrdersPaymentDetailSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Headers
 */
export const mjBizAppsOrdersPaymentHeaderSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentNumber: z.string().describe(`
        * * Field Name: PaymentNumber
        * * Display Name: Payment Number
        * * SQL Data Type: nvarchar(40)
        * * Description: Human-readable payment identifier (PAY-{seq}). Unique.`),
    ReceivingCompanyID: z.string().describe(`
        * * Field Name: ReceivingCompanyID
        * * Display Name: Receiving Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    BillToPersonID: z.string().nullable().describe(`
        * * Field Name: BillToPersonID
        * * Display Name: Bill To Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    BillToOrganizationID: z.string().nullable().describe(`
        * * Field Name: BillToOrganizationID
        * * Display Name: Bill To Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: FK to __mj_BizAppsCommon.Organization — the paying organization (D65).`),
    PaymentDate: z.date().describe(`
        * * Field Name: PaymentDate
        * * Display Name: Payment Date
        * * SQL Data Type: date
        * * Description: Date the money moved (bank date, not entry date).`),
    PaymentTypeID: z.string().describe(`
        * * Field Name: PaymentTypeID
        * * Display Name: Payment Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Types (vwPaymentTypes.ID)`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: Gross amount received (negative for reversal methods).`),
    ProcessingFeeAmount: z.number().describe(`
        * * Field Name: ProcessingFeeAmount
        * * Display Name: Processing Fee
        * * SQL Data Type: decimal(18, 2)
        * * Default Value: 0
        * * Description: Processor fee withheld from this payment.`),
    NetAmount: z.number().nullable().describe(`
        * * Field Name: NetAmount
        * * Display Name: Net Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: Net cash = Amount - ProcessingFeeAmount (engine-computed, BO-D47).`),
    PaymentProviderID: z.string().nullable().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)`),
    PaymentIntentID: z.string().nullable().describe(`
        * * Field Name: PaymentIntentID
        * * Display Name: Payment Intent
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Intents (vwPaymentIntents.ID)`),
    PaymentDetailID: z.string().nullable().describe(`
        * * Field Name: PaymentDetailID
        * * Display Name: Payment Detail
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Details (vwPaymentDetails.ID)`),
    ProviderChargeID: z.string().nullable().describe(`
        * * Field Name: ProviderChargeID
        * * Display Name: Provider Charge ID
        * * SQL Data Type: nvarchar(100)
        * * Description: Provider-side charge identifier (e.g. Stripe ch_...).`),
    ProviderRefundID: z.string().nullable().describe(`
        * * Field Name: ProviderRefundID
        * * Display Name: Provider Refund ID
        * * SQL Data Type: nvarchar(100)
        * * Description: Provider-side refund identifier when this payment is a provider refund.`),
    ReversesPaymentHeaderID: z.string().nullable().describe(`
        * * Field Name: ReversesPaymentHeaderID
        * * Display Name: Reverses Payment Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)`),
    ReversalReason: z.string().nullable().describe(`
        * * Field Name: ReversalReason
        * * Display Name: Reversal Reason
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Reason this payment reverses another (required by validation when ReversesPaymentHeaderID is set).`),
    Status: z.union([z.literal('Captured'), z.literal('Disputed'), z.literal('Failed'), z.literal('Pending'), z.literal('Refunded')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Pending
    * * Value List Type: List
    * * Possible Values 
    *   * Captured
    *   * Disputed
    *   * Failed
    *   * Pending
    *   * Refunded
        * * Description: Pending | Captured | Failed | Refunded | Disputed. Financial fields freeze at Captured (DB trigger); corrections via reversal payments.`),
    JournalEntryID: z.string().nullable().describe(`
        * * Field Name: JournalEntryID
        * * Display Name: Journal Entry
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Journal Entries (vwJournalEntries.ID)
        * * Description: FK to the __mj_BizAppsAccounting.JournalEntry booked at capture. Never cleared or replaced once set (trigger).`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Customer-facing description / memo.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Internal notes.`),
    IdempotencyKey: z.string().nullable().describe(`
        * * Field Name: IdempotencyKey
        * * Display Name: Idempotency Key
        * * SQL Data Type: nvarchar(200)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    ReversalSource: z.union([z.literal('BankReturn'), z.literal('Refund')]).nullable().describe(`
        * * Field Name: ReversalSource
        * * Display Name: Reversal Source
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * BankReturn
    *   * Refund
        * * Description: Who took the money back on a reversal: Refund (the seller chose to, via Orders.RefundPayment) or BankReturn (the bank reversed a debit). Set on every reversal and on nothing else. A bank return removes payment-gated access; a refund does not.`),
    ReceivingCompany: z.string().nullable().describe(`
        * * Field Name: ReceivingCompany
        * * Display Name: Receiving Company Name
        * * SQL Data Type: nvarchar(50)`),
    BillToPerson: z.string().nullable().describe(`
        * * Field Name: BillToPerson
        * * Display Name: Bill To Person Name
        * * SQL Data Type: nvarchar(250)`),
    BillToOrganization: z.string().nullable().describe(`
        * * Field Name: BillToOrganization
        * * Display Name: Bill To Organization Name
        * * SQL Data Type: nvarchar(255)`),
    PaymentType: z.string().nullable().describe(`
        * * Field Name: PaymentType
        * * Display Name: Payment Type Name
        * * SQL Data Type: nvarchar(200)`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider Name
        * * SQL Data Type: nvarchar(200)`),
    PaymentIntent: z.string().nullable().describe(`
        * * Field Name: PaymentIntent
        * * Display Name: Payment Intent
        * * SQL Data Type: nvarchar(100)`),
    PaymentDetail: z.string().nullable().describe(`
        * * Field Name: PaymentDetail
        * * Display Name: Payment Detail
        * * SQL Data Type: char(4)`),
    ReversesPaymentHeader: z.string().nullable().describe(`
        * * Field Name: ReversesPaymentHeader
        * * Display Name: Reverses Payment Header
        * * SQL Data Type: nvarchar(40)`),
    JournalEntry: z.string().nullable().describe(`
        * * Field Name: JournalEntry
        * * Display Name: Journal Entry Name
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersPaymentHeaderEntityType = z.infer<typeof mjBizAppsOrdersPaymentHeaderSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Intents
 */
export const mjBizAppsOrdersPaymentIntentSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentProviderID: z.string().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)`),
    ProviderIntentID: z.string().describe(`
        * * Field Name: ProviderIntentID
        * * Display Name: Provider Intent ID
        * * SQL Data Type: nvarchar(100)
        * * Description: Provider-side intent identifier (e.g. Stripe pi_...). Unique.`),
    Status: z.union([z.literal('Canceled'), z.literal('Failed'), z.literal('Processing'), z.literal('RequiresPayment'), z.literal('Succeeded')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(30)
    * * Value List Type: List
    * * Possible Values 
    *   * Canceled
    *   * Failed
    *   * Processing
    *   * RequiresPayment
    *   * Succeeded
        * * Description: RequiresPayment | Processing | Succeeded | Canceled | Failed. Mirrors the provider lifecycle.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: Amount being collected.`),
    OrderHeaderID: z.string().nullable().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    BillToPersonID: z.string().nullable().describe(`
        * * Field Name: BillToPersonID
        * * Display Name: Bill To Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    BillToOrganizationID: z.string().nullable().describe(`
        * * Field Name: BillToOrganizationID
        * * Display Name: Bill To Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: FK to __mj_BizAppsCommon.Organization — the organization being collected from (D65).`),
    ProviderEventID: z.string().nullable().describe(`
        * * Field Name: ProviderEventID
        * * Display Name: Provider Event ID
        * * SQL Data Type: nvarchar(100)
        * * Description: Last processed provider webhook event id — the idempotency key (unique when present).`),
    LastEventAt: z.date().nullable().describe(`
        * * Field Name: LastEventAt
        * * Display Name: Last Event At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp of the last provider event applied to this intent.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider
        * * SQL Data Type: nvarchar(200)`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    BillToPerson: z.string().nullable().describe(`
        * * Field Name: BillToPerson
        * * Display Name: Bill To Person Name
        * * SQL Data Type: nvarchar(250)`),
    BillToOrganization: z.string().nullable().describe(`
        * * Field Name: BillToOrganization
        * * Display Name: Bill To Organization Name
        * * SQL Data Type: nvarchar(255)`),
});

export type mjBizAppsOrdersPaymentIntentEntityType = z.infer<typeof mjBizAppsOrdersPaymentIntentSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Lines
 */
export const mjBizAppsOrdersPaymentLineSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentHeaderID: z.string().describe(`
        * * Field Name: PaymentHeaderID
        * * Display Name: Payment Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)`),
    OrderHeaderID: z.string().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    OrderLineID: z.string().nullable().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: Amount of the payment applied to this order (<> 0; negative when applying a credit memo).`),
    AllocatedAt: z.date().describe(`
        * * Field Name: AllocatedAt
        * * Display Name: Allocated At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp when this application was made.`),
    AllocatedByUserID: z.string().nullable().describe(`
        * * Field Name: AllocatedByUserID
        * * Display Name: Allocated By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)`),
    BookedAt: z.date().nullable().describe(`
        * * Field Name: BookedAt
        * * Display Name: Booked At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp when this allocation's journal entries were written; NULL until booked. Not a JournalEntryID: one payment line produces one entry PER COMPANY owning a line on the order it settles, so there is no single entry to point at — the entries are found via accounting's provenance pair (LinkedEntityID = Payment Lines, LinkedRecordID = this row). Idempotency key: checked before booking so a re-save never doubles the cash leg.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    OrderHeaderPaymentScheduleID: z.string().nullable().describe(`
        * * Field Name: OrderHeaderPaymentScheduleID
        * * Display Name: Order Header Payment Schedule ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
        * * Description: The instalment this allocation settles, when the payer said which one ("this is for the 2027 payment"). NULL applies the money to the order as a whole, oldest instalment first. Frozen with the rest of the allocation once the payment is Captured.`),
    PaymentHeader: z.string().nullable().describe(`
        * * Field Name: PaymentHeader
        * * Display Name: Payment Header
        * * SQL Data Type: nvarchar(40)`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    AllocatedByUser: z.string().nullable().describe(`
        * * Field Name: AllocatedByUser
        * * Display Name: Allocated By User
        * * SQL Data Type: nvarchar(100)`),
    OrderHeaderPaymentSchedule: z.string().nullable().describe(`
        * * Field Name: OrderHeaderPaymentSchedule
        * * Display Name: Order Header Payment Schedule
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersPaymentLineEntityType = z.infer<typeof mjBizAppsOrdersPaymentLineSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Provider Prices
 */
export const mjBizAppsOrdersPaymentProviderPriceSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentProviderID: z.string().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
        * * Description: The payment provider (gateway account) the price belongs to.`),
    ProviderPriceID: z.string().describe(`
        * * Field Name: ProviderPriceID
        * * Display Name: Provider Price ID
        * * SQL Data Type: nvarchar(255)
        * * Description: The gateway's own price id (for Stripe, price_...). Unique per provider.`),
    ProductID: z.string().describe(`
        * * Field Name: ProductID
        * * Display Name: Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
        * * Description: The Orders product an order created from a charge for this price carries.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(255)
        * * Description: What the price is, in the gateway's or finance's words, for the people maintaining the map. Not read by code.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether the map is used. An inactive row creates no orders, as if the price were unmapped.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    UseForNewSubscriptions: z.boolean().describe(`
        * * Field Name: UseForNewSubscriptions
        * * Display Name: Use For New Subscriptions
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: The price a new gateway-billed subscription to this product is created on. At most one active row per provider and product. Other active rows still map charges to the product (unmatched charges) but are never used for new subscriptions.`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider Name
        * * SQL Data Type: nvarchar(200)`),
    Product: z.string().nullable().describe(`
        * * Field Name: Product
        * * Display Name: Product Name
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersPaymentProviderPriceEntityType = z.infer<typeof mjBizAppsOrdersPaymentProviderPriceSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Provider Sync States
 */
export const mjBizAppsOrdersPaymentProviderSyncStateSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentProviderID: z.string().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
        * * Description: The provider row (rail + company) this watermark belongs to.`),
    ObjectName: z.string().describe(`
        * * Field Name: ObjectName
        * * Display Name: Object Name
        * * SQL Data Type: nvarchar(100)
        * * Description: The rail object polled, e.g. receivable-payments.`),
    Watermark: z.string().nullable().describe(`
        * * Field Name: Watermark
        * * Display Name: Watermark
        * * SQL Data Type: nvarchar(100)
        * * Description: The rail's max updatedTime seen on the last clean pass (ISO). The next pass reads from one day before it; dedupe is by payment id.`),
    LastPolledAt: z.date().nullable().describe(`
        * * Field Name: LastPolledAt
        * * Display Name: Last Polled At
        * * SQL Data Type: datetimeoffset
        * * Description: When the last pass started.`),
    LastSucceededAt: z.date().nullable().describe(`
        * * Field Name: LastSucceededAt
        * * Display Name: Last Succeeded At
        * * SQL Data Type: datetimeoffset
        * * Description: When the last pass completed without a fault.`),
    LastError: z.string().nullable().describe(`
        * * Field Name: LastError
        * * Display Name: Last Error
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The fault that stopped the last pass, if any.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersPaymentProviderSyncStateEntityType = z.infer<typeof mjBizAppsOrdersPaymentProviderSyncStateSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Provider Types
 */
export const mjBizAppsOrdersPaymentProviderTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    DriverClass: z.string().nullable().describe(`
        * * Field Name: DriverClass
        * * Display Name: Driver Class
        * * SQL Data Type: nvarchar(200)`),
    SupportsTokenization: z.boolean().describe(`
        * * Field Name: SupportsTokenization
        * * Display Name: Supports Tokenization
        * * SQL Data Type: bit
        * * Default Value: 0`),
    SupportsRefund: z.boolean().describe(`
        * * Field Name: SupportsRefund
        * * Display Name: Supports Refund
        * * SQL Data Type: bit
        * * Default Value: 0`),
    SupportsWebhooks: z.boolean().describe(`
        * * Field Name: SupportsWebhooks
        * * Display Name: Supports Webhooks
        * * SQL Data Type: bit
        * * Default Value: 0`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    SupportsSubscriptionBilling: z.boolean().describe(`
        * * Field Name: SupportsSubscriptionBilling
        * * Display Name: Supports Subscription Billing
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Whether the gateway can bill a subscription itself: charge the card each period and send its own receipts. Orders creates a gateway subscription only for a provider whose type supports it and whose account has BillsSubscriptions set.`),
});

export type mjBizAppsOrdersPaymentProviderTypeEntityType = z.infer<typeof mjBizAppsOrdersPaymentProviderTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Providers
 */
export const mjBizAppsOrdersPaymentProviderSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentProviderTypeID: z.string().describe(`
        * * Field Name: PaymentProviderTypeID
        * * Display Name: Payment Provider Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Provider Types (vwPaymentProviderTypes.ID)`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Display name of this provider account.`),
    CredentialsRef: z.string().nullable().describe(`
        * * Field Name: CredentialsRef
        * * Display Name: Credentials Reference
        * * SQL Data Type: nvarchar(200)
        * * Description: MJ Credentials engine key referencing the provider credentials. NEVER a secret value at rest.`),
    IsLiveMode: z.boolean().describe(`
        * * Field Name: IsLiveMode
        * * Display Name: Is Live Mode
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Whether this account points at the provider's live environment (vs test/sandbox).`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether this provider account is active.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    CompanyIntegrationID: z.string().nullable().describe(`
        * * Field Name: CompanyIntegrationID
        * * Display Name: Company Integration ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Company Integrations (vwCompanyIntegrations.ID)
        * * Description: The MJ Company Integration whose connector and credential this provider uses (Bill.com). NULL for providers that resolve credentials through CredentialsRef. A pointer, never a secret.`),
    BillsSubscriptions: z.boolean().describe(`
        * * Field Name: BillsSubscriptions
        * * Display Name: Bills Subscriptions
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Whether this account bills the auto-renewing subscriptions sold through it. When set and the type supports it, Orders creates a gateway subscription after the first payment, and the gateway charges each renewal. Turning it off stops new ones only: a subscription already billed by the gateway keeps being skipped by Orders' renewal jobs.`),
    PaymentProviderType: z.string().nullable().describe(`
        * * Field Name: PaymentProviderType
        * * Display Name: Provider Type
        * * SQL Data Type: nvarchar(200)`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
    CompanyIntegration: z.string().nullable().describe(`
        * * Field Name: CompanyIntegration
        * * Display Name: Company Integration
        * * SQL Data Type: nvarchar(255)`),
});

export type mjBizAppsOrdersPaymentProviderEntityType = z.infer<typeof mjBizAppsOrdersPaymentProviderSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Sequences
 */
export const mjBizAppsOrdersPaymentSequenceSchema = z.object({
    ID: z.number().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: int
        * * Default Value: 1`),
    NextSequenceNumber: z.number().describe(`
        * * Field Name: NextSequenceNumber
        * * Display Name: Next Sequence Number
        * * SQL Data Type: int
        * * Default Value: 1
        * * Description: The next payment sequence number to assign.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersPaymentSequenceEntityType = z.infer<typeof mjBizAppsOrdersPaymentSequenceSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Terms Types
 */
export const mjBizAppsOrdersPaymentTermsTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Stable machine code (Net30, DueOnReceipt, Prepaid, ...). Unique.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Display name of the payment terms.`),
    NetDays: z.number().describe(`
        * * Field Name: NetDays
        * * Display Name: Net Days
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Days from the posting date to DueDate (0 = due on receipt).`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Optional description of the terms.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether these terms are active and selectable.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersPaymentTermsTypeEntityType = z.infer<typeof mjBizAppsOrdersPaymentTermsTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Types
 */
export const mjBizAppsOrdersPaymentTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    IsReversal: z.boolean().describe(`
        * * Field Name: IsReversal
        * * Display Name: Is Reversal
        * * SQL Data Type: bit
        * * Default Value: 0`),
    RequiresProvider: z.boolean().describe(`
        * * Field Name: RequiresProvider
        * * Display Name: Requires Provider
        * * SQL Data Type: bit
        * * Default Value: 0`),
    RequiresInstrument: z.boolean().describe(`
        * * Field Name: RequiresInstrument
        * * Display Name: Requires Instrument
        * * SQL Data Type: bit
        * * Default Value: 0`),
    RequiresReference: z.boolean().describe(`
        * * Field Name: RequiresReference
        * * Display Name: Requires Reference
        * * SQL Data Type: bit
        * * Default Value: 0`),
    DetailExtensionEntity: z.string().nullable().describe(`
        * * Field Name: DetailExtensionEntity
        * * Display Name: Detail Extension Entity
        * * SQL Data Type: nvarchar(255)`),
    BookProcessingFeeInline: z.boolean().describe(`
        * * Field Name: BookProcessingFeeInline
        * * Display Name: Book Processing Fee Inline
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: When 1, a capture with a processor fee books it as its own journal entry (Dr Processing Fee / Cr Cash). DEFAULT 0: a per-payment fee leg cannot reconcile to a bank statement, because the processor batches into payouts and deducts costs that never attach to any payment - a failed-debit charge, a dispute fee, a monthly platform charge - so the whole processor cost is accrued in the accounting system at month end instead (D82). The fee is still READ from the gateway and still stored on PaymentHeader.ProcessingFeeAmount and NetAmount regardless; this flag decides only whether it becomes a ledger entry. Turn it on only for a tender whose per-payment fee attribution is genuinely needed, and expect to reconcile the difference.`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Active
        * * SQL Data Type: bit
        * * Default Value: 1`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersPaymentTypeEntityType = z.infer<typeof mjBizAppsOrdersPaymentTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Payment Webhook Deliveries
 */
export const mjBizAppsOrdersPaymentWebhookDeliverySchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentProviderID: z.string().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
        * * Description: The configured payment provider whose webhook endpoint received the delivery.`),
    ProviderEventID: z.string().nullable().describe(`
        * * Field Name: ProviderEventID
        * * Display Name: Provider Event ID
        * * SQL Data Type: nvarchar(100)
        * * Description: The gateway's own event id (for Stripe, evt_...). Unique per provider. Null only when the verified body could not be read or carried no id.`),
    EventKind: z.string().nullable().describe(`
        * * Field Name: EventKind
        * * Display Name: Event Kind
        * * SQL Data Type: nvarchar(100)
        * * Description: The gateway's event type, unmapped (for example payment_intent.succeeded or charge.refunded).`),
    PaymentIntentID: z.string().nullable().describe(`
        * * Field Name: PaymentIntentID
        * * Display Name: Payment Intent ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Intents (vwPaymentIntents.ID)
        * * Description: The payment intent Orders opened that this event is about. Null when the event names an intent Orders did not open, or no intent at all.`),
    ProviderIntentID: z.string().nullable().describe(`
        * * Field Name: ProviderIntentID
        * * Display Name: Provider Intent ID
        * * SQL Data Type: nvarchar(100)
        * * Description: The gateway's intent id as the event reported it (for Stripe, pi_...), kept even when Orders has no intent with that id.`),
    ProviderChargeID: z.string().nullable().describe(`
        * * Field Name: ProviderChargeID
        * * Display Name: Provider Charge ID
        * * SQL Data Type: nvarchar(100)
        * * Description: The gateway's charge id as the event reported it (for Stripe, ch_... or py_...), when it named one.`),
    Outcome: z.union([z.literal('AlreadyApplied'), z.literal('Applied'), z.literal('Failed'), z.literal('Ignored'), z.literal('Rejected')]).describe(`
        * * Field Name: Outcome
        * * Display Name: Outcome
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * AlreadyApplied
    *   * Applied
    *   * Failed
    *   * Ignored
    *   * Rejected
        * * Description: What Orders did with the latest delivery of this event. Applied: recorded against the intent. AlreadyApplied: a repeat or out-of-order event, answered without changing anything. Ignored: an event kind Orders does not act on, or an intent it did not open. Rejected: verified but unreadable or without an id. Failed: Orders could not record a valid event and asked the gateway to retry.`),
    ReasonCode: z.string().nullable().describe(`
        * * Field Name: ReasonCode
        * * Display Name: Reason Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Short machine-readable reason for the outcome, for filtering: kind_not_handled, unknown_intent, no_event_id, unreadable, duplicate, out_of_order, apply_failed. Null when the event was applied.`),
    Reason: z.string().nullable().describe(`
        * * Field Name: Reason
        * * Display Name: Reason
        * * SQL Data Type: nvarchar(1000)
        * * Description: The reason for the outcome, in words.`),
    OccurredAt: z.date().nullable().describe(`
        * * Field Name: OccurredAt
        * * Display Name: Occurred At
        * * SQL Data Type: datetimeoffset
        * * Description: When the gateway says the event happened (Stripe's created time). Null when the event did not say.`),
    FirstReceivedAt: z.date().describe(`
        * * Field Name: FirstReceivedAt
        * * Display Name: First Received At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: When Orders first received this event.`),
    LastReceivedAt: z.date().describe(`
        * * Field Name: LastReceivedAt
        * * Display Name: Last Received At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: When Orders last received this event. Differs from FirstReceivedAt when the gateway redelivered it.`),
    DeliveryCount: z.number().describe(`
        * * Field Name: DeliveryCount
        * * Display Name: Delivery Count
        * * SQL Data Type: int
        * * Default Value: 1
        * * Description: How many times the gateway delivered this event.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider
        * * SQL Data Type: nvarchar(200)`),
    PaymentIntent: z.string().nullable().describe(`
        * * Field Name: PaymentIntent
        * * Display Name: Payment Intent
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersPaymentWebhookDeliveryEntityType = z.infer<typeof mjBizAppsOrdersPaymentWebhookDeliverySchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Price List Assignments
 */
export const mjBizAppsOrdersPriceListAssignmentSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PriceListID: z.string().describe(`
        * * Field Name: PriceListID
        * * Display Name: Price List ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Price Lists (vwPriceLists.ID)`),
    OrganizationID: z.string().nullable().describe(`
        * * Field Name: OrganizationID
        * * Display Name: Organization ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)`),
    PersonID: z.string().nullable().describe(`
        * * Field Name: PersonID
        * * Display Name: Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)`),
    Priority: z.number().describe(`
        * * Field Name: Priority
        * * Display Name: Priority
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Breaks the tie when a person's own assignment and their organization's both apply. Higher wins.`),
    StartedAt: z.date().nullable().describe(`
        * * Field Name: StartedAt
        * * Display Name: Started At
        * * SQL Data Type: datetimeoffset`),
    EndedAt: z.date().nullable().describe(`
        * * Field Name: EndedAt
        * * Display Name: Ended At
        * * SQL Data Type: datetimeoffset`),
    Status: z.union([z.literal('Active'), z.literal('Inactive')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive`),
    Comments: z.string().nullable().describe(`
        * * Field Name: Comments
        * * Display Name: Comments
        * * SQL Data Type: nvarchar(MAX)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PriceList: z.string().nullable().describe(`
        * * Field Name: PriceList
        * * Display Name: Price List
        * * SQL Data Type: nvarchar(200)`),
    Organization: z.string().nullable().describe(`
        * * Field Name: Organization
        * * Display Name: Organization
        * * SQL Data Type: nvarchar(255)`),
    Person: z.string().nullable().describe(`
        * * Field Name: Person
        * * Display Name: Person
        * * SQL Data Type: nvarchar(250)`),
});

export type mjBizAppsOrdersPriceListAssignmentEntityType = z.infer<typeof mjBizAppsOrdersPriceListAssignmentSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Price Lists
 */
export const mjBizAppsOrdersPriceListSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Stable machine code. Unique.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Display name.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    EffectiveFrom: z.date().nullable().describe(`
        * * Field Name: EffectiveFrom
        * * Display Name: Effective From
        * * SQL Data Type: date
        * * Description: List validity start.`),
    EffectiveTo: z.date().nullable().describe(`
        * * Field Name: EffectiveTo
        * * Display Name: Effective To
        * * SQL Data Type: date
        * * Description: List validity end.`),
    Status: z.union([z.literal('Active'), z.literal('Inactive')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
        * * Description: Active | Inactive. Deliberately NO CompanyID on this table: every price in a list points at a Product that already carries its company, so a column here would only be an administrative guardrail - and it would force a group-wide member rate to be duplicated per company.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersPriceListEntityType = z.infer<typeof mjBizAppsOrdersPriceListSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Price Tiers
 */
export const mjBizAppsOrdersPriceTierSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    ProductPriceID: z.string().describe(`
        * * Field Name: ProductPriceID
        * * Display Name: Product Price
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Prices (vwProductPrices.ID)`),
    MinQuantity: z.number().describe(`
        * * Field Name: MinQuantity
        * * Display Name: Minimum Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Tier lower bound (inclusive).`),
    MaxQuantity: z.number().nullable().describe(`
        * * Field Name: MaxQuantity
        * * Display Name: Maximum Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Tier upper bound. NULL = unbounded top tier.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(19, 4)
        * * Description: Per-unit (or flat) price within this tier.`),
    SortOrder: z.number().describe(`
        * * Field Name: SortOrder
        * * Display Name: Sort Order
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Display order of tiers.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    ProductPrice: z.string().nullable().describe(`
        * * Field Name: ProductPrice
        * * Display Name: Product Price
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersPriceTierEntityType = z.infer<typeof mjBizAppsOrdersPriceTierSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Product Bundle Items
 */
export const mjBizAppsOrdersProductBundleItemSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    BundleProductID: z.string().describe(`
        * * Field Name: BundleProductID
        * * Display Name: Bundle Product ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    ComponentProductID: z.string().describe(`
        * * Field Name: ComponentProductID
        * * Display Name: Component Product ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    Quantity: z.number().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Default Value: 1
        * * Description: Quantity of the component per one bundle.`),
    PricingMode: z.union([z.literal('Bundled'), z.literal('SumOfParts')]).describe(`
        * * Field Name: PricingMode
        * * Display Name: Pricing Mode
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Bundled
    * * Value List Type: List
    * * Possible Values 
    *   * Bundled
    *   * SumOfParts
        * * Description: Bundled (fixed bundle price, SSP-allocated) | SumOfParts (components price individually).`),
    SortOrder: z.number().describe(`
        * * Field Name: SortOrder
        * * Display Name: Sort Order
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Display order of components within the bundle.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    BundleProduct: z.string().nullable().describe(`
        * * Field Name: BundleProduct
        * * Display Name: Bundle Product
        * * SQL Data Type: nvarchar(200)`),
    ComponentProduct: z.string().nullable().describe(`
        * * Field Name: ComponentProduct
        * * Display Name: Component Product
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersProductBundleItemEntityType = z.infer<typeof mjBizAppsOrdersProductBundleItemSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Product Categories
 */
export const mjBizAppsOrdersProductCategorySchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: The company that owns this category tree (D7). No shared/global categories. FK to __mj.Company.`),
    Code: z.string().nullable().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Stable machine code for the category. Unique when present.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Display name of the category.`),
    ParentProductCategoryID: z.string().nullable().describe(`
        * * Field Name: ParentProductCategoryID
        * * Display Name: Parent Category ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Optional description of the category.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether this category is active and selectable.`),
    DefaultIsTaxable: z.boolean().nullable().describe(`
        * * Field Name: DefaultIsTaxable
        * * Display Name: Default Is Taxable
        * * SQL Data Type: bit
        * * Description: Default taxability for products in this category (D73). NULL means the walk continues to this category's PARENT, then upward to the root, and only then to the product type. Taxability resolves product -> category -> ancestors -> type, most specific wins - the same walk GL accounts use.`),
    DefaultTaxCategory: z.string().nullable().describe(`
        * * Field Name: DefaultTaxCategory
        * * Display Name: Default Tax Category
        * * SQL Data Type: nvarchar(50)
        * * Description: Default taxability key for products in this category, matched against accounting's TaxRate.TaxCategory. NULL means the walk continues up the category tree and then to the product type.`),
    DefaultEntitlementGrantTiming: z.union([z.literal('OnActivation'), z.literal('OnConfirm'), z.literal('OnFirstPayment'), z.literal('OnPaidInFull')]).nullable().describe(`
        * * Field Name: DefaultEntitlementGrantTiming
        * * Display Name: Default Entitlement Grant Timing
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * OnActivation
    *   * OnConfirm
    *   * OnFirstPayment
    *   * OnPaidInFull`),
    DefaultEntitlementQuantityMode: z.union([z.literal('Flat'), z.literal('PerUnit')]).nullable().describe(`
        * * Field Name: DefaultEntitlementQuantityMode
        * * Display Name: Default Entitlement Quantity Mode
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Flat
    *   * PerUnit`),
    DefaultEntitlementValidityMode: z.union([z.literal('EventWindow'), z.literal('FixedDuration'), z.literal('Perpetual'), z.literal('SubscriptionTerm')]).nullable().describe(`
        * * Field Name: DefaultEntitlementValidityMode
        * * Display Name: Default Entitlement Validity Mode
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PricingDriverClass: z.string().nullable().describe(`
        * * Field Name: PricingDriverClass
        * * Display Name: Pricing Driver Class
        * * SQL Data Type: nvarchar(255)
        * * Description: ClassFactory key of a BasePriceResolver subclass for every product in this category (and, unless overridden, its child categories), or NULL. See Product.PricingDriverClass for the resolution order.`),
    RenewalIncreasePercent: z.number().nullable().describe(`
        * * Field Name: RenewalIncreasePercent
        * * Display Name: Renewal Increase Percent
        * * SQL Data Type: decimal(7, 4)
        * * Description: Percent added to a subscription's price when it renews, for every product in this category and its child categories. NULL means inherit from the parent category, then the company's OrderCompanyPolicy. A subscription or product value overrides it.`),
    RequiresSaleApproval: z.boolean().nullable().describe(`
        * * Field Name: RequiresSaleApproval
        * * Display Name: Requires Sale Approval
        * * SQL Data Type: bit
        * * Description: When true, every line for a product in this category holds its order at confirm until an approved concession, decided by the ConcessionLimit rule's approving role, covers it. NULL means inherit from the next level: the parent category, then the product type. A product's own value overrides this.`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
    ParentProductCategory: z.string().nullable().describe(`
        * * Field Name: ParentProductCategory
        * * Display Name: Parent Category
        * * SQL Data Type: nvarchar(200)`),
    RootParentProductCategoryID: z.string().nullable().describe(`
        * * Field Name: RootParentProductCategoryID
        * * Display Name: Root Parent Product Category ID
        * * SQL Data Type: uniqueidentifier`),
    ParentProductCategoryIDDepth: z.number().nullable().describe(`
        * * Field Name: ParentProductCategoryIDDepth
        * * Display Name: Parent Product Category ID Depth
        * * SQL Data Type: int`),
    ParentProductCategoryIDPath: z.string().nullable().describe(`
        * * Field Name: ParentProductCategoryIDPath
        * * Display Name: Parent Product Category ID Path
        * * SQL Data Type: nvarchar(MAX)`),
    ParentProductCategoryIDIsLeaf: z.boolean().nullable().describe(`
        * * Field Name: ParentProductCategoryIDIsLeaf
        * * Display Name: Parent Product Category ID Is Leaf
        * * SQL Data Type: bit`),
    ParentProductCategoryIDChildCount: z.number().nullable().describe(`
        * * Field Name: ParentProductCategoryIDChildCount
        * * Display Name: Parent Product Category ID Child Count
        * * SQL Data Type: int`),
});

export type mjBizAppsOrdersProductCategoryEntityType = z.infer<typeof mjBizAppsOrdersProductCategorySchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Product Entitlements
 */
export const mjBizAppsOrdersProductEntitlementSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    ProductID: z.string().describe(`
        * * Field Name: ProductID
        * * Display Name: Product ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    EntitlementType: z.union([z.literal('AccessLevel'), z.literal('Custom'), z.literal('Feature'), z.literal('ResourceQuantity')]).describe(`
        * * Field Name: EntitlementType
        * * Display Name: Entitlement Type
        * * SQL Data Type: nvarchar(40)
    * * Value List Type: List
    * * Possible Values 
    *   * AccessLevel
    *   * Custom
    *   * Feature
    *   * ResourceQuantity
        * * Description: Feature | AccessLevel | ResourceQuantity | Custom.`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Entitlement Code
        * * SQL Data Type: nvarchar(80)
        * * Description: Machine key consumed by downstream apps (unique per product).`),
    Name: z.string().nullable().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Display name of the entitlement.`),
    Quantity: z.number().nullable().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Granted quantity for ResourceQuantity entitlements (e.g. 100 GB, 5 seats).`),
    UnitOfMeasure: z.string().nullable().describe(`
        * * Field Name: UnitOfMeasure
        * * Display Name: Unit of Measure
        * * SQL Data Type: nvarchar(40)
        * * Description: Unit for Quantity (GB, seats, hours, ...).`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether this entitlement is currently granted by new purchases.`),
    ValidityMode: z.union([z.literal('EventWindow'), z.literal('FixedDuration'), z.literal('Perpetual'), z.literal('SubscriptionTerm')]).nullable().describe(`
        * * Field Name: ValidityMode
        * * Display Name: Validity Mode
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm`),
    ValidityDurationDays: z.number().nullable().describe(`
        * * Field Name: ValidityDurationDays
        * * Display Name: Validity Duration (Days)
        * * SQL Data Type: int`),
    AccessLeadHours: z.number().nullable().describe(`
        * * Field Name: AccessLeadHours
        * * Display Name: Access Lead Hours
        * * SQL Data Type: int`),
    AccessLagHours: z.number().nullable().describe(`
        * * Field Name: AccessLagHours
        * * Display Name: Access Lag Hours
        * * SQL Data Type: int`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    ChoiceGroupKey: z.string().nullable().describe(`
        * * Field Name: ChoiceGroupKey
        * * Display Name: Choice Group Key
        * * SQL Data Type: nvarchar(100)
        * * Description: With ChoiceOptionValue, makes this entitlement conditional: it is granted only on an order line that carries this choice (an OrderLineChoice row with this GroupKey and OptionValue). NULL grants it on every line of the product.`),
    ChoiceOptionValue: z.string().nullable().describe(`
        * * Field Name: ChoiceOptionValue
        * * Display Name: Choice Option Value
        * * SQL Data Type: nvarchar(100)
        * * Description: The option value, within ChoiceGroupKey, that the line must carry for this entitlement to be granted. Set together with ChoiceGroupKey or not at all.`),
    Product: z.string().nullable().describe(`
        * * Field Name: Product
        * * Display Name: Product Name
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersProductEntitlementEntityType = z.infer<typeof mjBizAppsOrdersProductEntitlementSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Product Prices
 */
export const mjBizAppsOrdersProductPriceSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    ProductID: z.string().nullable().describe(`
        * * Field Name: ProductID
        * * Display Name: Product ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    PriceListID: z.string().nullable().describe(`
        * * Field Name: PriceListID
        * * Display Name: Price List ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Price Lists (vwPriceLists.ID)
        * * Description: The list this rule belongs to. NULL means the product's BASE price, which is what a customer with no price-list assignment resolves to.`),
    PricingModel: z.union([z.literal('Flat'), z.literal('Package'), z.literal('PerUnit'), z.literal('Tiered'), z.literal('Usage'), z.literal('Volume')]).describe(`
        * * Field Name: PricingModel
        * * Display Name: Pricing Model
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Flat
    * * Value List Type: List
    * * Possible Values 
    *   * Flat
    *   * Package
    *   * PerUnit
    *   * Tiered
    *   * Usage
    *   * Volume
        * * Description: Flat | PerUnit | Tiered | Volume | Package | Usage.`),
    FeeType: z.union([z.literal('Overage'), z.literal('Recurring'), z.literal('Setup'), z.literal('Standard')]).describe(`
        * * Field Name: FeeType
        * * Display Name: Fee Type
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Standard
    * * Value List Type: List
    * * Possible Values 
    *   * Overage
    *   * Recurring
    *   * Setup
    *   * Standard
        * * Description: Standard | Setup | Recurring | Overage.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(19, 4)
        * * Description: Base/flat amount; tier detail lives in PriceTier.`),
    UnitOfMeasure: z.string().nullable().describe(`
        * * Field Name: UnitOfMeasure
        * * Display Name: Unit Of Measure
        * * SQL Data Type: nvarchar(40)
        * * Description: Pricing unit (each, month, hour, GB, seat, ...).`),
    PackageQuantity: z.number().nullable().describe(`
        * * Field Name: PackageQuantity
        * * Display Name: Package Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Package model only: this many units for Amount (twelve for the price of ten).`),
    MinQuantity: z.number().nullable().describe(`
        * * Field Name: MinQuantity
        * * Display Name: Minimum Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Minimum quantity this price applies to.`),
    MaxQuantity: z.number().nullable().describe(`
        * * Field Name: MaxQuantity
        * * Display Name: Maximum Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Maximum quantity this price applies to.`),
    EffectiveFrom: z.date().describe(`
        * * Field Name: EffectiveFrom
        * * Display Name: Effective From
        * * SQL Data Type: date
        * * Description: Price validity start.`),
    EffectiveTo: z.date().nullable().describe(`
        * * Field Name: EffectiveTo
        * * Display Name: Effective To
        * * SQL Data Type: date
        * * Description: Price validity end.`),
    RecurrenceMonths: z.string().nullable().describe(`
        * * Field Name: RecurrenceMonths
        * * Display Name: Recurrence Months
        * * SQL Data Type: nvarchar(40)
        * * Description: Comma-separated month numbers this rule applies in, e.g. '11,12' for a winter rate. Evaluated in TypeScript and never filtered in SQL, which is why it is a string rather than a child table.`),
    RecurrenceDaysOfWeek: z.string().nullable().describe(`
        * * Field Name: RecurrenceDaysOfWeek
        * * Display Name: Recurrence Days Of Week
        * * SQL Data Type: nvarchar(20)
        * * Description: Comma-separated ISO day numbers (Monday=1) this rule applies on.`),
    RecurrenceDayOfMonthMin: z.number().nullable().describe(`
        * * Field Name: RecurrenceDayOfMonthMin
        * * Display Name: Recurrence Day Of Month Min
        * * SQL Data Type: tinyint
        * * Description: Start of a day-of-month window, for rules like 'the first week of any month'.`),
    RecurrenceDayOfMonthMax: z.number().nullable().describe(`
        * * Field Name: RecurrenceDayOfMonthMax
        * * Display Name: Recurrence Day Of Month Max
        * * SQL Data Type: tinyint
        * * Description: End of the day-of-month window.`),
    TimeOfDayStart: z.date().nullable().describe(`
        * * Field Name: TimeOfDayStart
        * * Display Name: Time Of Day Start
        * * SQL Data Type: time
        * * Description: Start of a daily window, in the OWNING COMPANY's timezone. Left unstated, a happy-hour rate would run at the wrong hour for every entity but one.`),
    TimeOfDayEnd: z.date().nullable().describe(`
        * * Field Name: TimeOfDayEnd
        * * Display Name: Time Of Day End
        * * SQL Data Type: time
        * * Description: End of the daily window, in the owning company's timezone.`),
    Priority: z.number().describe(`
        * * Field Name: Priority
        * * Display Name: Priority
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Disambiguates overlapping rules; highest wins. Two applicable rules sharing a priority are refused at write time.`),
    Status: z.union([z.literal('Active'), z.literal('Inactive')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
        * * Description: Active | Inactive. Only Active rules resolve.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Why this rule exists, in words - the thing nobody can reconstruct from the predicates a year later.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(100)
        * * Description: Staff-facing name of this price (Member, Non-member, Early bird). Unique per product or per category.`),
    ProductCategoryID: z.string().nullable().describe(`
        * * Field Name: ProductCategoryID
        * * Display Name: Product Category ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)
        * * Description: When set, this price hangs on a Product Category and is inherited by products in that tree unless a same-Name row exists on the product. Exactly one of ProductID or ProductCategoryID.`),
    Applicability: z.string().nullable().describe(`
        * * Field Name: Applicability
        * * Display Name: Applicability
        * * SQL Data Type: nvarchar(MAX)
        * * Description: CompositeFilterDescriptor JSON (Kendo / mj-filter-builder). Null = always applies. Field names are Source.Field (e.g. BillToOrganization.Type). Evaluated in memory against Order, Product, bill-to/ship-to Person/Organization/Address.`),
    Product: z.string().nullable().describe(`
        * * Field Name: Product
        * * Display Name: Product
        * * SQL Data Type: nvarchar(200)`),
    PriceList: z.string().nullable().describe(`
        * * Field Name: PriceList
        * * Display Name: Price List
        * * SQL Data Type: nvarchar(200)`),
    ProductCategory: z.string().nullable().describe(`
        * * Field Name: ProductCategory
        * * Display Name: Product Category
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersProductPriceEntityType = z.infer<typeof mjBizAppsOrdersProductPriceSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Product Types
 */
export const mjBizAppsOrdersProductTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().nullable().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Stable machine code (Event, Membership, PhysicalGood, ...). Unique when present; seeded types carry codes.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(100)
        * * Description: Display name of the product type. Unique.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Optional description of the product type.`),
    RequiresFulfillment: z.boolean().describe(`
        * * Field Name: RequiresFulfillment
        * * Display Name: Requires Fulfillment
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: When 1, orders containing products of this type hold at Posted until a fulfiller marks every such line Fulfilled; when no line requires fulfillment the order auto-advances to Fulfilled.`),
    DefaultRevenueRecognitionTypeID: z.string().nullable().describe(`
        * * Field Name: DefaultRevenueRecognitionTypeID
        * * Display Name: Default Revenue Recognition Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Revenue Recognition Types (vwRevenueRecognitionTypes.ID)`),
    DefaultIsTaxable: z.boolean().describe(`
        * * Field Name: DefaultIsTaxable
        * * Display Name: Default Is Taxable
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Default taxability stamped onto new products of this type.`),
    DefaultTaxCategory: z.string().nullable().describe(`
        * * Field Name: DefaultTaxCategory
        * * Display Name: Default Tax Category
        * * SQL Data Type: nvarchar(50)
        * * Description: Default taxability key for products of this type - the backstop of the taxability walk, used when neither the product nor its category names one.`),
    DefaultSubscriptionTypeID: z.string().nullable().describe(`
        * * Field Name: DefaultSubscriptionTypeID
        * * Display Name: Default Subscription Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Types (vwSubscriptionTypes.ID)`),
    ProductExtensionEntity: z.string().nullable().describe(`
        * * Field Name: ProductExtensionEntity
        * * Display Name: Product Extension Entity
        * * SQL Data Type: nvarchar(255)
        * * Description: MJ entity name of the IsA Product-level extension for this type (e.g. MJ_BizApps_Orders: Event Products). NULL = no extension (BO-D37).`),
    OrderLineExtensionEntity: z.string().nullable().describe(`
        * * Field Name: OrderLineExtensionEntity
        * * Display Name: Order Line Extension Entity
        * * SQL Data Type: nvarchar(255)
        * * Description: MJ entity name of the IsA OrderLine-level extension for this type (e.g. MJ_BizApps_Orders: Event Order Lines). NULL = no extension (BO-D37).`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether this type is active and selectable.`),
    DefaultEntitlementGrantTiming: z.union([z.literal('OnActivation'), z.literal('OnConfirm'), z.literal('OnFirstPayment'), z.literal('OnPaidInFull')]).describe(`
        * * Field Name: DefaultEntitlementGrantTiming
        * * Display Name: Default Entitlement Grant Timing
        * * SQL Data Type: nvarchar(20)
        * * Default Value: OnConfirm
    * * Value List Type: List
    * * Possible Values 
    *   * OnActivation
    *   * OnConfirm
    *   * OnFirstPayment
    *   * OnPaidInFull`),
    DefaultEntitlementQuantityMode: z.union([z.literal('Flat'), z.literal('PerUnit')]).describe(`
        * * Field Name: DefaultEntitlementQuantityMode
        * * Display Name: Default Entitlement Quantity Mode
        * * SQL Data Type: nvarchar(20)
        * * Default Value: PerUnit
    * * Value List Type: List
    * * Possible Values 
    *   * Flat
    *   * PerUnit`),
    DefaultEntitlementValidityMode: z.union([z.literal('EventWindow'), z.literal('FixedDuration'), z.literal('Perpetual'), z.literal('SubscriptionTerm')]).describe(`
        * * Field Name: DefaultEntitlementValidityMode
        * * Display Name: Default Entitlement Validity Mode
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Perpetual
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PricingDriverClass: z.string().nullable().describe(`
        * * Field Name: PricingDriverClass
        * * Display Name: Pricing Driver Class
        * * SQL Data Type: nvarchar(255)
        * * Description: ClassFactory key of a BasePriceResolver subclass for every product of this type, or NULL. The natural home for behaviour-wide pricing such as usage metering.`),
    Configuration: z.string().nullable().describe(`
        * * Field Name: Configuration
        * * Display Name: Configuration
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Extensible JSON configuration for this product type including customUI (js, css, theme, componentOverrideKey), unitMode, allowQuantity, and fieldOverrides.`),
    RequiresSaleApproval: z.boolean().nullable().describe(`
        * * Field Name: RequiresSaleApproval
        * * Display Name: Requires Sale Approval
        * * SQL Data Type: bit
        * * Description: When true, every line for a product of this type holds its order at confirm until an approved concession, decided by the ConcessionLimit rule's approving role, covers it: the requester's own Sales Authority never approves it. For products priced per engagement, such as professional services or custom scope. NULL means not required. A product category or the product itself overrides this.`),
    DefaultRevenueRecognitionType: z.string().nullable().describe(`
        * * Field Name: DefaultRevenueRecognitionType
        * * Display Name: Default Revenue Recognition Type
        * * SQL Data Type: nvarchar(200)`),
    DefaultSubscriptionType: z.string().nullable().describe(`
        * * Field Name: DefaultSubscriptionType
        * * Display Name: Default Subscription Type
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersProductTypeEntityType = z.infer<typeof mjBizAppsOrdersProductTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Products
 */
export const mjBizAppsOrdersProductSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Display name of the product.`),
    SKU: z.string().nullable().describe(`
        * * Field Name: SKU
        * * Display Name: SKU
        * * SQL Data Type: nvarchar(80)
        * * Description: Stock-keeping unit / product code. Unique when present.`),
    ProductTypeID: z.string().describe(`
        * * Field Name: ProductTypeID
        * * Display Name: Product Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Types (vwProductTypes.ID)`),
    ProductCategoryID: z.string().describe(`
        * * Field Name: ProductCategoryID
        * * Display Name: Product Category
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: The company whose revenue this product accrues to — the SOURCE OF TRUTH for order-line ownership (D6). Stamped onto OrderLine.CompanyID at line save. GL routing is via accounting's GLAccountLink, anchored at this company (D5).`),
    Status: z.union([z.literal('Active'), z.literal('Discontinued'), z.literal('Draft'), z.literal('EOL')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Draft
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Discontinued
    *   * Draft
    *   * EOL
        * * Description: Draft | Active | Discontinued | EOL — catalog lifecycle. Data-only until the catalog engine gates ordering on it.`),
    SuccessorProductID: z.string().nullable().describe(`
        * * Field Name: SuccessorProductID
        * * Display Name: Successor Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    AvailableFrom: z.date().nullable().describe(`
        * * Field Name: AvailableFrom
        * * Display Name: Available From
        * * SQL Data Type: date
        * * Description: First date the product may be sold.`),
    AvailableTo: z.date().nullable().describe(`
        * * Field Name: AvailableTo
        * * Display Name: Available To
        * * SQL Data Type: date
        * * Description: Last date the product may be sold.`),
    RevenueRecognitionTypeID: z.string().describe(`
        * * Field Name: RevenueRecognitionTypeID
        * * Display Name: Revenue Recognition Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Revenue Recognition Types (vwRevenueRecognitionTypes.ID)
        * * Description: HOW revenue for this product is earned (plan D43). Resolves to a pluggable driver via RevenueRecognitionType.DriverClass; the driver returns a schedule and the order entity turns it into forward-dated journal entries.`),
    StandaloneSellingPrice: z.number().nullable().describe(`
        * * Field Name: StandaloneSellingPrice
        * * Display Name: Standalone Selling Price
        * * SQL Data Type: decimal(19, 4)
        * * Description: DEPRECATED — do not use as a list price or quote. What someone pays is MJ_BizApps_Orders: Product Prices (Name, Amount, Applicability). Bundle SSP allocation already reads those rows. Column retained so historical SPs and existing data still validate; do not populate it for new products.`),
    SubscriptionTypeID: z.string().nullable().describe(`
        * * Field Name: SubscriptionTypeID
        * * Display Name: Subscription Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Types (vwSubscriptionTypes.ID)`),
    IsTaxable: z.boolean().nullable().describe(`
        * * Field Name: IsTaxable
        * * Display Name: Is Taxable
        * * SQL Data Type: bit
        * * Description: Whether this product is subject to tax (tax subsystem lands at O4).`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Optional description of the product.`),
    TaxCategory: z.string().nullable().describe(`
        * * Field Name: TaxCategory
        * * Display Name: Tax Category
        * * SQL Data Type: nvarchar(50)
        * * Description: Taxability key, matched against accounting's TaxRate.TaxCategory. A string rather than a lookup table because accounting already keys taxability by string, and a table here would need syncing to it and could drift.`),
    EntitlementGrantTiming: z.union([z.literal('OnActivation'), z.literal('OnConfirm'), z.literal('OnFirstPayment'), z.literal('OnPaidInFull')]).nullable().describe(`
        * * Field Name: EntitlementGrantTiming
        * * Display Name: Entitlement Grant Timing
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * OnActivation
    *   * OnConfirm
    *   * OnFirstPayment
    *   * OnPaidInFull`),
    EntitlementQuantityMode: z.union([z.literal('Flat'), z.literal('PerUnit')]).nullable().describe(`
        * * Field Name: EntitlementQuantityMode
        * * Display Name: Entitlement Quantity Mode
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Flat
    *   * PerUnit`),
    EntitlementValidityMode: z.union([z.literal('EventWindow'), z.literal('FixedDuration'), z.literal('Perpetual'), z.literal('SubscriptionTerm')]).nullable().describe(`
        * * Field Name: EntitlementValidityMode
        * * Display Name: Entitlement Validity Mode
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PricingDriverClass: z.string().nullable().describe(`
        * * Field Name: PricingDriverClass
        * * Display Name: Pricing Driver Class
        * * SQL Data Type: nvarchar(255)
        * * Description: ClassFactory key of a BasePriceResolver subclass that prices this, or NULL for the standard metadata-driven walk. Resolved most-specific-first: product, then up the category chain, then the type, then the company policy. A client may price LOCALLY only when every level is NULL; anything else escalates to the server, because a plugin's answer cannot be reproduced from metadata.`),
    MaxQuantityPerLine: z.number().nullable().describe(`
        * * Field Name: MaxQuantityPerLine
        * * Display Name: Max Quantity Per Line
        * * SQL Data Type: decimal(18, 4)
        * * Description: Maximum quantity allowed on a single order line. NULL = no cap. Set to 1 for products that are one person / one unit per line (e.g. conference tickets).`),
    SubscriptionFamilyID: z.string().nullable().describe(`
        * * Field Name: SubscriptionFamilyID
        * * Display Name: Subscription Family ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Families (vwSubscriptionFamilies.ID)
        * * Description: The subscription family this product is a band of. At confirm, a line for this product is checked against the holder's subscriptions to the family's other products. NULL means the product has no other bands. Must belong to the product's company.`),
    RenewalIncreasePercent: z.number().nullable().describe(`
        * * Field Name: RenewalIncreasePercent
        * * Display Name: Renewal Increase Percent
        * * SQL Data Type: decimal(7, 4)
        * * Description: Percent added to a subscription's price when it renews onto this product. Overrides the product's category and the company. NULL means inherit from the category and its ancestors, then the company's OrderCompanyPolicy. A subscription's own value overrides it.`),
    RequiresSaleApproval: z.boolean().nullable().describe(`
        * * Field Name: RequiresSaleApproval
        * * Display Name: Requires Sale Approval
        * * SQL Data Type: bit
        * * Description: When true, every line for this product holds its order at confirm until an approved concession, decided by the ConcessionLimit rule's approving role, covers it: the requester's own Sales Authority never approves it. Overrides the product's category and type. NULL means inherit from the next level: the product category and its ancestors, then the product type.`),
    IsSellableNew: z.boolean().describe(`
        * * Field Name: IsSellableNew
        * * Display Name: Is Sellable New
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: 0 = kept for existing orders, imports and renewals, and not offered by the add-product pickers for a new sale. Pricing ignores it.`),
    EditionNumber: z.number().nullable().describe(`
        * * Field Name: EditionNumber
        * * Display Name: Edition Number
        * * SQL Data Type: int
        * * Description: Ordinal edition number within a physical product SuccessorProductID series (strictly increasing along the chain).`),
    ProductType: z.string().nullable().describe(`
        * * Field Name: ProductType
        * * Display Name: Product Type Name
        * * SQL Data Type: nvarchar(100)`),
    ProductCategory: z.string().nullable().describe(`
        * * Field Name: ProductCategory
        * * Display Name: Product Category Name
        * * SQL Data Type: nvarchar(200)`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company Name
        * * SQL Data Type: nvarchar(50)`),
    SuccessorProduct: z.string().nullable().describe(`
        * * Field Name: SuccessorProduct
        * * Display Name: Successor Product Name
        * * SQL Data Type: nvarchar(200)`),
    RevenueRecognitionType: z.string().nullable().describe(`
        * * Field Name: RevenueRecognitionType
        * * Display Name: Revenue Recognition Type Name
        * * SQL Data Type: nvarchar(200)`),
    SubscriptionType: z.string().nullable().describe(`
        * * Field Name: SubscriptionType
        * * Display Name: Subscription Type Name
        * * SQL Data Type: nvarchar(200)`),
    SubscriptionFamily: z.string().nullable().describe(`
        * * Field Name: SubscriptionFamily
        * * Display Name: Subscription Family
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersProductEntityType = z.infer<typeof mjBizAppsOrdersProductSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Promotion Codes
 */
export const mjBizAppsOrdersPromotionCodeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PromotionID: z.string().describe(`
        * * Field Name: PromotionID
        * * Display Name: Promotion ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotions (vwPromotions.ID)`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(60)`),
    MaxRedemptions: z.number().nullable().describe(`
        * * Field Name: MaxRedemptions
        * * Display Name: Max Redemptions
        * * SQL Data Type: int
        * * Description: Cap for THIS code, distinct from the promotion's overall cap.`),
    AssignedOrganizationID: z.string().nullable().describe(`
        * * Field Name: AssignedOrganizationID
        * * Display Name: Assigned Organization ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: Restricts the code to one organization. NULL means anyone may use it.`),
    AssignedPersonID: z.string().nullable().describe(`
        * * Field Name: AssignedPersonID
        * * Display Name: Assigned Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: Restricts the code to one individual. NULL means anyone may use it.`),
    EffectiveFrom: z.date().nullable().describe(`
        * * Field Name: EffectiveFrom
        * * Display Name: Effective From
        * * SQL Data Type: datetimeoffset`),
    EffectiveTo: z.date().nullable().describe(`
        * * Field Name: EffectiveTo
        * * Display Name: Effective To
        * * SQL Data Type: datetimeoffset`),
    Status: z.union([z.literal('Active'), z.literal('Expired'), z.literal('Inactive')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Expired
    *   * Inactive`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Promotion: z.string().nullable().describe(`
        * * Field Name: Promotion
        * * Display Name: Promotion
        * * SQL Data Type: nvarchar(200)`),
    AssignedOrganization: z.string().nullable().describe(`
        * * Field Name: AssignedOrganization
        * * Display Name: Assigned Organization
        * * SQL Data Type: nvarchar(255)`),
    AssignedPerson: z.string().nullable().describe(`
        * * Field Name: AssignedPerson
        * * Display Name: Assigned Person
        * * SQL Data Type: nvarchar(250)`),
});

export type mjBizAppsOrdersPromotionCodeEntityType = z.infer<typeof mjBizAppsOrdersPromotionCodeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Promotion Targets
 */
export const mjBizAppsOrdersPromotionTargetSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PromotionID: z.string().describe(`
        * * Field Name: PromotionID
        * * Display Name: Promotion
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotions (vwPromotions.ID)`),
    ProductID: z.string().nullable().describe(`
        * * Field Name: ProductID
        * * Display Name: Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    ProductCategoryID: z.string().nullable().describe(`
        * * Field Name: ProductCategoryID
        * * Display Name: Product Category
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)`),
    IncludeDescendants: z.boolean().describe(`
        * * Field Name: IncludeDescendants
        * * Display Name: Include Child Categories
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: For a category target, whether child categories are included.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Promotion: z.string().nullable().describe(`
        * * Field Name: Promotion
        * * Display Name: Promotion Name
        * * SQL Data Type: nvarchar(200)`),
    Product: z.string().nullable().describe(`
        * * Field Name: Product
        * * Display Name: Product Name
        * * SQL Data Type: nvarchar(200)`),
    ProductCategory: z.string().nullable().describe(`
        * * Field Name: ProductCategory
        * * Display Name: Product Category Name
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersPromotionTargetEntityType = z.infer<typeof mjBizAppsOrdersPromotionTargetSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Promotion Types
 */
export const mjBizAppsOrdersPromotionTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Active
        * * SQL Data Type: bit
        * * Default Value: 1`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersPromotionTypeEntityType = z.infer<typeof mjBizAppsOrdersPromotionTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Promotions
 */
export const mjBizAppsOrdersPromotionSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Internal handle for this offer. NOT the redeemable code - those live on PromotionCode.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    PromotionTypeID: z.string().describe(`
        * * Field Name: PromotionTypeID
        * * Display Name: Promotion Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotion Types (vwPromotionTypes.ID)`),
    CompanyID: z.string().nullable().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    Value: z.number().describe(`
        * * Field Name: Value
        * * Display Name: Value
        * * SQL Data Type: decimal(19, 4)
        * * Description: Magnitude, interpreted by the type: 0.10 for ten percent off, or a currency amount.`),
    AppliesAt: z.union([z.literal('Either'), z.literal('Line'), z.literal('Order')]).describe(`
        * * Field Name: AppliesAt
        * * Display Name: Applies At
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Either
    * * Value List Type: List
    * * Possible Values 
    *   * Either
    *   * Line
    *   * Order
        * * Description: Line | Order | Either. An order-level promotion is always allocated down to lines, because tax and GL are per line.`),
    AllowsStacking: z.boolean().describe(`
        * * Field Name: AllowsStacking
        * * Display Name: Allows Stacking
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Whether this may combine with others. Defaults OFF - a promotion must opt in. When two non-stacking promotions collide the HIGHER VALUE wins, and the loser is recorded as offered-not-applied so 'why didn''t my code work?' has an answer.`),
    StackSequence: z.number().describe(`
        * * Field Name: StackSequence
        * * Display Name: Stack Sequence
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Order of application when several stack.`),
    MaxRedemptions: z.number().nullable().describe(`
        * * Field Name: MaxRedemptions
        * * Display Name: Max Redemptions
        * * SQL Data Type: int
        * * Description: Total redemptions across all customers. NULL is unlimited. Counted from OrderAdjustment rather than a stored counter, which would drift the first time anything was voided.`),
    MaxRedemptionsPerCustomer: z.number().nullable().describe(`
        * * Field Name: MaxRedemptionsPerCustomer
        * * Display Name: Max Redemptions Per Customer
        * * SQL Data Type: int
        * * Description: Redemptions allowed per customer. NULL is unlimited.`),
    MinimumOrderAmount: z.number().nullable().describe(`
        * * Field Name: MinimumOrderAmount
        * * Display Name: Minimum Order Amount
        * * SQL Data Type: decimal(19, 4)
        * * Description: Order must reach this value for the promotion to apply.`),
    MinimumQuantity: z.number().nullable().describe(`
        * * Field Name: MinimumQuantity
        * * Display Name: Minimum Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Line must reach this quantity for the promotion to apply.`),
    EffectiveFrom: z.date().nullable().describe(`
        * * Field Name: EffectiveFrom
        * * Display Name: Effective From
        * * SQL Data Type: datetimeoffset`),
    EffectiveTo: z.date().nullable().describe(`
        * * Field Name: EffectiveTo
        * * Display Name: Effective To
        * * SQL Data Type: datetimeoffset`),
    RecurrenceMonths: z.string().nullable().describe(`
        * * Field Name: RecurrenceMonths
        * * Display Name: Recurrence Months
        * * SQL Data Type: nvarchar(40)`),
    RecurrenceDaysOfWeek: z.string().nullable().describe(`
        * * Field Name: RecurrenceDaysOfWeek
        * * Display Name: Recurrence Days Of Week
        * * SQL Data Type: nvarchar(20)`),
    TimeOfDayStart: z.date().nullable().describe(`
        * * Field Name: TimeOfDayStart
        * * Display Name: Time Of Day Start
        * * SQL Data Type: time`),
    TimeOfDayEnd: z.date().nullable().describe(`
        * * Field Name: TimeOfDayEnd
        * * Display Name: Time Of Day End
        * * SQL Data Type: time`),
    QualifierKey: z.string().nullable().describe(`
        * * Field Name: QualifierKey
        * * Display Name: Qualifier Key
        * * SQL Data Type: nvarchar(100)
        * * Description: ClassFactory key for a BasePromotionQualifier plugin implementing arbitrary eligibility - member for two years, first-time buyer, holds an active subscription - without a schema change.`),
    Status: z.union([z.literal('Active'), z.literal('Draft'), z.literal('Expired'), z.literal('Paused')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(10)
        * * Default Value: Draft
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Draft
    *   * Expired
    *   * Paused
        * * Description: Draft | Active | Paused | Expired. Only Active promotions resolve.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    AppliesToRenewals: z.boolean().describe(`
        * * Field Name: AppliesToRenewals
        * * Display Name: Applies To Renewals
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: When set, the automatic renewal of a subscription bought with this promotion's code carries the code onto the renewal order, and the pricing engine applies it again if it still qualifies. Off: the promotion discounts the first term only.`),
    PromotionType: z.string().nullable().describe(`
        * * Field Name: PromotionType
        * * Display Name: Promotion Type Name
        * * SQL Data Type: nvarchar(200)`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company Name
        * * SQL Data Type: nvarchar(50)`),
});

export type mjBizAppsOrdersPromotionEntityType = z.infer<typeof mjBizAppsOrdersPromotionSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Referral Programs
 */
export const mjBizAppsOrdersReferralProgramSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: The company that runs the program. A concession may name the program only on that company's orders.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: The program's name, unique within its company.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: The program's terms as the customer was told them.`),
    DaysPerReferral: z.number().describe(`
        * * Field Name: DaysPerReferral
        * * Display Name: Days Per Referral
        * * SQL Data Type: int
        * * Description: Days one referral earns. A Duration concession naming this program is approved by the program when it adds no more than this to a term bought by a renewal line; a larger one is routed for approval like any other concession. Must be a whole number above zero.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Only an active program approves a concession. Deactivate a program rather than deleting it: approved concessions keep naming it.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
});

export type mjBizAppsOrdersReferralProgramEntityType = z.infer<typeof mjBizAppsOrdersReferralProgramSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Refund Requests
 */
export const mjBizAppsOrdersRefundRequestSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    PaymentHeaderID: z.string().describe(`
        * * Field Name: PaymentHeaderID
        * * Display Name: Payment Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
        * * Description: The captured payment to refund.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: The amount to refund. The refund issued against an approved request must be this amount.`),
    Reason: z.string().describe(`
        * * Field Name: Reason
        * * Display Name: Reason
        * * SQL Data Type: nvarchar(1000)
        * * Description: Why the refund is needed. Required.`),
    Status: z.union([z.literal('Approved'), z.literal('Issued'), z.literal('Rejected'), z.literal('Requested'), z.literal('Withdrawn')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Requested
    * * Value List Type: List
    * * Possible Values 
    *   * Approved
    *   * Issued
    *   * Rejected
    *   * Requested
    *   * Withdrawn
        * * Description: Requested (awaiting approval), Approved (the requester may issue it), Rejected, Withdrawn (closed without being issued), or Issued (the refund was made).`),
    RequestedByUserID: z.string().describe(`
        * * Field Name: RequestedByUserID
        * * Display Name: Requested By User
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: The user who requested the refund, and the only one who may issue it once approved.`),
    RequestedAt: z.date().describe(`
        * * Field Name: RequestedAt
        * * Display Name: Requested At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: When the refund was requested.`),
    ApprovalTaskID: z.string().nullable().describe(`
        * * Field Name: ApprovalTaskID
        * * Display Name: Approval Task
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Tasks: Tasks (vwTasks.ID)
        * * Description: The Tasks approval request for this refund.`),
    ApprovalTaskRaisedAt: z.date().nullable().describe(`
        * * Field Name: ApprovalTaskRaisedAt
        * * Display Name: Approval Task Raised At
        * * SQL Data Type: datetimeoffset
        * * Description: When the approval task was raised. Set together with ApprovalTaskID.`),
    DecidedByUserID: z.string().nullable().describe(`
        * * Field Name: DecidedByUserID
        * * Display Name: Decided By User
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: The user whose decision on the approval task approved or rejected the request.`),
    DecidedAt: z.date().nullable().describe(`
        * * Field Name: DecidedAt
        * * Display Name: Decided At
        * * SQL Data Type: datetimeoffset
        * * Description: When the request was approved, rejected or withdrawn.`),
    DecisionNotes: z.string().nullable().describe(`
        * * Field Name: DecisionNotes
        * * Display Name: Decision Notes
        * * SQL Data Type: nvarchar(1000)
        * * Description: The notes recorded with the decision, or why a request closed without being issued.`),
    RefundPaymentHeaderID: z.string().nullable().describe(`
        * * Field Name: RefundPaymentHeaderID
        * * Display Name: Refund Payment Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
        * * Description: The refund payment issued against this request. Set when the request is Issued.`),
    IssuedAt: z.date().nullable().describe(`
        * * Field Name: IssuedAt
        * * Display Name: Issued At
        * * SQL Data Type: datetimeoffset
        * * Description: When the refund was issued.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    PaymentHeader: z.string().nullable().describe(`
        * * Field Name: PaymentHeader
        * * Display Name: Payment Header Details
        * * SQL Data Type: nvarchar(40)`),
    RequestedByUser: z.string().nullable().describe(`
        * * Field Name: RequestedByUser
        * * Display Name: Requested By User Details
        * * SQL Data Type: nvarchar(100)`),
    ApprovalTask: z.string().nullable().describe(`
        * * Field Name: ApprovalTask
        * * Display Name: Approval Task Details
        * * SQL Data Type: nvarchar(255)`),
    DecidedByUser: z.string().nullable().describe(`
        * * Field Name: DecidedByUser
        * * Display Name: Decided By User Details
        * * SQL Data Type: nvarchar(100)`),
    RefundPaymentHeader: z.string().nullable().describe(`
        * * Field Name: RefundPaymentHeader
        * * Display Name: Refund Payment Header Details
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersRefundRequestEntityType = z.infer<typeof mjBizAppsOrdersRefundRequestSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Revenue Recognition Types
 */
export const mjBizAppsOrdersRevenueRecognitionTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    DriverClass: z.string().describe(`
        * * Field Name: DriverClass
        * * Display Name: Driver Class
        * * SQL Data Type: nvarchar(200)`),
    IsDeferred: z.boolean().describe(`
        * * Field Name: IsDeferred
        * * Display Name: Is Deferred
        * * SQL Data Type: bit
        * * Default Value: 0`),
    RequiresServicePeriod: z.boolean().describe(`
        * * Field Name: RequiresServicePeriod
        * * Display Name: Requires Service Period
        * * SQL Data Type: bit
        * * Default Value: 0`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    ScheduleBasis: z.union([z.literal('AtBooking'), z.literal('OnMeasurement')]).describe(`
        * * Field Name: ScheduleBasis
        * * Display Name: Schedule Basis
        * * SQL Data Type: nvarchar(20)
        * * Default Value: AtBooking
    * * Value List Type: List
    * * Possible Values 
    *   * AtBooking
    *   * OnMeasurement
        * * Description: AtBooking: the driver computes the whole schedule at booking and every release entry is written forward-dated then. OnMeasurement: nothing is staged at booking; revenue is recognised by cumulative catch-up as progress observations are recorded (Orders.RecordProgress). A POC type is IsDeferred = 1 with OnMeasurement.`),
});

export type mjBizAppsOrdersRevenueRecognitionTypeEntityType = z.infer<typeof mjBizAppsOrdersRevenueRecognitionTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Sales Authorities
 */
export const mjBizAppsOrdersSalesAuthoritySchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    SalesRepUserID: z.string().describe(`
        * * Field Name: SalesRepUserID
        * * Display Name: Sales Rep User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)`),
    MaxDiscountPct: z.number().nullable().describe(`
        * * Field Name: MaxDiscountPct
        * * Display Name: Max Discount Percentage
        * * SQL Data Type: decimal(7, 4)
        * * Description: Maximum discount fraction (0-1) this rep may grant unaided.`),
    MaxOrderValue: z.number().nullable().describe(`
        * * Field Name: MaxOrderValue
        * * Display Name: Max Order Value
        * * SQL Data Type: decimal(18, 2)
        * * Description: Maximum order value this rep may confirm unaided.`),
    AllowedPaymentTermsTypeIDs: z.string().nullable().describe(`
        * * Field Name: AllowedPaymentTermsTypeIDs
        * * Display Name: Allowed Payment Terms
        * * SQL Data Type: nvarchar(MAX)
        * * Description: JSON array of PaymentTermsType IDs this rep may offer. NULL = all.`),
    AllowedProductCategoryIDs: z.string().nullable().describe(`
        * * Field Name: AllowedProductCategoryIDs
        * * Display Name: Allowed Product Categories
        * * SQL Data Type: nvarchar(MAX)
        * * Description: JSON array of ProductCategory IDs this rep may sell. NULL = all.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether this authority row is in force.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    MaxConcessionValue: z.number().nullable().describe(`
        * * Field Name: MaxConcessionValue
        * * Display Name: Max Concession Value
        * * SQL Data Type: decimal(18, 2)
        * * Description: Largest concession value, in currency, this rep may grant unaided, whatever form it takes. For a manual discount NULL leaves only MaxDiscountPct in force; for a concession delivered as duration, seats or scope NULL means no authority, so it goes to approval.`),
    MaxTermExtensionDays: z.number().nullable().describe(`
        * * Field Name: MaxTermExtensionDays
        * * Display Name: Max Term Extension Days
        * * SQL Data Type: int
        * * Description: Term extension, in days, at or above which a no-charge extension needs approval; shorter ones this rep may grant unaided. NULL means no authority to extend, so every extension goes to approval.`),
    MaxConcessionPctOfContract: z.number().nullable().describe(`
        * * Field Name: MaxConcessionPctOfContract
        * * Display Name: Max Concession Pct Of Contract
        * * SQL Data Type: decimal(7, 4)
        * * Description: Share of the order's net total, as a fraction (0.05 = 5%), at or above which the order's concessions need approval. Every concession on the order that is not Rejected counts toward it, whatever form it takes. NULL sets no limit on the share.`),
    SalesRepUser: z.string().nullable().describe(`
        * * Field Name: SalesRepUser
        * * Display Name: Sales Rep
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersSalesAuthorityEntityType = z.infer<typeof mjBizAppsOrdersSalesAuthoritySchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Sales Authority Mix Tiers
 */
export const mjBizAppsOrdersSalesAuthorityMixTierSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    SalesAuthorityID: z.string().describe(`
        * * Field Name: SalesAuthorityID
        * * Display Name: Sales Authority
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Sales Authorities (vwSalesAuthorities.ID)
        * * Description: The Sales Authority whose share limit this tier raises.`),
    MinProductTypes: z.number().describe(`
        * * Field Name: MinProductTypes
        * * Display Name: Min Product Types
        * * SQL Data Type: int
        * * Description: The fewest distinct product types the order's lines must span for this tier to apply. Two or more, unique per authority.`),
    MaxConcessionPctOfContract: z.number().describe(`
        * * Field Name: MaxConcessionPctOfContract
        * * Display Name: Max Concession Pct Of Contract
        * * SQL Data Type: decimal(7, 4)
        * * Description: The share limit, as a fraction from 0 to 1, on an order that meets this tier: the order's concessions as a share of its net total at or above it need approval, as for SalesAuthority.MaxConcessionPctOfContract. Only raises that limit; a value at or below it changes nothing.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersSalesAuthorityMixTierEntityType = z.infer<typeof mjBizAppsOrdersSalesAuthorityMixTierSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Sales Rules
 */
export const mjBizAppsOrdersSalesRuleSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Rule Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Display name of the rule.`),
    RuleType: z.union([z.literal('ConcessionLimit'), z.literal('CreditLimit'), z.literal('Custom'), z.literal('DiscountLimit'), z.literal('PaymentTermsRequired'), z.literal('PaymentTiming'), z.literal('ProductAuthorization')]).describe(`
        * * Field Name: RuleType
        * * Display Name: Rule Type
        * * SQL Data Type: nvarchar(40)
    * * Value List Type: List
    * * Possible Values 
    *   * ConcessionLimit
    *   * CreditLimit
    *   * Custom
    *   * DiscountLimit
    *   * PaymentTermsRequired
    *   * PaymentTiming
    *   * ProductAuthorization
        * * Description: DiscountLimit | ConcessionLimit | PaymentTiming | PaymentTermsRequired | ProductAuthorization | CreditLimit | Custom. ConcessionLimit names the role that approves a concession outside a rep's SalesAuthority. PaymentTiming names the role that approves a new sale's payment timing when it departs from due on receipt at confirm (a Timing concession); with no active PaymentTiming rule that confirm check is off.`),
    Scope: z.union([z.literal('Global'), z.literal('PerCustomer'), z.literal('PerProduct'), z.literal('PerSalesRep')]).describe(`
        * * Field Name: Scope
        * * Display Name: Scope
        * * SQL Data Type: nvarchar(40)
        * * Default Value: Global
    * * Value List Type: List
    * * Possible Values 
    *   * Global
    *   * PerCustomer
    *   * PerProduct
    *   * PerSalesRep
        * * Description: Global | PerProduct | PerCustomer | PerSalesRep — what ScopeReferenceID points at.`),
    ScopeReferenceID: z.string().nullable().describe(`
        * * Field Name: ScopeReferenceID
        * * Display Name: Scope Reference
        * * SQL Data Type: uniqueidentifier
        * * Description: Soft reference (no FK) to the scoped Product / Customer Organization / Sales Rep User when Scope is not Global.`),
    PredicateJson: z.string().nullable().describe(`
        * * Field Name: PredicateJson
        * * Display Name: Predicate Logic
        * * SQL Data Type: nvarchar(MAX)
        * * Description: JSON rule expression (admin-editable; evaluated by the F8 engine).`),
    ApprovalRequiredRoleID: z.string().nullable().describe(`
        * * Field Name: ApprovalRequiredRoleID
        * * Display Name: Approval Role ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Roles (vwRoles.ID)`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether this rule participates in Confirm evaluation.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    ConcessionTier: z.number().nullable().describe(`
        * * Field Name: ConcessionTier
        * * Display Name: Concession Tier
        * * SQL Data Type: int
        * * Description: ConcessionLimit rules only: this tier's rank. A concession goes to the highest-ranked active ConcessionLimit rule whose thresholds it meets; two active rules may not share a rank. NULL ranks as 0.`),
    MinConcessionValue: z.number().nullable().describe(`
        * * Field Name: MinConcessionValue
        * * Display Name: Minimum Concession Value
        * * SQL Data Type: decimal(18, 2)
        * * Description: ConcessionLimit rules only: a concession valued at or above this, in currency, meets this tier. NULL sets no value threshold.`),
    MinConcessionPctOfContract: z.number().nullable().describe(`
        * * Field Name: MinConcessionPctOfContract
        * * Display Name: Minimum Concession % of Contract
        * * SQL Data Type: decimal(7, 4)
        * * Description: ConcessionLimit rules only: a concession whose order's concessions, as a share of its net total (0.05 = 5%), are at or above this meets this tier. NULL sets no share threshold.`),
    MinTermExtensionDays: z.number().nullable().describe(`
        * * Field Name: MinTermExtensionDays
        * * Display Name: Minimum Term Extension (Days)
        * * SQL Data Type: int
        * * Description: ConcessionLimit rules only: a concession that changes a term's dates by this many days or more meets this tier. NULL sets no term-date threshold.`),
    RequiresDecisionWithinAuthority: z.boolean().describe(`
        * * Field Name: RequiresDecisionWithinAuthority
        * * Display Name: Requires Decision Within Authority
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: ConcessionLimit rules only: when 1, a concession routed to this tier is Pending even when the requester's SalesAuthority covers it, and the requester cannot decide it. When 0, a concession within authority is Approved on save.`),
    ApprovalRequiredRole: z.string().nullable().describe(`
        * * Field Name: ApprovalRequiredRole
        * * Display Name: Approval Required Role
        * * SQL Data Type: nvarchar(50)`),
});

export type mjBizAppsOrdersSalesRuleEntityType = z.infer<typeof mjBizAppsOrdersSalesRuleSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Shipment Event Types
 */
export const mjBizAppsOrdersShipmentEventTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the shipment event type.`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Canonical code: LabelCreated, DroppedOff, InTransit, OutForDelivery, Delivered, Exception, Cancelled, Returned.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(100)
        * * Description: Human-readable event type name.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Description of when this canonical event applies.`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Description: Monotonic progress sequence; shipment status does not regress to an earlier sequence.`),
    ResultingStatus: z.union([z.literal('Cancelled'), z.literal('Delivered'), z.literal('Exception'), z.literal('InTransit'), z.literal('LabelCreated'), z.literal('OutForDelivery'), z.literal('Returned')]).describe(`
        * * Field Name: ResultingStatus
        * * Display Name: Resulting Status
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Cancelled
    *   * Delivered
    *   * Exception
    *   * InTransit
    *   * LabelCreated
    *   * OutForDelivery
    *   * Returned
        * * Description: OrderShipment.Status this event advances the shipment to.`),
    IsCarrierPossession: z.boolean().describe(`
        * * Field Name: IsCarrierPossession
        * * Display Name: Is Carrier Possession
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when this event proves the carrier has physical possession (triggers Orders.FulfillOrderLines).`),
    IsTerminal: z.boolean().describe(`
        * * Field Name: IsTerminal
        * * Display Name: Is Terminal
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True for terminal statuses (Delivered, Cancelled, Returned).`),
    IsException: z.boolean().describe(`
        * * Field Name: IsException
        * * Display Name: Is Exception
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True for exception or return events.`),
    RaisesOutboundEvent: z.boolean().describe(`
        * * Field Name: RaisesOutboundEvent
        * * Display Name: Raises Outbound Event
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: True when this event emits a ShipmentStatusChanged OutboundEvent.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: True when this event type is active.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersShipmentEventTypeEntityType = z.infer<typeof mjBizAppsOrdersShipmentEventTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Shipping Provider Accounts
 */
export const mjBizAppsOrdersShippingProviderAccountSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the shipping provider account.`),
    ShippingProviderID: z.string().describe(`
        * * Field Name: ShippingProviderID
        * * Display Name: Shipping Provider ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Shipping Providers (vwShippingProviders.ID)
        * * Description: Carrier catalog entry this account uses.`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: Selling/shipping company that owns this carrier account.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Descriptive name for this carrier account (e.g., ICF FedEx - Madison warehouse).`),
    CredentialID: z.string().nullable().describe(`
        * * Field Name: CredentialID
        * * Display Name: Credential ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Credentials (vwCredentials.ID)
        * * Description: Pointer to an MJ: Credentials row holding encrypted carrier secrets; NULL for Manual.`),
    CarrierAccountNumber: z.string().nullable().describe(`
        * * Field Name: CarrierAccountNumber
        * * Display Name: Carrier Account Number
        * * SQL Data Type: nvarchar(50)
        * * Description: Non-secret carrier account number printed on labels and bills of lading.`),
    IsLiveMode: z.boolean().describe(`
        * * Field Name: IsLiveMode
        * * Display Name: Is Live Mode
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when this account talks to production carrier APIs; false for sandbox/test.`),
    Status: z.union([z.literal('Active'), z.literal('Inactive'), z.literal('Pending')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Pending
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
    *   * Pending
        * * Description: Lifecycle state: Active, Pending, or Inactive.`),
    Priority: z.number().describe(`
        * * Field Name: Priority
        * * Display Name: Priority
        * * SQL Data Type: int
        * * Default Value: 100
        * * Description: Selection priority among eligible accounts (lower number wins).`),
    StartsAt: z.date().nullable().describe(`
        * * Field Name: StartsAt
        * * Display Name: Starts At
        * * SQL Data Type: datetimeoffset
        * * Description: Optional inclusive start timestamp when this account becomes eligible.`),
    EndsAt: z.date().nullable().describe(`
        * * Field Name: EndsAt
        * * Display Name: Ends At
        * * SQL Data Type: datetimeoffset
        * * Description: Optional exclusive end timestamp after which this account stops being eligible.`),
    IsDefault: z.boolean().describe(`
        * * Field Name: IsDefault
        * * Display Name: Is Default
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when this is the default shipping account for the company (at most one active default per company).`),
    WeeklyLabelLimit: z.number().nullable().describe(`
        * * Field Name: WeeklyLabelLimit
        * * Display Name: Weekly Label Limit
        * * SQL Data Type: int
        * * Description: Optional per-account weekly label batch throttle overriding OrdersSettings.ShippingWeeklyLabelLimit.`),
    ShipFromAddressID: z.string().nullable().describe(`
        * * Field Name: ShipFromAddressID
        * * Display Name: Ship From Address ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
        * * Description: Default origin warehouse address for labels created on this account.`),
    DefaultServiceLevel: z.string().nullable().describe(`
        * * Field Name: DefaultServiceLevel
        * * Display Name: Default Service Level
        * * SQL Data Type: nvarchar(60)
        * * Description: Default carrier service level code (e.g., FEDEX_GROUND, PRIORITY_MAIL).`),
    LabelFormat: z.union([z.literal('PDF'), z.literal('PNG'), z.literal('ZPL')]).describe(`
        * * Field Name: LabelFormat
        * * Display Name: Label Format
        * * SQL Data Type: nvarchar(10)
        * * Default Value: PDF
    * * Value List Type: List
    * * Possible Values 
    *   * PDF
    *   * PNG
    *   * ZPL
        * * Description: Default label output format: PDF, PNG, or ZPL.`),
    ConfigJSON: z.string().nullable().describe(`
        * * Field Name: ConfigJSON
        * * Display Name: Config JSON
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Non-secret driver settings only (package defaults, poll cadence, webhook subscription id).`),
    Comments: z.string().nullable().describe(`
        * * Field Name: Comments
        * * Display Name: Comments
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Internal administrative notes for this carrier account.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    ShippingProvider: z.string().nullable().describe(`
        * * Field Name: ShippingProvider
        * * Display Name: Shipping Provider
        * * SQL Data Type: nvarchar(100)`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
    Credential: z.string().nullable().describe(`
        * * Field Name: Credential
        * * Display Name: Credential
        * * SQL Data Type: nvarchar(200)`),
    ShipFromAddress: z.string().nullable().describe(`
        * * Field Name: ShipFromAddress
        * * Display Name: Ship From Address
        * * SQL Data Type: nvarchar(400)`),
});

export type mjBizAppsOrdersShippingProviderAccountEntityType = z.infer<typeof mjBizAppsOrdersShippingProviderAccountSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Shipping Providers
 */
export const mjBizAppsOrdersShippingProviderSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the shipping provider.`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Stable driver registration code (@RegisterClass(BaseShippingProvider, Code)): FedEx, UPS, USPS, DHLExpress, EasyPost, Manual.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(100)
        * * Description: Human-readable display name of the shipping carrier or aggregator.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Description of the shipping carrier integration and its notes.`),
    CredentialTypeID: z.string().nullable().describe(`
        * * Field Name: CredentialTypeID
        * * Display Name: Credential Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Credential Types (vwCredentialTypes.ID)
        * * Description: MJ Credential Type that accounts for this carrier must reference; NULL for Manual.`),
    IsAggregator: z.boolean().describe(`
        * * Field Name: IsAggregator
        * * Display Name: Is Aggregator
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when this provider is a multi-carrier aggregator (such as EasyPost).`),
    SupportsLabels: z.boolean().describe(`
        * * Field Name: SupportsLabels
        * * Display Name: Supports Labels
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: True when the driver can generate shipping labels via API.`),
    SupportsVoid: z.boolean().describe(`
        * * Field Name: SupportsVoid
        * * Display Name: Supports Void
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: True when the driver supports voiding or refunding untendered labels.`),
    SupportsWebhooks: z.boolean().describe(`
        * * Field Name: SupportsWebhooks
        * * Display Name: Supports Webhooks
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when the carrier supports inbound tracking webhook pushes.`),
    SupportsAddressValidation: z.boolean().describe(`
        * * Field Name: SupportsAddressValidation
        * * Display Name: Supports Address Validation
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when the carrier exposes an address validation or serviceability endpoint.`),
    TrackingUrlTemplate: z.string().nullable().describe(`
        * * Field Name: TrackingUrlTemplate
        * * Display Name: Tracking URL Template
        * * SQL Data Type: nvarchar(500)
        * * Description: URL template containing {TrackingNumber} for customer-facing tracking links.`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0
        * * Description: Display sort order in carrier pickers.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: True when this carrier catalog entry is active and available for new accounts.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    CredentialType: z.string().nullable().describe(`
        * * Field Name: CredentialType
        * * Display Name: Credential Type
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersShippingProviderEntityType = z.infer<typeof mjBizAppsOrdersShippingProviderSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Standing Order Fulfillments
 */
export const mjBizAppsOrdersStandingOrderFulfillmentSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the standing order fulfillment.`),
    StandingOrderLineID: z.string().describe(`
        * * Field Name: StandingOrderLineID
        * * Display Name: Standing Order Line ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Standing Order Lines (vwStandingOrderLines.ID)
        * * Description: Standing order line being decided.`),
    FulfilledProductID: z.string().describe(`
        * * Field Name: FulfilledProductID
        * * Display Name: Fulfilled Product ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
        * * Description: Specific product edition decided.`),
    EditionNumber: z.number().nullable().describe(`
        * * Field Name: EditionNumber
        * * Display Name: Edition Number
        * * SQL Data Type: int
        * * Description: Product.EditionNumber stamped at write time.`),
    Status: z.union([z.literal('Cancelled'), z.literal('Held'), z.literal('Ordered'), z.literal('Skipped')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Cancelled
    *   * Held
    *   * Ordered
    *   * Skipped
        * * Description: Decision state: Ordered, Held, Skipped, or Cancelled.`),
    HoldReason: z.union([z.literal('PriceCapExceeded'), z.literal('PaymentDeclined'), z.literal('AuthenticationRequired'), z.literal('PaymentOutcomeUnknown'), z.literal('NoShipToAddress'), z.literal('CardInactive'), z.literal('OrderConfirmFailed')]).nullable().describe(`
        * * Field Name: HoldReason
        * * Display Name: Hold Reason
        * * SQL Data Type: nvarchar(30)
    * * Value List Type: List
    * * Possible Values 
    *   * PriceCapExceeded
    *   * PaymentDeclined
    *   * AuthenticationRequired
    *   * PaymentOutcomeUnknown
    *   * NoShipToAddress
    *   * CardInactive
    *   * OrderConfirmFailed
        * * Description: Reason the edition is held for human action.`),
    SkipReason: z.union([z.literal('SupersededByNewerEdition'), z.literal('MaxEditionsReached'), z.literal('ManualSkip')]).nullable().describe(`
        * * Field Name: SkipReason
        * * Display Name: Skip Reason
        * * SQL Data Type: nvarchar(30)
    * * Value List Type: List
    * * Possible Values 
    *   * SupersededByNewerEdition
    *   * MaxEditionsReached
    *   * ManualSkip
        * * Description: Reason the edition was permanently skipped.`),
    OrderHeaderID: z.string().nullable().describe(`
        * * Field Name: OrderHeaderID
        * * Display Name: Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
        * * Description: Generated (possibly combined) OrderHeader for Ordered or Draft-Held rows.`),
    OrderLineID: z.string().nullable().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
        * * Description: Generated OrderLine.`),
    Quantity: z.number().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Quantity ordered or held.`),
    UnitPrice: z.number().nullable().describe(`
        * * Field Name: UnitPrice
        * * Display Name: Unit Price
        * * SQL Data Type: decimal(19, 4)
        * * Description: Engine unit price observed at run time (evidence for PriceCapExceeded holds).`),
    RunAsOfDate: z.date().describe(`
        * * Field Name: RunAsOfDate
        * * Display Name: Run As Of Date
        * * SQL Data Type: date
        * * Description: Business as-of date of the run that created this row.`),
    ProcessedAt: z.date().describe(`
        * * Field Name: ProcessedAt
        * * Display Name: Processed At
        * * SQL Data Type: datetimeoffset
        * * Default Value: sysdatetimeoffset()
        * * Description: Timestamp when this decision row was recorded.`),
    ResolvedAt: z.date().nullable().describe(`
        * * Field Name: ResolvedAt
        * * Display Name: Resolved At
        * * SQL Data Type: datetimeoffset
        * * Description: Timestamp when a Held row was resolved.`),
    ResolvedByUserID: z.string().nullable().describe(`
        * * Field Name: ResolvedByUserID
        * * Display Name: Resolved By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: User who resolved a Held row.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Internal resolution notes.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    FulfilledProduct: z.string().nullable().describe(`
        * * Field Name: FulfilledProduct
        * * Display Name: Fulfilled Product
        * * SQL Data Type: nvarchar(200)`),
    OrderHeader: z.string().nullable().describe(`
        * * Field Name: OrderHeader
        * * Display Name: Order Header
        * * SQL Data Type: nvarchar(40)`),
    ResolvedByUser: z.string().nullable().describe(`
        * * Field Name: ResolvedByUser
        * * Display Name: Resolved By User
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersStandingOrderFulfillmentEntityType = z.infer<typeof mjBizAppsOrdersStandingOrderFulfillmentSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Standing Order Lines
 */
export const mjBizAppsOrdersStandingOrderLineSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the standing order line.`),
    StandingOrderID: z.string().describe(`
        * * Field Name: StandingOrderID
        * * Display Name: Standing Order ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Standing Orders (vwStandingOrders.ID)
        * * Description: Parent standing order.`),
    LineNumber: z.number().describe(`
        * * Field Name: LineNumber
        * * Display Name: Line Number
        * * SQL Data Type: int
        * * Description: Line position within the standing order.`),
    TrackedProductID: z.string().describe(`
        * * Field Name: TrackedProductID
        * * Display Name: Tracked Product ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
        * * Description: Baseline product edition at signup; editions along its SuccessorProductID chain qualify.`),
    IncludeCurrentEdition: z.boolean().describe(`
        * * Field Name: IncludeCurrentEdition
        * * Display Name: Include Current Edition
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when TrackedProductID itself should also ship on the first eligible run.`),
    Quantity: z.number().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Quantity to ship per qualifying edition.`),
    MinQuantity: z.number().nullable().describe(`
        * * Field Name: MinQuantity
        * * Display Name: Min Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Optional lower bound for Quantity edits.`),
    MaxQuantity: z.number().nullable().describe(`
        * * Field Name: MaxQuantity
        * * Display Name: Max Quantity
        * * SQL Data Type: decimal(18, 4)
        * * Description: Optional upper bound for Quantity edits.`),
    MaxUnitPrice: z.number().nullable().describe(`
        * * Field Name: MaxUnitPrice
        * * Display Name: Max Unit Price
        * * SQL Data Type: decimal(19, 4)
        * * Description: Optional unit price cap; engine price above this holds the line with PriceCapExceeded.`),
    Status: z.union([z.literal('Active'), z.literal('Ended'), z.literal('Paused')]).nullable().describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Ended
    *   * Paused
        * * Description: Optional line-level status override; NULL inherits from header (header always gates).`),
    PauseReason: z.string().nullable().describe(`
        * * Field Name: PauseReason
        * * Display Name: Pause Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Required reason when line Status is Paused.`),
    PauseSource: z.union([z.literal('CRMSignal'), z.literal('Customer'), z.literal('Manual'), z.literal('PaymentFailure')]).nullable().describe(`
        * * Field Name: PauseSource
        * * Display Name: Pause Source
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * CRMSignal
    *   * Customer
    *   * Manual
    *   * PaymentFailure
        * * Description: Origin of a line-level pause.`),
    PausedAt: z.date().nullable().describe(`
        * * Field Name: PausedAt
        * * Display Name: Paused At
        * * SQL Data Type: datetimeoffset
        * * Description: Timestamp when this line was paused.`),
    PausedByUserID: z.string().nullable().describe(`
        * * Field Name: PausedByUserID
        * * Display Name: Paused By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: User who paused this line.`),
    StartDate: z.date().nullable().describe(`
        * * Field Name: StartDate
        * * Display Name: Start Date
        * * SQL Data Type: date
        * * Description: Optional line-level start date narrowing the header StartDate.`),
    EndDate: z.date().nullable().describe(`
        * * Field Name: EndDate
        * * Display Name: End Date
        * * SQL Data Type: date
        * * Description: Optional line-level end date narrowing the header EndDate.`),
    MaxEditions: z.number().nullable().describe(`
        * * Field Name: MaxEditions
        * * Display Name: Max Editions
        * * SQL Data Type: int
        * * Description: Optional line-level edition cap overriding StandingOrder.MaxEditions.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Internal line notes.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    GiftMessage: z.string().nullable().describe(`
        * * Field Name: GiftMessage
        * * Display Name: Gift Message
        * * SQL Data Type: nvarchar(1000)
        * * Description: Optional per-line gift message override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftMessage.`),
    GiftCardSignature: z.string().nullable().describe(`
        * * Field Name: GiftCardSignature
        * * Display Name: Gift Card Signature
        * * SQL Data Type: nvarchar(250)
        * * Description: Optional per-line gift card signature override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftCardSignature.`),
    StandingOrder: z.string().nullable().describe(`
        * * Field Name: StandingOrder
        * * Display Name: Standing Order
        * * SQL Data Type: nvarchar(40)`),
    TrackedProduct: z.string().nullable().describe(`
        * * Field Name: TrackedProduct
        * * Display Name: Tracked Product
        * * SQL Data Type: nvarchar(200)`),
    PausedByUser: z.string().nullable().describe(`
        * * Field Name: PausedByUser
        * * Display Name: Paused By User
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersStandingOrderLineEntityType = z.infer<typeof mjBizAppsOrdersStandingOrderLineSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Standing Orders
 */
export const mjBizAppsOrdersStandingOrderSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()
        * * Description: Unique identifier for the standing order.`),
    StandingOrderNumber: z.string().describe(`
        * * Field Name: StandingOrderNumber
        * * Display Name: Standing Order Number
        * * SQL Data Type: nvarchar(40)
        * * Description: Human-readable standing order number (e.g., SO-000123).`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: Selling company for generated orders.`),
    BillToPersonID: z.string().nullable().describe(`
        * * Field Name: BillToPersonID
        * * Display Name: Bill To Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: Individual billed for generated orders.`),
    BillToOrganizationID: z.string().nullable().describe(`
        * * Field Name: BillToOrganizationID
        * * Display Name: Bill To Organization ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: Organization billed for generated orders.`),
    ShipToPersonID: z.string().nullable().describe(`
        * * Field Name: ShipToPersonID
        * * Display Name: Ship To Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: Recipient Person when different from Bill-To.`),
    ShipToOrganizationID: z.string().nullable().describe(`
        * * Field Name: ShipToOrganizationID
        * * Display Name: Ship To Organization ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: Recipient Organization when different from Bill-To.`),
    ShipToAddressID: z.string().nullable().describe(`
        * * Field Name: ShipToAddressID
        * * Display Name: Ship To Address ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
        * * Description: Optional pinned shipping address; NULL resolves the recipient current default address at run time.`),
    BillToAddressID: z.string().nullable().describe(`
        * * Field Name: BillToAddressID
        * * Display Name: Bill To Address ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
        * * Description: Optional pinned billing address; NULL resolves the bill-to current default address at run time.`),
    IsFreeOrder: z.boolean().describe(`
        * * Field Name: IsFreeOrder
        * * Display Name: Is Free Order
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Payment Mode 1: generates complimentary free orders (100% giveaway discount, $0 AR).`),
    FreeOrderReason: z.string().nullable().describe(`
        * * Field Name: FreeOrderReason
        * * Display Name: Free Order Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Required reason copied to generated free orders when IsFreeOrder = 1.`),
    CustomerPaymentMethodID: z.string().nullable().describe(`
        * * Field Name: CustomerPaymentMethodID
        * * Display Name: Customer Payment Method ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Customer Payment Methods (vwCustomerPaymentMethods.ID)
        * * Description: Payment Mode 2: saved tokenized card or ACH method charged off-session before confirm.`),
    PaymentTermsTypeID: z.string().nullable().describe(`
        * * Field Name: PaymentTermsTypeID
        * * Display Name: Payment Terms Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)
        * * Description: Payment Mode 3: invoice terms (e.g., Net 30) booking AR and issuing an invoice at confirm.`),
    MaxEditions: z.number().nullable().describe(`
        * * Field Name: MaxEditions
        * * Display Name: Max Editions
        * * SQL Data Type: int
        * * Description: Optional default cap on ordered editions per line; overridden by StandingOrderLine.MaxEditions.`),
    StartDate: z.date().describe(`
        * * Field Name: StartDate
        * * Display Name: Start Date
        * * SQL Data Type: date
        * * Description: Inclusive date when this standing order becomes eligible to run.`),
    EndDate: z.date().nullable().describe(`
        * * Field Name: EndDate
        * * Display Name: End Date
        * * SQL Data Type: date
        * * Description: Optional inclusive end date after which the standing order auto-ends.`),
    Status: z.union([z.literal('Active'), z.literal('Ended'), z.literal('Paused')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Ended
    *   * Paused
        * * Description: Header lifecycle state gating all lines: Active, Paused, or Ended.`),
    PauseReason: z.string().nullable().describe(`
        * * Field Name: PauseReason
        * * Display Name: Pause Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Required explanation when Status is Paused.`),
    PauseSource: z.union([z.literal('CRMSignal'), z.literal('Customer'), z.literal('Manual'), z.literal('PaymentFailure')]).nullable().describe(`
        * * Field Name: PauseSource
        * * Display Name: Pause Source
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * CRMSignal
    *   * Customer
    *   * Manual
    *   * PaymentFailure
        * * Description: Origin of pause: Manual, CRMSignal, PaymentFailure, or Customer.`),
    PausedAt: z.date().nullable().describe(`
        * * Field Name: PausedAt
        * * Display Name: Paused At
        * * SQL Data Type: datetimeoffset
        * * Description: Timestamp when the standing order was paused.`),
    PausedByUserID: z.string().nullable().describe(`
        * * Field Name: PausedByUserID
        * * Display Name: Paused By User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: User who paused the standing order.`),
    EndedAt: z.date().nullable().describe(`
        * * Field Name: EndedAt
        * * Display Name: Ended At
        * * SQL Data Type: datetimeoffset
        * * Description: Timestamp when the standing order ended.`),
    EndReason: z.string().nullable().describe(`
        * * Field Name: EndReason
        * * Display Name: End Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Reason the standing order ended.`),
    OwnerUserID: z.string().nullable().describe(`
        * * Field Name: OwnerUserID
        * * Display Name: Owner User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: Account director or owner assigned review Tasks; falls back to StandingOrderReviewRole.`),
    SalesRepUserID: z.string().nullable().describe(`
        * * Field Name: SalesRepUserID
        * * Display Name: Sales Rep User ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
        * * Description: Sales rep copied to generated OrderHeader.SalesRepUserID.`),
    LastRunAt: z.date().nullable().describe(`
        * * Field Name: LastRunAt
        * * Display Name: Last Run At
        * * SQL Data Type: datetimeoffset
        * * Description: Watermark timestamp of the last non-preview run.`),
    Notes: z.string().nullable().describe(`
        * * Field Name: Notes
        * * Display Name: Notes
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Internal notes.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    GiftMessage: z.string().nullable().describe(`
        * * Field Name: GiftMessage
        * * Display Name: Gift Message
        * * SQL Data Type: nvarchar(1000)
        * * Description: Optional standing-order-level default gift message propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.`),
    GiftCardSignature: z.string().nullable().describe(`
        * * Field Name: GiftCardSignature
        * * Display Name: Gift Card Signature
        * * SQL Data Type: nvarchar(250)
        * * Description: Optional standing-order-level default gift card signature propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
    BillToPerson: z.string().nullable().describe(`
        * * Field Name: BillToPerson
        * * Display Name: Bill To Person
        * * SQL Data Type: nvarchar(250)`),
    BillToOrganization: z.string().nullable().describe(`
        * * Field Name: BillToOrganization
        * * Display Name: Bill To Organization
        * * SQL Data Type: nvarchar(255)`),
    ShipToPerson: z.string().nullable().describe(`
        * * Field Name: ShipToPerson
        * * Display Name: Ship To Person
        * * SQL Data Type: nvarchar(250)`),
    ShipToOrganization: z.string().nullable().describe(`
        * * Field Name: ShipToOrganization
        * * Display Name: Ship To Organization
        * * SQL Data Type: nvarchar(255)`),
    ShipToAddress: z.string().nullable().describe(`
        * * Field Name: ShipToAddress
        * * Display Name: Ship To Address
        * * SQL Data Type: nvarchar(400)`),
    BillToAddress: z.string().nullable().describe(`
        * * Field Name: BillToAddress
        * * Display Name: Bill To Address
        * * SQL Data Type: nvarchar(400)`),
    CustomerPaymentMethod: z.string().nullable().describe(`
        * * Field Name: CustomerPaymentMethod
        * * Display Name: Customer Payment Method
        * * SQL Data Type: nvarchar(100)`),
    PaymentTermsType: z.string().nullable().describe(`
        * * Field Name: PaymentTermsType
        * * Display Name: Payment Terms Type
        * * SQL Data Type: nvarchar(200)`),
    PausedByUser: z.string().nullable().describe(`
        * * Field Name: PausedByUser
        * * Display Name: Paused By User
        * * SQL Data Type: nvarchar(100)`),
    OwnerUser: z.string().nullable().describe(`
        * * Field Name: OwnerUser
        * * Display Name: Owner User
        * * SQL Data Type: nvarchar(100)`),
    SalesRepUser: z.string().nullable().describe(`
        * * Field Name: SalesRepUser
        * * Display Name: Sales Rep User
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersStandingOrderEntityType = z.infer<typeof mjBizAppsOrdersStandingOrderSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Stored Value Accounts
 */
export const mjBizAppsOrdersStoredValueAccountSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Gift Card Number
        * * SQL Data Type: nvarchar(60)
        * * Description: The gift-card number / instrument code. Unique.`),
    IssuingCompanyID: z.string().describe(`
        * * Field Name: IssuingCompanyID
        * * Display Name: Issuing Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)`),
    InitialAmount: z.number().describe(`
        * * Field Name: InitialAmount
        * * Display Name: Initial Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: Face value at issuance.`),
    CurrentBalance: z.number().describe(`
        * * Field Name: CurrentBalance
        * * Display Name: Current Balance
        * * SQL Data Type: decimal(18, 2)
        * * Description: Current remaining balance (ledger-maintained via StoredValueTransaction).`),
    Status: z.union([z.literal('Active'), z.literal('Depleted'), z.literal('Expired'), z.literal('Suspended'), z.literal('Voided')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Depleted
    *   * Expired
    *   * Suspended
    *   * Voided
        * * Description: Active | Depleted | Expired | Suspended | Voided.`),
    IssuedFromOrderLineID: z.string().nullable().describe(`
        * * Field Name: IssuedFromOrderLineID
        * * Display Name: Issued From Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    BeneficiaryPersonID: z.string().nullable().describe(`
        * * Field Name: BeneficiaryPersonID
        * * Display Name: Beneficiary Person ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: FK to __mj_BizAppsCommon.Person — the card recipient.`),
    BeneficiaryOrganizationID: z.string().nullable().describe(`
        * * Field Name: BeneficiaryOrganizationID
        * * Display Name: Beneficiary Organization ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: FK to __mj_BizAppsCommon.Organization — the benefiting organization.`),
    ExpiresAt: z.date().nullable().describe(`
        * * Field Name: ExpiresAt
        * * Display Name: Expires At
        * * SQL Data Type: date
        * * Description: Expiration date where legally permitted. NULL = never.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    IssuingCompany: z.string().nullable().describe(`
        * * Field Name: IssuingCompany
        * * Display Name: Issuing Company
        * * SQL Data Type: nvarchar(50)`),
    BeneficiaryPerson: z.string().nullable().describe(`
        * * Field Name: BeneficiaryPerson
        * * Display Name: Beneficiary Person
        * * SQL Data Type: nvarchar(250)`),
    BeneficiaryOrganization: z.string().nullable().describe(`
        * * Field Name: BeneficiaryOrganization
        * * Display Name: Beneficiary Organization
        * * SQL Data Type: nvarchar(255)`),
});

export type mjBizAppsOrdersStoredValueAccountEntityType = z.infer<typeof mjBizAppsOrdersStoredValueAccountSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Stored Value Transactions
 */
export const mjBizAppsOrdersStoredValueTransactionSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    StoredValueAccountID: z.string().describe(`
        * * Field Name: StoredValueAccountID
        * * Display Name: Stored Value Account ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Stored Value Accounts (vwStoredValueAccounts.ID)`),
    TransactionType: z.union([z.literal('Adjust'), z.literal('Expire'), z.literal('Issue'), z.literal('Redeem'), z.literal('Refund')]).describe(`
        * * Field Name: TransactionType
        * * Display Name: Transaction Type
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Adjust
    *   * Expire
    *   * Issue
    *   * Redeem
    *   * Refund
        * * Description: Issue | Redeem | Refund | Adjust | Expire.`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)
        * * Description: Signed amount (+issue/refund, -redeem/expire).`),
    BalanceAfter: z.number().describe(`
        * * Field Name: BalanceAfter
        * * Display Name: Balance After
        * * SQL Data Type: decimal(18, 2)
        * * Description: Account balance after applying this transaction.`),
    RelatedPaymentID: z.string().nullable().describe(`
        * * Field Name: RelatedPaymentID
        * * Display Name: Related Payment ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)`),
    RelatedOrderHeaderID: z.string().nullable().describe(`
        * * Field Name: RelatedOrderHeaderID
        * * Display Name: Related Order Header ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    OccurredAt: z.date().describe(`
        * * Field Name: OccurredAt
        * * Display Name: Occurred At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp of the transaction.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    StoredValueAccount: z.string().nullable().describe(`
        * * Field Name: StoredValueAccount
        * * Display Name: Stored Value Account
        * * SQL Data Type: nvarchar(60)`),
    RelatedPayment: z.string().nullable().describe(`
        * * Field Name: RelatedPayment
        * * Display Name: Related Payment
        * * SQL Data Type: nvarchar(40)`),
    RelatedOrderHeader: z.string().nullable().describe(`
        * * Field Name: RelatedOrderHeader
        * * Display Name: Related Order Header
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersStoredValueTransactionEntityType = z.infer<typeof mjBizAppsOrdersStoredValueTransactionSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Subscription Events
 */
export const mjBizAppsOrdersSubscriptionEventSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    SubscriptionID: z.string().describe(`
        * * Field Name: SubscriptionID
        * * Display Name: Subscription
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)`),
    EventType: z.union([z.literal('Activated'), z.literal('AmountChanged'), z.literal('Canceled'), z.literal('CancellationRequested'), z.literal('Created'), z.literal('Extended'), z.literal('Migrated'), z.literal('Paused'), z.literal('PaymentFailed'), z.literal('PaymentSucceeded'), z.literal('RenewalOrderSpawned'), z.literal('Rescheduled'), z.literal('Resumed'), z.literal('Shortened'), z.literal('TrialEnded'), z.literal('TrialStarted')]).describe(`
        * * Field Name: EventType
        * * Display Name: Event Type
        * * SQL Data Type: nvarchar(40)
    * * Value List Type: List
    * * Possible Values 
    *   * Activated
    *   * AmountChanged
    *   * Canceled
    *   * CancellationRequested
    *   * Created
    *   * Extended
    *   * Migrated
    *   * Paused
    *   * PaymentFailed
    *   * PaymentSucceeded
    *   * RenewalOrderSpawned
    *   * Rescheduled
    *   * Resumed
    *   * Shortened
    *   * TrialEnded
    *   * TrialStarted
        * * Description: The lifecycle event kind (Created ... RenewalOrderSpawned).`),
    OccurredAt: z.date().describe(`
        * * Field Name: OccurredAt
        * * Display Name: Occurred At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp the event occurred.`),
    EventData: z.string().nullable().describe(`
        * * Field Name: EventData
        * * Display Name: Event Data
        * * SQL Data Type: nvarchar(MAX)
        * * Description: JSON event payload (provider webhook body or internal context).`),
    ProviderEventID: z.string().nullable().describe(`
        * * Field Name: ProviderEventID
        * * Display Name: Provider Event ID
        * * SQL Data Type: nvarchar(100)
        * * Description: Provider webhook event id — the idempotency key (unique when present).`),
    RelatedPaymentID: z.string().nullable().describe(`
        * * Field Name: RelatedPaymentID
        * * Display Name: Related Payment
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)`),
    RelatedOrderHeaderID: z.string().nullable().describe(`
        * * Field Name: RelatedOrderHeaderID
        * * Display Name: Related Order Header
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Subscription: z.string().nullable().describe(`
        * * Field Name: Subscription
        * * Display Name: Subscription
        * * SQL Data Type: nvarchar(40)`),
    RelatedPayment: z.string().nullable().describe(`
        * * Field Name: RelatedPayment
        * * Display Name: Related Payment
        * * SQL Data Type: nvarchar(40)`),
    RelatedOrderHeader: z.string().nullable().describe(`
        * * Field Name: RelatedOrderHeader
        * * Display Name: Related Order Header
        * * SQL Data Type: nvarchar(40)`),
});

export type mjBizAppsOrdersSubscriptionEventEntityType = z.infer<typeof mjBizAppsOrdersSubscriptionEventSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Subscription Families
 */
export const mjBizAppsOrdersSubscriptionFamilySchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: The selling company that owns the family. Only that company's products can belong to it.`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)
        * * Description: Short code for the family, unique within its company.`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)
        * * Description: Display name of the offering the family's bands belong to.`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)
        * * Description: Optional notes on the offering and its bands.`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: False retires the family from new product assignments. Products already in it keep it, and the overlap check still applies to them.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company
        * * SQL Data Type: nvarchar(50)`),
});

export type mjBizAppsOrdersSubscriptionFamilyEntityType = z.infer<typeof mjBizAppsOrdersSubscriptionFamilySchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Subscription Sequences
 */
export const mjBizAppsOrdersSubscriptionSequenceSchema = z.object({
    ID: z.number().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: int
        * * Default Value: 1`),
    NextSequenceNumber: z.number().describe(`
        * * Field Name: NextSequenceNumber
        * * Display Name: Next Sequence Number
        * * SQL Data Type: int
        * * Default Value: 1
        * * Description: The next subscription sequence number to assign.`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersSubscriptionSequenceEntityType = z.infer<typeof mjBizAppsOrdersSubscriptionSequenceSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Subscription Terms
 */
export const mjBizAppsOrdersSubscriptionTermSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    SubscriptionID: z.string().describe(`
        * * Field Name: SubscriptionID
        * * Display Name: Subscription
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)`),
    TermNumber: z.number().describe(`
        * * Field Name: TermNumber
        * * Display Name: Term Number
        * * SQL Data Type: int`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    StartDate: z.date().describe(`
        * * Field Name: StartDate
        * * Display Name: Start Date
        * * SQL Data Type: date`),
    EndDate: z.date().describe(`
        * * Field Name: EndDate
        * * Display Name: End Date
        * * SQL Data Type: date`),
    Amount: z.number().describe(`
        * * Field Name: Amount
        * * Display Name: Amount
        * * SQL Data Type: decimal(18, 2)`),
    IsProrated: z.boolean().describe(`
        * * Field Name: IsProrated
        * * Display Name: Is Prorated
        * * SQL Data Type: bit
        * * Default Value: 0`),
    ProrationFactor: z.number().nullable().describe(`
        * * Field Name: ProrationFactor
        * * Display Name: Proration Factor
        * * SQL Data Type: decimal(9, 6)`),
    RevenueRecognitionTypeID: z.string().describe(`
        * * Field Name: RevenueRecognitionTypeID
        * * Display Name: Revenue Recognition Type ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Revenue Recognition Types (vwRevenueRecognitionTypes.ID)`),
    Status: z.union([z.literal('Active'), z.literal('Canceled'), z.literal('Completed'), z.literal('Lapsed'), z.literal('Scheduled')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Scheduled
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Canceled
    *   * Completed
    *   * Lapsed
    *   * Scheduled`),
    CanceledAt: z.date().nullable().describe(`
        * * Field Name: CanceledAt
        * * Display Name: Canceled At
        * * SQL Data Type: datetimeoffset`),
    CancellationEffectiveDate: z.date().nullable().describe(`
        * * Field Name: CancellationEffectiveDate
        * * Display Name: Cancellation Effective Date
        * * SQL Data Type: date`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    Quantity: z.number().describe(`
        * * Field Name: Quantity
        * * Display Name: Quantity
        * * SQL Data Type: int
        * * Default Value: 1
        * * Description: How many seats this term covers: the quantity the order line bought, before any proration. A prorated first period scales the order line's Quantity to price the short period, so the line cannot be read for the seat count; entitlement grants and renewals read this instead. Whole seats only, at least 1.`),
    Subscription: z.string().nullable().describe(`
        * * Field Name: Subscription
        * * Display Name: Subscription
        * * SQL Data Type: nvarchar(40)`),
    RevenueRecognitionType: z.string().nullable().describe(`
        * * Field Name: RevenueRecognitionType
        * * Display Name: Revenue Recognition Type
        * * SQL Data Type: nvarchar(200)`),
});

export type mjBizAppsOrdersSubscriptionTermEntityType = z.infer<typeof mjBizAppsOrdersSubscriptionTermSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Subscription Types
 */
export const mjBizAppsOrdersSubscriptionTypeSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    Code: z.string().describe(`
        * * Field Name: Code
        * * Display Name: Code
        * * SQL Data Type: nvarchar(40)`),
    Name: z.string().describe(`
        * * Field Name: Name
        * * Display Name: Name
        * * SQL Data Type: nvarchar(200)`),
    Description: z.string().nullable().describe(`
        * * Field Name: Description
        * * Display Name: Description
        * * SQL Data Type: nvarchar(MAX)`),
    DriverClass: z.string().nullable().describe(`
        * * Field Name: DriverClass
        * * Display Name: Driver Class
        * * SQL Data Type: nvarchar(200)`),
    SubscriberScope: z.union([z.literal('Either'), z.literal('Organization'), z.literal('Person')]).describe(`
        * * Field Name: SubscriberScope
        * * Display Name: Subscriber Scope
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Either
    * * Value List Type: List
    * * Possible Values 
    *   * Either
    *   * Organization
    *   * Person`),
    BenefitModel: z.union([z.literal('Holder'), z.literal('Individual'), z.literal('Organization')]).describe(`
        * * Field Name: BenefitModel
        * * Display Name: Benefit Model
        * * SQL Data Type: nvarchar(30)
        * * Default Value: Holder
    * * Value List Type: List
    * * Possible Values 
    *   * Holder
    *   * Individual
    *   * Organization`),
    StartMode: z.union([z.literal('CalendarAnchored'), z.literal('Deferred'), z.literal('Immediate')]).describe(`
        * * Field Name: StartMode
        * * Display Name: Start Mode
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Immediate
    * * Value List Type: List
    * * Possible Values 
    *   * CalendarAnchored
    *   * Deferred
    *   * Immediate`),
    DeferredStartDays: z.number().nullable().describe(`
        * * Field Name: DeferredStartDays
        * * Display Name: Deferred Start Days
        * * SQL Data Type: int`),
    AnchorMonth: z.number().nullable().describe(`
        * * Field Name: AnchorMonth
        * * Display Name: Anchor Month
        * * SQL Data Type: tinyint`),
    AnchorDay: z.number().nullable().describe(`
        * * Field Name: AnchorDay
        * * Display Name: Anchor Day
        * * SQL Data Type: tinyint`),
    PartialPeriodMode: z.union([z.literal('ChargeFull'), z.literal('ExtendToNextAnchor'), z.literal('Prorate')]).nullable().describe(`
        * * Field Name: PartialPeriodMode
        * * Display Name: Partial Period Mode
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * ChargeFull
    *   * ExtendToNextAnchor
    *   * Prorate`),
    DefaultTermMonths: z.number().nullable().describe(`
        * * Field Name: DefaultTermMonths
        * * Display Name: Default Term (Months)
        * * SQL Data Type: int`),
    BillingCadence: z.union([z.literal('Annual'), z.literal('Custom'), z.literal('Monthly'), z.literal('Quarterly')]).describe(`
        * * Field Name: BillingCadence
        * * Display Name: Billing Cadence
        * * SQL Data Type: nvarchar(20)
        * * Default Value: Annual
    * * Value List Type: List
    * * Possible Values 
    *   * Annual
    *   * Custom
    *   * Monthly
    *   * Quarterly`),
    RecognitionCadence: z.union([z.literal('Annual'), z.literal('MatchBilling'), z.literal('Monthly'), z.literal('Quarterly')]).describe(`
        * * Field Name: RecognitionCadence
        * * Display Name: Recognition Cadence
        * * SQL Data Type: nvarchar(20)
        * * Default Value: MatchBilling
    * * Value List Type: List
    * * Possible Values 
    *   * Annual
    *   * MatchBilling
    *   * Monthly
    *   * Quarterly`),
    CustomCycleDays: z.number().nullable().describe(`
        * * Field Name: CustomCycleDays
        * * Display Name: Custom Cycle Days
        * * SQL Data Type: int`),
    TrialDays: z.number().describe(`
        * * Field Name: TrialDays
        * * Display Name: Trial Days
        * * SQL Data Type: int
        * * Default Value: 0`),
    ConcurrencyMode: z.union([z.literal('AllowMultiple'), z.literal('ExtendExisting'), z.literal('RejectDuplicate')]).describe(`
        * * Field Name: ConcurrencyMode
        * * Display Name: Concurrency Mode
        * * SQL Data Type: nvarchar(20)
        * * Default Value: ExtendExisting
    * * Value List Type: List
    * * Possible Values 
    *   * AllowMultiple
    *   * ExtendExisting
    *   * RejectDuplicate`),
    ReactivationMode: z.union([z.literal('AlwaysCreateNew'), z.literal('ReactivateExisting'), z.literal('ReactivateWithinWindow')]).describe(`
        * * Field Name: ReactivationMode
        * * Display Name: Reactivation Mode
        * * SQL Data Type: nvarchar(30)
        * * Default Value: AlwaysCreateNew
    * * Value List Type: List
    * * Possible Values 
    *   * AlwaysCreateNew
    *   * ReactivateExisting
    *   * ReactivateWithinWindow`),
    ReactivationWindowDays: z.number().nullable().describe(`
        * * Field Name: ReactivationWindowDays
        * * Display Name: Reactivation Window (Days)
        * * SQL Data Type: int`),
    AutoRenewDefault: z.boolean().describe(`
        * * Field Name: AutoRenewDefault
        * * Display Name: Auto Renew Default
        * * SQL Data Type: bit
        * * Default Value: 1`),
    RenewalLeadDays: z.number().nullable().describe(`
        * * Field Name: RenewalLeadDays
        * * Display Name: Renewal Lead Days
        * * SQL Data Type: int`),
    CancellationMode: z.union([z.literal('EndOfBillingPeriod'), z.literal('EndOfTerm'), z.literal('Immediate')]).describe(`
        * * Field Name: CancellationMode
        * * Display Name: Cancellation Mode
        * * SQL Data Type: nvarchar(20)
        * * Default Value: EndOfTerm
    * * Value List Type: List
    * * Possible Values 
    *   * EndOfBillingPeriod
    *   * EndOfTerm
    *   * Immediate`),
    CancellationRefundMode: z.union([z.literal('FullRefundWithinWindow'), z.literal('NoRefund'), z.literal('ProrateUnused')]).describe(`
        * * Field Name: CancellationRefundMode
        * * Display Name: Cancellation Refund Mode
        * * SQL Data Type: nvarchar(30)
        * * Default Value: NoRefund
    * * Value List Type: List
    * * Possible Values 
    *   * FullRefundWithinWindow
    *   * NoRefund
    *   * ProrateUnused`),
    CancellationWindowDays: z.number().nullable().describe(`
        * * Field Name: CancellationWindowDays
        * * Display Name: Cancellation Window (Days)
        * * SQL Data Type: int`),
    GracePeriodDays: z.number().describe(`
        * * Field Name: GracePeriodDays
        * * Display Name: Grace Period (Days)
        * * SQL Data Type: int
        * * Default Value: 0`),
    Sequence: z.number().describe(`
        * * Field Name: Sequence
        * * Display Name: Sequence
        * * SQL Data Type: int
        * * Default Value: 0`),
    IsActive: z.boolean().describe(`
        * * Field Name: IsActive
        * * Display Name: Is Active
        * * SQL Data Type: bit
        * * Default Value: 1`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
});

export type mjBizAppsOrdersSubscriptionTypeEntityType = z.infer<typeof mjBizAppsOrdersSubscriptionTypeSchema>;

/**
 * zod schema definition for the entity MJ_BizApps_Orders: Subscriptions
 */
export const mjBizAppsOrdersSubscriptionSchema = z.object({
    ID: z.string().describe(`
        * * Field Name: ID
        * * Display Name: ID
        * * SQL Data Type: uniqueidentifier
        * * Default Value: newsequentialid()`),
    SubscriptionNumber: z.string().describe(`
        * * Field Name: SubscriptionNumber
        * * Display Name: Subscription Number
        * * SQL Data Type: nvarchar(40)
        * * Description: Human-readable subscription identifier. Unique.`),
    CompanyID: z.string().describe(`
        * * Field Name: CompanyID
        * * Display Name: Company
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
        * * Description: The company whose product this subscription continues — stamped from Product.CompanyID at creation (D6). FK to __mj.Company.`),
    OrderLineID: z.string().describe(`
        * * Field Name: OrderLineID
        * * Display Name: Order Line
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)`),
    SubscriptionTypeID: z.string().describe(`
        * * Field Name: SubscriptionTypeID
        * * Display Name: Subscription Type
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Types (vwSubscriptionTypes.ID)`),
    ProductID: z.string().describe(`
        * * Field Name: ProductID
        * * Display Name: Product
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)`),
    HolderOrganizationID: z.string().nullable().describe(`
        * * Field Name: HolderOrganizationID
        * * Display Name: Holder Organization
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
        * * Description: FK to __mj_BizAppsCommon.Organization — the organization HOLDING this subscription (D65), fed from the order line's ship-to and possibly different from whoever paid.`),
    BeneficiaryPersonID: z.string().nullable().describe(`
        * * Field Name: BeneficiaryPersonID
        * * Display Name: Beneficiary Person
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
        * * Description: FK to __mj_BizAppsCommon.Person — who benefits (the member/seat), when distinct from the payer (BO-D39).`),
    Status: z.union([z.literal('Active'), z.literal('Canceled'), z.literal('Migrated'), z.literal('Paused'), z.literal('Trialing')]).describe(`
        * * Field Name: Status
        * * Display Name: Status
        * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Canceled
    *   * Migrated
    *   * Paused
    *   * Trialing
        * * Description: Active | Paused | Canceled | Migrated | Trialing.`),
    StartDate: z.date().describe(`
        * * Field Name: StartDate
        * * Display Name: Start Date
        * * SQL Data Type: date
        * * Description: Date the subscription began.`),
    TrialEndDate: z.date().nullable().describe(`
        * * Field Name: TrialEndDate
        * * Display Name: Trial End Date
        * * SQL Data Type: date
        * * Description: When the trial ends (Trialing status).`),
    CanceledAt: z.date().nullable().describe(`
        * * Field Name: CanceledAt
        * * Display Name: Canceled At
        * * SQL Data Type: datetimeoffset
        * * Description: UTC timestamp the cancellation was recorded.`),
    EndDate: z.date().nullable().describe(`
        * * Field Name: EndDate
        * * Display Name: End Date
        * * SQL Data Type: date
        * * Description: Final service date after cancellation/migration.`),
    AutoRenew: z.boolean().describe(`
        * * Field Name: AutoRenew
        * * Display Name: Auto Renew
        * * SQL Data Type: bit
        * * Default Value: 1
        * * Description: Whether renewal orders spawn automatically (Jeremy: auto-renew flag).`),
    RenewalLeadDays: z.number().nullable().describe(`
        * * Field Name: RenewalLeadDays
        * * Display Name: Renewal Lead Days
        * * SQL Data Type: int
        * * Description: How many days before CurrentPeriodEnd the renewal order is raised (Jeremy: invoice about three months ahead).`),
    PaymentProviderID: z.string().nullable().describe(`
        * * Field Name: PaymentProviderID
        * * Display Name: Payment Provider
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
        * * Description: The payment provider that bills this subscription. Required when ProviderSubscriptionID is set.`),
    ProviderSubscriptionID: z.string().nullable().describe(`
        * * Field Name: ProviderSubscriptionID
        * * Display Name: Provider Subscription ID
        * * SQL Data Type: nvarchar(100)
        * * Description: The gateway's id for a subscription it bills (for Stripe, sub_...). When set, the gateway named by PaymentProviderID charges every renewal and Orders' renewal jobs skip the subscription; NULL means Orders renews it.`),
    MigratesFromSubscriptionID: z.string().nullable().describe(`
        * * Field Name: MigratesFromSubscriptionID
        * * Display Name: Migrates From Subscription
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)`),
    MigratesToSubscriptionID: z.string().nullable().describe(`
        * * Field Name: MigratesToSubscriptionID
        * * Display Name: Migrates To Subscription
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)`),
    __mj_CreatedAt: z.date().describe(`
        * * Field Name: __mj_CreatedAt
        * * Display Name: Created At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    __mj_UpdatedAt: z.date().describe(`
        * * Field Name: __mj_UpdatedAt
        * * Display Name: Updated At
        * * SQL Data Type: datetimeoffset
        * * Default Value: getutcdate()`),
    DefaultCustomerPaymentMethodID: z.string().nullable().describe(`
        * * Field Name: DefaultCustomerPaymentMethodID
        * * Display Name: Default Customer Payment Method ID
        * * SQL Data Type: uniqueidentifier
        * * Related Entity/Foreign Key: MJ_BizApps_Orders: Customer Payment Methods (vwCustomerPaymentMethods.ID)
        * * Description: The saved card (wallet entry) this subscription is charged with at renewal. Set when the checkout that created the subscription kept the buyer's card. NULL means there is no renewal card and an automatic renewal cannot be charged.`),
    RenewalIncreasePercent: z.number().nullable().describe(`
        * * Field Name: RenewalIncreasePercent
        * * Display Name: Renewal Increase Percent
        * * SQL Data Type: decimal(7, 4)
        * * Description: Percent added to this subscription's price when it renews: the contract's negotiated annual increase. Overrides the product, its category and the company. NULL means inherit from the product, then its category and ancestors, then the company's OrderCompanyPolicy; NULL everywhere means no increase. Set 0 to renew with no increase where a default would apply.`),
    CarryDiscountOnRenewal: z.boolean().describe(`
        * * Field Name: CarryDiscountOnRenewal
        * * Display Name: Carry Discount On Renewal
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: Whether the discount on the term being renewed carries into the renewal. Off by default: a first-term discount lapses and the renewal starts from the undiscounted price. Set it for a discount agreed to continue, such as a multi-year concession.`),
    CancelAtPeriodEnd: z.boolean().describe(`
        * * Field Name: CancelAtPeriodEnd
        * * Display Name: Cancel At Period End
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when the customer has given notice that this subscription will cancel at the end of its current term. Keeps the subscription active through its paid term while preventing automated renewal spawning and excluding future renewals from cash forecasts.`),
    CancelNoticeDate: z.date().nullable().describe(`
        * * Field Name: CancelNoticeDate
        * * Display Name: Cancel Notice Date
        * * SQL Data Type: date
        * * Description: Date the customer gave notice to cancel at period end.`),
    CancelNoticeReason: z.string().nullable().describe(`
        * * Field Name: CancelNoticeReason
        * * Display Name: Cancel Notice Reason
        * * SQL Data Type: nvarchar(500)
        * * Description: Optional reason recorded when a subscription is marked Cancel at Period End.`),
    RetainPaymentScheduleOnRenewal: z.boolean().describe(`
        * * Field Name: RetainPaymentScheduleOnRenewal
        * * Display Name: Retain Payment Schedule On Renewal
        * * SQL Data Type: bit
        * * Default Value: 0
        * * Description: True when renewals of this subscription should retain the prior order's multi-installment payment schedule proportions and timing.`),
    Company: z.string().nullable().describe(`
        * * Field Name: Company
        * * Display Name: Company Name
        * * SQL Data Type: nvarchar(50)`),
    SubscriptionType: z.string().nullable().describe(`
        * * Field Name: SubscriptionType
        * * Display Name: Subscription Type Name
        * * SQL Data Type: nvarchar(200)`),
    Product: z.string().nullable().describe(`
        * * Field Name: Product
        * * Display Name: Product Name
        * * SQL Data Type: nvarchar(200)`),
    HolderOrganization: z.string().nullable().describe(`
        * * Field Name: HolderOrganization
        * * Display Name: Holder Organization Name
        * * SQL Data Type: nvarchar(255)`),
    BeneficiaryPerson: z.string().nullable().describe(`
        * * Field Name: BeneficiaryPerson
        * * Display Name: Beneficiary Person Name
        * * SQL Data Type: nvarchar(250)`),
    PaymentProvider: z.string().nullable().describe(`
        * * Field Name: PaymentProvider
        * * Display Name: Payment Provider Name
        * * SQL Data Type: nvarchar(200)`),
    MigratesFromSubscription: z.string().nullable().describe(`
        * * Field Name: MigratesFromSubscription
        * * Display Name: Migrates From Subscription
        * * SQL Data Type: nvarchar(40)`),
    MigratesToSubscription: z.string().nullable().describe(`
        * * Field Name: MigratesToSubscription
        * * Display Name: Migrates To Subscription
        * * SQL Data Type: nvarchar(40)`),
    DefaultCustomerPaymentMethod: z.string().nullable().describe(`
        * * Field Name: DefaultCustomerPaymentMethod
        * * Display Name: Default Customer Payment Method
        * * SQL Data Type: nvarchar(100)`),
});

export type mjBizAppsOrdersSubscriptionEntityType = z.infer<typeof mjBizAppsOrdersSubscriptionSchema>;
