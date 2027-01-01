import { BaseEntity, EntitySaveOptions, EntityDeleteOptions, CompositeKey, ValidationResult, ValidationErrorInfo, ValidationErrorType, Metadata, ProviderType, DatabaseProviderBase, RunView } from "@memberjunction/core";
import { RegisterClass, UUIDsEqual } from "@memberjunction/global";
export * from '../schemas/__mj_BizAppsOrders.js';
import type {
  mjBizAppsOrdersChargeTypeEntityType,
  mjBizAppsOrdersCheckoutSessionStepEntityType,
  mjBizAppsOrdersCheckoutSessionEntityType,
  mjBizAppsOrdersCheckoutWidgetDistributionEntityType,
  mjBizAppsOrdersCheckoutWidgetEntityType,
  mjBizAppsOrdersCustomerPaymentMethodEntityType,
  mjBizAppsOrdersCustomerPaymentTermsEntityType,
  mjBizAppsOrdersCustomerTaxExemptionEntityType,
  mjBizAppsOrdersDimensionDefaultEntityType,
  mjBizAppsOrdersEntitlementAccessOverrideEntityType,
  mjBizAppsOrdersEntitlementGrantEntityType,
  mjBizAppsOrdersEventOrderLineEntityType,
  mjBizAppsOrdersEventProductEntityType,
  mjBizAppsOrdersExternalCustomerEntityType,
  mjBizAppsOrdersExternalInvoiceEntityType,
  mjBizAppsOrdersExternalPaymentEntityType,
  mjBizAppsOrdersInstalmentLineAllocationEntityType,
  mjBizAppsOrdersInstalmentLineBillingEntityType,
  mjBizAppsOrdersOrderAdjustmentAllocationEntityType,
  mjBizAppsOrdersOrderAdjustmentEntityType,
  mjBizAppsOrdersOrderChargeAllocationEntityType,
  mjBizAppsOrdersOrderChargeEntityType,
  mjBizAppsOrdersOrderCheckoutAnswerEntityType,
  mjBizAppsOrdersOrderCompanyPolicyEntityType,
  mjBizAppsOrdersOrderConcessionEntityType,
  mjBizAppsOrdersOrderHeaderPaymentScheduleEntityType,
  mjBizAppsOrdersOrderHeaderEntityType,
  mjBizAppsOrdersOrderLineChoiceEntityType,
  mjBizAppsOrdersOrderLineDimensionEntityType,
  mjBizAppsOrdersOrderLinePriceComponentEntityType,
  mjBizAppsOrdersOrderLineProgressMeasurementEntityType,
  mjBizAppsOrdersOrderLineEntityType,
  mjBizAppsOrdersOrderSequenceEntityType,
  mjBizAppsOrdersOrderShipmentEventEntityType,
  mjBizAppsOrdersOrderShipmentLineEntityType,
  mjBizAppsOrdersOrderShipmentEntityType,
  mjBizAppsOrdersOutboundDeliveryEntityType,
  mjBizAppsOrdersOutboundEventEntityType,
  mjBizAppsOrdersPaymentDetailEntityType,
  mjBizAppsOrdersPaymentHeaderEntityType,
  mjBizAppsOrdersPaymentIntentEntityType,
  mjBizAppsOrdersPaymentLineEntityType,
  mjBizAppsOrdersPaymentProviderPriceEntityType,
  mjBizAppsOrdersPaymentProviderSyncStateEntityType,
  mjBizAppsOrdersPaymentProviderTypeEntityType,
  mjBizAppsOrdersPaymentProviderEntityType,
  mjBizAppsOrdersPaymentSequenceEntityType,
  mjBizAppsOrdersPaymentTermsTypeEntityType,
  mjBizAppsOrdersPaymentTypeEntityType,
  mjBizAppsOrdersPaymentWebhookDeliveryEntityType,
  mjBizAppsOrdersPriceListAssignmentEntityType,
  mjBizAppsOrdersPriceListEntityType,
  mjBizAppsOrdersPriceTierEntityType,
  mjBizAppsOrdersProductBundleItemEntityType,
  mjBizAppsOrdersProductCategoryEntityType,
  mjBizAppsOrdersProductEntitlementEntityType,
  mjBizAppsOrdersProductPriceEntityType,
  mjBizAppsOrdersProductTypeEntityType,
  mjBizAppsOrdersProductEntityType,
  mjBizAppsOrdersPromotionCodeEntityType,
  mjBizAppsOrdersPromotionTargetEntityType,
  mjBizAppsOrdersPromotionTypeEntityType,
  mjBizAppsOrdersPromotionEntityType,
  mjBizAppsOrdersReferralProgramEntityType,
  mjBizAppsOrdersRefundRequestEntityType,
  mjBizAppsOrdersRevenueRecognitionTypeEntityType,
  mjBizAppsOrdersSalesAuthorityEntityType,
  mjBizAppsOrdersSalesAuthorityMixTierEntityType,
  mjBizAppsOrdersSalesRuleEntityType,
  mjBizAppsOrdersShipmentEventTypeEntityType,
  mjBizAppsOrdersShippingProviderAccountEntityType,
  mjBizAppsOrdersShippingProviderEntityType,
  mjBizAppsOrdersStandingOrderFulfillmentEntityType,
  mjBizAppsOrdersStandingOrderLineEntityType,
  mjBizAppsOrdersStandingOrderEntityType,
  mjBizAppsOrdersStoredValueAccountEntityType,
  mjBizAppsOrdersStoredValueTransactionEntityType,
  mjBizAppsOrdersSubscriptionEventEntityType,
  mjBizAppsOrdersSubscriptionFamilyEntityType,
  mjBizAppsOrdersSubscriptionSequenceEntityType,
  mjBizAppsOrdersSubscriptionTermEntityType,
  mjBizAppsOrdersSubscriptionTypeEntityType,
  mjBizAppsOrdersSubscriptionEntityType
} from '../schemas/__mj_BizAppsOrders.js';
import { mjBizAppsCommonAddressEntity } from '@mj-biz-apps/common-entities';

/**
 * MJ_BizApps_Orders: Charge Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ChargeType
 * * Base View: vwChargeTypes
 * * @description A kind of charge and how it computes. Shipping, handling, surcharges AND TAX are all charges - modelling tax this way means multi-layer tax (state, county, city) is several charges rather than a special case, so ordering, allocation, GL treatment and overrides are written once and apply to all of them.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Charge Types')
export class mjBizAppsOrdersChargeTypeEntity extends BaseEntity<mjBizAppsOrdersChargeTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Charge Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Charge Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersChargeTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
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
    * * Description: Shipping | Handling | Tax | Surcharge | Fee.
    */
    get Category(): 'Fee' | 'Handling' | 'Shipping' | 'Surcharge' | 'Tax' {
        return this.Get('Category');
    }
    set Category(value: 'Fee' | 'Handling' | 'Shipping' | 'Surcharge' | 'Tax') {
        this.Set('Category', value);
    }

    /**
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
    * * Description: What the charge computes on: LineNet (the discounted line), LineNetPlusCharges (after earlier charges in sequence), OrderNet, or Flat. This is the field that makes tax-on-shipping work, which is jurisdiction-dependent and therefore configuration rather than code.
    */
    get Basis(): 'Flat' | 'LineNet' | 'LineNetPlusCharges' | 'OrderNet' {
        return this.Get('Basis');
    }
    set Basis(value: 'Flat' | 'LineNet' | 'LineNetPlusCharges' | 'OrderNet') {
        this.Set('Basis', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Application order. Charges compute in this order and later ones may build on earlier ones via Basis.
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: AllowsOverride
    * * Display Name: Allows Override
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether a human may override a computed charge of this type.
    */
    get AllowsOverride(): boolean {
        return this.Get('AllowsOverride');
    }
    set AllowsOverride(value: boolean) {
        this.Set('AllowsOverride', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Checkout Session Steps - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: CheckoutSessionStep
 * * Base View: vwCheckoutSessionSteps
 * * @description One post-payment step of one checkout session: whether it ran, how many times, and how the last attempt ended. Written outside the step's own transaction, so a rolled-back step still records its failure. A Failed row, or a Running row left unfinished, needs review; Orders.ReplayCheckoutStep re-drives it.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Checkout Session Steps')
export class mjBizAppsOrdersCheckoutSessionStepEntity extends BaseEntity<mjBizAppsOrdersCheckoutSessionStepEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Checkout Session Steps record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Checkout Session Steps record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersCheckoutSessionStepEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Checkout Session Steps entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Attempts: The number of attempts must be zero or greater to prevent negative attempt counts from being recorded.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAttemptsNonNegative(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The number of attempts must be zero or greater to prevent negative attempt counts from being recorded.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAttemptsNonNegative(result: ValidationResult) {
    	if (this.Attempts < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Attempts",
    			"Attempts cannot be negative. It must be 0 or greater.",
    			this.Attempts,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: CheckoutSessionID
    * * Display Name: Checkout Session ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Sessions (vwCheckoutSessions.ID)
    * * Description: The checkout session this step belongs to.
    */
    get CheckoutSessionID(): string {
        return this.Get('CheckoutSessionID');
    }
    set CheckoutSessionID(value: string) {
        this.Set('CheckoutSessionID', value);
    }

    /**
    * * Field Name: StepName
    * * Display Name: Step Name
    * * SQL Data Type: nvarchar(50)
    * * Value List Type: List
    * * Possible Values 
    *   * Capture
    *   * Confirm
    * * Description: Which post-payment step. Confirm: the order confirms, booking and creating entitlement grants in one transaction. Capture: the payment is booked against the order.
    */
    get StepName(): 'Capture' | 'Confirm' {
        return this.Get('StepName');
    }
    set StepName(value: 'Capture' | 'Confirm') {
        this.Set('StepName', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Running
    * * Value List Type: List
    * * Possible Values 
    *   * Failed
    *   * Running
    *   * Succeeded
    * * Description: Running: an attempt started and has not reported back; one left Running long after LastAttemptAt was interrupted. Succeeded: the step is done, and replaying it does nothing. Failed: the last attempt failed; LastError says why.
    */
    get Status(): 'Failed' | 'Running' | 'Succeeded' {
        return this.Get('Status');
    }
    set Status(value: 'Failed' | 'Running' | 'Succeeded') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Attempts
    * * Display Name: Attempts
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: How many times the step has been attempted, from any source.
    */
    get Attempts(): number {
        return this.Get('Attempts');
    }
    set Attempts(value: number) {
        this.Set('Attempts', value);
    }

    /**
    * * Field Name: LastError
    * * Display Name: Last Error
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The error from the last failed attempt. Cleared when the step succeeds.
    */
    get LastError(): string | null {
        return this.Get('LastError');
    }
    set LastError(value: string | null) {
        this.Set('LastError', value);
    }

    /**
    * * Field Name: Retryable
    * * Display Name: Retryable
    * * SQL Data Type: bit
    * * Description: Whether the last failure can succeed on a later attempt without anything changing (1), or needs a fix to the data first (0). NULL when the step has not failed or the step does not classify its failures.
    */
    get Retryable(): boolean | null {
        return this.Get('Retryable');
    }
    set Retryable(value: boolean | null) {
        this.Set('Retryable', value);
    }

    /**
    * * Field Name: LastAttemptSource
    * * Display Name: Last Attempt Source
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Checkout
    *   * Replay
    *   * Webhook
    * * Description: What started the last attempt. Checkout: the buyer's complete call. Webhook: a payment-provider event. Replay: an operator, through Orders.ReplayCheckoutStep.
    */
    get LastAttemptSource(): 'Checkout' | 'Replay' | 'Webhook' {
        return this.Get('LastAttemptSource');
    }
    set LastAttemptSource(value: 'Checkout' | 'Replay' | 'Webhook') {
        this.Set('LastAttemptSource', value);
    }

    /**
    * * Field Name: LastReplayedByUserID
    * * Display Name: Last Replayed By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: The operator who last replayed this step. NULL if it was never replayed.
    */
    get LastReplayedByUserID(): string | null {
        return this.Get('LastReplayedByUserID');
    }
    set LastReplayedByUserID(value: string | null) {
        this.Set('LastReplayedByUserID', value);
    }

    /**
    * * Field Name: FirstAttemptAt
    * * Display Name: First Attempt At
    * * SQL Data Type: datetimeoffset
    * * Description: When the step was first attempted.
    */
    get FirstAttemptAt(): Date {
        return this.Get('FirstAttemptAt');
    }
    set FirstAttemptAt(value: Date) {
        this.Set('FirstAttemptAt', value);
    }

    /**
    * * Field Name: LastAttemptAt
    * * Display Name: Last Attempt At
    * * SQL Data Type: datetimeoffset
    * * Description: When the most recent attempt started.
    */
    get LastAttemptAt(): Date {
        return this.Get('LastAttemptAt');
    }
    set LastAttemptAt(value: Date) {
        this.Set('LastAttemptAt', value);
    }

    /**
    * * Field Name: SucceededAt
    * * Display Name: Succeeded At
    * * SQL Data Type: datetimeoffset
    * * Description: When the step succeeded. NULL until it does.
    */
    get SucceededAt(): Date | null {
        return this.Get('SucceededAt');
    }
    set SucceededAt(value: Date | null) {
        this.Set('SucceededAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: CheckoutSession
    * * Display Name: Checkout Session
    * * SQL Data Type: nvarchar(100)
    */
    get CheckoutSession(): string | null {
        return this.Get('CheckoutSession');
    }

    /**
    * * Field Name: LastReplayedByUser
    * * Display Name: Last Replayed By User
    * * SQL Data Type: nvarchar(100)
    */
    get LastReplayedByUser(): string | null {
        return this.Get('LastReplayedByUser');
    }
}


/**
 * MJ_BizApps_Orders: Checkout Sessions - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: CheckoutSession
 * * Base View: vwCheckoutSessions
 * * @description Server-side state tracking for an anonymous or authenticated checkout attempt, linking client session key to draft orders and payment intents.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Checkout Sessions')
export class mjBizAppsOrdersCheckoutSessionEntity extends BaseEntity<mjBizAppsOrdersCheckoutSessionEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Checkout Sessions record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Checkout Sessions record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersCheckoutSessionEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: CheckoutWidgetID
    * * Display Name: Checkout Widget ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Widgets (vwCheckoutWidgets.ID)
    */
    get CheckoutWidgetID(): string {
        return this.Get('CheckoutWidgetID');
    }
    set CheckoutWidgetID(value: string) {
        this.Set('CheckoutWidgetID', value);
    }

    /**
    * * Field Name: DistributionID
    * * Display Name: Distribution ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Widget Distributions (vwCheckoutWidgetDistributions.ID)
    */
    get DistributionID(): string | null {
        return this.Get('DistributionID');
    }
    set DistributionID(value: string | null) {
        this.Set('DistributionID', value);
    }

    /**
    * * Field Name: ClientSessionKey
    * * Display Name: Client Session Key
    * * SQL Data Type: nvarchar(100)
    */
    get ClientSessionKey(): string {
        return this.Get('ClientSessionKey');
    }
    set ClientSessionKey(value: string) {
        this.Set('ClientSessionKey', value);
    }

    /**
    * * Field Name: Email
    * * Display Name: Email
    * * SQL Data Type: nvarchar(255)
    */
    get Email(): string | null {
        return this.Get('Email');
    }
    set Email(value: string | null) {
        this.Set('Email', value);
    }

    /**
    * * Field Name: PersonID
    * * Display Name: Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get PersonID(): string | null {
        return this.Get('PersonID');
    }
    set PersonID(value: string | null) {
        this.Set('PersonID', value);
    }

    /**
    * * Field Name: DraftOrderID
    * * Display Name: Draft Order ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get DraftOrderID(): string | null {
        return this.Get('DraftOrderID');
    }
    set DraftOrderID(value: string | null) {
        this.Set('DraftOrderID', value);
    }

    /**
    * * Field Name: PaymentIntentID
    * * Display Name: Payment Intent ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Intents (vwPaymentIntents.ID)
    */
    get PaymentIntentID(): string | null {
        return this.Get('PaymentIntentID');
    }
    set PaymentIntentID(value: string | null) {
        this.Set('PaymentIntentID', value);
    }

    /**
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
    *   * Processing
    */
    get Status(): 'Abandoned' | 'Confirmed' | 'Expired' | 'Open' | 'Processing' {
        return this.Get('Status');
    }
    set Status(value: 'Abandoned' | 'Confirmed' | 'Expired' | 'Open' | 'Processing') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: ExpiresAt
    * * Display Name: Expires At
    * * SQL Data Type: datetimeoffset
    */
    get ExpiresAt(): Date {
        return this.Get('ExpiresAt');
    }
    set ExpiresAt(value: Date) {
        this.Set('ExpiresAt', value);
    }

    /**
    * * Field Name: MetadataJSON
    * * Display Name: Metadata
    * * SQL Data Type: nvarchar(MAX)
    */
    get MetadataJSON(): string | null {
        return this.Get('MetadataJSON');
    }
    set MetadataJSON(value: string | null) {
        this.Set('MetadataJSON', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: AutoRenewConsentAt
    * * Display Name: Auto Renew Consent At
    * * SQL Data Type: datetimeoffset
    * * Description: When the buyer agreed to be charged automatically at renewal. NULL when the widget asked for no such agreement.
    */
    get AutoRenewConsentAt(): Date | null {
        return this.Get('AutoRenewConsentAt');
    }
    set AutoRenewConsentAt(value: Date | null) {
        this.Set('AutoRenewConsentAt', value);
    }

    /**
    * * Field Name: AutoRenewConsentText
    * * Display Name: Auto Renew Consent Text
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The automatic-renewal wording the buyer agreed to, copied from the widget's server-side configuration (autoRenewConsentText) at the moment of agreement.
    */
    get AutoRenewConsentText(): string | null {
        return this.Get('AutoRenewConsentText');
    }
    set AutoRenewConsentText(value: string | null) {
        this.Set('AutoRenewConsentText', value);
    }

    /**
    * * Field Name: CheckoutWidget
    * * Display Name: Checkout Widget
    * * SQL Data Type: nvarchar(100)
    */
    get CheckoutWidget(): string | null {
        return this.Get('CheckoutWidget');
    }

    /**
    * * Field Name: Distribution
    * * Display Name: Distribution
    * * SQL Data Type: nvarchar(255)
    */
    get Distribution(): string | null {
        return this.Get('Distribution');
    }

    /**
    * * Field Name: Person
    * * Display Name: Person
    * * SQL Data Type: nvarchar(250)
    */
    get Person(): string | null {
        return this.Get('Person');
    }

    /**
    * * Field Name: DraftOrder
    * * Display Name: Draft Order
    * * SQL Data Type: nvarchar(40)
    */
    get DraftOrder(): string | null {
        return this.Get('DraftOrder');
    }

    /**
    * * Field Name: PaymentIntent
    * * Display Name: Payment Intent
    * * SQL Data Type: nvarchar(100)
    */
    get PaymentIntent(): string | null {
        return this.Get('PaymentIntent');
    }
}


/**
 * MJ_BizApps_Orders: Checkout Widget Distributions - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: CheckoutWidgetDistribution
 * * Base View: vwCheckoutWidgetDistributions
 * * @description Public distribution endpoint for a CheckoutWidget, wrapping an anonymous scoped magic link invite and vanity slug with instant revocation capability.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Checkout Widget Distributions')
export class mjBizAppsOrdersCheckoutWidgetDistributionEntity extends BaseEntity<mjBizAppsOrdersCheckoutWidgetDistributionEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Checkout Widget Distributions record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Checkout Widget Distributions record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersCheckoutWidgetDistributionEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: CheckoutWidgetID
    * * Display Name: Checkout Widget
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Widgets (vwCheckoutWidgets.ID)
    */
    get CheckoutWidgetID(): string {
        return this.Get('CheckoutWidgetID');
    }
    set CheckoutWidgetID(value: string) {
        this.Set('CheckoutWidgetID', value);
    }

    /**
    * * Field Name: Slug
    * * Display Name: Vanity Slug
    * * SQL Data Type: nvarchar(255)
    */
    get Slug(): string {
        return this.Get('Slug');
    }
    set Slug(value: string) {
        this.Set('Slug', value);
    }

    /**
    * * Field Name: MagicLinkInviteID
    * * Display Name: Magic Link Invite
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Magic Link Invites (vwMagicLinkInvites.ID)
    */
    get MagicLinkInviteID(): string | null {
        return this.Get('MagicLinkInviteID');
    }
    set MagicLinkInviteID(value: string | null) {
        this.Set('MagicLinkInviteID', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Revoked
    */
    get Status(): 'Active' | 'Revoked' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Revoked') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: RevokedAt
    * * Display Name: Revoked At
    * * SQL Data Type: datetimeoffset
    */
    get RevokedAt(): Date | null {
        return this.Get('RevokedAt');
    }
    set RevokedAt(value: Date | null) {
        this.Set('RevokedAt', value);
    }

    /**
    * * Field Name: RevocationReason
    * * Display Name: Revocation Reason
    * * SQL Data Type: nvarchar(500)
    */
    get RevocationReason(): string | null {
        return this.Get('RevocationReason');
    }
    set RevocationReason(value: string | null) {
        this.Set('RevocationReason', value);
    }

    /**
    * * Field Name: EmbedSnippet
    * * Display Name: Embed Snippet
    * * SQL Data Type: nvarchar(MAX)
    */
    get EmbedSnippet(): string | null {
        return this.Get('EmbedSnippet');
    }
    set EmbedSnippet(value: string | null) {
        this.Set('EmbedSnippet', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: CheckoutWidget
    * * Display Name: Checkout Widget Name
    * * SQL Data Type: nvarchar(100)
    */
    get CheckoutWidget(): string | null {
        return this.Get('CheckoutWidget');
    }
}


/**
 * MJ_BizApps_Orders: Checkout Widgets - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: CheckoutWidget
 * * Base View: vwCheckoutWidgets
 * * @description Metadata configuration for an embeddable checkout widget instance. Specifies selling company, product lines, layout rules, theme variables, and security policies.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Checkout Widgets')
export class mjBizAppsOrdersCheckoutWidgetEntity extends BaseEntity<mjBizAppsOrdersCheckoutWidgetEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Checkout Widgets record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Checkout Widgets record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersCheckoutWidgetEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(100)
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Draft
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Disabled
    *   * Draft
    */
    get Status(): 'Active' | 'Disabled' | 'Draft' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Disabled' | 'Draft') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Configuration
    * * Display Name: Configuration
    * * SQL Data Type: nvarchar(MAX)
    */
    get Configuration(): string | null {
        return this.Get('Configuration');
    }
    set Configuration(value: string | null) {
        this.Set('Configuration', value);
    }

    /**
    * * Field Name: CustomCSS
    * * Display Name: Custom CSS
    * * SQL Data Type: nvarchar(MAX)
    */
    get CustomCSS(): string | null {
        return this.Get('CustomCSS');
    }
    set CustomCSS(value: string | null) {
        this.Set('CustomCSS', value);
    }

    /**
    * * Field Name: CustomJS
    * * Display Name: Custom JavaScript
    * * SQL Data Type: nvarchar(MAX)
    */
    get CustomJS(): string | null {
        return this.Get('CustomJS');
    }
    set CustomJS(value: string | null) {
        this.Set('CustomJS', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }
}


/**
 * MJ_BizApps_Orders: Customer Payment Methods - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: CustomerPaymentMethod
 * * Base View: vwCustomerPaymentMethods
 * * @description A stored payment method token for a customer (BO-D46). Provider token references only — never card data.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Customer Payment Methods')
export class mjBizAppsOrdersCustomerPaymentMethodEntity extends BaseEntity<mjBizAppsOrdersCustomerPaymentMethodEntityType> {

  /**
  * Embedded record: MJ_BizApps_Orders: Payment Details
  *
  * 1:1 peer joined by this record's PaymentDetailID. Loaded and saved with this
  * MJ_BizApps_Orders: Customer Payment Methods record — see packages/MJCore/docs/embedded-records.md.
  * Declared by EntityField.EmbeddedRecord on 'MJ_BizApps_Orders: Customer Payment Methods.PaymentDetailID'; edit that row, not this file.
  * Always present after GetEntityObject / NewRecord.
  */
  private readonly __emb_PaymentDetailID = this.DeclareEmbeddedRecord<mjBizAppsOrdersPaymentDetailEntity>({
      ForeignKeyField: 'PaymentDetailID',
        RelatedEntity: 'MJ_BizApps_Orders: Payment Details',
        OnClear: 'delete',
        LoadNested: 'inherit',
  });
  public get PaymentDetailID_Object(): mjBizAppsOrdersPaymentDetailEntity {
      return this.__emb_PaymentDetailID.Value!;
  }
  public PaymentDetailID_EnsureObject(): mjBizAppsOrdersPaymentDetailEntity {
      return this.__emb_PaymentDetailID.Ensure();
  }

    /**
    * Loads the MJ_BizApps_Orders: Customer Payment Methods record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Customer Payment Methods record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersCustomerPaymentMethodEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Customer Payment Methods entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: An owner must be assigned to each record. Either an Owner Person or an Owner Organization must be specified.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAtLeastOneOwnerSpecified(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * An owner must be assigned to each record. Either an Owner Person or an Owner Organization must be specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAtLeastOneOwnerSpecified(result: ValidationResult) {
    	if (this.OwnerPersonID == null && this.OwnerOrganizationID == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"OwnerPersonID",
    			"An owner must be specified. Either Owner Person or Owner Organization must be set.",
    			this.OwnerPersonID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OwnerPersonID
    * * Display Name: Owner Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get OwnerPersonID(): string | null {
        return this.Get('OwnerPersonID');
    }
    set OwnerPersonID(value: string | null) {
        this.Set('OwnerPersonID', value);
    }

    /**
    * * Field Name: OwnerOrganizationID
    * * Display Name: Owner Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: FK to __mj_BizAppsCommon.Organization — the organization this saved method belongs to (D65). Nullable; CK_CustomerPaymentMethod_Owner requires a person or an organization.
    */
    get OwnerOrganizationID(): string | null {
        return this.Get('OwnerOrganizationID');
    }
    set OwnerOrganizationID(value: string | null) {
        this.Set('OwnerOrganizationID', value);
    }

    /**
    * * Field Name: PaymentDetailID
    * * Display Name: Payment Detail ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Details (vwPaymentDetails.ID)
    */
    get PaymentDetailID(): string {
        return this.Get('PaymentDetailID');
    }
    set PaymentDetailID(value: string) {
        this.Set('PaymentDetailID', value);
    }

    /**
    * * Field Name: Nickname
    * * Display Name: Nickname
    * * SQL Data Type: nvarchar(100)
    */
    get Nickname(): string | null {
        return this.Get('Nickname');
    }
    set Nickname(value: string | null) {
        this.Set('Nickname', value);
    }

    /**
    * * Field Name: IsDefault
    * * Display Name: Is Default
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Whether this is the customer's default method for charge-on-file.
    */
    get IsDefault(): boolean {
        return this.Get('IsDefault');
    }
    set IsDefault(value: boolean) {
        this.Set('IsDefault', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether this method is active/usable.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OwnerPerson
    * * Display Name: Owner Person Name
    * * SQL Data Type: nvarchar(250)
    */
    get OwnerPerson(): string | null {
        return this.Get('OwnerPerson');
    }

    /**
    * * Field Name: OwnerOrganization
    * * Display Name: Owner Organization Name
    * * SQL Data Type: nvarchar(255)
    */
    get OwnerOrganization(): string | null {
        return this.Get('OwnerOrganization');
    }

    /**
    * * Field Name: PaymentDetail
    * * Display Name: Payment Detail
    * * SQL Data Type: char(4)
    */
    get PaymentDetail(): string | null {
        return this.Get('PaymentDetail');
    }
}


/**
 * MJ_BizApps_Orders: Customer Payment Terms - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: CustomerPaymentTerms
 * * Base View: vwCustomerPaymentTerms
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Customer Payment Terms')
export class mjBizAppsOrdersCustomerPaymentTermsEntity extends BaseEntity<mjBizAppsOrdersCustomerPaymentTermsEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Customer Payment Terms record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Customer Payment Terms record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersCustomerPaymentTermsEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Customer Payment Terms entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: When both start and end dates are provided, the end date must be after the start date.
    * * Table-Level: Each record must be associated with either an Organization or a Person, but not both. One of these associations is required to ensure proper ownership.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateEndedAtAfterStartedAt(result);
        this.ValidateOrganizationOrPersonAssociation(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * When both start and end dates are provided, the end date must be after the start date.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEndedAtAfterStartedAt(result: ValidationResult) {
    	if (this.StartedAt != null && this.EndedAt != null && this.EndedAt <= this.StartedAt) {
    		result.Errors.push(new ValidationErrorInfo(
    			"EndedAt",
    			"End date must be after start date.",
    			this.EndedAt,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Each record must be associated with either an Organization or a Person, but not both. One of these associations is required to ensure proper ownership.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateOrganizationOrPersonAssociation(result: ValidationResult) {
    	const hasOrganization = this.OrganizationID != null;
    	const hasPerson = this.PersonID != null;
    
    	if (hasOrganization && hasPerson) {
    		result.Errors.push(new ValidationErrorInfo(
    			"OrganizationID",
    			"Cannot associate with both an Organization and a Person. Please choose only one.",
    			this.OrganizationID,
    			ValidationErrorType.Failure
    		));
    	} else if (!hasOrganization && !hasPerson) {
    		result.Errors.push(new ValidationErrorInfo(
    			"OrganizationID",
    			"Must associate with either an Organization or a Person.",
    			null,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrganizationID
    * * Display Name: Organization
    * * SQL Data Type: uniqueidentifier
    */
    get OrganizationID(): string | null {
        return this.Get('OrganizationID');
    }
    set OrganizationID(value: string | null) {
        this.Set('OrganizationID', value);
    }

    /**
    * * Field Name: PersonID
    * * Display Name: Person
    * * SQL Data Type: uniqueidentifier
    */
    get PersonID(): string | null {
        return this.Get('PersonID');
    }
    set PersonID(value: string | null) {
        this.Set('PersonID', value);
    }

    /**
    * * Field Name: PaymentTermsTypeID
    * * Display Name: Payment Terms Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)
    */
    get PaymentTermsTypeID(): string {
        return this.Get('PaymentTermsTypeID');
    }
    set PaymentTermsTypeID(value: string) {
        this.Set('PaymentTermsTypeID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    */
    get CompanyID(): string | null {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string | null) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: StartedAt
    * * Display Name: Started At
    * * SQL Data Type: datetimeoffset
    */
    get StartedAt(): Date | null {
        return this.Get('StartedAt');
    }
    set StartedAt(value: Date | null) {
        this.Set('StartedAt', value);
    }

    /**
    * * Field Name: EndedAt
    * * Display Name: Ended At
    * * SQL Data Type: datetimeoffset
    */
    get EndedAt(): Date | null {
        return this.Get('EndedAt');
    }
    set EndedAt(value: Date | null) {
        this.Set('EndedAt', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(10)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
    */
    get Status(): 'Active' | 'Inactive' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Inactive') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Comments
    * * Display Name: Comments
    * * SQL Data Type: nvarchar(MAX)
    */
    get Comments(): string | null {
        return this.Get('Comments');
    }
    set Comments(value: string | null) {
        this.Set('Comments', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PaymentTermsType
    * * Display Name: Payment Terms Type
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentTermsType(): string | null {
        return this.Get('PaymentTermsType');
    }
}


/**
 * MJ_BizApps_Orders: Customer Tax Exemptions - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: CustomerTaxExemption
 * * Base View: vwCustomerTaxExemptions
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Customer Tax Exemptions')
export class mjBizAppsOrdersCustomerTaxExemptionEntity extends BaseEntity<mjBizAppsOrdersCustomerTaxExemptionEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Customer Tax Exemptions record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Customer Tax Exemptions record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersCustomerTaxExemptionEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Customer Tax Exemptions entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: If both a start date and an end date are specified, the end date must be after the start date to ensure logical chronological order.
    * * Table-Level: Either an Organization or a Person must be specified, but not both. Exactly one of these associations is required.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateEndedAtAfterStartedAt(result);
        this.ValidateOrganizationOrPersonRequired(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * If both a start date and an end date are specified, the end date must be after the start date to ensure logical chronological order.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEndedAtAfterStartedAt(result: ValidationResult) {
    	if (this.StartedAt != null && this.EndedAt != null) {
    		if (this.EndedAt.getTime() <= this.StartedAt.getTime()) {
    			result.Errors.push(new ValidationErrorInfo(
    				"EndedAt",
    				"The end date must be after the start date.",
    				this.EndedAt,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Either an Organization or a Person must be specified, but not both. Exactly one of these associations is required.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateOrganizationOrPersonRequired(result: ValidationResult) {
    	const hasOrg = this.OrganizationID != null;
    	const hasPerson = this.PersonID != null;
    
    	if ((hasOrg && hasPerson) || (!hasOrg && !hasPerson)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"OrganizationID",
    			"Exactly one of Organization or Person must be specified. You cannot provide both or leave both empty.",
    			this.OrganizationID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrganizationID
    * * Display Name: Organization ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    */
    get OrganizationID(): string | null {
        return this.Get('OrganizationID');
    }
    set OrganizationID(value: string | null) {
        this.Set('OrganizationID', value);
    }

    /**
    * * Field Name: PersonID
    * * Display Name: Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get PersonID(): string | null {
        return this.Get('PersonID');
    }
    set PersonID(value: string | null) {
        this.Set('PersonID', value);
    }

    /**
    * * Field Name: TaxJurisdictionID
    * * Display Name: Tax Jurisdiction ID
    * * SQL Data Type: uniqueidentifier
    */
    get TaxJurisdictionID(): string | null {
        return this.Get('TaxJurisdictionID');
    }
    set TaxJurisdictionID(value: string | null) {
        this.Set('TaxJurisdictionID', value);
    }

    /**
    * * Field Name: TaxCategory
    * * Display Name: Tax Category
    * * SQL Data Type: nvarchar(50)
    */
    get TaxCategory(): string | null {
        return this.Get('TaxCategory');
    }
    set TaxCategory(value: string | null) {
        this.Set('TaxCategory', value);
    }

    /**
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
    *   * Resale
    */
    get ExemptionType(): 'Educational' | 'Government' | 'NonProfit' | 'Other' | 'Resale' {
        return this.Get('ExemptionType');
    }
    set ExemptionType(value: 'Educational' | 'Government' | 'NonProfit' | 'Other' | 'Resale') {
        this.Set('ExemptionType', value);
    }

    /**
    * * Field Name: CertificateRef
    * * Display Name: Certificate Reference
    * * SQL Data Type: nvarchar(200)
    */
    get CertificateRef(): string | null {
        return this.Get('CertificateRef');
    }
    set CertificateRef(value: string | null) {
        this.Set('CertificateRef', value);
    }

    /**
    * * Field Name: CertificateIssuedAt
    * * Display Name: Certificate Issued At
    * * SQL Data Type: date
    */
    get CertificateIssuedAt(): Date | null {
        return this.Get('CertificateIssuedAt');
    }
    set CertificateIssuedAt(value: Date | null) {
        this.Set('CertificateIssuedAt', value);
    }

    /**
    * * Field Name: CertificateExpiresAt
    * * Display Name: Certificate Expires At
    * * SQL Data Type: date
    */
    get CertificateExpiresAt(): Date | null {
        return this.Get('CertificateExpiresAt');
    }
    set CertificateExpiresAt(value: Date | null) {
        this.Set('CertificateExpiresAt', value);
    }

    /**
    * * Field Name: StartedAt
    * * Display Name: Started At
    * * SQL Data Type: datetimeoffset
    */
    get StartedAt(): Date | null {
        return this.Get('StartedAt');
    }
    set StartedAt(value: Date | null) {
        this.Set('StartedAt', value);
    }

    /**
    * * Field Name: EndedAt
    * * Display Name: Ended At
    * * SQL Data Type: datetimeoffset
    */
    get EndedAt(): Date | null {
        return this.Get('EndedAt');
    }
    set EndedAt(value: Date | null) {
        this.Set('EndedAt', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(10)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
    */
    get Status(): 'Active' | 'Inactive' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Inactive') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Comments
    * * Display Name: Comments
    * * SQL Data Type: nvarchar(MAX)
    */
    get Comments(): string | null {
        return this.Get('Comments');
    }
    set Comments(value: string | null) {
        this.Set('Comments', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Organization
    * * Display Name: Organization
    * * SQL Data Type: nvarchar(255)
    */
    get Organization(): string | null {
        return this.Get('Organization');
    }

    /**
    * * Field Name: Person
    * * Display Name: Person
    * * SQL Data Type: nvarchar(250)
    */
    get Person(): string | null {
        return this.Get('Person');
    }
}


/**
 * MJ_BizApps_Orders: Dimension Defaults - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: DimensionDefault
 * * Base View: vwDimensionDefaults
 * * @description Default GL dimension values for order lines, resolved by the same precedence as GL account links: product, then its category and that category's ancestors, then its product type, then the line's company. Most specific wins, per dimension.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Dimension Defaults')
export class mjBizAppsOrdersDimensionDefaultEntity extends BaseEntity<mjBizAppsOrdersDimensionDefaultEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Dimension Defaults record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Dimension Defaults record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersDimensionDefaultEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Dimension Defaults entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: End date must be after the start date when both dates are specified.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateEndedAtAfterStartedAt(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * End date must be after the start date when both dates are specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEndedAtAfterStartedAt(result: ValidationResult) {
    	if (this.EndedAt != null && this.StartedAt != null && this.EndedAt <= this.StartedAt) {
    		result.Errors.push(new ValidationErrorInfo(
    			"EndedAt",
    			"End date must be after the start date.",
    			this.EndedAt,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: EntityID
    * * Display Name: Entity ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Entities (vwEntities.ID)
    * * Description: The kind of record this default hangs off — MJ Entity id for Products, Product Categories, Product Types or Companies.
    */
    get EntityID(): string {
        return this.Get('EntityID');
    }
    set EntityID(value: string) {
        this.Set('EntityID', value);
    }

    /**
    * * Field Name: RecordID
    * * Display Name: Record ID
    * * SQL Data Type: nvarchar(400)
    * * Description: The record this default hangs off, within EntityID.
    */
    get RecordID(): string {
        return this.Get('RecordID');
    }
    set RecordID(value: string) {
        this.Set('RecordID', value);
    }

    /**
    * * Field Name: DimensionID
    * * Display Name: Dimension ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimensions (vwDimensions.ID)
    * * Description: The analysis axis this default supplies, from __mj_BizAppsAccounting.Dimension.
    */
    get DimensionID(): string {
        return this.Get('DimensionID');
    }
    set DimensionID(value: string) {
        this.Set('DimensionID', value);
    }

    /**
    * * Field Name: DimensionValueID
    * * Display Name: Dimension Value ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimension Values (vwDimensionValues.ID)
    * * Description: The value supplied for that axis, from __mj_BizAppsAccounting.DimensionValue.
    */
    get DimensionValueID(): string {
        return this.Get('DimensionValueID');
    }
    set DimensionValueID(value: string) {
        this.Set('DimensionValueID', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(10)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Disabled
    *   * Pending
    * * Description: Pending, Active or Disabled. Only Active rows are considered, matching how GL account links are resolved.
    */
    get Status(): 'Active' | 'Disabled' | 'Pending' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Disabled' | 'Pending') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: StartedAt
    * * Display Name: Started At
    * * SQL Data Type: datetimeoffset
    * * Description: Start of the window this default applies to. NULL is open-ended. Judged against the order date, not today, so a back-dated order resolves what was live when it was placed.
    */
    get StartedAt(): Date | null {
        return this.Get('StartedAt');
    }
    set StartedAt(value: Date | null) {
        this.Set('StartedAt', value);
    }

    /**
    * * Field Name: EndedAt
    * * Display Name: Ended At
    * * SQL Data Type: datetimeoffset
    * * Description: End of the window this default applies to. NULL is open-ended.
    */
    get EndedAt(): Date | null {
        return this.Get('EndedAt');
    }
    set EndedAt(value: Date | null) {
        this.Set('EndedAt', value);
    }

    /**
    * * Field Name: Comments
    * * Display Name: Comments
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Free-text note for why this default exists. Not read by anything.
    */
    get Comments(): string | null {
        return this.Get('Comments');
    }
    set Comments(value: string | null) {
        this.Set('Comments', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Entity
    * * Display Name: Entity
    * * SQL Data Type: nvarchar(255)
    */
    get Entity(): string | null {
        return this.Get('Entity');
    }

    /**
    * * Field Name: Dimension
    * * Display Name: Dimension
    * * SQL Data Type: nvarchar(100)
    */
    get Dimension(): string | null {
        return this.Get('Dimension');
    }

    /**
    * * Field Name: DimensionValue
    * * Display Name: Dimension Value
    * * SQL Data Type: nvarchar(200)
    */
    get DimensionValue(): string | null {
        return this.Get('DimensionValue');
    }
}


/**
 * MJ_BizApps_Orders: Entitlement Access Overrides - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: EntitlementAccessOverride
 * * Base View: vwEntitlementAccessOverrides
 * * @description An approved exception to payment-gated access on one order: WaivePaymentHold lifts the hold on a new purchase awaiting its first payment, DeferCutoff lifts the past-due cutoff on a renewal. In force only once approved through Tasks, and only through EffectiveThrough.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Entitlement Access Overrides')
export class mjBizAppsOrdersEntitlementAccessOverrideEntity extends BaseEntity<mjBizAppsOrdersEntitlementAccessOverrideEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Entitlement Access Overrides record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Entitlement Access Overrides record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersEntitlementAccessOverrideEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Entitlement Access Overrides entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Reason: Reason must contain text and cannot be left blank or consist only of whitespace
    * * Table-Level: Approval Task ID and Approval Task Raised At must either both be provided or both be left blank to maintain approval task tracking consistency.
    * * Table-Level: Ensures decision tracking fields match the override status: requested overrides cannot have a decision user or decision date, withdrawn overrides must have a decision date, and expired, rejected, or approved overrides must have both a decision user and a decision date.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateReasonNotEmpty(result);
        this.ValidateApprovalTaskIDAndApprovalTaskRaisedAt(result);
        this.ValidateStatusDecisionFields(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Reason must contain text and cannot be left blank or consist only of whitespace
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateReasonNotEmpty(result: ValidationResult) {
    	if (this.Reason != null && this.Reason.trim().length === 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Reason",
    			"Reason must contain text and cannot be blank or consist only of whitespace.",
    			this.Reason,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Approval Task ID and Approval Task Raised At must either both be provided or both be left blank to maintain approval task tracking consistency.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateApprovalTaskIDAndApprovalTaskRaisedAt(result: ValidationResult) {
    	if ((this.ApprovalTaskID != null && this.ApprovalTaskRaisedAt == null) || (this.ApprovalTaskID == null && this.ApprovalTaskRaisedAt != null)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ApprovalTaskID",
    			"Approval Task ID and Approval Task Raised At date/time must either both be set or both be empty.",
    			this.ApprovalTaskID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Ensures decision tracking fields match the override status: requested overrides cannot have a decision user or decision date, withdrawn overrides must have a decision date, and expired, rejected, or approved overrides must have both a decision user and a decision date.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateStatusDecisionFields(result: ValidationResult) {
    	if (this.Status === 'Requested') {
    		if (this.DecidedByUserID != null || this.DecidedAt != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"Status",
    				"Requested overrides cannot have a decision user or decision date.",
    				this.Status,
    				ValidationErrorType.Failure
    			));
    		}
    	} else if (this.Status === 'Withdrawn') {
    		if (this.DecidedAt == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"DecidedAt",
    				"Withdrawn overrides must have a decision date.",
    				this.DecidedAt,
    				ValidationErrorType.Failure
    			));
    		}
    	} else if (this.Status === 'Expired' || this.Status === 'Rejected' || this.Status === 'Approved') {
    		if (this.DecidedByUserID == null || this.DecidedAt == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"Status",
    				"Expired, rejected, or approved overrides must have both a decision user and a decision date.",
    				this.Status,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * Description: The order the override applies to. It does not carry to a later renewal or a revised order, which are different orders.
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: OverrideType
    * * Display Name: Override Type
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * DeferCutoff
    *   * WaivePaymentHold
    * * Description: WaivePaymentHold (lifts AwaitingPayment) or DeferCutoff (lifts PastDue).
    */
    get OverrideType(): 'DeferCutoff' | 'WaivePaymentHold' {
        return this.Get('OverrideType');
    }
    set OverrideType(value: 'DeferCutoff' | 'WaivePaymentHold') {
        this.Set('OverrideType', value);
    }

    /**
    * * Field Name: Reason
    * * Display Name: Reason
    * * SQL Data Type: nvarchar(1000)
    * * Description: Why the exception is needed. Required.
    */
    get Reason(): string {
        return this.Get('Reason');
    }
    set Reason(value: string) {
        this.Set('Reason', value);
    }

    /**
    * * Field Name: EffectiveThrough
    * * Display Name: Effective Through
    * * SQL Data Type: date
    * * Description: The last day the override holds, inclusive. Required. After it the payment rule decides the grants again.
    */
    get EffectiveThrough(): Date {
        return this.Get('EffectiveThrough');
    }
    set EffectiveThrough(value: Date) {
        this.Set('EffectiveThrough', value);
    }

    /**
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
    * * Description: Requested (awaiting approval), Approved (in force through EffectiveThrough), Rejected, Withdrawn (the approval task closed without a decision that could be applied), or Expired (EffectiveThrough has passed and the grants have been re-decided).
    */
    get Status(): 'Approved' | 'Expired' | 'Rejected' | 'Requested' | 'Withdrawn' {
        return this.Get('Status');
    }
    set Status(value: 'Approved' | 'Expired' | 'Rejected' | 'Requested' | 'Withdrawn') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: RequestedByUserID
    * * Display Name: Requested By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: The user who requested the override.
    */
    get RequestedByUserID(): string {
        return this.Get('RequestedByUserID');
    }
    set RequestedByUserID(value: string) {
        this.Set('RequestedByUserID', value);
    }

    /**
    * * Field Name: RequestedAt
    * * Display Name: Requested At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: When the override was requested.
    */
    get RequestedAt(): Date {
        return this.Get('RequestedAt');
    }
    set RequestedAt(value: Date) {
        this.Set('RequestedAt', value);
    }

    /**
    * * Field Name: ApprovalTaskID
    * * Display Name: Approval Task ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Tasks: Tasks (vwTasks.ID)
    * * Description: The Tasks approval request for this override.
    */
    get ApprovalTaskID(): string | null {
        return this.Get('ApprovalTaskID');
    }
    set ApprovalTaskID(value: string | null) {
        this.Set('ApprovalTaskID', value);
    }

    /**
    * * Field Name: ApprovalTaskRaisedAt
    * * Display Name: Approval Task Raised At
    * * SQL Data Type: datetimeoffset
    * * Description: When the approval task was raised. Set together with ApprovalTaskID.
    */
    get ApprovalTaskRaisedAt(): Date | null {
        return this.Get('ApprovalTaskRaisedAt');
    }
    set ApprovalTaskRaisedAt(value: Date | null) {
        this.Set('ApprovalTaskRaisedAt', value);
    }

    /**
    * * Field Name: DecidedByUserID
    * * Display Name: Decided By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: The user whose decision on the approval task approved or rejected the override.
    */
    get DecidedByUserID(): string | null {
        return this.Get('DecidedByUserID');
    }
    set DecidedByUserID(value: string | null) {
        this.Set('DecidedByUserID', value);
    }

    /**
    * * Field Name: DecidedAt
    * * Display Name: Decided At
    * * SQL Data Type: datetimeoffset
    * * Description: When the override was approved, rejected or withdrawn.
    */
    get DecidedAt(): Date | null {
        return this.Get('DecidedAt');
    }
    set DecidedAt(value: Date | null) {
        this.Set('DecidedAt', value);
    }

    /**
    * * Field Name: DecisionNotes
    * * Display Name: Decision Notes
    * * SQL Data Type: nvarchar(1000)
    * * Description: The notes recorded with the decision, or why a closed approval task was not applied.
    */
    get DecisionNotes(): string | null {
        return this.Get('DecisionNotes');
    }
    set DecisionNotes(value: string | null) {
        this.Set('DecisionNotes', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: RequestedByUser
    * * Display Name: Requested By User
    * * SQL Data Type: nvarchar(100)
    */
    get RequestedByUser(): string | null {
        return this.Get('RequestedByUser');
    }

    /**
    * * Field Name: ApprovalTask
    * * Display Name: Approval Task
    * * SQL Data Type: nvarchar(255)
    */
    get ApprovalTask(): string | null {
        return this.Get('ApprovalTask');
    }

    /**
    * * Field Name: DecidedByUser
    * * Display Name: Decided By User
    * * SQL Data Type: nvarchar(100)
    */
    get DecidedByUser(): string | null {
        return this.Get('DecidedByUser');
    }
}


/**
 * MJ_BizApps_Orders: Entitlement Grants - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: EntitlementGrant
 * * Base View: vwEntitlementGrants
 * * @description A granted entitlement instance created at Post / subscription activation (BO-D39), carrying the beneficiary (defaults to the buyer; a line may designate another). Downstream apps read grants to provision access.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Entitlement Grants')
export class mjBizAppsOrdersEntitlementGrantEntity extends BaseEntity<mjBizAppsOrdersEntitlementGrantEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Entitlement Grants record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Entitlement Grants record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersEntitlementGrantEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Entitlement Grants entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: A revocation date must be set when the status is Revoked, and cannot be set for any other status
    * * Table-Level: Active records cannot have a suspension date or suspension reason set
    * * Table-Level: The validity end date must be on or after the validity start date if both dates are specified.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateRevokedAtComparedToStatus(result);
        this.ValidateSuspensionFieldsWhenActive(result);
        this.ValidateValidToAfterOrEqualValidFrom(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * A revocation date must be set when the status is Revoked, and cannot be set for any other status
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRevokedAtComparedToStatus(result: ValidationResult) {
    	if (this.Status === 'Revoked' && this.RevokedAt == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			'RevokedAt',
    			'Revocation date must be set when status is Revoked.',
    			this.RevokedAt,
    			ValidationErrorType.Failure
    		));
    	} else if (this.Status !== 'Revoked' && this.RevokedAt != null) {
    		result.Errors.push(new ValidationErrorInfo(
    			'RevokedAt',
    			'Revocation date cannot be set unless status is Revoked.',
    			this.RevokedAt,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Active records cannot have a suspension date or suspension reason set
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateSuspensionFieldsWhenActive(result: ValidationResult) {
    	if (this.Status === 'Active') {
    		if (this.SuspendedAt != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"SuspendedAt",
    				"An active record cannot have a suspension date set.",
    				this.SuspendedAt,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.SuspensionReason != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"SuspensionReason",
    				"An active record cannot have a suspension reason set.",
    				this.SuspensionReason,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * The validity end date must be on or after the validity start date if both dates are specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateValidToAfterOrEqualValidFrom(result: ValidationResult) {
    	if (this.ValidFrom != null && this.ValidTo != null) {
    		const fromTime = new Date(this.ValidFrom).getTime();
    		const toTime = new Date(this.ValidTo).getTime();
    		if (toTime < fromTime) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ValidTo",
    				"The validity end date (ValidTo) must be on or after the validity start date (ValidFrom).",
    				this.ValidTo,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: ProductEntitlementID
    * * Display Name: Product Entitlement
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Entitlements (vwProductEntitlements.ID)
    */
    get ProductEntitlementID(): string {
        return this.Get('ProductEntitlementID');
    }
    set ProductEntitlementID(value: string) {
        this.Set('ProductEntitlementID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get OrderLineID(): string | null {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string | null) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: SubscriptionID
    * * Display Name: Subscription
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)
    */
    get SubscriptionID(): string | null {
        return this.Get('SubscriptionID');
    }
    set SubscriptionID(value: string | null) {
        this.Set('SubscriptionID', value);
    }

    /**
    * * Field Name: BeneficiaryPersonID
    * * Display Name: Beneficiary Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: FK to __mj_BizAppsCommon.Person — the benefiting person (attendee, recipient, honoree).
    */
    get BeneficiaryPersonID(): string | null {
        return this.Get('BeneficiaryPersonID');
    }
    set BeneficiaryPersonID(value: string | null) {
        this.Set('BeneficiaryPersonID', value);
    }

    /**
    * * Field Name: BeneficiaryOrganizationID
    * * Display Name: Beneficiary Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: FK to __mj_BizAppsCommon.Organization — the benefiting organization.
    */
    get BeneficiaryOrganizationID(): string | null {
        return this.Get('BeneficiaryOrganizationID');
    }
    set BeneficiaryOrganizationID(value: string | null) {
        this.Set('BeneficiaryOrganizationID', value);
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Granted quantity (defaults from the entitlement definition).
    */
    get Quantity(): number | null {
        return this.Get('Quantity');
    }
    set Quantity(value: number | null) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: ValidFrom
    * * Display Name: Valid From
    * * SQL Data Type: datetimeoffset
    * * Description: Grant validity start.
    */
    get ValidFrom(): Date | null {
        return this.Get('ValidFrom');
    }
    set ValidFrom(value: Date | null) {
        this.Set('ValidFrom', value);
    }

    /**
    * * Field Name: ValidTo
    * * Display Name: Valid To
    * * SQL Data Type: datetimeoffset
    * * Description: Grant validity end.
    */
    get ValidTo(): Date | null {
        return this.Get('ValidTo');
    }
    set ValidTo(value: Date | null) {
        this.Set('ValidTo', value);
    }

    /**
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
    * * Description: Active | Suspended | Revoked | Expired.
    */
    get Status(): 'Active' | 'Expired' | 'Revoked' | 'Suspended' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Expired' | 'Revoked' | 'Suspended') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: ProvisionedAt
    * * Display Name: Provisioned At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp downstream provisioning completed (NULL until provisioned).
    */
    get ProvisionedAt(): Date | null {
        return this.Get('ProvisionedAt');
    }
    set ProvisionedAt(value: Date | null) {
        this.Set('ProvisionedAt', value);
    }

    /**
    * * Field Name: ValidityModeApplied
    * * Display Name: Validity Mode
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm
    */
    get ValidityModeApplied(): 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' | null {
        return this.Get('ValidityModeApplied');
    }
    set ValidityModeApplied(value: 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' | null) {
        this.Set('ValidityModeApplied', value);
    }

    /**
    * * Field Name: SubscriptionTermID
    * * Display Name: Subscription Term
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Terms (vwSubscriptionTerms.ID)
    */
    get SubscriptionTermID(): string | null {
        return this.Get('SubscriptionTermID');
    }
    set SubscriptionTermID(value: string | null) {
        this.Set('SubscriptionTermID', value);
    }

    /**
    * * Field Name: RevokedAt
    * * Display Name: Revoked At
    * * SQL Data Type: datetimeoffset
    */
    get RevokedAt(): Date | null {
        return this.Get('RevokedAt');
    }
    set RevokedAt(value: Date | null) {
        this.Set('RevokedAt', value);
    }

    /**
    * * Field Name: RevocationReason
    * * Display Name: Revocation Reason
    * * SQL Data Type: nvarchar(300)
    */
    get RevocationReason(): string | null {
        return this.Get('RevocationReason');
    }
    set RevocationReason(value: string | null) {
        this.Set('RevocationReason', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: GrantTimingApplied
    * * Display Name: Grant Timing Applied
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * OnActivation
    *   * OnConfirm
    *   * OnFirstPayment
    *   * OnPaidInFull
    * * Description: The grant timing that produced this grant (OnConfirm, OnPaidInFull, OnFirstPayment, OnActivation), resolved at confirm from product, category and product type. Access is re-decided from this when the order's payments change. NULL on grants written before the column existed.
    */
    get GrantTimingApplied(): 'OnActivation' | 'OnConfirm' | 'OnFirstPayment' | 'OnPaidInFull' | null {
        return this.Get('GrantTimingApplied');
    }
    set GrantTimingApplied(value: 'OnActivation' | 'OnConfirm' | 'OnFirstPayment' | 'OnPaidInFull' | null) {
        this.Set('GrantTimingApplied', value);
    }

    /**
    * * Field Name: SuspendedAt
    * * Display Name: Suspended At
    * * SQL Data Type: datetimeoffset
    * * Description: When the grant was last suspended. Set together with SuspensionReason and cleared when the grant becomes Active again.
    */
    get SuspendedAt(): Date | null {
        return this.Get('SuspendedAt');
    }
    set SuspendedAt(value: Date | null) {
        this.Set('SuspendedAt', value);
    }

    /**
    * * Field Name: SuspensionReason
    * * Display Name: Suspension Reason
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * AwaitingActivation
    *   * AwaitingPayment
    *   * PastDue
    * * Description: Why the grant is suspended: AwaitingPayment (a new purchase whose first payment has not been received), PastDue (a renewal past the configured cutoff), or AwaitingActivation. AwaitingPayment and PastDue are lifted automatically when payment arrives.
    */
    get SuspensionReason(): 'AwaitingActivation' | 'AwaitingPayment' | 'PastDue' | null {
        return this.Get('SuspensionReason');
    }
    set SuspensionReason(value: 'AwaitingActivation' | 'AwaitingPayment' | 'PastDue' | null) {
        this.Set('SuspensionReason', value);
    }

    /**
    * * Field Name: ProductEntitlement
    * * Display Name: Product Entitlement Name
    * * SQL Data Type: nvarchar(200)
    */
    get ProductEntitlement(): string | null {
        return this.Get('ProductEntitlement');
    }

    /**
    * * Field Name: Subscription
    * * Display Name: Subscription
    * * SQL Data Type: nvarchar(40)
    */
    get Subscription(): string | null {
        return this.Get('Subscription');
    }

    /**
    * * Field Name: BeneficiaryPerson
    * * Display Name: Beneficiary Person Name
    * * SQL Data Type: nvarchar(250)
    */
    get BeneficiaryPerson(): string | null {
        return this.Get('BeneficiaryPerson');
    }

    /**
    * * Field Name: BeneficiaryOrganization
    * * Display Name: Beneficiary Organization Name
    * * SQL Data Type: nvarchar(255)
    */
    get BeneficiaryOrganization(): string | null {
        return this.Get('BeneficiaryOrganization');
    }
}


/**
 * MJ_BizApps_Orders: Event Order Lines - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: EventOrderLine
 * * Base View: vwEventOrderLines
 * * @description IsA Disjoint child of OrderLine (same UUID): per-line attendee detail; the attendee is typically the EntitlementGrant beneficiary (BO-D39).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Event Order Lines')
export class mjBizAppsOrdersEventOrderLineEntity extends BaseEntity<mjBizAppsOrdersEventOrderLineEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Event Order Lines record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Event Order Lines record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersEventOrderLineEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: CheckInAt
    * * Display Name: Check-In Time
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp the attendee checked in.
    */
    get CheckInAt(): Date | null {
        return this.Get('CheckInAt');
    }
    set CheckInAt(value: Date | null) {
        this.Set('CheckInAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PersonID
    * * Display Name: Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: FK to __mj_BizAppsCommon.Person — the attendee. Required for a new event line; check-in is separate and optional.
    */
    get PersonID(): string {
        return this.Get('PersonID');
    }
    set PersonID(value: string) {
        this.Set('PersonID', value);
    }

    /**
    * * Field Name: DietaryPreferences
    * * Display Name: Dietary Preferences
    * * SQL Data Type: nvarchar(500)
    * * Description: Dietary preferences for the attendee (vegetarian, kosher, etc.). Shown to conference organizers.
    */
    get DietaryPreferences(): string | null {
        return this.Get('DietaryPreferences');
    }
    set DietaryPreferences(value: string | null) {
        this.Set('DietaryPreferences', value);
    }

    /**
    * * Field Name: Allergies
    * * Display Name: Allergies
    * * SQL Data Type: nvarchar(500)
    * * Description: Food or other allergies conference organizers should know about.
    */
    get Allergies(): string | null {
        return this.Get('Allergies');
    }
    set Allergies(value: string | null) {
        this.Set('Allergies', value);
    }

    /**
    * * Field Name: Comments
    * * Display Name: Comments
    * * SQL Data Type: nvarchar(2000)
    * * Description: Free-form notes for conference organizers about this attendee.
    */
    get Comments(): string | null {
        return this.Get('Comments');
    }
    set Comments(value: string | null) {
        this.Set('Comments', value);
    }

    /**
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
    * * Description: Attendee operational lifecycle status: Registered, Attended, No Show, or Cancelled.
    */
    get AttendanceStatus(): 'Attended' | 'Cancelled' | 'No Show' | 'Registered' {
        return this.Get('AttendanceStatus');
    }
    set AttendanceStatus(value: 'Attended' | 'Cancelled' | 'No Show' | 'Registered') {
        this.Set('AttendanceStatus', value);
    }

    /**
    * * Field Name: BadgePrintedAt
    * * Display Name: Badge Printed At
    * * SQL Data Type: datetimeoffset
    * * Description: Timestamp when the attendee credential badge was printed at registration desk or kiosk.
    */
    get BadgePrintedAt(): Date | null {
        return this.Get('BadgePrintedAt');
    }
    set BadgePrintedAt(value: Date | null) {
        this.Set('BadgePrintedAt', value);
    }

    /**
    * * Field Name: BadgeName
    * * Display Name: Badge Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Preferred attendee name override for badge printing (e.g. nickname or chosen name).
    */
    get BadgeName(): string | null {
        return this.Get('BadgeName');
    }
    set BadgeName(value: string | null) {
        this.Set('BadgeName', value);
    }

    /**
    * * Field Name: BadgeCompany
    * * Display Name: Badge Company
    * * SQL Data Type: nvarchar(200)
    * * Description: Organization or company name to display on the badge if different from primary organization.
    */
    get BadgeCompany(): string | null {
        return this.Get('BadgeCompany');
    }
    set BadgeCompany(value: string | null) {
        this.Set('BadgeCompany', value);
    }

    /**
    * * Field Name: BadgeTitle
    * * Display Name: Badge Title
    * * SQL Data Type: nvarchar(200)
    * * Description: Job title to display on attendee credential badge.
    */
    get BadgeTitle(): string | null {
        return this.Get('BadgeTitle');
    }
    set BadgeTitle(value: string | null) {
        this.Set('BadgeTitle', value);
    }

    /**
    * * Field Name: TicketTier
    * * Display Name: Ticket Tier
    * * SQL Data Type: nvarchar(50)
    * * Description: Ticket or registration tier: General, VIP, Speaker, Sponsor, Exhibitor, Staff, Student.
    */
    get TicketTier(): string | null {
        return this.Get('TicketTier');
    }
    set TicketTier(value: string | null) {
        this.Set('TicketTier', value);
    }

    /**
    * * Field Name: TableAssignment
    * * Display Name: Table Assignment
    * * SQL Data Type: nvarchar(100)
    * * Description: Table or seating assignment for seated meals, banquets, or breakout tracks.
    */
    get TableAssignment(): string | null {
        return this.Get('TableAssignment');
    }
    set TableAssignment(value: string | null) {
        this.Set('TableAssignment', value);
    }

    /**
    * * Field Name: SpecialRequests
    * * Display Name: Special Requests
    * * SQL Data Type: nvarchar(2000)
    * * Description: Accessibility and accommodation requests (wheelchair seating, ASL interpretation, etc.).
    */
    get SpecialRequests(): string | null {
        return this.Get('SpecialRequests');
    }
    set SpecialRequests(value: string | null) {
        this.Set('SpecialRequests', value);
    }

    /**
    * * Field Name: CheckInNotes
    * * Display Name: Check-In Notes
    * * SQL Data Type: nvarchar(2000)
    * * Description: Staff notes taken during check-in or on-site event operations.
    */
    get CheckInNotes(): string | null {
        return this.Get('CheckInNotes');
    }
    set CheckInNotes(value: string | null) {
        this.Set('CheckInNotes', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: ProductID
    * * Display Name: Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ProductID(): string {
        return this.Get('ProductID');
    }
    set ProductID(value: string) {
        this.Set('ProductID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: LineNumber
    * * Display Name: Line Number
    * * SQL Data Type: int
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get LineNumber(): number {
        return this.Get('LineNumber');
    }
    set LineNumber(value: number) {
        this.Set('LineNumber', value);
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: decimal(18, 4)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get Quantity(): number {
        return this.Get('Quantity');
    }
    set Quantity(value: number) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: UnitPrice
    * * Display Name: Unit Price
    * * SQL Data Type: decimal(19, 4)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get UnitPrice(): number {
        return this.Get('UnitPrice');
    }
    set UnitPrice(value: number) {
        this.Set('UnitPrice', value);
    }

    /**
    * * Field Name: ProductPriceID
    * * Display Name: Product Price
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Prices (vwProductPrices.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ProductPriceID(): string | null {
        return this.Get('ProductPriceID');
    }
    set ProductPriceID(value: string | null) {
        this.Set('ProductPriceID', value);
    }

    /**
    * * Field Name: DiscountPct
    * * Display Name: Discount Percentage
    * * SQL Data Type: decimal(7, 4)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get DiscountPct(): number {
        return this.Get('DiscountPct');
    }
    set DiscountPct(value: number) {
        this.Set('DiscountPct', value);
    }

    /**
    * * Field Name: DiscountAmount
    * * Display Name: Discount Amount
    * * SQL Data Type: decimal(19, 4)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get DiscountAmount(): number {
        return this.Get('DiscountAmount');
    }
    set DiscountAmount(value: number) {
        this.Set('DiscountAmount', value);
    }

    /**
    * * Field Name: LineTotalNet
    * * Display Name: Line Total Net
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get LineTotalNet(): number | null {
        return this.Get('LineTotalNet');
    }
    set LineTotalNet(value: number | null) {
        this.Set('LineTotalNet', value);
    }

    /**
    * * Field Name: ChargeAmount
    * * Display Name: Charge Amount
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ChargeAmount(): number {
        return this.Get('ChargeAmount');
    }
    set ChargeAmount(value: number) {
        this.Set('ChargeAmount', value);
    }

    /**
    * * Field Name: LineTax
    * * Display Name: Line Tax
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get LineTax(): number {
        return this.Get('LineTax');
    }
    set LineTax(value: number) {
        this.Set('LineTax', value);
    }

    /**
    * * Field Name: LineTotalGross
    * * Display Name: Line Total Gross
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get LineTotalGross(): number | null {
        return this.Get('LineTotalGross');
    }
    set LineTotalGross(value: number | null) {
        this.Set('LineTotalGross', value);
    }

    /**
    * * Field Name: ShipToAddressID
    * * Display Name: Ship To Address
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ShipToAddressID(): string | null {
        return this.Get('ShipToAddressID');
    }
    set ShipToAddressID(value: string | null) {
        this.Set('ShipToAddressID', value);
    }

    /**
    * * Field Name: ShipToOrganizationID
    * * Display Name: Ship To Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ShipToOrganizationID(): string | null {
        return this.Get('ShipToOrganizationID');
    }
    set ShipToOrganizationID(value: string | null) {
        this.Set('ShipToOrganizationID', value);
    }

    /**
    * * Field Name: ShipToPersonID
    * * Display Name: Ship To Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ShipToPersonID(): string | null {
        return this.Get('ShipToPersonID');
    }
    set ShipToPersonID(value: string | null) {
        this.Set('ShipToPersonID', value);
    }

    /**
    * * Field Name: RenewsSubscriptionID
    * * Display Name: Renews Subscription
    * * SQL Data Type: uniqueidentifier
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get RenewsSubscriptionID(): string | null {
        return this.Get('RenewsSubscriptionID');
    }
    set RenewsSubscriptionID(value: string | null) {
        this.Set('RenewsSubscriptionID', value);
    }

    /**
    * * Field Name: ServicePeriodStart
    * * Display Name: Service Period Start
    * * SQL Data Type: date
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ServicePeriodStart(): Date | null {
        return this.Get('ServicePeriodStart');
    }
    set ServicePeriodStart(value: Date | null) {
        this.Set('ServicePeriodStart', value);
    }

    /**
    * * Field Name: ServicePeriodEnd
    * * Display Name: Service Period End
    * * SQL Data Type: date
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ServicePeriodEnd(): Date | null {
        return this.Get('ServicePeriodEnd');
    }
    set ServicePeriodEnd(value: Date | null) {
        this.Set('ServicePeriodEnd', value);
    }

    /**
    * * Field Name: FulfillmentStatus
    * * Display Name: Fulfillment Status
    * * SQL Data Type: nvarchar(20)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get FulfillmentStatus(): string | null {
        return this.Get('FulfillmentStatus');
    }
    set FulfillmentStatus(value: string | null) {
        this.Set('FulfillmentStatus', value);
    }

    /**
    * * Field Name: ReversesOrderLineID
    * * Display Name: Reverses Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ReversesOrderLineID(): string | null {
        return this.Get('ReversesOrderLineID');
    }
    set ReversesOrderLineID(value: string | null) {
        this.Set('ReversesOrderLineID', value);
    }

    /**
    * * Field Name: SourceBundleProductID
    * * Display Name: Source Bundle Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get SourceBundleProductID(): string | null {
        return this.Get('SourceBundleProductID');
    }
    set SourceBundleProductID(value: string | null) {
        this.Set('SourceBundleProductID', value);
    }

    /**
    * * Field Name: ParentOrderLineID
    * * Display Name: Parent Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ParentOrderLineID(): string | null {
        return this.Get('ParentOrderLineID');
    }
    set ParentOrderLineID(value: string | null) {
        this.Set('ParentOrderLineID', value);
    }

    /**
    * * Field Name: IsRollupParent
    * * Display Name: Is Rollup Parent
    * * SQL Data Type: bit
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get IsRollupParent(): boolean {
        return this.Get('IsRollupParent');
    }
    set IsRollupParent(value: boolean) {
        this.Set('IsRollupParent', value);
    }

    /**
    * * Field Name: IsQuantityOverridden
    * * Display Name: Is Quantity Overridden
    * * SQL Data Type: bit
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get IsQuantityOverridden(): boolean {
        return this.Get('IsQuantityOverridden');
    }
    set IsQuantityOverridden(value: boolean) {
        this.Set('IsQuantityOverridden', value);
    }

    /**
    * * Field Name: SubscriptionID
    * * Display Name: Subscription
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get SubscriptionID(): string | null {
        return this.Get('SubscriptionID');
    }
    set SubscriptionID(value: string | null) {
        this.Set('SubscriptionID', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(500)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: JournalEntryID
    * * Display Name: Journal Entry
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Journal Entries (vwJournalEntries.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get JournalEntryID(): string | null {
        return this.Get('JournalEntryID');
    }
    set JournalEntryID(value: string | null) {
        this.Set('JournalEntryID', value);
    }

    /**
    * * Field Name: PriceOverridden
    * * Display Name: Price Overridden
    * * SQL Data Type: bit
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get PriceOverridden(): boolean {
        return this.Get('PriceOverridden');
    }
    set PriceOverridden(value: boolean) {
        this.Set('PriceOverridden', value);
    }

    /**
    * * Field Name: PriceOverrideReason
    * * Display Name: Price Override Reason
    * * SQL Data Type: nvarchar(MAX)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get PriceOverrideReason(): string | null {
        return this.Get('PriceOverrideReason');
    }
    set PriceOverrideReason(value: string | null) {
        this.Set('PriceOverrideReason', value);
    }

    /**
    * * Field Name: DimensionID
    * * Display Name: Dimension ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimensions (vwDimensions.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get DimensionID(): string | null {
        return this.Get('DimensionID');
    }
    set DimensionID(value: string | null) {
        this.Set('DimensionID', value);
    }

    /**
    * * Field Name: DimensionValueID
    * * Display Name: Dimension Value ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimension Values (vwDimensionValues.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get DimensionValueID(): string | null {
        return this.Get('DimensionValueID');
    }
    set DimensionValueID(value: string | null) {
        this.Set('DimensionValueID', value);
    }

    /**
    * * Field Name: BilledToDate
    * * Display Name: Billed To Date
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get BilledToDate(): number {
        return this.Get('BilledToDate');
    }
    set BilledToDate(value: number) {
        this.Set('BilledToDate', value);
    }

    /**
    * * Field Name: RecognizedToDate
    * * Display Name: Recognized To Date
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get RecognizedToDate(): number {
        return this.Get('RecognizedToDate');
    }
    set RecognizedToDate(value: number) {
        this.Set('RecognizedToDate', value);
    }

    /**
    * * Field Name: ShipToAddressSnapshot
    * * Display Name: Ship To Address Snapshot
    * * SQL Data Type: nvarchar(MAX)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ShipToAddressSnapshot(): string | null {
        return this.Get('ShipToAddressSnapshot');
    }
    set ShipToAddressSnapshot(value: string | null) {
        this.Set('ShipToAddressSnapshot', value);
    }

    /**
    * * Field Name: SubscriptionAction
    * * Display Name: Subscription Action
    * * SQL Data Type: nvarchar(20)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get SubscriptionAction(): string | null {
        return this.Get('SubscriptionAction');
    }
    set SubscriptionAction(value: string | null) {
        this.Set('SubscriptionAction', value);
    }

    /**
    * * Field Name: AcknowledgesCoverageOverlap
    * * Display Name: Acknowledges Coverage Overlap
    * * SQL Data Type: bit
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get AcknowledgesCoverageOverlap(): boolean {
        return this.Get('AcknowledgesCoverageOverlap');
    }
    set AcknowledgesCoverageOverlap(value: boolean) {
        this.Set('AcknowledgesCoverageOverlap', value);
    }

    /**
    * * Field Name: ExtendedAmount
    * * Display Name: Extended Amount
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ExtendedAmount(): number | null {
        return this.Get('ExtendedAmount');
    }
    set ExtendedAmount(value: number | null) {
        this.Set('ExtendedAmount', value);
    }

    /**
    * * Field Name: CoverageOverlapReason
    * * Display Name: Coverage Overlap Reason
    * * SQL Data Type: nvarchar(1000)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get CoverageOverlapReason(): string | null {
        return this.Get('CoverageOverlapReason');
    }
    set CoverageOverlapReason(value: string | null) {
        this.Set('CoverageOverlapReason', value);
    }

    /**
    * * Field Name: ScheduleReduction
    * * Display Name: Schedule Reduction
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get ScheduleReduction(): number | null {
        return this.Get('ScheduleReduction');
    }
    set ScheduleReduction(value: number | null) {
        this.Set('ScheduleReduction', value);
    }

    /**
    * * Field Name: CreditMemoAmount
    * * Display Name: Credit Memo Amount
    * * SQL Data Type: decimal(18, 2)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get CreditMemoAmount(): number | null {
        return this.Get('CreditMemoAmount');
    }
    set CreditMemoAmount(value: number | null) {
        this.Set('CreditMemoAmount', value);
    }

    /**
    * * Field Name: InvoiceText
    * * Display Name: Invoice Text
    * * SQL Data Type: nvarchar(500)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get InvoiceText(): string | null {
        return this.Get('InvoiceText');
    }
    set InvoiceText(value: string | null) {
        this.Set('InvoiceText', value);
    }

    /**
    * * Field Name: GiftMessage
    * * Display Name: Gift Message
    * * SQL Data Type: nvarchar(1000)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get GiftMessage(): string | null {
        return this.Get('GiftMessage');
    }
    set GiftMessage(value: string | null) {
        this.Set('GiftMessage', value);
    }

    /**
    * * Field Name: GiftCardSignature
    * * Display Name: Gift Card Signature
    * * SQL Data Type: nvarchar(250)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Order Lines
    */
    get GiftCardSignature(): string | null {
        return this.Get('GiftCardSignature');
    }
    set GiftCardSignature(value: string | null) {
        this.Set('GiftCardSignature', value);
    }

    /**
    * * Field Name: Person
    * * Display Name: Person
    * * SQL Data Type: nvarchar(250)
    */
    get Person(): string | null {
        return this.Get('Person');
    }
}


/**
 * MJ_BizApps_Orders: Event Products - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: EventProduct
 * * Base View: vwEventProducts
 * * @description IsA Disjoint child of Product (same UUID): event-specific catalog fields (BO-D37). A product is at most one subtype.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Event Products')
export class mjBizAppsOrdersEventProductEntity extends BaseEntity<mjBizAppsOrdersEventProductEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Event Products record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Event Products record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersEventProductEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Event Products entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Capacity: Capacity, if specified, must be greater than zero.
    * * Table-Level: The event end date and time must be on or after the event start date and time, if an end date is provided.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateCapacityGreaterThanZero(result);
        this.ValidateEventEndsAtAfterEventStartsAt(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Capacity, if specified, must be greater than zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateCapacityGreaterThanZero(result: ValidationResult) {
    	if (this.Capacity != null && this.Capacity <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Capacity",
    			"Capacity must be greater than zero.",
    			this.Capacity,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The event end date and time must be on or after the event start date and time, if an end date is provided.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEventEndsAtAfterEventStartsAt(result: ValidationResult) {
    	if (this.EventEndsAt != null && this.EventStartsAt != null) {
    		const start = new Date(this.EventStartsAt).getTime();
    		const end = new Date(this.EventEndsAt).getTime();
    		if (end < start) {
    			result.Errors.push(new ValidationErrorInfo(
    				"EventEndsAt",
    				"The event end date and time must be on or after the start date and time.",
    				this.EventEndsAt,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: EventStartsAt
    * * Display Name: Event Starts At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC start of the event (also the SingleDate recognition date for Deferred event products).
    */
    get EventStartsAt(): Date {
        return this.Get('EventStartsAt');
    }
    set EventStartsAt(value: Date) {
        this.Set('EventStartsAt', value);
    }

    /**
    * * Field Name: EventEndsAt
    * * Display Name: Event Ends At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC end of the event.
    */
    get EventEndsAt(): Date | null {
        return this.Get('EventEndsAt');
    }
    set EventEndsAt(value: Date | null) {
        this.Set('EventEndsAt', value);
    }

    /**
    * * Field Name: VenueName
    * * Display Name: Venue Name
    * * SQL Data Type: nvarchar(300)
    * * Description: Venue display name.
    */
    get VenueName(): string | null {
        return this.Get('VenueName');
    }
    set VenueName(value: string | null) {
        this.Set('VenueName', value);
    }

    /**
    * * Field Name: VenueAddressID
    * * Display Name: Venue Address
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    * * Description: FK to __mj_BizAppsCommon.Address — the venue address.
    */
    get VenueAddressID(): string | null {
        return this.Get('VenueAddressID');
    }
    set VenueAddressID(value: string | null) {
        this.Set('VenueAddressID', value);
    }

    /**
    * * Field Name: Capacity
    * * Display Name: Capacity
    * * SQL Data Type: int
    * * Description: Maximum attendee count. NULL = uncapped.
    */
    get Capacity(): number | null {
        return this.Get('Capacity');
    }
    set Capacity(value: number | null) {
        this.Set('Capacity', value);
    }

    /**
    * * Field Name: RequiresAttendeeInfo
    * * Display Name: Requires Attendee Info
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether order lines for this event require attendee info (EventOrderLine).
    */
    get RequiresAttendeeInfo(): boolean {
        return this.Get('RequiresAttendeeInfo');
    }
    set RequiresAttendeeInfo(value: boolean) {
        this.Set('RequiresAttendeeInfo', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: EventFormat
    * * Display Name: Event Format
    * * SQL Data Type: nvarchar(20)
    * * Default Value: In-Person
    * * Value List Type: List
    * * Possible Values 
    *   * Hybrid
    *   * In-Person
    *   * Virtual
    * * Description: Event delivery format: In-Person, Virtual, or Hybrid.
    */
    get EventFormat(): 'Hybrid' | 'In-Person' | 'Virtual' {
        return this.Get('EventFormat');
    }
    set EventFormat(value: 'Hybrid' | 'In-Person' | 'Virtual') {
        this.Set('EventFormat', value);
    }

    /**
    * * Field Name: VirtualMeetingUrl
    * * Display Name: Virtual Meeting URL
    * * SQL Data Type: nvarchar(1000)
    * * Description: Meeting/broadcast URL for virtual or hybrid event sessions (Zoom, Teams, etc.).
    */
    get VirtualMeetingUrl(): string | null {
        return this.Get('VirtualMeetingUrl');
    }
    set VirtualMeetingUrl(value: string | null) {
        this.Set('VirtualMeetingUrl', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: SKU
    * * Display Name: SKU
    * * SQL Data Type: nvarchar(80)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get SKU(): string | null {
        return this.Get('SKU');
    }
    set SKU(value: string | null) {
        this.Set('SKU', value);
    }

    /**
    * * Field Name: ProductTypeID
    * * Display Name: Product Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Types (vwProductTypes.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get ProductTypeID(): string {
        return this.Get('ProductTypeID');
    }
    set ProductTypeID(value: string) {
        this.Set('ProductTypeID', value);
    }

    /**
    * * Field Name: ProductCategoryID
    * * Display Name: Product Category
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get ProductCategoryID(): string {
        return this.Get('ProductCategoryID');
    }
    set ProductCategoryID(value: string) {
        this.Set('ProductCategoryID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get Status(): string {
        return this.Get('Status');
    }
    set Status(value: string) {
        this.Set('Status', value);
    }

    /**
    * * Field Name: SuccessorProductID
    * * Display Name: Successor Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get SuccessorProductID(): string | null {
        return this.Get('SuccessorProductID');
    }
    set SuccessorProductID(value: string | null) {
        this.Set('SuccessorProductID', value);
    }

    /**
    * * Field Name: AvailableFrom
    * * Display Name: Available From
    * * SQL Data Type: date
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get AvailableFrom(): Date | null {
        return this.Get('AvailableFrom');
    }
    set AvailableFrom(value: Date | null) {
        this.Set('AvailableFrom', value);
    }

    /**
    * * Field Name: AvailableTo
    * * Display Name: Available To
    * * SQL Data Type: date
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get AvailableTo(): Date | null {
        return this.Get('AvailableTo');
    }
    set AvailableTo(value: Date | null) {
        this.Set('AvailableTo', value);
    }

    /**
    * * Field Name: RevenueRecognitionTypeID
    * * Display Name: Revenue Recognition Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Revenue Recognition Types (vwRevenueRecognitionTypes.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get RevenueRecognitionTypeID(): string {
        return this.Get('RevenueRecognitionTypeID');
    }
    set RevenueRecognitionTypeID(value: string) {
        this.Set('RevenueRecognitionTypeID', value);
    }

    /**
    * * Field Name: StandaloneSellingPrice
    * * Display Name: Standalone Selling Price
    * * SQL Data Type: decimal(19, 4)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get StandaloneSellingPrice(): number | null {
        return this.Get('StandaloneSellingPrice');
    }
    set StandaloneSellingPrice(value: number | null) {
        this.Set('StandaloneSellingPrice', value);
    }

    /**
    * * Field Name: SubscriptionTypeID
    * * Display Name: Subscription Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Types (vwSubscriptionTypes.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get SubscriptionTypeID(): string | null {
        return this.Get('SubscriptionTypeID');
    }
    set SubscriptionTypeID(value: string | null) {
        this.Set('SubscriptionTypeID', value);
    }

    /**
    * * Field Name: IsTaxable
    * * Display Name: Is Taxable
    * * SQL Data Type: bit
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get IsTaxable(): boolean | null {
        return this.Get('IsTaxable');
    }
    set IsTaxable(value: boolean | null) {
        this.Set('IsTaxable', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: TaxCategory
    * * Display Name: Tax Category
    * * SQL Data Type: nvarchar(50)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get TaxCategory(): string | null {
        return this.Get('TaxCategory');
    }
    set TaxCategory(value: string | null) {
        this.Set('TaxCategory', value);
    }

    /**
    * * Field Name: EntitlementGrantTiming
    * * Display Name: Entitlement Grant Timing
    * * SQL Data Type: nvarchar(20)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get EntitlementGrantTiming(): string | null {
        return this.Get('EntitlementGrantTiming');
    }
    set EntitlementGrantTiming(value: string | null) {
        this.Set('EntitlementGrantTiming', value);
    }

    /**
    * * Field Name: EntitlementQuantityMode
    * * Display Name: Entitlement Quantity Mode
    * * SQL Data Type: nvarchar(20)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get EntitlementQuantityMode(): string | null {
        return this.Get('EntitlementQuantityMode');
    }
    set EntitlementQuantityMode(value: string | null) {
        this.Set('EntitlementQuantityMode', value);
    }

    /**
    * * Field Name: EntitlementValidityMode
    * * Display Name: Entitlement Validity Mode
    * * SQL Data Type: nvarchar(20)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get EntitlementValidityMode(): string | null {
        return this.Get('EntitlementValidityMode');
    }
    set EntitlementValidityMode(value: string | null) {
        this.Set('EntitlementValidityMode', value);
    }

    /**
    * * Field Name: PricingDriverClass
    * * Display Name: Pricing Driver Class
    * * SQL Data Type: nvarchar(255)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get PricingDriverClass(): string | null {
        return this.Get('PricingDriverClass');
    }
    set PricingDriverClass(value: string | null) {
        this.Set('PricingDriverClass', value);
    }

    /**
    * * Field Name: MaxQuantityPerLine
    * * Display Name: Max Quantity Per Line
    * * SQL Data Type: decimal(18, 4)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get MaxQuantityPerLine(): number | null {
        return this.Get('MaxQuantityPerLine');
    }
    set MaxQuantityPerLine(value: number | null) {
        this.Set('MaxQuantityPerLine', value);
    }

    /**
    * * Field Name: SubscriptionFamilyID
    * * Display Name: Subscription Family
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Families (vwSubscriptionFamilies.ID)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get SubscriptionFamilyID(): string | null {
        return this.Get('SubscriptionFamilyID');
    }
    set SubscriptionFamilyID(value: string | null) {
        this.Set('SubscriptionFamilyID', value);
    }

    /**
    * * Field Name: RenewalIncreasePercent
    * * Display Name: Renewal Increase Percent
    * * SQL Data Type: decimal(7, 4)
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get RenewalIncreasePercent(): number | null {
        return this.Get('RenewalIncreasePercent');
    }
    set RenewalIncreasePercent(value: number | null) {
        this.Set('RenewalIncreasePercent', value);
    }

    /**
    * * Field Name: RequiresSaleApproval
    * * Display Name: Requires Sale Approval
    * * SQL Data Type: bit
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get RequiresSaleApproval(): boolean | null {
        return this.Get('RequiresSaleApproval');
    }
    set RequiresSaleApproval(value: boolean | null) {
        this.Set('RequiresSaleApproval', value);
    }

    /**
    * * Field Name: IsSellableNew
    * * Display Name: Is Sellable New
    * * SQL Data Type: bit
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get IsSellableNew(): boolean {
        return this.Get('IsSellableNew');
    }
    set IsSellableNew(value: boolean) {
        this.Set('IsSellableNew', value);
    }

    /**
    * * Field Name: EditionNumber
    * * Display Name: Edition Number
    * * SQL Data Type: int
    * * IS-A Source: Inherited from MJ_BizApps_Orders: Products
    */
    get EditionNumber(): number | null {
        return this.Get('EditionNumber');
    }
    set EditionNumber(value: number | null) {
        this.Set('EditionNumber', value);
    }

    /**
    * * Field Name: VenueAddress
    * * Display Name: Venue Address Details
    * * SQL Data Type: nvarchar(400)
    */
    get VenueAddress(): string | null {
        return this.Get('VenueAddress');
    }
}


/**
 * MJ_BizApps_Orders: External Customers - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ExternalCustomer
 * * Base View: vwExternalCustomers
 * * @description A bill-to party's customer record on an external AR rail, per provider row (a Bill.com organisation is per company). Exactly one of BillToOrganizationID / BillToPersonID.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: External Customers')
export class mjBizAppsOrdersExternalCustomerEntity extends BaseEntity<mjBizAppsOrdersExternalCustomerEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: External Customers record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: External Customers record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersExternalCustomerEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: External Customers entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: Exactly one billing contact must be provided: either a billing organization or a billing person, but not both or neither.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateBillToOrganizationOrPerson(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Exactly one billing contact must be provided: either a billing organization or a billing person, but not both or neither.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateBillToOrganizationOrPerson(result: ValidationResult) {
    	const hasOrg = this.BillToOrganizationID != null;
    	const hasPerson = this.BillToPersonID != null;
    
    	if ((hasOrg && hasPerson) || (!hasOrg && !hasPerson)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"BillToOrganizationID",
    			"Exactly one billing target must be specified: either a Billing Organization or a Billing Person.",
    			this.BillToOrganizationID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    * * Description: The provider row (rail + company) this customer record belongs to.
    */
    get PaymentProviderID(): string {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: BillToOrganizationID
    * * Display Name: Bill To Organization ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: The organisation this rail customer represents, when the bill-to is an organisation.
    */
    get BillToOrganizationID(): string | null {
        return this.Get('BillToOrganizationID');
    }
    set BillToOrganizationID(value: string | null) {
        this.Set('BillToOrganizationID', value);
    }

    /**
    * * Field Name: BillToPersonID
    * * Display Name: Bill To Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: The person this rail customer represents, when the bill-to is a person.
    */
    get BillToPersonID(): string | null {
        return this.Get('BillToPersonID');
    }
    set BillToPersonID(value: string | null) {
        this.Set('BillToPersonID', value);
    }

    /**
    * * Field Name: ExternalCustomerRef
    * * Display Name: External Customer Ref
    * * SQL Data Type: nvarchar(100)
    * * Description: The rail's customer id (Bill.com 0cu…). Our party id is also sent as the rail's account number so the link is recoverable from that side.
    */
    get ExternalCustomerRef(): string {
        return this.Get('ExternalCustomerRef');
    }
    set ExternalCustomerRef(value: string) {
        this.Set('ExternalCustomerRef', value);
    }

    /**
    * * Field Name: LastSyncedAt
    * * Display Name: Last Synced At
    * * SQL Data Type: datetimeoffset
    * * Description: When the rail customer was last created or refreshed from here.
    */
    get LastSyncedAt(): Date | null {
        return this.Get('LastSyncedAt');
    }
    set LastSyncedAt(value: Date | null) {
        this.Set('LastSyncedAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: BillToOrganization
    * * Display Name: Bill To Organization
    * * SQL Data Type: nvarchar(255)
    */
    get BillToOrganization(): string | null {
        return this.Get('BillToOrganization');
    }

    /**
    * * Field Name: BillToPerson
    * * Display Name: Bill To Person
    * * SQL Data Type: nvarchar(250)
    */
    get BillToPerson(): string | null {
        return this.Get('BillToPerson');
    }
}


/**
 * MJ_BizApps_Orders: External Invoices - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ExternalInvoice
 * * Base View: vwExternalInvoices
 * * @description One attempt to place a billing unit — (order, selling company, instalment or none) — on an external AR rail such as Bill.com. Written as Sending before the rail is called, then Sent with the rail's invoice id, or Failed with the reason, or Canceled. The authoritative invoice-to-order mapping the payment poller matches on; never matched by ExternalDocumentNumber.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: External Invoices')
export class mjBizAppsOrdersExternalInvoiceEntity extends BaseEntity<mjBizAppsOrdersExternalInvoiceEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: External Invoices record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: External Invoices record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersExternalInvoiceEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: External Invoices entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Amount: Amount must be greater than zero to ensure valid transaction values.
    * * Table-Level: Invoices with a status of 'Sent' must have both an external invoice reference and a sent timestamp.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAmountGreaterThanZero(result);
        this.ValidateSentStatusRequirements(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Amount must be greater than zero to ensure valid transaction values.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAmountGreaterThanZero(result: ValidationResult) {
    	if (this.Amount != null && this.Amount <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Amount",
    			"Amount must be greater than zero.",
    			this.Amount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Invoices with a status of 'Sent' must have both an external invoice reference and a sent timestamp.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateSentStatusRequirements(result: ValidationResult) {
    	if (this.Status === 'Sent') {
    		if (this.ExternalInvoiceRef == null || this.SentAt == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"Status",
    				"Invoices marked as 'Sent' must include both an External Invoice Reference and a Sent At date.",
    				this.Status,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    * * Description: The provider row that names the rail and the company whose Bill.com organisation this invoice lives in.
    */
    get PaymentProviderID(): string {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * Description: The order this unit bills.
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: The selling company of the DOCUMENT (one per company on a split order), not necessarily the order header's company.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: OrderHeaderPaymentScheduleID
    * * Display Name: Order Header Payment Schedule ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
    * * Description: The instalment this unit is, when the order is billed on a schedule. NULL for an order billed as a whole.
    */
    get OrderHeaderPaymentScheduleID(): string | null {
        return this.Get('OrderHeaderPaymentScheduleID');
    }
    set OrderHeaderPaymentScheduleID(value: string | null) {
        this.Set('OrderHeaderPaymentScheduleID', value);
    }

    /**
    * * Field Name: DocumentNumber
    * * Display Name: Document Number
    * * SQL Data Type: nvarchar(40)
    * * Description: Our frozen document number, sent as the rail's invoice number: ORD-1234, ORD-1234-2, ORD-1234-B2.
    */
    get DocumentNumber(): string {
        return this.Get('DocumentNumber');
    }
    set DocumentNumber(value: string) {
        this.Set('DocumentNumber', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: What the unit bills, which the rail's lines must total to the cent.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: DueDate
    * * Display Name: Due Date
    * * SQL Data Type: date
    * * Description: Due date sent to the rail; NULL means on receipt.
    */
    get DueDate(): Date | null {
        return this.Get('DueDate');
    }
    set DueDate(value: Date | null) {
        this.Set('DueDate', value);
    }

    /**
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
    * * Description: Sending (claim written, rail not yet confirmed), Sent (rail holds it), Canceled (archived on the rail), Failed (rail refused or the total did not tie).
    */
    get Status(): 'Canceled' | 'Failed' | 'Sending' | 'Sent' {
        return this.Get('Status');
    }
    set Status(value: 'Canceled' | 'Failed' | 'Sending' | 'Sent') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: ExternalCustomerRef
    * * Display Name: External Customer Ref
    * * SQL Data Type: nvarchar(100)
    * * Description: The rail's customer id the invoice was issued to (Bill.com 0cu…).
    */
    get ExternalCustomerRef(): string | null {
        return this.Get('ExternalCustomerRef');
    }
    set ExternalCustomerRef(value: string | null) {
        this.Set('ExternalCustomerRef', value);
    }

    /**
    * * Field Name: ExternalInvoiceRef
    * * Display Name: External Invoice Ref
    * * SQL Data Type: nvarchar(100)
    * * Description: The rail's invoice id (Bill.com 00e…). NULL while Sending or Failed.
    */
    get ExternalInvoiceRef(): string | null {
        return this.Get('ExternalInvoiceRef');
    }
    set ExternalInvoiceRef(value: string | null) {
        this.Set('ExternalInvoiceRef', value);
    }

    /**
    * * Field Name: ExternalTotal
    * * Display Name: External Total
    * * SQL Data Type: decimal(18, 2)
    * * Description: The rail's total on read-back after create; must equal Amount or the send is failed and the rail invoice archived.
    */
    get ExternalTotal(): number | null {
        return this.Get('ExternalTotal');
    }
    set ExternalTotal(value: number | null) {
        this.Set('ExternalTotal', value);
    }

    /**
    * * Field Name: ExternalDueAmount
    * * Display Name: External Due Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: The rail's last-seen amount still due, net of applied and scheduled payments.
    */
    get ExternalDueAmount(): number | null {
        return this.Get('ExternalDueAmount');
    }
    set ExternalDueAmount(value: number | null) {
        this.Set('ExternalDueAmount', value);
    }

    /**
    * * Field Name: ExternalStatus
    * * Display Name: External Status
    * * SQL Data Type: nvarchar(40)
    * * Description: The rail's last-seen invoice status, verbatim.
    */
    get ExternalStatus(): string | null {
        return this.Get('ExternalStatus');
    }
    set ExternalStatus(value: string | null) {
        this.Set('ExternalStatus', value);
    }

    /**
    * * Field Name: SentAt
    * * Display Name: Sent At
    * * SQL Data Type: datetimeoffset
    * * Description: When the rail confirmed the invoice. The audit fact: unsent is SentAt IS NULL.
    */
    get SentAt(): Date | null {
        return this.Get('SentAt');
    }
    set SentAt(value: Date | null) {
        this.Set('SentAt', value);
    }

    /**
    * * Field Name: CanceledAt
    * * Display Name: Canceled At
    * * SQL Data Type: datetimeoffset
    * * Description: When the rail invoice was archived from here.
    */
    get CanceledAt(): Date | null {
        return this.Get('CanceledAt');
    }
    set CanceledAt(value: Date | null) {
        this.Set('CanceledAt', value);
    }

    /**
    * * Field Name: CancelReason
    * * Display Name: Cancel Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Why it was cancelled, as typed by the person who did it.
    */
    get CancelReason(): string | null {
        return this.Get('CancelReason');
    }
    set CancelReason(value: string | null) {
        this.Set('CancelReason', value);
    }

    /**
    * * Field Name: LastSyncedAt
    * * Display Name: Last Synced At
    * * SQL Data Type: datetimeoffset
    * * Description: When ExternalTotal/ExternalDueAmount/ExternalStatus were last refreshed from the rail.
    */
    get LastSyncedAt(): Date | null {
        return this.Get('LastSyncedAt');
    }
    set LastSyncedAt(value: Date | null) {
        this.Set('LastSyncedAt', value);
    }

    /**
    * * Field Name: LastError
    * * Display Name: Last Error
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The rail's or our last refusal, for a Failed or stuck Sending row.
    */
    get LastError(): string | null {
        return this.Get('LastError');
    }
    set LastError(value: string | null) {
        this.Set('LastError', value);
    }

    /**
    * * Field Name: IssuedByUserID
    * * Display Name: Issued By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: Who asked for the send (a person, or the scheduler's context user).
    */
    get IssuedByUserID(): string | null {
        return this.Get('IssuedByUserID');
    }
    set IssuedByUserID(value: string | null) {
        this.Set('IssuedByUserID', value);
    }

    /**
    * * Field Name: UnitScheduleKey
    * * Display Name: Unit Schedule Key
    * * SQL Data Type: uniqueidentifier
    * * Description: Persisted computed: OrderHeaderPaymentScheduleID or the zero GUID, so the live-unit unique index can include a nullable key.
    */
    get UnitScheduleKey(): string {
        return this.Get('UnitScheduleKey');
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: OrderHeaderPaymentSchedule
    * * Display Name: Order Header Payment Schedule
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeaderPaymentSchedule(): string | null {
        return this.Get('OrderHeaderPaymentSchedule');
    }

    /**
    * * Field Name: IssuedByUser
    * * Display Name: Issued By User
    * * SQL Data Type: nvarchar(100)
    */
    get IssuedByUser(): string | null {
        return this.Get('IssuedByUser');
    }
}


/**
 * MJ_BizApps_Orders: External Payments - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ExternalPayment
 * * Base View: vwExternalPayments
 * * @description Every receivable payment the poller has seen on an external AR rail (Bill.com), and what it did with it. Captured rows name the PaymentHeader they created; Held, Unmatched and ReversalNeeded rows are the exceptions worklist. The idempotency guarantee itself is PaymentHeader.IdempotencyKey; this is the lookup in front of it and the audit trail.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: External Payments')
export class mjBizAppsOrdersExternalPaymentEntity extends BaseEntity<mjBizAppsOrdersExternalPaymentEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: External Payments record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: External Payments record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersExternalPaymentEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: External Payments entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: Captured payments must be associated with a payment header.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidatePaymentHeaderRequiredForCapturedDisposition(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Captured payments must be associated with a payment header.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePaymentHeaderRequiredForCapturedDisposition(result: ValidationResult) {
    	if (this.Disposition === "Captured" && this.PaymentHeaderID == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"PaymentHeaderID",
    			"A payment header is required when the payment disposition is Captured.",
    			this.PaymentHeaderID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    * * Description: The provider row (rail + company) the payment was read from.
    */
    get PaymentProviderID(): string {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: ExternalPaymentRef
    * * Display Name: External Payment Ref
    * * SQL Data Type: nvarchar(100)
    * * Description: The rail's payment id (Bill.com 0rp…). Unique per provider.
    */
    get ExternalPaymentRef(): string {
        return this.Get('ExternalPaymentRef');
    }
    set ExternalPaymentRef(value: string) {
        this.Set('ExternalPaymentRef', value);
    }

    /**
    * * Field Name: ExternalCustomerRef
    * * Display Name: External Customer Ref
    * * SQL Data Type: nvarchar(100)
    * * Description: The rail's customer id the payment came from.
    */
    get ExternalCustomerRef(): string | null {
        return this.Get('ExternalCustomerRef');
    }
    set ExternalCustomerRef(value: string | null) {
        this.Set('ExternalCustomerRef', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: The payment's gross amount as the rail reports it.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: UnappliedAmount
    * * Display Name: Unapplied Amount
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: The part the rail has not applied to any invoice (over-payment or unlinked). Stays on the rail as the customer's credit.
    */
    get UnappliedAmount(): number {
        return this.Get('UnappliedAmount');
    }
    set UnappliedAmount(value: number) {
        this.Set('UnappliedAmount', value);
    }

    /**
    * * Field Name: PaymentDate
    * * Display Name: Payment Date
    * * SQL Data Type: date
    * * Description: When the rail says funds moved.
    */
    get PaymentDate(): Date | null {
        return this.Get('PaymentDate');
    }
    set PaymentDate(value: Date | null) {
        this.Set('PaymentDate', value);
    }

    /**
    * * Field Name: ExternalStatus
    * * Display Name: External Status
    * * SQL Data Type: nvarchar(40)
    * * Description: The rail's status string, verbatim, as last seen.
    */
    get ExternalStatus(): string | null {
        return this.Get('ExternalStatus');
    }
    set ExternalStatus(value: string | null) {
        this.Set('ExternalStatus', value);
    }

    /**
    * * Field Name: ExternalUpdatedAt
    * * Display Name: External Updated At
    * * SQL Data Type: datetimeoffset
    * * Description: The rail's updatedTime as last seen — the watermark candidate.
    */
    get ExternalUpdatedAt(): Date | null {
        return this.Get('ExternalUpdatedAt');
    }
    set ExternalUpdatedAt(value: Date | null) {
        this.Set('ExternalUpdatedAt', value);
    }

    /**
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
    * * Description: Captured, Held (pending or unknown status), Unmatched (an invoice we did not issue), Refused (Orders.CapturePayment refused it — a split-company order, an ambiguous payer, a configuration fault), Ignored (nothing to do, or set aside by a person), Reapplied (captured, and the rail has since applied it to different invoices), ReversalNeeded (captured, and the rail now reports it reversed).
    */
    get Disposition(): 'Captured' | 'Held' | 'Ignored' | 'Reapplied' | 'Refused' | 'ReversalNeeded' | 'Unmatched' {
        return this.Get('Disposition');
    }
    set Disposition(value: 'Captured' | 'Held' | 'Ignored' | 'Reapplied' | 'Refused' | 'ReversalNeeded' | 'Unmatched') {
        this.Set('Disposition', value);
    }

    /**
    * * Field Name: DispositionReason
    * * Display Name: Disposition Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Why, in words a person can act on.
    */
    get DispositionReason(): string | null {
        return this.Get('DispositionReason');
    }
    set DispositionReason(value: string | null) {
        this.Set('DispositionReason', value);
    }

    /**
    * * Field Name: PaymentHeaderID
    * * Display Name: Payment Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
    * * Description: The Orders payment created for a Captured row.
    */
    get PaymentHeaderID(): string | null {
        return this.Get('PaymentHeaderID');
    }
    set PaymentHeaderID(value: string | null) {
        this.Set('PaymentHeaderID', value);
    }

    /**
    * * Field Name: Payload
    * * Display Name: Payload
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The rail's record as received, JSON, for the audit trail.
    */
    get Payload(): string | null {
        return this.Get('Payload');
    }
    set Payload(value: string | null) {
        this.Set('Payload', value);
    }

    /**
    * * Field Name: FirstSeenAt
    * * Display Name: First Seen At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: First poll that saw this payment.
    */
    get FirstSeenAt(): Date {
        return this.Get('FirstSeenAt');
    }
    set FirstSeenAt(value: Date) {
        this.Set('FirstSeenAt', value);
    }

    /**
    * * Field Name: LastSeenAt
    * * Display Name: Last Seen At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: Most recent poll that saw this payment.
    */
    get LastSeenAt(): Date {
        return this.Get('LastSeenAt');
    }
    set LastSeenAt(value: Date) {
        this.Set('LastSeenAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: PaymentHeader
    * * Display Name: Payment Header
    * * SQL Data Type: nvarchar(40)
    */
    get PaymentHeader(): string | null {
        return this.Get('PaymentHeader');
    }
}


/**
 * MJ_BizApps_Orders: Instalment Line Allocations - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: InstalmentLineAllocation
 * * Base View: vwInstalmentLineAllocations
 * * @description Which order lines an instalment bills, when the contract ties the payment to specific products. One row per instalment and line. An instalment with rows bills exactly those amounts, and they must add up to the instalment; an instalment with none bills what is left of the order's lines pro rata. Written with the schedule through Orders.ReplacePaymentSchedule. Once the instalment is invoiced the rows are history: InstalmentLineBilling records what it billed.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Instalment Line Allocations')
export class mjBizAppsOrdersInstalmentLineAllocationEntity extends BaseEntity<mjBizAppsOrdersInstalmentLineAllocationEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Instalment Line Allocations record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Instalment Line Allocations record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersInstalmentLineAllocationEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Instalment Line Allocations entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Amount: Amount must be greater than zero.
    * * Percent: Percent, if specified, must be greater than 0 and less than or equal to 100.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAmountGreaterThanZero(result);
        this.ValidatePercentRange(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Amount must be greater than zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAmountGreaterThanZero(result: ValidationResult) {
    	if (this.Amount != null && this.Amount <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Amount",
    			"Amount must be greater than zero.",
    			this.Amount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Percent, if specified, must be greater than 0 and less than or equal to 100.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePercentRange(result: ValidationResult) {
    	if (this.Percent != null && (this.Percent <= 0 || this.Percent > 100)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Percent",
    			"Percent must be greater than 0 and less than or equal to 100.",
    			this.Percent,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderPaymentScheduleID
    * * Display Name: Payment Schedule
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
    * * Description: The instalment.
    */
    get OrderHeaderPaymentScheduleID(): string {
        return this.Get('OrderHeaderPaymentScheduleID');
    }
    set OrderHeaderPaymentScheduleID(value: string) {
        this.Set('OrderHeaderPaymentScheduleID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: The line of the same order that the instalment bills.
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: How much of the line the instalment bills, tax and charges included. This is what is invoiced.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: Percent
    * * Display Name: Percent
    * * SQL Data Type: decimal(9, 4)
    * * Description: The percent of the line the user entered, when the allocation was entered as a percent. Shown beside the amount and never used to bill.
    */
    get Percent(): number | null {
        return this.Get('Percent');
    }
    set Percent(value: number | null) {
        this.Set('Percent', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: InvoiceText
    * * Display Name: Invoice Text
    * * SQL Data Type: nvarchar(500)
    * * Description: What the invoice prints for this allocated order line on this instalment, exactly as written, in place of the order line's invoice text or the product name and service period. Empty falls back to OrderLine.InvoiceText, then the product name. Cannot change once the instalment is invoiced.
    */
    get InvoiceText(): string | null {
        return this.Get('InvoiceText');
    }
    set InvoiceText(value: string | null) {
        this.Set('InvoiceText', value);
    }

    /**
    * * Field Name: OrderHeaderPaymentSchedule
    * * Display Name: Payment Schedule
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeaderPaymentSchedule(): string | null {
        return this.Get('OrderHeaderPaymentSchedule');
    }
}


/**
 * MJ_BizApps_Orders: Instalment Line Billings - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: InstalmentLineBilling
 * * Base View: vwInstalmentLineBillings
 * * @description What one instalment invoice billed one order line, part by part: the line's net, the tax and charges no charge allocation covers, and each allocated charge type. Written by the server when the instalment is invoiced, in the same transaction as its journal entry and the line's BilledToDate, and never changed afterwards. Later invoices on the order read these rows as billed instead of slicing earlier instalments again.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Instalment Line Billings')
export class mjBizAppsOrdersInstalmentLineBillingEntity extends BaseEntity<mjBizAppsOrdersInstalmentLineBillingEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Instalment Line Billings record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Instalment Line Billings record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersInstalmentLineBillingEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Instalment Line Billings entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: A ChargeTypeID is required when Part is 'Charge', and must be empty when Part is anything else.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateChargeTypeIDComparedToPart(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * A ChargeTypeID is required when Part is 'Charge', and must be empty when Part is anything else.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateChargeTypeIDComparedToPart(result: ValidationResult) {
    	if (this.Part === 'Charge' && this.ChargeTypeID == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ChargeTypeID",
    			"ChargeTypeID is required when Part is 'Charge'.",
    			this.ChargeTypeID,
    			ValidationErrorType.Failure
    		));
    	} else if (this.Part !== 'Charge' && this.ChargeTypeID != null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ChargeTypeID",
    			"ChargeTypeID must be empty when Part is not 'Charge'.",
    			this.ChargeTypeID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderPaymentScheduleID
    * * Display Name: Order Header Payment Schedule ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
    * * Description: The invoiced instalment.
    */
    get OrderHeaderPaymentScheduleID(): string {
        return this.Get('OrderHeaderPaymentScheduleID');
    }
    set OrderHeaderPaymentScheduleID(value: string) {
        this.Set('OrderHeaderPaymentScheduleID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: The line the instalment billed.
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: Part
    * * Display Name: Part
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Charge
    *   * Net
    *   * Unallocated
    * * Description: Which amount of the line: Net (before tax and charges), Unallocated (tax and charges no charge allocation covers) or Charge (one allocated charge type, named by ChargeTypeID). An instalment has at most one row per line and part.
    */
    get Part(): 'Charge' | 'Net' | 'Unallocated' {
        return this.Get('Part');
    }
    set Part(value: 'Charge' | 'Net' | 'Unallocated') {
        this.Set('Part', value);
    }

    /**
    * * Field Name: ChargeTypeID
    * * Display Name: Charge Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Charge Types (vwChargeTypes.ID)
    * * Description: For a Charge part, the charge type billed. NULL for Net and Unallocated.
    */
    get ChargeTypeID(): string | null {
        return this.Get('ChargeTypeID');
    }
    set ChargeTypeID(value: string | null) {
        this.Set('ChargeTypeID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: What the instalment billed for this part, signed as the line is: negative on a line that reverses another.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderHeaderPaymentSchedule
    * * Display Name: Order Header Payment Schedule
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeaderPaymentSchedule(): string | null {
        return this.Get('OrderHeaderPaymentSchedule');
    }

    /**
    * * Field Name: ChargeType
    * * Display Name: Charge Type
    * * SQL Data Type: nvarchar(200)
    */
    get ChargeType(): string | null {
        return this.Get('ChargeType');
    }
}


/**
 * MJ_BizApps_Orders: Order Adjustment Allocations - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderAdjustmentAllocation
 * * Base View: vwOrderAdjustmentAllocations
 * * @description Which lines an adjustment reduces, and by how much. Mandatory rather than optional: tax and GL are per line, and on a multi-company order this split decides WHOSE revenue is reduced. A line-level adjustment gets one row; an order-level one gets several, pro-rata by line value with the largest line absorbing the rounding remainder.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Adjustment Allocations')
export class mjBizAppsOrdersOrderAdjustmentAllocationEntity extends BaseEntity<mjBizAppsOrdersOrderAdjustmentAllocationEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Adjustment Allocations record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Adjustment Allocations record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderAdjustmentAllocationEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderAdjustmentID
    * * Display Name: Order Adjustment
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Adjustments (vwOrderAdjustments.ID)
    */
    get OrderAdjustmentID(): string {
        return this.Get('OrderAdjustmentID');
    }
    set OrderAdjustmentID(value: string) {
        this.Set('OrderAdjustmentID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(19, 4)
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Order Adjustments - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderAdjustment
 * * Base View: vwOrderAdjustments
 * * @description An applied reduction. Serves as BOTH the applied discount and the redemption ledger - one concept, not two. Manual discounts (no promotion) ride the same table and must carry a Reason, enforced by CHECK, so an unexplained discount is unstorable rather than merely discouraged.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Adjustments')
export class mjBizAppsOrdersOrderAdjustmentEntity extends BaseEntity<mjBizAppsOrdersOrderAdjustmentEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Adjustments record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Adjustments record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderAdjustmentEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Adjustments entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Amount: The amount must be greater than zero to ensure all entries represent a positive financial value.
    * * Table-Level: A promotion must be selected, or a valid reason must be provided.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAmountGreaterThanZero(result);
        this.ValidatePromotionIDOrReasonRequired(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The amount must be greater than zero to ensure all entries represent a positive financial value.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAmountGreaterThanZero(result: ValidationResult) {
    	if (this.Amount != null && this.Amount <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Amount",
    			"The amount must be greater than zero.",
    			this.Amount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A promotion must be selected, or a valid reason must be provided.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePromotionIDOrReasonRequired(result: ValidationResult) {
    	if (this.PromotionID == null && (this.Reason == null || this.Reason.trim().length === 0)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Reason",
    			"Either a promotion must be selected or a reason must be provided.",
    			this.Reason,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: The line reduced. NULL means order-level, in which case OrderAdjustmentAllocation distributes it across lines.
    */
    get OrderLineID(): string | null {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string | null) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: PromotionID
    * * Display Name: Promotion
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotions (vwPromotions.ID)
    * * Description: The promotion redeemed. NULL means a manual discount, which then requires a Reason and a SalesAuthority.
    */
    get PromotionID(): string | null {
        return this.Get('PromotionID');
    }
    set PromotionID(value: string | null) {
        this.Set('PromotionID', value);
    }

    /**
    * * Field Name: PromotionCodeID
    * * Display Name: Promotion Code
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotion Codes (vwPromotionCodes.ID)
    */
    get PromotionCodeID(): string | null {
        return this.Get('PromotionCodeID');
    }
    set PromotionCodeID(value: string | null) {
        this.Set('PromotionCodeID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Adjustment Amount
    * * SQL Data Type: decimal(19, 4)
    * * Description: Always POSITIVE - it is a reduction, and the direction is carried by what the pipeline does with it rather than by the stored sign.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: Reason
    * * Display Name: Reason
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Why this discount was given. Required when no promotion is named.
    */
    get Reason(): string | null {
        return this.Get('Reason');
    }
    set Reason(value: string | null) {
        this.Set('Reason', value);
    }

    /**
    * * Field Name: AppliedByUserID
    * * Display Name: Applied By
    * * SQL Data Type: uniqueidentifier
    */
    get AppliedByUserID(): string | null {
        return this.Get('AppliedByUserID');
    }
    set AppliedByUserID(value: string | null) {
        this.Set('AppliedByUserID', value);
    }

    /**
    * * Field Name: AppliedAt
    * * Display Name: Applied At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    */
    get AppliedAt(): Date {
        return this.Get('AppliedAt');
    }
    set AppliedAt(value: Date) {
        this.Set('AppliedAt', value);
    }

    /**
    * * Field Name: AuthorizedBySalesAuthorityID
    * * Display Name: Authorized By Sales Authority
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Sales Authorities (vwSalesAuthorities.ID)
    * * Description: Which SalesAuthority permitted a manual discount. Stamped so that lowering a rep's limit later does not retroactively make past discounts look unauthorized.
    */
    get AuthorizedBySalesAuthorityID(): string | null {
        return this.Get('AuthorizedBySalesAuthorityID');
    }
    set AuthorizedBySalesAuthorityID(value: string | null) {
        this.Set('AuthorizedBySalesAuthorityID', value);
    }

    /**
    * * Field Name: ApprovedByUserID
    * * Display Name: Approved By
    * * SQL Data Type: uniqueidentifier
    * * Description: Who approved a discount exceeding the applying user's authority. Over-limit discounts ESCALATE rather than being refused - a hard refusal is what pushes people to record the discount as something else.
    */
    get ApprovedByUserID(): string | null {
        return this.Get('ApprovedByUserID');
    }
    set ApprovedByUserID(value: string | null) {
        this.Set('ApprovedByUserID', value);
    }

    /**
    * * Field Name: ApprovedAt
    * * Display Name: Approved At
    * * SQL Data Type: datetimeoffset
    */
    get ApprovedAt(): Date | null {
        return this.Get('ApprovedAt');
    }
    set ApprovedAt(value: Date | null) {
        this.Set('ApprovedAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: Promotion
    * * Display Name: Promotion Name
    * * SQL Data Type: nvarchar(200)
    */
    get Promotion(): string | null {
        return this.Get('Promotion');
    }

    /**
    * * Field Name: PromotionCode
    * * Display Name: Promotion Code
    * * SQL Data Type: nvarchar(60)
    */
    get PromotionCode(): string | null {
        return this.Get('PromotionCode');
    }
}


/**
 * MJ_BizApps_Orders: Order Charge Allocations - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderChargeAllocation
 * * Base View: vwOrderChargeAllocations
 * * @description Which lines a charge belongs to. Needed for tax (per line), GL (per line's company) and returns (refunding a line refunds its share of the charge). The same shape as OrderAdjustmentAllocation, deliberately.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Charge Allocations')
export class mjBizAppsOrdersOrderChargeAllocationEntity extends BaseEntity<mjBizAppsOrdersOrderChargeAllocationEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Charge Allocations record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Charge Allocations record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderChargeAllocationEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderChargeID
    * * Display Name: Order Charge
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Charges (vwOrderCharges.ID)
    */
    get OrderChargeID(): string {
        return this.Get('OrderChargeID');
    }
    set OrderChargeID(value: string) {
        this.Set('OrderChargeID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(19, 4)
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Order Charges - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderCharge
 * * Base View: vwOrderCharges
 * * @description An amount added to an order - shipping, handling, a tax layer. Computed, never hand-typed, but overridable ON THE RECORD: forbidding overrides outright is what gets worked around with a fake discount line, which is worse than the thing it prevents. A CHECK makes 'waived without saying why' unstorable.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Charges')
export class mjBizAppsOrdersOrderChargeEntity extends BaseEntity<mjBizAppsOrdersOrderChargeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Charges record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Charges record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderChargeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Charges entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: If a charge is marked as overridden, both a non-empty override reason and a computed amount must be provided to ensure proper documentation and tracking.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateOverrideReasonAndComputedAmountWhenOverridden(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * If a charge is marked as overridden, both a non-empty override reason and a computed amount must be provided to ensure proper documentation and tracking.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateOverrideReasonAndComputedAmountWhenOverridden(result: ValidationResult) {
    	if (this.IsOverridden) {
    		const hasReason = this.OverrideReason != null && this.OverrideReason.trim().length > 0;
    		const hasComputedAmount = this.ComputedAmount != null;
    
    		if (!hasReason) {
    			result.Errors.push(new ValidationErrorInfo(
    				"OverrideReason",
    				"An override reason is required when the charge is marked as overridden.",
    				this.OverrideReason,
    				ValidationErrorType.Failure
    			));
    		}
    
    		if (!hasComputedAmount) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ComputedAmount",
    				"A computed amount is required when the charge is marked as overridden.",
    				this.ComputedAmount,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: ChargeTypeID
    * * Display Name: Charge Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Charge Types (vwChargeTypes.ID)
    */
    get ChargeTypeID(): string {
        return this.Get('ChargeTypeID');
    }
    set ChargeTypeID(value: string) {
        this.Set('ChargeTypeID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(19, 4)
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: BasisAmount
    * * Display Name: Basis Amount
    * * SQL Data Type: decimal(19, 4)
    * * Description: What the charge was computed on, kept so the arithmetic can be reproduced.
    */
    get BasisAmount(): number | null {
        return this.Get('BasisAmount');
    }
    set BasisAmount(value: number | null) {
        this.Set('BasisAmount', value);
    }

    /**
    * * Field Name: Rate
    * * Display Name: Rate
    * * SQL Data Type: decimal(9, 6)
    * * Description: The rate applied, for rate-driven charges such as tax.
    */
    get Rate(): number | null {
        return this.Get('Rate');
    }
    set Rate(value: number | null) {
        this.Set('Rate', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: TaxJurisdictionID
    * * Display Name: Tax Jurisdiction
    * * SQL Data Type: uniqueidentifier
    * * Description: For tax charges, the accounting TaxJurisdiction this layer came from. A soft reference across schemas.
    */
    get TaxJurisdictionID(): string | null {
        return this.Get('TaxJurisdictionID');
    }
    set TaxJurisdictionID(value: string | null) {
        this.Set('TaxJurisdictionID', value);
    }

    /**
    * * Field Name: TaxRateID
    * * Display Name: Tax Rate
    * * SQL Data Type: uniqueidentifier
    * * Description: For tax charges, the accounting TaxRate that produced the number - provenance, so it can be defended years later.
    */
    get TaxRateID(): string | null {
        return this.Get('TaxRateID');
    }
    set TaxRateID(value: string | null) {
        this.Set('TaxRateID', value);
    }

    /**
    * * Field Name: CalculationSource
    * * Display Name: Calculation Source
    * * SQL Data Type: nvarchar(50)
    * * Default Value: Internal
    * * Description: Internal, or the name of the external provider that returned this amount.
    */
    get CalculationSource(): string {
        return this.Get('CalculationSource');
    }
    set CalculationSource(value: string) {
        this.Set('CalculationSource', value);
    }

    /**
    * * Field Name: IsOverridden
    * * Display Name: Is Overridden
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Whether a human replaced the computed amount. Requires a reason and preserves the computed value.
    */
    get IsOverridden(): boolean {
        return this.Get('IsOverridden');
    }
    set IsOverridden(value: boolean) {
        this.Set('IsOverridden', value);
    }

    /**
    * * Field Name: ComputedAmount
    * * Display Name: Computed Amount
    * * SQL Data Type: decimal(19, 4)
    * * Description: What the charge would have been before the override.
    */
    get ComputedAmount(): number | null {
        return this.Get('ComputedAmount');
    }
    set ComputedAmount(value: number | null) {
        this.Set('ComputedAmount', value);
    }

    /**
    * * Field Name: OverrideReason
    * * Display Name: Override Reason
    * * SQL Data Type: nvarchar(MAX)
    */
    get OverrideReason(): string | null {
        return this.Get('OverrideReason');
    }
    set OverrideReason(value: string | null) {
        this.Set('OverrideReason', value);
    }

    /**
    * * Field Name: OverriddenByUserID
    * * Display Name: Overridden By
    * * SQL Data Type: uniqueidentifier
    */
    get OverriddenByUserID(): string | null {
        return this.Get('OverriddenByUserID');
    }
    set OverriddenByUserID(value: string | null) {
        this.Set('OverriddenByUserID', value);
    }

    /**
    * * Field Name: OverriddenAt
    * * Display Name: Overridden At
    * * SQL Data Type: datetimeoffset
    */
    get OverriddenAt(): Date | null {
        return this.Get('OverriddenAt');
    }
    set OverriddenAt(value: Date | null) {
        this.Set('OverriddenAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: ChargeType
    * * Display Name: Charge Type Name
    * * SQL Data Type: nvarchar(200)
    */
    get ChargeType(): string | null {
        return this.Get('ChargeType');
    }
}


/**
 * MJ_BizApps_Orders: Order Checkout Answers - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderCheckoutAnswer
 * * Base View: vwOrderCheckoutAnswers
 * * @description The buyer's answer to one question a checkout widget asked before payment, recorded on the order the checkout confirmed. The questions are defined in the widget's Configuration.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Checkout Answers')
export class mjBizAppsOrdersOrderCheckoutAnswerEntity extends BaseEntity<mjBizAppsOrdersOrderCheckoutAnswerEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Checkout Answers record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Checkout Answers record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderCheckoutAnswerEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * Description: The order the checkout confirmed.
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: QuestionKey
    * * Display Name: Question Key
    * * SQL Data Type: nvarchar(100)
    * * Description: The question's key in the widget's Configuration. Stable across label edits, so answers to the same question can be reported together.
    */
    get QuestionKey(): string {
        return this.Get('QuestionKey');
    }
    set QuestionKey(value: string) {
        this.Set('QuestionKey', value);
    }

    /**
    * * Field Name: QuestionLabel
    * * Display Name: Question Label
    * * SQL Data Type: nvarchar(500)
    * * Description: The question as the buyer saw it, copied at order time.
    */
    get QuestionLabel(): string {
        return this.Get('QuestionLabel');
    }
    set QuestionLabel(value: string) {
        this.Set('QuestionLabel', value);
    }

    /**
    * * Field Name: Answer
    * * Display Name: Answer
    * * SQL Data Type: nvarchar(1000)
    * * Description: The answer. For a select question, the value of the option the buyer chose; for a text question, the text entered.
    */
    get Answer(): string {
        return this.Get('Answer');
    }
    set Answer(value: string) {
        this.Set('Answer', value);
    }

    /**
    * * Field Name: OtherText
    * * Display Name: Other Text
    * * SQL Data Type: nvarchar(1000)
    * * Description: The free-text answer the buyer gave after choosing the question's "Other" option. NULL for any other answer.
    */
    get OtherText(): string | null {
        return this.Get('OtherText');
    }
    set OtherText(value: string | null) {
        this.Set('OtherText', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }
}


/**
 * MJ_BizApps_Orders: Order Company Policies - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderCompanyPolicy
 * * Base View: vwOrderCompanyPolicies
 * * @description Per-company pricing policy. IS-A __mj.Company: ID is the Company ID, mirroring accounting's AccountingCompanyProfile. A company with no row takes the defaults, so this never needs backfilling.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Company Policies')
export class mjBizAppsOrdersOrderCompanyPolicyEntity extends BaseEntity<mjBizAppsOrdersOrderCompanyPolicyEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Company Policies record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Company Policies record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderCompanyPolicyEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Company Policies entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * RenewalIncreasePercent: Renewal increase percentage must be between 0 and 100, or left blank.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateRenewalIncreasePercentRange(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Renewal increase percentage must be between 0 and 100, or left blank.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRenewalIncreasePercentRange(result: ValidationResult) {
    	if (this.RenewalIncreasePercent != null && (this.RenewalIncreasePercent < 0 || this.RenewalIncreasePercent > 100)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"RenewalIncreasePercent",
    			"Renewal increase percentage must be between 0 and 100.",
    			this.RenewalIncreasePercent,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: AllowPromotionStacking
    * * Display Name: Allow Promotion Stacking
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Company-level flip permitting promotions to combine at all. A promotion must ALSO opt in via its own AllowsStacking.
    */
    get AllowPromotionStacking(): boolean {
        return this.Get('AllowPromotionStacking');
    }
    set AllowPromotionStacking(value: boolean) {
        this.Set('AllowPromotionStacking', value);
    }

    /**
    * * Field Name: StackingMode
    * * Display Name: Stacking Mode
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Sequential
    * * Value List Type: List
    * * Possible Values 
    *   * Additive
    *   * Sequential
    * * Description: Sequential (each promotion applies to the running total: ten percent then ten percent is nineteen) or Additive (percentages sum: twenty). Per company rather than per promotion, because the mode describes how a SET combines and two promotions disagreeing has no coherent answer. Sequential is the default because it discounts less, so a misconfiguration costs nothing.
    */
    get StackingMode(): 'Additive' | 'Sequential' {
        return this.Get('StackingMode');
    }
    set StackingMode(value: 'Additive' | 'Sequential') {
        this.Set('StackingMode', value);
    }

    /**
    * * Field Name: RefuseUnpricedLines
    * * Display Name: Refuse Unpriced Lines
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: When nothing prices a line and no UnitPrice was supplied, refuse it rather than booking zero. A silently-zero price is an invoice for nothing that looks deliberate.
    */
    get RefuseUnpricedLines(): boolean {
        return this.Get('RefuseUnpricedLines');
    }
    set RefuseUnpricedLines(value: boolean) {
        this.Set('RefuseUnpricedLines', value);
    }

    /**
    * * Field Name: DefaultPriceListID
    * * Display Name: Default Price List ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Price Lists (vwPriceLists.ID)
    * * Description: Fallback list for customers with no assignment of their own.
    */
    get DefaultPriceListID(): string | null {
        return this.Get('DefaultPriceListID');
    }
    set DefaultPriceListID(value: string | null) {
        this.Set('DefaultPriceListID', value);
    }

    /**
    * * Field Name: DefaultPaymentTermsTypeID
    * * Display Name: Default Payment Terms
    * * SQL Data Type: uniqueidentifier
    */
    get DefaultPaymentTermsTypeID(): string | null {
        return this.Get('DefaultPaymentTermsTypeID');
    }
    set DefaultPaymentTermsTypeID(value: string | null) {
        this.Set('DefaultPaymentTermsTypeID', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PricingDriverClass
    * * Display Name: Pricing Driver Class
    * * SQL Data Type: nvarchar(255)
    * * Description: ClassFactory key of this company's house BasePriceResolver, or NULL. This is where every plugin registered before this column existed was keyed (Company:<id>), so it is the level that makes those visible to metadata.
    */
    get PricingDriverClass(): string | null {
        return this.Get('PricingDriverClass');
    }
    set PricingDriverClass(value: string | null) {
        this.Set('PricingDriverClass', value);
    }

    /**
    * * Field Name: RenewalIncreasePercent
    * * Display Name: Renewal Increase Percent
    * * SQL Data Type: decimal(7, 4)
    * * Description: Percent added to a subscription's price when it renews, for every product this company sells. The last step of the inheritance walk: a subscription, its product or its product category overrides it. NULL means no increase. The increase applies from the first day of the renewal term, so every invoice in that term carries the same price.
    */
    get RenewalIncreasePercent(): number | null {
        return this.Get('RenewalIncreasePercent');
    }
    set RenewalIncreasePercent(value: number | null) {
        this.Set('RenewalIncreasePercent', value);
    }

    /**
    * * Field Name: DefaultRetainPaymentScheduleOnRenewal
    * * Display Name: Default Retain Payment Schedule On Renewal
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Default value applied to Subscription.RetainPaymentScheduleOnRenewal for new subscriptions created under this company.
    */
    get DefaultRetainPaymentScheduleOnRenewal(): boolean {
        return this.Get('DefaultRetainPaymentScheduleOnRenewal');
    }
    set DefaultRetainPaymentScheduleOnRenewal(value: boolean) {
        this.Set('DefaultRetainPaymentScheduleOnRenewal', value);
    }

    /**
    * * Field Name: DefaultPriceList
    * * Display Name: Default Price List
    * * SQL Data Type: nvarchar(200)
    */
    get DefaultPriceList(): string | null {
        return this.Get('DefaultPriceList');
    }
}


/**
 * MJ_BizApps_Orders: Order Concessions - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderConcession
 * * Base View: vwOrderConcessions
 * * @description A concession granted on an order, valued the same way whatever form it takes: a price reduction, a term extended at no charge, seats or a product added at no charge. Within the requester's SalesAuthority it is Approved on save; outside it, Pending until a holder of the ConcessionLimit rule's role decides it. An order with a Pending concession cannot be confirmed and its documents cannot be sent.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Concessions')
export class mjBizAppsOrdersOrderConcessionEntity extends BaseEntity<mjBizAppsOrdersOrderConcessionEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Concessions record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Concessions record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderConcessionEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Concessions entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * ComputedValue: Computed value must be greater than or equal to zero.
    * * CumulativeShare: Cumulative share must be greater than or equal to zero to ensure positive or zero accumulation.
    * * Table-Level: Credit memo details (amount and number) must either both be blank, or if a credit memo is issued, the amount must be greater than zero, a memo number and new amount must be provided, and the status must be Approved.
    * * Table-Level: If a record's status is neither 'Withdrawn' nor 'Pending', it must include both the user who made the decision and the date/time when the decision was made.
    * * Table-Level: Validates date rules and field restrictions based on the delivery form. When the delivery form is 'Shift' or 'Shorten', prior and new start and end dates are required alongside a subscription term, while restricting quantity and payment terms changes. Shift requires equal movement of start and end dates to a new date, while Shorten requires reducing the date range within original boundaries.
    * * Table-Level: When the delivery form is set to 'Duration', a valid subscription term must be selected and the number of added days must be greater than zero.
    * * Table-Level: When DeliveryForm is 'Timing', TimingFacts must be provided, ComputedValue must be 0, and OrderLineID, SubscriptionTermID, AddedDays, and AddedQuantity must be empty. When DeliveryForm is not 'Timing', TimingFacts must be empty.
    * * Table-Level: Ensures that if a payment schedule or schedule reduction is specified, a new amount must also be provided.
    * * Table-Level: If a new amount is specified, the delivery form must be set to 'Price', and both a subscription term and order line must be associated with the record along with the new amount being greater than zero.
    * * Table-Level: If a refund is requested, a new amount must be specified.
    * * Table-Level: If the delivery form is set to Scope or Price, an order line must be specified.
    * * Table-Level: Payment terms types (prior or new) can only be specified when the delivery form is set to 'Terms'.
    * * Table-Level: If a schedule reduction is specified, it must be greater than zero and the record status must be set to 'Approved'.
    * * Table-Level: When the delivery form is 'Seats', an associated order line must be provided and the added quantity must be greater than zero.
    * * Table-Level: When the delivery form is set to 'Terms', a new payment terms type and added days are required (and new terms must differ from prior terms), while order line, subscription term, and added quantity must be empty.
    * * Table-Level: If an item's status is Withdrawn, it must include both the user who withdrew it and the withdrawal timestamp; for any other status, both withdrawal fields must be empty.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateComputedValueGreaterThanOrEqualToZero(result);
        this.ValidateCumulativeShareNonNegative(result);
        this.ValidateCreditMemoDetails(result);
        this.ValidateDecisionFieldsForStatus(result);
        this.ValidateDeliveryFormAndDates(result);
        this.ValidateDeliveryFormDurationRequirements(result);
        this.ValidateDeliveryFormTimingFields(result);
        this.ValidateNewAmountAndScheduleReductionDetails(result);
        this.ValidateNewAmountRequirements(result);
        this.ValidateNewAmountWhenRefundRequested(result);
        this.ValidateOrderLineIDRequiredForDeliveryForm(result);
        this.ValidatePaymentTermsTypesForDeliveryForm(result);
        this.ValidateScheduleReductionStatus(result);
        this.ValidateSeatsDeliveryFormRequirements(result);
        this.ValidateTermsDeliveryFormFields(result);
        this.ValidateWithdrawalDetailsByStatus(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Computed value must be greater than or equal to zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateComputedValueGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.ComputedValue != null && this.ComputedValue < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ComputedValue",
    			"Computed value must be greater than or equal to 0.",
    			this.ComputedValue,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Cumulative share must be greater than or equal to zero to ensure positive or zero accumulation.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateCumulativeShareNonNegative(result: ValidationResult) {
    	if (this.CumulativeShare != null && this.CumulativeShare < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"CumulativeShare",
    			"Cumulative share must be greater than or equal to 0.",
    			this.CumulativeShare,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Credit memo details (amount and number) must either both be blank, or if a credit memo is issued, the amount must be greater than zero, a memo number and new amount must be provided, and the status must be Approved.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateCreditMemoDetails(result: ValidationResult) {
    	const hasNoCreditMemo = this.CreditMemoAmount == null && this.CreditMemoNumber == null;
    	const hasValidCreditMemo = this.CreditMemoAmount != null && this.CreditMemoAmount > 0 && 
    		this.CreditMemoNumber != null && this.CreditMemoNumber.trim() !== "" && 
    		this.NewAmount != null && this.Status === "Approved";
    
    	if (!hasNoCreditMemo && !hasValidCreditMemo) {
    		result.Errors.push(new ValidationErrorInfo(
    			"CreditMemoAmount",
    			"Credit memo amount and number must both be empty, or if specifying a credit memo, the amount must be greater than zero, credit memo number and new amount must be provided, and status must be Approved.",
    			this.CreditMemoAmount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If a record's status is neither 'Withdrawn' nor 'Pending', it must include both the user who made the decision and the date/time when the decision was made.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDecisionFieldsForStatus(result: ValidationResult) {
    	if (this.Status !== "Withdrawn" && this.Status !== "Pending") {
    		if (this.DecidedByUserID == null || this.DecidedAt == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"Status",
    				"DecidedByUserID and DecidedAt are required when Status is not Withdrawn or Pending.",
    				this.Status,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Validates date rules and field restrictions based on the delivery form. When the delivery form is 'Shift' or 'Shorten', prior and new start and end dates are required alongside a subscription term, while restricting quantity and payment terms changes. Shift requires equal movement of start and end dates to a new date, while Shorten requires reducing the date range within original boundaries.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDeliveryFormAndDates(result: ValidationResult) {
    	const deliveryForm = this.DeliveryForm;
    	const isShift = deliveryForm === "Shift";
    	const isShorten = deliveryForm === "Shorten";
    
    	if (!isShift && !isShorten) {
    		if (this.PriorStartDate != null || this.PriorEndDate != null || this.NewStartDate != null || this.NewEndDate != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"DeliveryForm",
    				"Start and end dates must not be specified when DeliveryForm is not 'Shift' or 'Shorten'.",
    				deliveryForm,
    				ValidationErrorType.Failure
    			));
    		}
    	} else {
    		if (this.SubscriptionTermID == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"SubscriptionTermID",
    				"SubscriptionTermID is required when DeliveryForm is 'Shift' or 'Shorten'.",
    				this.SubscriptionTermID,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.PriorStartDate == null || this.PriorEndDate == null || this.NewStartDate == null || this.NewEndDate == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"DeliveryForm",
    				"Prior and new start and end dates are required when DeliveryForm is 'Shift' or 'Shorten'.",
    				deliveryForm,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.AddedQuantity != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"AddedQuantity",
    				"AddedQuantity must be null when DeliveryForm is 'Shift' or 'Shorten'.",
    				this.AddedQuantity,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.PriorPaymentTermsTypeID != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"PriorPaymentTermsTypeID",
    				"PriorPaymentTermsTypeID must be null when DeliveryForm is 'Shift' or 'Shorten'.",
    				this.PriorPaymentTermsTypeID,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.NewPaymentTermsTypeID != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"NewPaymentTermsTypeID",
    				"NewPaymentTermsTypeID must be null when DeliveryForm is 'Shift' or 'Shorten'.",
    				this.NewPaymentTermsTypeID,
    				ValidationErrorType.Failure
    			));
    		}
    
    		if (this.NewStartDate != null && this.NewEndDate != null && new Date(this.NewEndDate).getTime() < new Date(this.NewStartDate).getTime()) {
    			result.Errors.push(new ValidationErrorInfo(
    				"NewEndDate",
    				"NewEndDate must be greater than or equal to NewStartDate.",
    				this.NewEndDate,
    				ValidationErrorType.Failure
    			));
    		}
    
    		if (this.PriorStartDate != null && this.PriorEndDate != null && this.NewStartDate != null && this.NewEndDate != null) {
    			const pStart = new Date(this.PriorStartDate).getTime();
    			const pEnd = new Date(this.PriorEndDate).getTime();
    			const nStart = new Date(this.NewStartDate).getTime();
    			const nEnd = new Date(this.NewEndDate).getTime();
    			const msPerDay = 1000 * 60 * 60 * 24;
    
    			if (isShift) {
    				const startDays = Math.round((nStart - pStart) / msPerDay);
    				const endDays = Math.round((nEnd - pEnd) / msPerDay);
    				if (startDays !== endDays) {
    					result.Errors.push(new ValidationErrorInfo(
    						"NewStartDate",
    						"For a 'Shift' delivery form, start date and end date must shift by the exact same number of days.",
    						this.NewStartDate,
    						ValidationErrorType.Failure
    					));
    				}
    				if (nStart === pStart) {
    					result.Errors.push(new ValidationErrorInfo(
    						"NewStartDate",
    						"For a 'Shift' delivery form, NewStartDate must differ from PriorStartDate.",
    						this.NewStartDate,
    						ValidationErrorType.Failure
    					));
    				}
    			}
    
    			if (isShorten) {
    				if (nStart < pStart || nEnd > pEnd) {
    					result.Errors.push(new ValidationErrorInfo(
    						"DeliveryForm",
    						"For a 'Shorten' delivery form, the new date range must be within the prior date range.",
    						deliveryForm,
    						ValidationErrorType.Failure
    					));
    				}
    				if (nStart === pStart && nEnd === pEnd) {
    					result.Errors.push(new ValidationErrorInfo(
    						"DeliveryForm",
    						"For a 'Shorten' delivery form, at least one of the start or end dates must change.",
    						deliveryForm,
    						ValidationErrorType.Failure
    					));
    				}
    			}
    		}
    	}
    }

    /**
    * When the delivery form is set to 'Duration', a valid subscription term must be selected and the number of added days must be greater than zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDeliveryFormDurationRequirements(result: ValidationResult) {
    	if (this.DeliveryForm === 'Duration' && (this.SubscriptionTermID == null || this.AddedDays == null || this.AddedDays <= 0)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"DeliveryForm",
    			"When the delivery form is 'Duration', a subscription term must be specified and the added days must be greater than zero.",
    			this.DeliveryForm,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When DeliveryForm is 'Timing', TimingFacts must be provided, ComputedValue must be 0, and OrderLineID, SubscriptionTermID, AddedDays, and AddedQuantity must be empty. When DeliveryForm is not 'Timing', TimingFacts must be empty.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDeliveryFormTimingFields(result: ValidationResult) {
    	if (this.DeliveryForm === 'Timing') {
    		if (this.TimingFacts == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"TimingFacts",
    				"TimingFacts is required when DeliveryForm is 'Timing'.",
    				this.TimingFacts,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.OrderLineID != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"OrderLineID",
    				"OrderLineID must be empty when DeliveryForm is 'Timing'.",
    				this.OrderLineID,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.SubscriptionTermID != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"SubscriptionTermID",
    				"SubscriptionTermID must be empty when DeliveryForm is 'Timing'.",
    				this.SubscriptionTermID,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.AddedDays != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"AddedDays",
    				"AddedDays must be empty when DeliveryForm is 'Timing'.",
    				this.AddedDays,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.AddedQuantity != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"AddedQuantity",
    				"AddedQuantity must be empty when DeliveryForm is 'Timing'.",
    				this.AddedQuantity,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.ComputedValue !== 0) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ComputedValue",
    				"ComputedValue must be 0 when DeliveryForm is 'Timing'.",
    				this.ComputedValue,
    				ValidationErrorType.Failure
    			));
    		}
    	} else {
    		if (this.TimingFacts != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"TimingFacts",
    				"TimingFacts must be empty when DeliveryForm is not 'Timing'.",
    				this.TimingFacts,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Ensures that if a payment schedule or schedule reduction is specified, a new amount must also be provided.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateNewAmountAndScheduleReductionDetails(result: ValidationResult) {
    	if (this.NewAmount == null && (this.AppliesToPaymentScheduleID != null || this.ScheduleReduction != null)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"NewAmount",
    			"A new amount must be provided when specifying a payment schedule or schedule reduction.",
    			this.NewAmount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If a new amount is specified, the delivery form must be set to 'Price', and both a subscription term and order line must be associated with the record along with the new amount being greater than zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateNewAmountRequirements(result: ValidationResult) {
    	if (this.NewAmount != null) {
    		if (this.DeliveryForm !== 'Price' || this.SubscriptionTermID == null || this.OrderLineID == null || this.NewAmount <= 0) {
    			result.Errors.push(new ValidationErrorInfo(
    				"NewAmount",
    				"When a New Amount is specified, the Delivery Form must be 'Price', a Subscription Term and Order Line must be assigned, and the amount must be greater than zero.",
    				this.NewAmount,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * If a refund is requested, a new amount must be specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateNewAmountWhenRefundRequested(result: ValidationResult) {
    	if (this.RefundRequested && this.NewAmount == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"NewAmount",
    			"A new amount must be provided when a refund is requested.",
    			this.NewAmount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If the delivery form is set to Scope or Price, an order line must be specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateOrderLineIDRequiredForDeliveryForm(result: ValidationResult) {
    	if ((this.DeliveryForm === 'Scope' || this.DeliveryForm === 'Price') && this.OrderLineID == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"OrderLineID",
    			"An Order Line is required when Delivery Form is set to Scope or Price.",
    			this.OrderLineID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Payment terms types (prior or new) can only be specified when the delivery form is set to 'Terms'.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePaymentTermsTypesForDeliveryForm(result: ValidationResult) {
    	if (this.DeliveryForm !== 'Terms') {
    		if (this.PriorPaymentTermsTypeID != null || this.NewPaymentTermsTypeID != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"DeliveryForm",
    				"Prior and new payment terms types can only be provided when DeliveryForm is 'Terms'.",
    				this.DeliveryForm,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * If a schedule reduction is specified, it must be greater than zero and the record status must be set to 'Approved'.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateScheduleReductionStatus(result: ValidationResult) {
    	if (this.ScheduleReduction != null && (this.ScheduleReduction <= 0 || this.Status !== 'Approved')) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ScheduleReduction",
    			"Schedule reduction must be greater than 0 and can only be applied when the status is Approved.",
    			this.ScheduleReduction,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When the delivery form is 'Seats', an associated order line must be provided and the added quantity must be greater than zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateSeatsDeliveryFormRequirements(result: ValidationResult) {
    	if (this.DeliveryForm === 'Seats') {
    		if (this.OrderLineID == null || this.AddedQuantity == null || this.AddedQuantity <= 0) {
    			result.Errors.push(new ValidationErrorInfo(
    				"DeliveryForm",
    				"When DeliveryForm is set to 'Seats', an Order Line must be specified and Added Quantity must be greater than 0.",
    				this.DeliveryForm,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * When the delivery form is set to 'Terms', a new payment terms type and added days are required (and new terms must differ from prior terms), while order line, subscription term, and added quantity must be empty.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateTermsDeliveryFormFields(result: ValidationResult) {
    	if (this.DeliveryForm === 'Terms') {
    		if (
    			this.NewPaymentTermsTypeID == null ||
    			(this.PriorPaymentTermsTypeID != null && UUIDsEqual(this.PriorPaymentTermsTypeID, this.NewPaymentTermsTypeID)) ||
    			this.AddedDays == null ||
    			this.OrderLineID != null ||
    			this.SubscriptionTermID != null ||
    			this.AddedQuantity != null
    		) {
    			result.Errors.push(new ValidationErrorInfo(
    				"DeliveryForm",
    				"When DeliveryForm is 'Terms', a new payment terms type and added days are required (with new terms differing from prior terms), while order line, subscription term, and added quantity must be empty.",
    				this.DeliveryForm,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * If an item's status is Withdrawn, it must include both the user who withdrew it and the withdrawal timestamp; for any other status, both withdrawal fields must be empty.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateWithdrawalDetailsByStatus(result: ValidationResult) {
    	if (this.Status === "Withdrawn") {
    		if (this.WithdrawnByUserID == null || this.WithdrawnAt == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"WithdrawnByUserID",
    				"When Status is 'Withdrawn', both the user who withdrew it and the withdrawal timestamp must be provided.",
    				this.WithdrawnByUserID,
    				ValidationErrorType.Failure
    			));
    		}
    	} else {
    		if (this.WithdrawnByUserID != null || this.WithdrawnAt != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"WithdrawnByUserID",
    				"Withdrawal details can only be specified when Status is 'Withdrawn'.",
    				this.WithdrawnByUserID,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * Description: The order the concession is granted on. For a term extension, the order whose line bought the term.
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: The line a Price, Scope or Seats concession applies to.
    */
    get OrderLineID(): string | null {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string | null) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: SubscriptionTermID
    * * Display Name: Subscription Term ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Terms (vwSubscriptionTerms.ID)
    * * Description: The subscription term a Duration concession extends.
    */
    get SubscriptionTermID(): string | null {
        return this.Get('SubscriptionTermID');
    }
    set SubscriptionTermID(value: string | null) {
        this.Set('SubscriptionTermID', value);
    }

    /**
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
    * * Description: How the value was given: Price (a lower price than the price engine's, or a booked term's amount lowered when NewAmount is set), Duration (a term extended at no charge), Scope (a product added at no charge), Seats (quantity added at no charge), Terms (a confirmed order's payment terms changed), Shift (a booked term's start and end moved by the same number of days), Shorten (a booked term started later or ended earlier), Timing (a new sale's payment timing departs from due on receipt at confirm: a delayed service start, an instalment due after the service starts, or payment terms other than due on receipt).
    */
    get DeliveryForm(): 'Duration' | 'Price' | 'Scope' | 'Seats' | 'Shift' | 'Shorten' | 'Terms' | 'Timing' {
        return this.Get('DeliveryForm');
    }
    set DeliveryForm(value: 'Duration' | 'Price' | 'Scope' | 'Seats' | 'Shift' | 'Shorten' | 'Terms' | 'Timing') {
        this.Set('DeliveryForm', value);
    }

    /**
    * * Field Name: ReasonCategory
    * * Display Name: Reason Category
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Dispute
    *   * Other
    *   * Referral
    *   * Retention
    * * Description: Why it was granted: Retention, Referral, Dispute (a reduction agreed on a disputed charge) or Other. Each has different economics and is reported separately.
    */
    get ReasonCategory(): 'Dispute' | 'Other' | 'Referral' | 'Retention' {
        return this.Get('ReasonCategory');
    }
    set ReasonCategory(value: 'Dispute' | 'Other' | 'Referral' | 'Retention') {
        this.Set('ReasonCategory', value);
    }

    /**
    * * Field Name: Reason
    * * Display Name: Reason
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The requester's explanation of the concession.
    */
    get Reason(): string {
        return this.Get('Reason');
    }
    set Reason(value: string) {
        this.Set('Reason', value);
    }

    /**
    * * Field Name: AddedDays
    * * Display Name: Added Days
    * * SQL Data Type: int
    * * Description: Days added to the term at no charge. Required for Duration.
    */
    get AddedDays(): number | null {
        return this.Get('AddedDays');
    }
    set AddedDays(value: number | null) {
        this.Set('AddedDays', value);
    }

    /**
    * * Field Name: AddedQuantity
    * * Display Name: Added Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Quantity added to the line at no charge. Required for Seats.
    */
    get AddedQuantity(): number | null {
        return this.Get('AddedQuantity');
    }
    set AddedQuantity(value: number | null) {
        this.Set('AddedQuantity', value);
    }

    /**
    * * Field Name: ComputedValue
    * * Display Name: Computed Value
    * * SQL Data Type: decimal(18, 2)
    * * Description: What the concession is worth, in currency, at the arrangement's own rate. Computed on save from the line or term; never authored.
    */
    get ComputedValue(): number {
        return this.Get('ComputedValue');
    }
    set ComputedValue(value: number) {
        this.Set('ComputedValue', value);
    }

    /**
    * * Field Name: OrderNetTotal
    * * Display Name: Order Net Total
    * * SQL Data Type: decimal(18, 2)
    * * Description: The order's net total when the concession was recorded, measured again when it is decided: its lines after discounts, before tax and charges, with reversal lines left out. Computed on save; never authored.
    */
    get OrderNetTotal(): number | null {
        return this.Get('OrderNetTotal');
    }
    set OrderNetTotal(value: number | null) {
        this.Set('OrderNetTotal', value);
    }

    /**
    * * Field Name: CumulativeShare
    * * Display Name: Cumulative Share
    * * SQL Data Type: decimal(9, 4)
    * * Description: Every concession on the order that is not Rejected, this one included, as a fraction of OrderNetTotal: measured when it was recorded and again when it is decided. This is what SalesAuthority.MaxConcessionPctOfContract is checked against, and on a decided concession it is the share its approver decided at. NULL when OrderNetTotal is zero. Computed on save; never authored.
    */
    get CumulativeShare(): number | null {
        return this.Get('CumulativeShare');
    }
    set CumulativeShare(value: number | null) {
        this.Set('CumulativeShare', value);
    }

    /**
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
    * * Description: Pending | Approved | Rejected | Withdrawn. Set to Approved on save when the requester's SalesAuthority covers the concession; otherwise decided by a holder of the ConcessionLimit rule's role. Withdrawn: taken back by its requester (or a user who may update concessions) while Pending, or while Approved on an order not yet confirmed and not tied to a booked term; it stays on the order as a record and counts toward nothing.
    */
    get Status(): 'Approved' | 'Pending' | 'Rejected' | 'Withdrawn' {
        return this.Get('Status');
    }
    set Status(value: 'Approved' | 'Pending' | 'Rejected' | 'Withdrawn') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: RequestedByUserID
    * * Display Name: Requested By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: The user who recorded the concession. Their SalesAuthority is what it is checked against.
    */
    get RequestedByUserID(): string {
        return this.Get('RequestedByUserID');
    }
    set RequestedByUserID(value: string) {
        this.Set('RequestedByUserID', value);
    }

    /**
    * * Field Name: AuthorizedBySalesAuthorityID
    * * Display Name: Authorized By Sales Authority ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Sales Authorities (vwSalesAuthorities.ID)
    * * Description: The SalesAuthority that covered the concession when it was approved without escalation. Stamped so a later change to the limit does not change how past concessions read.
    */
    get AuthorizedBySalesAuthorityID(): string | null {
        return this.Get('AuthorizedBySalesAuthorityID');
    }
    set AuthorizedBySalesAuthorityID(value: string | null) {
        this.Set('AuthorizedBySalesAuthorityID', value);
    }

    /**
    * * Field Name: SalesRuleID
    * * Display Name: Sales Rule ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Sales Rules (vwSalesRules.ID)
    * * Description: The ConcessionLimit rule whose role must decide this concession. Set when it exceeded the requester's authority.
    */
    get SalesRuleID(): string | null {
        return this.Get('SalesRuleID');
    }
    set SalesRuleID(value: string | null) {
        this.Set('SalesRuleID', value);
    }

    /**
    * * Field Name: DecidedByUserID
    * * Display Name: Decided By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: Who approved or rejected it. For a concession within the requester's authority, the requester.
    */
    get DecidedByUserID(): string | null {
        return this.Get('DecidedByUserID');
    }
    set DecidedByUserID(value: string | null) {
        this.Set('DecidedByUserID', value);
    }

    /**
    * * Field Name: DecidedAt
    * * Display Name: Decided At
    * * SQL Data Type: datetimeoffset
    * * Description: When it was approved or rejected.
    */
    get DecidedAt(): Date | null {
        return this.Get('DecidedAt');
    }
    set DecidedAt(value: Date | null) {
        this.Set('DecidedAt', value);
    }

    /**
    * * Field Name: DecisionNotes
    * * Display Name: Decision Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The approver's note on the decision.
    */
    get DecisionNotes(): string | null {
        return this.Get('DecisionNotes');
    }
    set DecisionNotes(value: string | null) {
        this.Set('DecisionNotes', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PriorPaymentTermsTypeID
    * * Display Name: Prior Payment Terms Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)
    * * Description: For a Terms concession, the order's payment terms before the change. NULL when the order had none and was due on receipt.
    */
    get PriorPaymentTermsTypeID(): string | null {
        return this.Get('PriorPaymentTermsTypeID');
    }
    set PriorPaymentTermsTypeID(value: string | null) {
        this.Set('PriorPaymentTermsTypeID', value);
    }

    /**
    * * Field Name: NewPaymentTermsTypeID
    * * Display Name: New Payment Terms Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)
    * * Description: For a Terms concession, the payment terms the order moves to when it is approved.
    */
    get NewPaymentTermsTypeID(): string | null {
        return this.Get('NewPaymentTermsTypeID');
    }
    set NewPaymentTermsTypeID(value: string | null) {
        this.Set('NewPaymentTermsTypeID', value);
    }

    /**
    * * Field Name: SignedAmendmentReference
    * * Display Name: Signed Amendment Reference
    * * SQL Data Type: nvarchar(500)
    * * Description: Where the signed contract amendment for this concession is kept: a document number or a link. Set once the customer has signed; may be set or corrected after the concession is decided. NULL while no signed amendment is on file.
    */
    get SignedAmendmentReference(): string | null {
        return this.Get('SignedAmendmentReference');
    }
    set SignedAmendmentReference(value: string | null) {
        this.Set('SignedAmendmentReference', value);
    }

    /**
    * * Field Name: ReferralProgramID
    * * Display Name: Referral Program ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Referral Programs (vwReferralPrograms.ID)
    * * Description: For a Duration concession granted under a referral program, the program. Set by the requester when recording it; the program approves the concession when it is in program (see ReferralProgram.DaysPerReferral).
    */
    get ReferralProgramID(): string | null {
        return this.Get('ReferralProgramID');
    }
    set ReferralProgramID(value: string | null) {
        this.Set('ReferralProgramID', value);
    }

    /**
    * * Field Name: PriorStartDate
    * * Display Name: Prior Start Date
    * * SQL Data Type: date
    * * Description: For a Shift or Shorten concession, the term's start date before the change.
    */
    get PriorStartDate(): Date | null {
        return this.Get('PriorStartDate');
    }
    set PriorStartDate(value: Date | null) {
        this.Set('PriorStartDate', value);
    }

    /**
    * * Field Name: PriorEndDate
    * * Display Name: Prior End Date
    * * SQL Data Type: date
    * * Description: For a Shift or Shorten concession, the term's end date before the change.
    */
    get PriorEndDate(): Date | null {
        return this.Get('PriorEndDate');
    }
    set PriorEndDate(value: Date | null) {
        this.Set('PriorEndDate', value);
    }

    /**
    * * Field Name: NewStartDate
    * * Display Name: New Start Date
    * * SQL Data Type: date
    * * Description: For a Shift or Shorten concession, the term's start date once it is approved and applied.
    */
    get NewStartDate(): Date | null {
        return this.Get('NewStartDate');
    }
    set NewStartDate(value: Date | null) {
        this.Set('NewStartDate', value);
    }

    /**
    * * Field Name: NewEndDate
    * * Display Name: New End Date
    * * SQL Data Type: date
    * * Description: For a Shift or Shorten concession, the term's end date once it is approved and applied.
    */
    get NewEndDate(): Date | null {
        return this.Get('NewEndDate');
    }
    set NewEndDate(value: Date | null) {
        this.Set('NewEndDate', value);
    }

    /**
    * * Field Name: NewAmount
    * * Display Name: New Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: For an amount change, the term's new amount: net of discount, before tax, and lower than its amount when recorded. NULL for every other concession.
    */
    get NewAmount(): number | null {
        return this.Get('NewAmount');
    }
    set NewAmount(value: number | null) {
        this.Set('NewAmount', value);
    }

    /**
    * * Field Name: AppliesToPaymentScheduleID
    * * Display Name: Applies To Payment Schedule
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
    * * Description: For an amount change about one invoice, the invoiced instalment it is about. NULL spreads the reduction over the instalments not yet invoiced.
    */
    get AppliesToPaymentScheduleID(): string | null {
        return this.Get('AppliesToPaymentScheduleID');
    }
    set AppliesToPaymentScheduleID(value: string | null) {
        this.Set('AppliesToPaymentScheduleID', value);
    }

    /**
    * * Field Name: ScheduleReduction
    * * Display Name: Schedule Reduction
    * * SQL Data Type: decimal(18, 2)
    * * Description: For an approved amount change, the reduction and its tax taken off the order's instalments not yet invoiced. The order's balance and its schedule check subtract it from the booked lines. Set by the server when the change is applied.
    */
    get ScheduleReduction(): number | null {
        return this.Get('ScheduleReduction');
    }
    set ScheduleReduction(value: number | null) {
        this.Set('ScheduleReduction', value);
    }

    /**
    * * Field Name: CreditMemoAmount
    * * Display Name: Credit Memo Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: For an approved amount change, the reduction and its tax credited on a credit memo: the part the instalments not yet invoiced could not absorb. The order's balance subtracts it. Set by the server when the change is approved.
    */
    get CreditMemoAmount(): number | null {
        return this.Get('CreditMemoAmount');
    }
    set CreditMemoAmount(value: number | null) {
        this.Set('CreditMemoAmount', value);
    }

    /**
    * * Field Name: CreditMemoNumber
    * * Display Name: Credit Memo Number
    * * SQL Data Type: nvarchar(50)
    * * Description: The credit memo's document number: the order number, then CM and the memo's sequence on that order. Set with CreditMemoAmount and never reused.
    */
    get CreditMemoNumber(): string | null {
        return this.Get('CreditMemoNumber');
    }
    set CreditMemoNumber(value: string | null) {
        this.Set('CreditMemoNumber', value);
    }

    /**
    * * Field Name: RefundRequested
    * * Display Name: Refund Requested
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: For an amount change about a paid invoice: the customer asked for the credit back rather than off the next instalment. The approval records the credit; finance refunds it from the order's payments.
    */
    get RefundRequested(): boolean {
        return this.Get('RefundRequested');
    }
    set RefundRequested(value: boolean) {
        this.Set('RefundRequested', value);
    }

    /**
    * * Field Name: WithdrawnByUserID
    * * Display Name: Withdrawn By User
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: The user who withdrew the concession. Set only when Status is Withdrawn.
    */
    get WithdrawnByUserID(): string | null {
        return this.Get('WithdrawnByUserID');
    }
    set WithdrawnByUserID(value: string | null) {
        this.Set('WithdrawnByUserID', value);
    }

    /**
    * * Field Name: WithdrawnAt
    * * Display Name: Withdrawn At
    * * SQL Data Type: datetimeoffset
    * * Description: When the concession was withdrawn. Set only when Status is Withdrawn.
    */
    get WithdrawnAt(): Date | null {
        return this.Get('WithdrawnAt');
    }
    set WithdrawnAt(value: Date | null) {
        this.Set('WithdrawnAt', value);
    }

    /**
    * * Field Name: TimingFacts
    * * Display Name: Timing Facts
    * * SQL Data Type: nvarchar(2000)
    * * Description: For a Timing concession, the order's payment timing when the concession was recorded: the service start of each line that is not a renewal, the payment terms, and each live instalment's due date and amount. An approved Timing concession covers the order at confirm only while the order still has exactly these facts. NULL on every other form.
    */
    get TimingFacts(): string | null {
        return this.Get('TimingFacts');
    }
    set TimingFacts(value: string | null) {
        this.Set('TimingFacts', value);
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: RequestedByUser
    * * Display Name: Requested By User
    * * SQL Data Type: nvarchar(100)
    */
    get RequestedByUser(): string | null {
        return this.Get('RequestedByUser');
    }

    /**
    * * Field Name: SalesRule
    * * Display Name: Sales Rule
    * * SQL Data Type: nvarchar(200)
    */
    get SalesRule(): string | null {
        return this.Get('SalesRule');
    }

    /**
    * * Field Name: DecidedByUser
    * * Display Name: Decided By User
    * * SQL Data Type: nvarchar(100)
    */
    get DecidedByUser(): string | null {
        return this.Get('DecidedByUser');
    }

    /**
    * * Field Name: PriorPaymentTermsType
    * * Display Name: Prior Payment Terms Type
    * * SQL Data Type: nvarchar(200)
    */
    get PriorPaymentTermsType(): string | null {
        return this.Get('PriorPaymentTermsType');
    }

    /**
    * * Field Name: NewPaymentTermsType
    * * Display Name: New Payment Terms Type
    * * SQL Data Type: nvarchar(200)
    */
    get NewPaymentTermsType(): string | null {
        return this.Get('NewPaymentTermsType');
    }

    /**
    * * Field Name: ReferralProgram
    * * Display Name: Referral Program
    * * SQL Data Type: nvarchar(200)
    */
    get ReferralProgram(): string | null {
        return this.Get('ReferralProgram');
    }

    /**
    * * Field Name: AppliesToPaymentSchedule
    * * Display Name: Applies To Payment Schedule
    * * SQL Data Type: nvarchar(40)
    */
    get AppliesToPaymentSchedule(): string | null {
        return this.Get('AppliesToPaymentSchedule');
    }

    /**
    * * Field Name: WithdrawnByUser
    * * Display Name: Withdrawn By User Name
    * * SQL Data Type: nvarchar(100)
    */
    get WithdrawnByUser(): string | null {
        return this.Get('WithdrawnByUser');
    }
}


/**
 * MJ_BizApps_Orders: Order Header Payment Schedules - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderHeaderPaymentSchedule
 * * Base View: vwOrderHeaderPaymentSchedules
 * * @description One instalment of an order's billing schedule (D85). Editable while Scheduled provided the per-company sum still ties to the order; immutable once Invoiced (D88). An order with no rows is billed as one implicit instalment on its DueDate.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Header Payment Schedules')
export class mjBizAppsOrdersOrderHeaderPaymentScheduleEntity extends BaseEntity<mjBizAppsOrdersOrderHeaderPaymentScheduleEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Header Payment Schedules record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Header Payment Schedules record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderHeaderPaymentScheduleEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Header Payment Schedules entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Amount: Amount must be greater than zero to ensure valid financial calculations and prevent zero or negative installment amounts.
    * * Table-Level: The credited amount must be at least 0 and cannot exceed the total amount
    * * Table-Level: Invoices that are not in Canceled or Scheduled status must have both a Document Number and an Invoiced At timestamp to maintain complete invoicing records.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAmountGreaterThanZero(result);
        this.ValidateAmountCreditedRange(result);
        this.ValidateInvoicingDetailsByStatus(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Amount must be greater than zero to ensure valid financial calculations and prevent zero or negative installment amounts.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAmountGreaterThanZero(result: ValidationResult) {
    	if (this.Amount != null && this.Amount <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Amount",
    			"Amount must be greater than zero.",
    			this.Amount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The credited amount must be at least 0 and cannot exceed the total amount
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAmountCreditedRange(result: ValidationResult) {
    	if (this.AmountCredited < 0 || this.AmountCredited > this.Amount) {
    		result.Errors.push(new ValidationErrorInfo(
    			"AmountCredited",
    			"Amount credited must be between 0 and the total amount.",
    			this.AmountCredited,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Invoices that are not in Canceled or Scheduled status must have both a Document Number and an Invoiced At timestamp to maintain complete invoicing records.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateInvoicingDetailsByStatus(result: ValidationResult) {
    	if (this.Status !== 'Canceled' && this.Status !== 'Scheduled') {
    		if (this.DocumentNumber == null || this.InvoicedAt == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"DocumentNumber",
    				"Document Number and Invoiced At date are required when status is not Canceled or Scheduled.",
    				this.DocumentNumber,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: The selling company this instalment bills for. Stamped server-side from the order's lines (D86), never authored; a multi-company order carries one schedule per company.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: InstallmentNumber
    * * Display Name: Installment Number
    * * SQL Data Type: int
    * * Description: 1-based position within the order and company. Unique per (order, company). Part of the frozen document number, so it must not be renumbered after invoicing.
    */
    get InstallmentNumber(): number {
        return this.Get('InstallmentNumber');
    }
    set InstallmentNumber(value: number) {
        this.Set('InstallmentNumber', value);
    }

    /**
    * * Field Name: DueDate
    * * Display Name: Due Date
    * * SQL Data Type: date
    * * Description: When this instalment is due. Re-datable while Scheduled; frozen once Invoiced. The earliest unpaid row's DueDate is the order's NextDueDate, which ageing reads.
    */
    get DueDate(): Date {
        return this.Get('DueDate');
    }
    set DueDate(value: Date) {
        this.Set('DueDate', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: The instalment amount. Per (order, company) the non-Canceled rows must sum to that company's LineTotalGross once the order is Confirmed; enforced at confirm and again at invoicing.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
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
    * * Description: Scheduled | Invoiced | Paid | Canceled | WrittenOff. Scheduled -> Invoiced is Orders.IssueInstalmentInvoice; Invoiced <-> Paid follows the rollup; WrittenOff and Canceled are explicit and never overwritten.
    */
    get Status(): 'Canceled' | 'Invoiced' | 'Paid' | 'Scheduled' | 'WrittenOff' {
        return this.Get('Status');
    }
    set Status(value: 'Canceled' | 'Invoiced' | 'Paid' | 'Scheduled' | 'WrittenOff') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: DocumentNumber
    * * Display Name: Document Number
    * * SQL Data Type: nvarchar(40)
    * * Description: The invoice number the customer holds, frozen by Orders.IssueInstalmentInvoice and never recomputed (D87). NULL while Scheduled. Format: ORD-1234-2, or ORD-1234-B2 on a company-split order.
    */
    get DocumentNumber(): string | null {
        return this.Get('DocumentNumber');
    }
    set DocumentNumber(value: string | null) {
        this.Set('DocumentNumber', value);
    }

    /**
    * * Field Name: InvoicedAt
    * * Display Name: Invoiced At
    * * SQL Data Type: datetimeoffset
    * * Description: When the instalment was invoiced. NULL while Scheduled. Set once, never cleared.
    */
    get InvoicedAt(): Date | null {
        return this.Get('InvoicedAt');
    }
    set InvoicedAt(value: Date | null) {
        this.Set('InvoicedAt', value);
    }

    /**
    * * Field Name: InvoicedByUserID
    * * Display Name: Invoiced By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: Who issued the instalment invoice.
    */
    get InvoicedByUserID(): string | null {
        return this.Get('InvoicedByUserID');
    }
    set InvoicedByUserID(value: string | null) {
        this.Set('InvoicedByUserID', value);
    }

    /**
    * * Field Name: JournalEntryID
    * * Display Name: Journal Entry ID
    * * SQL Data Type: uniqueidentifier
    * * Description: The AR reclass journal entry (Unbilled Receivable -> Accounts Receivable) booked when the instalment was invoiced. Soft reference into accounting. NULL until the reclass entry ships (AIDP-25).
    */
    get JournalEntryID(): string | null {
        return this.Get('JournalEntryID');
    }
    set JournalEntryID(value: string | null) {
        this.Set('JournalEntryID', value);
    }

    /**
    * * Field Name: ExternalSystem
    * * Display Name: External System
    * * SQL Data Type: nvarchar(40)
    * * Description: The outbound system that holds the invoice (e.g. BillCom). Written by the delivery integration, not by Orders.
    */
    get ExternalSystem(): string | null {
        return this.Get('ExternalSystem');
    }
    set ExternalSystem(value: string | null) {
        this.Set('ExternalSystem', value);
    }

    /**
    * * Field Name: ExternalInvoiceRef
    * * Display Name: External Invoice Ref
    * * SQL Data Type: nvarchar(100)
    * * Description: The external system's own invoice id, so "what is this invoice's Bill.com id" is answerable from the database.
    */
    get ExternalInvoiceRef(): string | null {
        return this.Get('ExternalInvoiceRef');
    }
    set ExternalInvoiceRef(value: string | null) {
        this.Set('ExternalInvoiceRef', value);
    }

    /**
    * * Field Name: SentAt
    * * Display Name: Sent At
    * * SQL Data Type: datetimeoffset
    * * Description: When the invoice was delivered to the customer. NULL means unsent — the audit fact behind reversing an unsent invoice.
    */
    get SentAt(): Date | null {
        return this.Get('SentAt');
    }
    set SentAt(value: Date | null) {
        this.Set('SentAt', value);
    }

    /**
    * * Field Name: AmountPaid
    * * Display Name: Amount Paid
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: Trigger-maintained: payments named to this row plus the oldest-due-first share of payments applied to the order as a whole. Never authored.
    */
    get AmountPaid(): number {
        return this.Get('AmountPaid');
    }
    set AmountPaid(value: number) {
        this.Set('AmountPaid', value);
    }

    /**
    * * Field Name: Balance
    * * Display Name: Balance
    * * SQL Data Type: decimal(18, 2)
    * * Description: Trigger-maintained: Amount - AmountCredited - AmountPaid, computed in the same statement as AmountPaid. Never authored.
    */
    get Balance(): number | null {
        return this.Get('Balance');
    }
    set Balance(value: number | null) {
        this.Set('Balance', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(500)
    * * Description: What this instalment is for (e.g. "Year 2 of 3"), shown on the order and the billing worklist. An internal note: the invoice does not print it. InvoiceText is what the invoice prints.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Free text. Editable at any status.
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: AmountCredited
    * * Display Name: Amount Credited
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: What credit memos have credited on this instalment's invoice. Balance is Amount less AmountCredited less AmountPaid.
    */
    get AmountCredited(): number {
        return this.Get('AmountCredited');
    }
    set AmountCredited(value: number) {
        this.Set('AmountCredited', value);
    }

    /**
    * * Field Name: InvoiceText
    * * Display Name: Invoice Text
    * * SQL Data Type: nvarchar(500)
    * * Description: What the invoice for this instalment prints in place of the standard "Installment 2 of 4" wording, exactly as written: the label in the totals of our document and the whole text of the line sent to the external invoicing rail when unallocated, or the invoice-level memo when itemized by line allocations. Empty means the standard wording. Not used when the order has a single instalment, which is invoiced line by line. Cannot change once the instalment is invoiced.
    */
    get InvoiceText(): string | null {
        return this.Get('InvoiceText');
    }
    set InvoiceText(value: string | null) {
        this.Set('InvoiceText', value);
    }

    /**
    * * Field Name: ExpectedPaymentDate
    * * Display Name: Expected Payment Date
    * * SQL Data Type: date
    * * Description: Expected cash receipt date recorded for this installment from a customer remittance notice or scheduled payment. Used by cash forecasting without altering DueDate. Cleared automatically when the installment balance reaches zero.
    */
    get ExpectedPaymentDate(): Date | null {
        return this.Get('ExpectedPaymentDate');
    }
    set ExpectedPaymentDate(value: Date | null) {
        this.Set('ExpectedPaymentDate', value);
    }

    /**
    * * Field Name: ExpectedPaymentSource
    * * Display Name: Expected Payment Source
    * * SQL Data Type: nvarchar(30)
    * * Value List Type: List
    * * Possible Values 
    *   * Other
    *   * Remittance
    *   * ScheduledPayment
    * * Description: Source of ExpectedPaymentDate for this installment: Remittance, ScheduledPayment, or Other.
    */
    get ExpectedPaymentSource(): 'Other' | 'Remittance' | 'ScheduledPayment' | null {
        return this.Get('ExpectedPaymentSource');
    }
    set ExpectedPaymentSource(value: 'Other' | 'Remittance' | 'ScheduledPayment' | null) {
        this.Set('ExpectedPaymentSource', value);
    }

    /**
    * * Field Name: ExpectedPaymentNote
    * * Display Name: Expected Payment Note
    * * SQL Data Type: nvarchar(500)
    * * Description: Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.
    */
    get ExpectedPaymentNote(): string | null {
        return this.Get('ExpectedPaymentNote');
    }
    set ExpectedPaymentNote(value: string | null) {
        this.Set('ExpectedPaymentNote', value);
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: InvoicedByUser
    * * Display Name: Invoiced By User
    * * SQL Data Type: nvarchar(100)
    */
    get InvoicedByUser(): string | null {
        return this.Get('InvoicedByUser');
    }
}


/**
 * MJ_BizApps_Orders: Order Headers - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderHeader
 * * Base View: vwOrderHeaders
 * * @description An order header — the customer's commitment AND the receivable (D2). On the FIRST transition to Confirmed, one balanced journal entry per line is booked into BizApps Accounting (D10). CompanyID is the originating/owning company — a document/visibility anchor, never GL resolution. No currency columns (FX deferred, D24).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Headers')
export class mjBizAppsOrdersOrderHeaderEntity extends BaseEntity<mjBizAppsOrdersOrderHeaderEntityType> {

  /**
  * Related records: MJ_BizApps_Orders: Order Lines
  *
  * Loads, validates and persists as one unit with this MJ_BizApps_Orders: Order Headers record — see
  * guides/TRANSACTIONS_AND_BATCHING_GUIDE.md. Declared by the RelatedRecordCollection metadata on
  * the 'MJ_BizApps_Orders: Order Headers → MJ_BizApps_Orders: Order Lines' relationship; edit that row, not this file.
  *
  */
  public readonly Lines = this.DeclareRelatedRecords<mjBizAppsOrdersOrderLineEntity>({
      Name: 'Lines',
        RelatedEntity: 'MJ_BizApps_Orders: Order Lines',
        RelatedEntityJoinField: 'OrderHeaderID',
        OrderBy: 'LineNumber ASC',
        Load: 'explicit',
        OnRemove: 'delete',
        Source: 'database',
        Sequence: { Field: 'LineNumber', From: 1 },
  });


  /**
  * Related records: MJ_BizApps_Orders: Order Adjustments
  *
  * Loads, validates and persists as one unit with this MJ_BizApps_Orders: Order Headers record — see
  * guides/TRANSACTIONS_AND_BATCHING_GUIDE.md. Declared by the RelatedRecordCollection metadata on
  * the 'MJ_BizApps_Orders: Order Headers → MJ_BizApps_Orders: Order Adjustments' relationship; edit that row, not this file.
  *
  */
  public readonly Adjustments = this.DeclareRelatedRecords<mjBizAppsOrdersOrderAdjustmentEntity>({
      Name: 'Adjustments',
        RelatedEntity: 'MJ_BizApps_Orders: Order Adjustments',
        RelatedEntityJoinField: 'OrderHeaderID',
        OrderBy: 'Sequence ASC',
        Load: 'explicit',
        OnRemove: 'delete',
        Source: 'database',
        Sequence: { Field: 'Sequence', From: 1 },
  });


  /**
  * Related records: MJ_BizApps_Orders: Order Charges
  *
  * Loads, validates and persists as one unit with this MJ_BizApps_Orders: Order Headers record — see
  * guides/TRANSACTIONS_AND_BATCHING_GUIDE.md. Declared by the RelatedRecordCollection metadata on
  * the 'MJ_BizApps_Orders: Order Headers → MJ_BizApps_Orders: Order Charges' relationship; edit that row, not this file.
  *
  */
  public readonly Charges = this.DeclareRelatedRecords<mjBizAppsOrdersOrderChargeEntity>({
      Name: 'Charges',
        RelatedEntity: 'MJ_BizApps_Orders: Order Charges',
        RelatedEntityJoinField: 'OrderHeaderID',
        OrderBy: 'Sequence ASC',
        Load: 'explicit',
        OnRemove: 'delete',
        Source: 'database',
        Sequence: { Field: 'Sequence', From: 1 },
  });


  /**
  * Related records: MJ_BizApps_Orders: Order Checkout Answers
  *
  * Loads, validates and persists as one unit with this MJ_BizApps_Orders: Order Headers record — see
  * guides/TRANSACTIONS_AND_BATCHING_GUIDE.md. Declared by the RelatedRecordCollection metadata on
  * the 'MJ_BizApps_Orders: Order Headers → MJ_BizApps_Orders: Order Checkout Answers' relationship; edit that row, not this file.
  *
  */
  public readonly CheckoutAnswers = this.DeclareRelatedRecords<mjBizAppsOrdersOrderCheckoutAnswerEntity>({
      Name: 'CheckoutAnswers',
        RelatedEntity: 'MJ_BizApps_Orders: Order Checkout Answers',
        RelatedEntityJoinField: 'OrderHeaderID',
        OrderBy: 'QuestionKey ASC',
        Load: 'explicit',
        OnRemove: 'delete',
        Source: 'database',
  });


  /**
  * Embedded record: MJ_BizApps_Common: Addresses
  *
  * 1:1 peer joined by this record's BillToAddressID. Loaded and saved with this
  * MJ_BizApps_Orders: Order Headers record — see packages/MJCore/docs/embedded-records.md.
  * Declared by EntityField.EmbeddedRecord on 'MJ_BizApps_Orders: Order Headers.BillToAddressID'; edit that row, not this file.
  * Null until BillToAddressID_EnsureObject() or Load() finds a value.
  */
  private readonly __emb_BillToAddressID = this.DeclareEmbeddedRecord<mjBizAppsCommonAddressEntity>({
      ForeignKeyField: 'BillToAddressID',
        RelatedEntity: 'MJ_BizApps_Common: Addresses',
        OnClear: 'orphan',
        LoadNested: 'inherit',
  });
  public get BillToAddressID_Object(): mjBizAppsCommonAddressEntity | null {
      return this.__emb_BillToAddressID.Value;
  }
  public BillToAddressID_EnsureObject(): mjBizAppsCommonAddressEntity {
      return this.__emb_BillToAddressID.Ensure();
  }


  /**
  * Embedded record: MJ_BizApps_Common: Addresses
  *
  * 1:1 peer joined by this record's ShipToAddressID. Loaded and saved with this
  * MJ_BizApps_Orders: Order Headers record — see packages/MJCore/docs/embedded-records.md.
  * Declared by EntityField.EmbeddedRecord on 'MJ_BizApps_Orders: Order Headers.ShipToAddressID'; edit that row, not this file.
  * Null until ShipToAddressID_EnsureObject() or Load() finds a value.
  */
  private readonly __emb_ShipToAddressID = this.DeclareEmbeddedRecord<mjBizAppsCommonAddressEntity>({
      ForeignKeyField: 'ShipToAddressID',
        RelatedEntity: 'MJ_BizApps_Common: Addresses',
        OnClear: 'orphan',
        LoadNested: 'inherit',
  });
  public get ShipToAddressID_Object(): mjBizAppsCommonAddressEntity | null {
      return this.__emb_ShipToAddressID.Value;
  }
  public ShipToAddressID_EnsureObject(): mjBizAppsCommonAddressEntity {
      return this.__emb_ShipToAddressID.Ensure();
  }


  /**
  * Embedded record: MJ_BizApps_Orders: Payment Details
  *
  * 1:1 peer joined by this record's InitialPaymentDetailID. Loaded and saved with this
  * MJ_BizApps_Orders: Order Headers record — see packages/MJCore/docs/embedded-records.md.
  * Declared by EntityField.EmbeddedRecord on 'MJ_BizApps_Orders: Order Headers.InitialPaymentDetailID'; edit that row, not this file.
  * Null until InitialPaymentDetailID_EnsureObject() or Load() finds a value.
  */
  private readonly __emb_InitialPaymentDetailID = this.DeclareEmbeddedRecord<mjBizAppsOrdersPaymentDetailEntity>({
      ForeignKeyField: 'InitialPaymentDetailID',
        RelatedEntity: 'MJ_BizApps_Orders: Payment Details',
        OnClear: 'delete',
        LoadNested: 'inherit',
  });
  public get InitialPaymentDetailID_Object(): mjBizAppsOrdersPaymentDetailEntity | null {
      return this.__emb_InitialPaymentDetailID.Value;
  }
  public InitialPaymentDetailID_EnsureObject(): mjBizAppsOrdersPaymentDetailEntity {
      return this.__emb_InitialPaymentDetailID.Ensure();
  }

    /**
    * Loads the MJ_BizApps_Orders: Order Headers record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Headers record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderHeaderEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Headers entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * BillToAddressSnapshot: Ensures that if a billing address snapshot is provided, it contains valid JSON-formatted data.
    * * InitialPaymentAmount: Initial payment amount cannot be negative. This ensures that all payment values recorded are valid positive amounts or zero.
    * * ShipToAddressSnapshot: If a shipping address snapshot is provided, it must be formatted as valid JSON data.
    * * Table-Level: Free orders must include a non-empty reason explaining why the order is free
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateBillToAddressSnapshotIsValidJson(result);
        this.ValidateInitialPaymentAmountNonNegative(result);
        this.ValidateShipToAddressSnapshotIsValidJson(result);
        this.ValidateFreeOrderReasonRequiredWhenIsFreeOrder(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Ensures that if a billing address snapshot is provided, it contains valid JSON-formatted data.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateBillToAddressSnapshotIsValidJson(result: ValidationResult) {
    	if (this.BillToAddressSnapshot != null && this.BillToAddressSnapshot.trim() !== "") {
    		try {
    			JSON.parse(this.BillToAddressSnapshot);
    		} catch (e) {
    			result.Errors.push(new ValidationErrorInfo(
    				"BillToAddressSnapshot",
    				"Bill-To Address Snapshot must be a valid JSON formatted string.",
    				this.BillToAddressSnapshot,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Initial payment amount cannot be negative. This ensures that all payment values recorded are valid positive amounts or zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateInitialPaymentAmountNonNegative(result: ValidationResult) {
    	if (this.InitialPaymentAmount != null && this.InitialPaymentAmount < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"InitialPaymentAmount",
    			"Initial payment amount must be greater than or equal to 0.",
    			this.InitialPaymentAmount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If a shipping address snapshot is provided, it must be formatted as valid JSON data.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateShipToAddressSnapshotIsValidJson(result: ValidationResult) {
    	if (this.ShipToAddressSnapshot != null && this.ShipToAddressSnapshot.trim() !== "") {
    		try {
    			JSON.parse(this.ShipToAddressSnapshot);
    		} catch (e) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ShipToAddressSnapshot",
    				"Ship To Address Snapshot must be a valid JSON string.",
    				this.ShipToAddressSnapshot,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Free orders must include a non-empty reason explaining why the order is free
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateFreeOrderReasonRequiredWhenIsFreeOrder(result: ValidationResult) {
    	if (this.IsFreeOrder && (this.FreeOrderReason == null || this.FreeOrderReason.trim().length === 0)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"FreeOrderReason",
    			"A reason must be provided when the order is marked as a free order.",
    			this.FreeOrderReason,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderNumber
    * * Display Name: Order Number
    * * SQL Data Type: nvarchar(40)
    * * Description: Human-readable order identifier. Unique.
    */
    get OrderNumber(): string {
        return this.Get('OrderNumber');
    }
    set OrderNumber(value: string) {
        this.Set('OrderNumber', value);
    }

    /**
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
    * * Description: Sale | Return | Cancellation | Amendment | AccountCredit. Non-Sale types are the correction/reversal document family (BO-D9/D15). AccountCredit is a DELIBERATELY ISSUED credit document; an ordinary Sale order can also carry a credit balance simply by being over-paid, and both are spendable through the Account Credit payment type (D68).
    */
    get OrderType(): 'AccountCredit' | 'Amendment' | 'Cancellation' | 'Return' | 'Sale' {
        return this.Get('OrderType');
    }
    set OrderType(value: 'AccountCredit' | 'Amendment' | 'Cancellation' | 'Return' | 'Sale') {
        this.Set('OrderType', value);
    }

    /**
    * * Field Name: OrderDate
    * * Display Name: Order Date
    * * SQL Data Type: date
    * * Description: Effective date of the order; used as the journal entry EffectiveDate and the as-of date for GL-account link resolution.
    */
    get OrderDate(): Date {
        return this.Get('OrderDate');
    }
    set OrderDate(value: Date) {
        this.Set('OrderDate', value);
    }

    /**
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
    * * Description: Draft | Quoted | Confirmed | Posted | Fulfilled | Voided. Voided is reachable only from Draft/Quoted; the JE fires once on the first Confirmed.
    */
    get Status(): 'Confirmed' | 'Draft' | 'Quoted' | 'Voided' {
        return this.Get('Status');
    }
    set Status(value: 'Confirmed' | 'Draft' | 'Quoted' | 'Voided') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: The ORIGINATING/owning company (D6): document, visibility, and sales-attribution anchor (pairs with SalesRepUserID). NEVER used for GL resolution — revenue company is per line via the product's company. FK to __mj.Company.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: BillToPersonID
    * * Display Name: Bill To Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get BillToPersonID(): string | null {
        return this.Get('BillToPersonID');
    }
    set BillToPersonID(value: string | null) {
        this.Set('BillToPersonID', value);
    }

    /**
    * * Field Name: BillToOrganizationID
    * * Display Name: Bill To Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: FK to __mj_BizAppsCommon.Organization — the paying organization (D65). Nullable; a personal order names only a person.
    */
    get BillToOrganizationID(): string | null {
        return this.Get('BillToOrganizationID');
    }
    set BillToOrganizationID(value: string | null) {
        this.Set('BillToOrganizationID', value);
    }

    /**
    * * Field Name: SalesRepUserID
    * * Display Name: Sales Rep
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    */
    get SalesRepUserID(): string | null {
        return this.Get('SalesRepUserID');
    }
    set SalesRepUserID(value: string | null) {
        this.Set('SalesRepUserID', value);
    }

    /**
    * * Field Name: BillToAddressID
    * * Display Name: Billing Address
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    * * Description: FK to __mj_BizAppsCommon.Address — the billing address for this order/invoice. Nullable.
    */
    get BillToAddressID(): string | null {
        return this.Get('BillToAddressID');
    }
    set BillToAddressID(value: string | null) {
        this.Set('BillToAddressID', value);
    }

    /**
    * * Field Name: ShipToAddressID
    * * Display Name: Shipping Address
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    * * Description: FK to __mj_BizAppsCommon.Address — the shipping/service address; drives tax jurisdiction when tax lands. Nullable.
    */
    get ShipToAddressID(): string | null {
        return this.Get('ShipToAddressID');
    }
    set ShipToAddressID(value: string | null) {
        this.Set('ShipToAddressID', value);
    }

    /**
    * * Field Name: ShipToOrganizationID
    * * Display Name: Ship To Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    */
    get ShipToOrganizationID(): string | null {
        return this.Get('ShipToOrganizationID');
    }
    set ShipToOrganizationID(value: string | null) {
        this.Set('ShipToOrganizationID', value);
    }

    /**
    * * Field Name: ShipToPersonID
    * * Display Name: Ship To Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get ShipToPersonID(): string | null {
        return this.Get('ShipToPersonID');
    }
    set ShipToPersonID(value: string | null) {
        this.Set('ShipToPersonID', value);
    }

    /**
    * * Field Name: PaymentTermsTypeID
    * * Display Name: Payment Terms
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)
    */
    get PaymentTermsTypeID(): string | null {
        return this.Get('PaymentTermsTypeID');
    }
    set PaymentTermsTypeID(value: string | null) {
        this.Set('PaymentTermsTypeID', value);
    }

    /**
    * * Field Name: TotalGross
    * * Display Name: Total Gross
    * * SQL Data Type: decimal(18, 2)
    * * Description: Engine-materialized order total = SUM(OrderLine.LineTotalGross). Never user-entered; frozen after Confirm.
    */
    get TotalGross(): number | null {
        return this.Get('TotalGross');
    }
    set TotalGross(value: number | null) {
        this.Set('TotalGross', value);
    }

    /**
    * * Field Name: AmountPaid
    * * Display Name: Amount Paid
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: Engine-materialized total cash applied to this order = SUM(posted PaymentLine.Amount). Never user-entered.
    */
    get AmountPaid(): number {
        return this.Get('AmountPaid');
    }
    set AmountPaid(value: number) {
        this.Set('AmountPaid', value);
    }

    /**
    * * Field Name: Balance
    * * Display Name: Balance
    * * SQL Data Type: decimal(18, 2)
    * * Description: Engine-materialized open balance = TotalGross - AmountPaid. Negative means a credit memo owed to the customer.
    */
    get Balance(): number | null {
        return this.Get('Balance');
    }
    set Balance(value: number | null) {
        this.Set('Balance', value);
    }

    /**
    * * Field Name: DueDate
    * * Display Name: Due Date
    * * SQL Data Type: date
    * * Description: Payment due date, derived at Confirm/Post from PaymentTermsType.NetDays (posting date + net days) when not manually supplied. Editable override.
    */
    get DueDate(): Date | null {
        return this.Get('DueDate');
    }
    set DueDate(value: Date | null) {
        this.Set('DueDate', value);
    }

    /**
    * * Field Name: ExternalDocumentNumber
    * * Display Name: External Document Number
    * * SQL Data Type: nvarchar(80)
    * * Description: External document/invoice number for downstream systems (e.g. bill.com sync, UPD-1). Free-form; may equal OrderNumber. Not unique pending the dual-numbering decision.
    */
    get ExternalDocumentNumber(): string | null {
        return this.Get('ExternalDocumentNumber');
    }
    set ExternalDocumentNumber(value: string | null) {
        this.Set('ExternalDocumentNumber', value);
    }

    /**
    * * Field Name: InitialPaymentTypeID
    * * Display Name: Initial Payment Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Types (vwPaymentTypes.ID)
    */
    get InitialPaymentTypeID(): string | null {
        return this.Get('InitialPaymentTypeID');
    }
    set InitialPaymentTypeID(value: string | null) {
        this.Set('InitialPaymentTypeID', value);
    }

    /**
    * * Field Name: InitialPaymentAmount
    * * Display Name: Initial Payment Amount
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    */
    get InitialPaymentAmount(): number {
        return this.Get('InitialPaymentAmount');
    }
    set InitialPaymentAmount(value: number) {
        this.Set('InitialPaymentAmount', value);
    }

    /**
    * * Field Name: InitialPaymentDetailID
    * * Display Name: Initial Payment Detail
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Details (vwPaymentDetails.ID)
    */
    get InitialPaymentDetailID(): string | null {
        return this.Get('InitialPaymentDetailID');
    }
    set InitialPaymentDetailID(value: string | null) {
        this.Set('InitialPaymentDetailID', value);
    }

    /**
    * * Field Name: PostedAt
    * * Display Name: Posted At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp of the transition to Posted — the issue/tax-point date of the invoice.
    */
    get PostedAt(): Date | null {
        return this.Get('PostedAt');
    }
    set PostedAt(value: Date | null) {
        this.Set('PostedAt', value);
    }

    /**
    * * Field Name: PostedByUserID
    * * Display Name: Posted By
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    */
    get PostedByUserID(): string | null {
        return this.Get('PostedByUserID');
    }
    set PostedByUserID(value: string | null) {
        this.Set('PostedByUserID', value);
    }

    /**
    * * Field Name: ReversesOrderHeaderID
    * * Display Name: Reverses Order
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get ReversesOrderHeaderID(): string | null {
        return this.Get('ReversesOrderHeaderID');
    }
    set ReversesOrderHeaderID(value: string | null) {
        this.Set('ReversesOrderHeaderID', value);
    }

    /**
    * * Field Name: ReversalReason
    * * Display Name: Reversal Reason
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Reason this order reverses another (required by validation when ReversesOrderHeaderID is set).
    */
    get ReversalReason(): string | null {
        return this.Get('ReversalReason');
    }
    set ReversalReason(value: string | null) {
        this.Set('ReversalReason', value);
    }

    /**
    * * Field Name: RequestedDeliveryDate
    * * Display Name: Requested Delivery Date
    * * SQL Data Type: date
    * * Description: Customer-requested delivery/service date. Informational.
    */
    get RequestedDeliveryDate(): Date | null {
        return this.Get('RequestedDeliveryDate');
    }
    set RequestedDeliveryDate(value: Date | null) {
        this.Set('RequestedDeliveryDate', value);
    }

    /**
    * * Field Name: ApprovalTaskID
    * * Display Name: Approval Task
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Tasks: Tasks (vwTasks.ID)
    * * Description: The order's most recent open approval task in the tasks app, raised for a Pending concession. A convenience pointer: Task Links carry the authoritative link between a task and the record it decides.
    */
    get ApprovalTaskID(): string | null {
        return this.Get('ApprovalTaskID');
    }
    set ApprovalTaskID(value: string | null) {
        this.Set('ApprovalTaskID', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Optional free-text description / memo for the order.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Internal notes on the order (Description is the customer-facing memo).
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: ConfirmedAt
    * * Display Name: Confirmed At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp of the first transition to Confirmed.
    */
    get ConfirmedAt(): Date | null {
        return this.Get('ConfirmedAt');
    }
    set ConfirmedAt(value: Date | null) {
        this.Set('ConfirmedAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Origin
    * * Display Name: Origin
    * * SQL Data Type: nvarchar(50)
    * * Default Value: Direct
    */
    get Origin(): string {
        return this.Get('Origin');
    }
    set Origin(value: string) {
        this.Set('Origin', value);
    }

    /**
    * * Field Name: SourceCheckoutWidgetID
    * * Display Name: Source Checkout Widget ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Checkout Widgets (vwCheckoutWidgets.ID)
    */
    get SourceCheckoutWidgetID(): string | null {
        return this.Get('SourceCheckoutWidgetID');
    }
    set SourceCheckoutWidgetID(value: string | null) {
        this.Set('SourceCheckoutWidgetID', value);
    }

    /**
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
    * * Description: Operational fulfillment progress rolled up across order lines: Pending, PartiallyFulfilled, Fulfilled, NotApplicable (no physical goods), or Returned.
    */
    get FulfillmentStatus(): 'Fulfilled' | 'NotApplicable' | 'PartiallyFulfilled' | 'Pending' | 'Returned' {
        return this.Get('FulfillmentStatus');
    }
    set FulfillmentStatus(value: 'Fulfilled' | 'NotApplicable' | 'PartiallyFulfilled' | 'Pending' | 'Returned') {
        this.Set('FulfillmentStatus', value);
    }

    /**
    * * Field Name: BillToAddressSnapshot
    * * Display Name: Bill To Address Snapshot
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The bill-to address as it was when the order was first confirmed: JSON with AddressID, Line1, Line2, Line3, City, StateProvince, PostalCode and Country. NULL until the order is confirmed. Written once and never changed (trg_OrderHeader_AddressFrozenAfterConfirm, 51015). Reporting and invoicing read this on a confirmed order instead of the live Address row.
    */
    get BillToAddressSnapshot(): string | null {
        return this.Get('BillToAddressSnapshot');
    }
    set BillToAddressSnapshot(value: string | null) {
        this.Set('BillToAddressSnapshot', value);
    }

    /**
    * * Field Name: ShipToAddressSnapshot
    * * Display Name: Ship To Address Snapshot
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The ship-to address as it was when the order was first confirmed: JSON with AddressID, Line1, Line2, Line3, City, StateProvince, PostalCode and Country. NULL until the order is confirmed. Written once and never changed (trg_OrderHeader_AddressFrozenAfterConfirm, 51015). Reporting and invoicing read this on a confirmed order instead of the live Address row.
    */
    get ShipToAddressSnapshot(): string | null {
        return this.Get('ShipToAddressSnapshot');
    }
    set ShipToAddressSnapshot(value: string | null) {
        this.Set('ShipToAddressSnapshot', value);
    }

    /**
    * * Field Name: ConfirmedByUserID
    * * Display Name: Confirmed By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: The user whose save first confirmed (booked) this order, stamped from that save's context user in the same write as ConfirmedAt. A booking made by an unattended process, such as a renewal job, records the user that process runs as. NULL until the order is confirmed, and NULL on orders confirmed before this column existed, whose confirmer is not known. Never changes once ConfirmedAt is set (trg_OrderHeader_ConfirmedByFrozenAfterBooking, 51017).
    */
    get ConfirmedByUserID(): string | null {
        return this.Get('ConfirmedByUserID');
    }
    set ConfirmedByUserID(value: string | null) {
        this.Set('ConfirmedByUserID', value);
    }

    /**
    * * Field Name: IPCountry
    * * Display Name: IP Country
    * * SQL Data Type: char(2)
    * * Description: ISO 3166-1 alpha-2 country of the buyer's IP address at self-serve checkout, read from the country header the proxy or CDN in front of the server sets. VAT location evidence alongside the billing address. The IP address itself is never stored. NULL when the order did not come through self-serve checkout, when no country header is configured, or when the country could not be resolved.
    */
    get IPCountry(): string | null {
        return this.Get('IPCountry');
    }
    set IPCountry(value: string | null) {
        this.Set('IPCountry', value);
    }

    /**
    * * Field Name: CardIssuingCountry
    * * Display Name: Card Issuing Country
    * * SQL Data Type: char(2)
    * * Description: ISO 3166-1 alpha-2 country of the issuer of the card that paid at self-serve checkout, as the payment gateway reports it. VAT location evidence alongside the billing address. NULL when the order was not paid by card through self-serve checkout, or when the gateway did not report a country.
    */
    get CardIssuingCountry(): string | null {
        return this.Get('CardIssuingCountry');
    }
    set CardIssuingCountry(value: string | null) {
        this.Set('CardIssuingCountry', value);
    }

    /**
    * * Field Name: InitialPaymentReceivedDate
    * * Display Name: Initial Payment Received Date
    * * SQL Data Type: date
    * * Description: The day the initial payment's money arrived, when it differs from the order's date (for example a wire received before the order was entered). The payment created at confirm is dated from this day, and from OrderDate when it is NULL. Read only at confirm; changing it afterwards does not move the payment, whose date finance corrects on the payment itself.
    */
    get InitialPaymentReceivedDate(): Date | null {
        return this.Get('InitialPaymentReceivedDate');
    }
    set InitialPaymentReceivedDate(value: Date | null) {
        this.Set('InitialPaymentReceivedDate', value);
    }

    /**
    * * Field Name: ExpectedPaymentDate
    * * Display Name: Expected Payment Date
    * * SQL Data Type: date
    * * Description: Expected cash receipt date recorded from a customer remittance notice or scheduled payment. Used by cash forecasting in place of standard days-to-pay without altering the invoice due date. Cleared automatically when the order balance reaches zero.
    */
    get ExpectedPaymentDate(): Date | null {
        return this.Get('ExpectedPaymentDate');
    }
    set ExpectedPaymentDate(value: Date | null) {
        this.Set('ExpectedPaymentDate', value);
    }

    /**
    * * Field Name: ExpectedPaymentSource
    * * Display Name: Expected Payment Source
    * * SQL Data Type: nvarchar(30)
    * * Value List Type: List
    * * Possible Values 
    *   * Other
    *   * Remittance
    *   * ScheduledPayment
    * * Description: Source of ExpectedPaymentDate: Remittance, ScheduledPayment, or Other.
    */
    get ExpectedPaymentSource(): 'Other' | 'Remittance' | 'ScheduledPayment' | null {
        return this.Get('ExpectedPaymentSource');
    }
    set ExpectedPaymentSource(value: 'Other' | 'Remittance' | 'ScheduledPayment' | null) {
        this.Set('ExpectedPaymentSource', value);
    }

    /**
    * * Field Name: ExpectedPaymentNote
    * * Display Name: Expected Payment Note
    * * SQL Data Type: nvarchar(500)
    * * Description: Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.
    */
    get ExpectedPaymentNote(): string | null {
        return this.Get('ExpectedPaymentNote');
    }
    set ExpectedPaymentNote(value: string | null) {
        this.Set('ExpectedPaymentNote', value);
    }

    /**
    * * Field Name: IsFreeOrder
    * * Display Name: Free Order
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when this order is a free / complimentary order (for example, a CEO welcome box or standing giveaway). Every line keeps its catalog unit price for giveaway value reporting while the billed total, tax, discount, and AR are 0 with no concession approval.
    */
    get IsFreeOrder(): boolean {
        return this.Get('IsFreeOrder');
    }
    set IsFreeOrder(value: boolean) {
        this.Set('IsFreeOrder', value);
    }

    /**
    * * Field Name: FreeOrderReason
    * * Display Name: Free Order Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Required explanation when IsFreeOrder is true (for example, CEO welcome box or partner giveaway). Recorded for audit and giveaway value reporting.
    */
    get FreeOrderReason(): string | null {
        return this.Get('FreeOrderReason');
    }
    set FreeOrderReason(value: string | null) {
        this.Set('FreeOrderReason', value);
    }

    /**
    * * Field Name: GiftMessage
    * * Display Name: Gift Message
    * * SQL Data Type: nvarchar(1000)
    * * Description: Optional order-level default gift message printed on the packing slip or gift card unless overridden on an individual OrderLine.
    */
    get GiftMessage(): string | null {
        return this.Get('GiftMessage');
    }
    set GiftMessage(value: string | null) {
        this.Set('GiftMessage', value);
    }

    /**
    * * Field Name: GiftCardSignature
    * * Display Name: Gift Card Signature
    * * SQL Data Type: nvarchar(250)
    * * Description: Optional order-level default gift card signature (for example, sender name or team) printed on the packing slip or gift card unless overridden on an individual OrderLine.
    */
    get GiftCardSignature(): string | null {
        return this.Get('GiftCardSignature');
    }
    set GiftCardSignature(value: string | null) {
        this.Set('GiftCardSignature', value);
    }

    /**
    * * Field Name: Company
    * * Display Name: Company Name
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: BillToPerson
    * * Display Name: Bill To Person Name
    * * SQL Data Type: nvarchar(250)
    */
    get BillToPerson(): string | null {
        return this.Get('BillToPerson');
    }

    /**
    * * Field Name: BillToOrganization
    * * Display Name: Bill To Organization Name
    * * SQL Data Type: nvarchar(255)
    */
    get BillToOrganization(): string | null {
        return this.Get('BillToOrganization');
    }

    /**
    * * Field Name: SalesRepUser
    * * Display Name: Sales Rep Name
    * * SQL Data Type: nvarchar(100)
    */
    get SalesRepUser(): string | null {
        return this.Get('SalesRepUser');
    }

    /**
    * * Field Name: BillToAddress
    * * Display Name: Billing Address Details
    * * SQL Data Type: nvarchar(400)
    */
    get BillToAddress(): string | null {
        return this.Get('BillToAddress');
    }

    /**
    * * Field Name: ShipToAddress
    * * Display Name: Shipping Address Details
    * * SQL Data Type: nvarchar(400)
    */
    get ShipToAddress(): string | null {
        return this.Get('ShipToAddress');
    }

    /**
    * * Field Name: ShipToOrganization
    * * Display Name: Ship To Organization Name
    * * SQL Data Type: nvarchar(255)
    */
    get ShipToOrganization(): string | null {
        return this.Get('ShipToOrganization');
    }

    /**
    * * Field Name: ShipToPerson
    * * Display Name: Ship To Person Name
    * * SQL Data Type: nvarchar(250)
    */
    get ShipToPerson(): string | null {
        return this.Get('ShipToPerson');
    }

    /**
    * * Field Name: PaymentTermsType
    * * Display Name: Payment Terms Name
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentTermsType(): string | null {
        return this.Get('PaymentTermsType');
    }

    /**
    * * Field Name: InitialPaymentType
    * * Display Name: Initial Payment Type Name
    * * SQL Data Type: nvarchar(200)
    */
    get InitialPaymentType(): string | null {
        return this.Get('InitialPaymentType');
    }

    /**
    * * Field Name: InitialPaymentDetail
    * * Display Name: Initial Payment Detail Info
    * * SQL Data Type: char(4)
    */
    get InitialPaymentDetail(): string | null {
        return this.Get('InitialPaymentDetail');
    }

    /**
    * * Field Name: PostedByUser
    * * Display Name: Posted By User Name
    * * SQL Data Type: nvarchar(100)
    */
    get PostedByUser(): string | null {
        return this.Get('PostedByUser');
    }

    /**
    * * Field Name: ReversesOrderHeader
    * * Display Name: Reverses Order Name
    * * SQL Data Type: nvarchar(40)
    */
    get ReversesOrderHeader(): string | null {
        return this.Get('ReversesOrderHeader');
    }

    /**
    * * Field Name: SourceCheckoutWidget
    * * Display Name: Source Checkout Widget
    * * SQL Data Type: nvarchar(100)
    */
    get SourceCheckoutWidget(): string | null {
        return this.Get('SourceCheckoutWidget');
    }

    /**
    * * Field Name: ConfirmedByUser
    * * Display Name: Confirmed By User
    * * SQL Data Type: nvarchar(100)
    */
    get ConfirmedByUser(): string | null {
        return this.Get('ConfirmedByUser');
    }

    /**
    * * Field Name: __mj_Latitude_BillToAddressID
    * * Display Name: Billing Address Latitude
    * * SQL Data Type: decimal(9, 6)
    */
    get __mj_Latitude_BillToAddressID(): number | null {
        return this.Get('__mj_Latitude_BillToAddressID');
    }

    /**
    * * Field Name: __mj_Longitude_BillToAddressID
    * * Display Name: Billing Address Longitude
    * * SQL Data Type: decimal(9, 6)
    */
    get __mj_Longitude_BillToAddressID(): number | null {
        return this.Get('__mj_Longitude_BillToAddressID');
    }

    /**
    * * Field Name: __mj_Latitude_ShipToAddressID
    * * Display Name: Shipping Address Latitude
    * * SQL Data Type: decimal(9, 6)
    */
    get __mj_Latitude_ShipToAddressID(): number | null {
        return this.Get('__mj_Latitude_ShipToAddressID');
    }

    /**
    * * Field Name: __mj_Longitude_ShipToAddressID
    * * Display Name: Shipping Address Longitude
    * * SQL Data Type: decimal(9, 6)
    */
    get __mj_Longitude_ShipToAddressID(): number | null {
        return this.Get('__mj_Longitude_ShipToAddressID');
    }

    /**
    * * Field Name: NextDueDate
    * * Display Name: Next Due Date
    * * SQL Data Type: date
    */
    get NextDueDate(): Date | null {
        return this.Get('NextDueDate');
    }

    /**
    * * Field Name: IsOverdue
    * * Display Name: Is Overdue
    * * SQL Data Type: int
    */
    get IsOverdue(): number {
        return this.Get('IsOverdue');
    }
}


/**
 * MJ_BizApps_Orders: Order Line Choices - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderLineChoice
 * * Base View: vwOrderLineChoices
 * * @description One option the buyer chose from a choice group at checkout, recorded on the order line it was chosen for. The choice groups are defined in the checkout widget's Configuration. A renewal copies the choices onto its line, so conditional entitlements follow them.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Line Choices')
export class mjBizAppsOrdersOrderLineChoiceEntity extends BaseEntity<mjBizAppsOrdersOrderLineChoiceEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Line Choices record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Line Choices record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderLineChoiceEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: The order line the option was chosen for.
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: GroupKey
    * * Display Name: Group Key
    * * SQL Data Type: nvarchar(100)
    * * Description: The choice group's key in the widget's Configuration. Matched by ProductEntitlement.ChoiceGroupKey.
    */
    get GroupKey(): string {
        return this.Get('GroupKey');
    }
    set GroupKey(value: string) {
        this.Set('GroupKey', value);
    }

    /**
    * * Field Name: GroupLabel
    * * Display Name: Group Label
    * * SQL Data Type: nvarchar(500)
    * * Description: The choice group as the buyer saw it, copied at order time.
    */
    get GroupLabel(): string {
        return this.Get('GroupLabel');
    }
    set GroupLabel(value: string) {
        this.Set('GroupLabel', value);
    }

    /**
    * * Field Name: OptionValue
    * * Display Name: Option Value
    * * SQL Data Type: nvarchar(100)
    * * Description: The value of the option chosen. Matched by ProductEntitlement.ChoiceOptionValue.
    */
    get OptionValue(): string {
        return this.Get('OptionValue');
    }
    set OptionValue(value: string) {
        this.Set('OptionValue', value);
    }

    /**
    * * Field Name: OptionLabel
    * * Display Name: Option Label
    * * SQL Data Type: nvarchar(500)
    * * Description: The option as the buyer saw it, copied at order time.
    */
    get OptionLabel(): string {
        return this.Get('OptionLabel');
    }
    set OptionLabel(value: string) {
        this.Set('OptionLabel', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Order Line Dimensions - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderLineDimension
 * * Base View: vwOrderLineDimensions
 * * @description Analytical dimension tag on an order line (one value per dimension). Soft refs to __mj_BizAppsAccounting Dimension/DimensionValue; the booking draft propagates tags onto JE lines for batch-dimension detail.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Line Dimensions')
export class mjBizAppsOrdersOrderLineDimensionEntity extends BaseEntity<mjBizAppsOrdersOrderLineDimensionEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Line Dimensions record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Line Dimensions record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderLineDimensionEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: DimensionID
    * * Display Name: Dimension
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimensions (vwDimensions.ID)
    * * Description: FK to __mj_BizAppsAccounting.Dimension.
    */
    get DimensionID(): string {
        return this.Get('DimensionID');
    }
    set DimensionID(value: string) {
        this.Set('DimensionID', value);
    }

    /**
    * * Field Name: DimensionValueID
    * * Display Name: Dimension Value
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimension Values (vwDimensionValues.ID)
    * * Description: FK to __mj_BizAppsAccounting.DimensionValue.
    */
    get DimensionValueID(): string {
        return this.Get('DimensionValueID');
    }
    set DimensionValueID(value: string) {
        this.Set('DimensionValueID', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Dimension
    * * Display Name: Dimension Name
    * * SQL Data Type: nvarchar(100)
    */
    get Dimension(): string | null {
        return this.Get('Dimension');
    }

    /**
    * * Field Name: DimensionValue
    * * Display Name: Dimension Value Name
    * * SQL Data Type: nvarchar(200)
    */
    get DimensionValue(): string | null {
        return this.Get('DimensionValue');
    }
}


/**
 * MJ_BizApps_Orders: Order Line Price Components - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderLinePriceComponent
 * * Base View: vwOrderLinePriceComponents
 * * @description How a line's total was arrived at, one row per pipeline stage with a running total. Pricing disputes are inevitable and 'the system computed it' is not an answer to a customer or an auditor. Provenance uses the polymorphic origin pair so a component can point at a ProductPrice, a Promotion, an OrderCharge or a TaxRate without a column per source type.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Line Price Components')
export class mjBizAppsOrdersOrderLinePriceComponentEntity extends BaseEntity<mjBizAppsOrdersOrderLinePriceComponentEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Line Price Components record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Line Price Components record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderLinePriceComponentEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Line Price Components entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: Source entity and source record must either both be provided or both be left empty to ensure source references remain complete.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateSourceEntityAndRecordPair(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Source entity and source record must either both be provided or both be left empty to ensure source references remain complete.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateSourceEntityAndRecordPair(result: ValidationResult) {
    	const hasEntity = this.SourceEntityID != null;
    	const hasRecord = this.SourceRecordID != null;
    
    	if ((hasEntity && !hasRecord) || (!hasEntity && hasRecord)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"SourceEntityID",
    			"Source Entity and Source Record must either both be provided or both be left blank.",
    			this.SourceEntityID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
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
    * * Description: Base | Rule | Adjustment | Charge | Tax - which pipeline stage produced this component.
    */
    get ComponentType(): 'Adjustment' | 'Base' | 'Charge' | 'Rule' | 'Tax' {
        return this.Get('ComponentType');
    }
    set ComponentType(value: 'Adjustment' | 'Base' | 'Charge' | 'Rule' | 'Tax') {
        this.Set('ComponentType', value);
    }

    /**
    * * Field Name: Label
    * * Display Name: Label
    * * SQL Data Type: nvarchar(200)
    */
    get Label(): string {
        return this.Get('Label');
    }
    set Label(value: string) {
        this.Set('Label', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(19, 4)
    * * Description: SIGNED: negative for a discount, positive for a charge.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: RunningTotal
    * * Display Name: Running Total
    * * SQL Data Type: decimal(19, 4)
    * * Description: The line total after this component, so the decomposition reads top to bottom.
    */
    get RunningTotal(): number {
        return this.Get('RunningTotal');
    }
    set RunningTotal(value: number) {
        this.Set('RunningTotal', value);
    }

    /**
    * * Field Name: SourceEntityID
    * * Display Name: Source Entity ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Entities (vwEntities.ID)
    * * Description: The MJ Entity of whatever produced this component. Set together with SourceRecordID, or neither.
    */
    get SourceEntityID(): string | null {
        return this.Get('SourceEntityID');
    }
    set SourceEntityID(value: string | null) {
        this.Set('SourceEntityID', value);
    }

    /**
    * * Field Name: SourceRecordID
    * * Display Name: Source Record ID
    * * SQL Data Type: nvarchar(400)
    * * Description: Primary key of the producing record, as text. A soft reference by nature - it points at whichever table the stage used.
    */
    get SourceRecordID(): string | null {
        return this.Get('SourceRecordID');
    }
    set SourceRecordID(value: string | null) {
        this.Set('SourceRecordID', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: SourceRecordUUID
    * * Display Name: Source Record UUID
    * * SQL Data Type: uniqueidentifier
    */
    get SourceRecordUUID(): string | null {
        return this.Get('SourceRecordUUID');
    }

    /**
    * * Field Name: SourceEntity
    * * Display Name: Source Entity
    * * SQL Data Type: nvarchar(255)
    */
    get SourceEntity(): string | null {
        return this.Get('SourceEntity');
    }
}


/**
 * MJ_BizApps_Orders: Order Line Progress Measurements - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderLineProgressMeasurement
 * * Base View: vwOrderLineProgressMeasurements
 * * @description One attested progress observation on a percentage-of-completion order line (D90). PercentComplete is CUMULATIVE; Orders.RecordProgress posts the difference between the target it implies and what is already recognised, so a backward slide reverses through the same subtraction. A Posted row is immutable — corrections happen forward, in the next observation.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Line Progress Measurements')
export class mjBizAppsOrdersOrderLineProgressMeasurementEntity extends BaseEntity<mjBizAppsOrdersOrderLineProgressMeasurementEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Line Progress Measurements record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Line Progress Measurements record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderLineProgressMeasurementEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Line Progress Measurements entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * PercentComplete: Percent complete must be a decimal value between 0 and 1 inclusive, representing a percentage from 0% to 100%.
    * * Table-Level: A measurement record cannot supersede itself. The superseded measurement must refer to a different measurement.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidatePercentCompleteRange(result);
        this.ValidateSupersedesMeasurementIDNotEqualToID(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Percent complete must be a decimal value between 0 and 1 inclusive, representing a percentage from 0% to 100%.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePercentCompleteRange(result: ValidationResult) {
    	if (this.PercentComplete != null && (this.PercentComplete < 0 || this.PercentComplete > 1)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"PercentComplete",
    			"Percent complete must be a value between 0 and 1.",
    			this.PercentComplete,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A measurement record cannot supersede itself. The superseded measurement must refer to a different measurement.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    	public ValidateSupersedesMeasurementIDNotEqualToID(result: ValidationResult) {
    		if (this.SupersedesMeasurementID != null && UUIDsEqual(this.SupersedesMeasurementID, this.ID)) {
    			result.Errors.push(new ValidationErrorInfo(
    				"SupersedesMeasurementID",
    				"A measurement cannot supersede itself. Select a different measurement or leave the field empty.",
    				this.SupersedesMeasurementID,
    				ValidationErrorType.Failure
    			));
    		}
    	}

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: The percentage-of-completion order line this observation is about.
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: MeasurementDate
    * * Display Name: Measurement Date
    * * SQL Data Type: date
    * * Description: The date this observation governs — the period it belongs to on the close calendar. One observation per line per date among observations that replace nothing (UQ_OLPM_Period, filtered); a superseding observation may carry the date of the one it replaces. It is also the recognition entry's EffectiveDate.
    */
    get MeasurementDate(): Date {
        return this.Get('MeasurementDate');
    }
    set MeasurementDate(value: Date) {
        this.Set('MeasurementDate', value);
    }

    /**
    * * Field Name: PercentComplete
    * * Display Name: Percent Complete
    * * SQL Data Type: decimal(7, 4)
    * * Description: CUMULATIVE fraction earned to date, 0..1. Not the increment: the entry is target (LineTotalNet × PercentComplete) minus what is already recognised.
    */
    get PercentComplete(): number {
        return this.Get('PercentComplete');
    }
    set PercentComplete(value: number) {
        this.Set('PercentComplete', value);
    }

    /**
    * * Field Name: MethodCode
    * * Display Name: Method Code
    * * SQL Data Type: nvarchar(40)
    * * Description: The ProgressRecognitionDriver that produced the percent — ManualAttestation is the one that ships. Whatever the method, a named person signs the observation and the attestation is what posts.
    */
    get MethodCode(): string {
        return this.Get('MethodCode');
    }
    set MethodCode(value: string) {
        this.Set('MethodCode', value);
    }

    /**
    * * Field Name: MeasureNumerator
    * * Display Name: Measure Numerator
    * * SQL Data Type: decimal(18, 4)
    * * Description: Optional quantitative input behind the percent (cost incurred, units delivered), kept for audit. PercentComplete drives the entry regardless.
    */
    get MeasureNumerator(): number | null {
        return this.Get('MeasureNumerator');
    }
    set MeasureNumerator(value: number | null) {
        this.Set('MeasureNumerator', value);
    }

    /**
    * * Field Name: MeasureDenominator
    * * Display Name: Measure Denominator
    * * SQL Data Type: decimal(18, 4)
    * * Description: Optional quantitative denominator behind the percent (estimated total cost, total units), kept for audit.
    */
    get MeasureDenominator(): number | null {
        return this.Get('MeasureDenominator');
    }
    set MeasureDenominator(value: number | null) {
        this.Set('MeasureDenominator', value);
    }

    /**
    * * Field Name: AttestedByUserID
    * * Display Name: Attested By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: Who signed this observation. Every recognition entry names the observation and the person who signed it.
    */
    get AttestedByUserID(): string | null {
        return this.Get('AttestedByUserID');
    }
    set AttestedByUserID(value: string | null) {
        this.Set('AttestedByUserID', value);
    }

    /**
    * * Field Name: SourceEntityID
    * * Display Name: Source Entity ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Entities (vwEntities.ID)
    * * Description: Where a derived number came from, when it was derived (entity). NULL for a plain attestation.
    */
    get SourceEntityID(): string | null {
        return this.Get('SourceEntityID');
    }
    set SourceEntityID(value: string | null) {
        this.Set('SourceEntityID', value);
    }

    /**
    * * Field Name: SourceRecordID
    * * Display Name: Source Record ID
    * * SQL Data Type: nvarchar(400)
    * * Description: Where a derived number came from, when it was derived (record). NULL for a plain attestation.
    */
    get SourceRecordID(): string | null {
        return this.Get('SourceRecordID');
    }
    set SourceRecordID(value: string | null) {
        this.Set('SourceRecordID', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Free text from the signer.
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: RecognizedToDateBefore
    * * Display Name: Recognized To Date Before
    * * SQL Data Type: decimal(18, 2)
    * * Description: Revenue recognised on the line before this observation posted, as a magnitude: positive on a reversal (negative-quantity) line too, where the line's own RecognizedToDate is negative. Materialised for the audit chain; agrees with the size of the sum of posted recognition entries for the line.
    */
    get RecognizedToDateBefore(): number | null {
        return this.Get('RecognizedToDateBefore');
    }
    set RecognizedToDateBefore(value: number | null) {
        this.Set('RecognizedToDateBefore', value);
    }

    /**
    * * Field Name: RecognizedToDateAfter
    * * Display Name: Recognized To Date After
    * * SQL Data Type: decimal(18, 2)
    * * Description: Revenue recognised on the line after this observation posted, as a magnitude: |LineTotalNet| × PercentComplete, rounded to the cent. Positive on a reversal (negative-quantity) line too, where the line's own RecognizedToDate is negative. At 100% it is the line amount's size exactly.
    */
    get RecognizedToDateAfter(): number | null {
        return this.Get('RecognizedToDateAfter');
    }
    set RecognizedToDateAfter(value: number | null) {
        this.Set('RecognizedToDateAfter', value);
    }

    /**
    * * Field Name: RecognitionAmount
    * * Display Name: Recognition Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: The delta this observation posted: After − Before, on magnitudes. NEGATIVE on a backward slide (the entry is mirrored, Dr Sales / Cr Deferred Revenue), whatever the line's sign; on a reversal line the entry itself carries the line's sign. Zero when the observation moved nothing, in which case no entry was written.
    */
    get RecognitionAmount(): number | null {
        return this.Get('RecognitionAmount');
    }
    set RecognitionAmount(value: number | null) {
        this.Set('RecognitionAmount', value);
    }

    /**
    * * Field Name: JournalEntryID
    * * Display Name: Journal Entry ID
    * * SQL Data Type: uniqueidentifier
    * * Description: The RevenueRecognition journal entry this observation produced. Soft reference into accounting. NULL when the delta was zero.
    */
    get JournalEntryID(): string | null {
        return this.Get('JournalEntryID');
    }
    set JournalEntryID(value: string | null) {
        this.Set('JournalEntryID', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Draft
    * * Value List Type: List
    * * Possible Values 
    *   * Draft
    *   * Posted
    * * Description: Draft | Posted. Orders.RecordProgress writes Posted rows; a Posted row is immutable (trigger). Draft is reserved for an observation saved before it is posted.
    */
    get Status(): 'Draft' | 'Posted' {
        return this.Get('Status');
    }
    set Status(value: 'Draft' | 'Posted') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: SupersedesMeasurementID
    * * Display Name: Supersedes Measurement ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Line Progress Measurements (vwOrderLineProgressMeasurements.ID)
    * * Description: The posted observation this row replaces. Set only by Orders.RecordProgress for a user holding MJ.BizApps.Orders.Progress.Supersede. The replaced row is not edited: its recognition is reversed by ReversalJournalEntryID and it stops counting as the line's last observation. At most one row may supersede any observation.
    */
    get SupersedesMeasurementID(): string | null {
        return this.Get('SupersedesMeasurementID');
    }
    set SupersedesMeasurementID(value: string | null) {
        this.Set('SupersedesMeasurementID', value);
    }

    /**
    * * Field Name: ReversalJournalEntryID
    * * Display Name: Reversal Journal Entry ID
    * * SQL Data Type: uniqueidentifier
    * * Description: Soft reference into accounting: the entry reversing the superseded observation's recognition. Dated on that observation's MeasurementDate, so the revenue it recognised nets to zero on that date, unless that date is on or before the company's AccountingCompanyProfile.BooksClosedThroughDate; then on the first day after it. The Deferred/Unbilled split follows the line's billing at the time of the supersede. NULL when this row supersedes nothing, or when the superseded observation posted no entry.
    */
    get ReversalJournalEntryID(): string | null {
        return this.Get('ReversalJournalEntryID');
    }
    set ReversalJournalEntryID(value: string | null) {
        this.Set('ReversalJournalEntryID', value);
    }

    /**
    * * Field Name: SourceRecordUUID
    * * Display Name: Source Record UUID
    * * SQL Data Type: uniqueidentifier
    */
    get SourceRecordUUID(): string | null {
        return this.Get('SourceRecordUUID');
    }

    /**
    * * Field Name: AttestedByUser
    * * Display Name: Attested By User
    * * SQL Data Type: nvarchar(100)
    */
    get AttestedByUser(): string | null {
        return this.Get('AttestedByUser');
    }

    /**
    * * Field Name: SourceEntity
    * * Display Name: Source Entity
    * * SQL Data Type: nvarchar(255)
    */
    get SourceEntity(): string | null {
        return this.Get('SourceEntity');
    }
}


/**
 * MJ_BizApps_Orders: Order Lines - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderLine
 * * Base View: vwOrderLines
 * * @description A line item on an order. Line amount = Quantity * UnitPrice. Each line books its OWN journal entry at Confirm (D10) in the line's company.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Lines')
export class mjBizAppsOrdersOrderLineEntity extends BaseEntity<mjBizAppsOrdersOrderLineEntityType> {

  /**
  * Related records: MJ_BizApps_Orders: Order Line Choices
  *
  * Loads, validates and persists as one unit with this MJ_BizApps_Orders: Order Lines record — see
  * guides/TRANSACTIONS_AND_BATCHING_GUIDE.md. Declared by the RelatedRecordCollection metadata on
  * the 'MJ_BizApps_Orders: Order Lines → MJ_BizApps_Orders: Order Line Choices' relationship; edit that row, not this file.
  *
  */
  public readonly Choices = this.DeclareRelatedRecords<mjBizAppsOrdersOrderLineChoiceEntity>({
      Name: 'Choices',
        RelatedEntity: 'MJ_BizApps_Orders: Order Line Choices',
        RelatedEntityJoinField: 'OrderLineID',
        OrderBy: 'GroupKey ASC, OptionValue ASC',
        Load: 'explicit',
        OnRemove: 'delete',
        Source: 'database',
  });

    /**
    * Loads the MJ_BizApps_Orders: Order Lines record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Lines record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderLineEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Lines entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * DiscountAmount: Discount amount must be zero or greater to prevent invalid negative values from being applied.
    * * DiscountPct: Discount percentage must be a value between 0 and 1 (inclusive), representing a range of 0% to 100%.
    * * Quantity: The quantity specified for the line item must not be zero.
    * * ShipToAddressSnapshot: If a ship-to address snapshot is provided, it must be formatted as a valid JSON string.
    * * UnitPrice: The unit price for any item must be zero or greater. Negative prices are not allowed.
    * * Table-Level: When a credit memo amount is specified, it must be zero or greater and must reference the order line being reversed.
    * * Table-Level: Dimension and Dimension Value must either both be specified or both be left blank to ensure complete dimension tracking.
    * * Table-Level: An order line cannot be its own parent. If a parent order line is specified, it must refer to a different order line.
    * * Table-Level: If an order line's quantity is marked as overridden, it must be associated with a parent order line.
    * * Table-Level: Rollup parent order lines cannot have discount, charge, or tax amounts; those values must all be zero when IsRollupParent is enabled.
    * * Table-Level: When a schedule reduction is specified, it must be zero or greater and the order line must reference an original order line that it reverses.
    * * Table-Level: If both the service period start and end dates are provided, the end date must be on or after the start date.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateDiscountAmountGreaterThanOrEqualToZero(result);
        this.ValidateDiscountPctRange(result);
        this.ValidateQuantityNotZero(result);
        this.ValidateShipToAddressSnapshotFormat(result);
        this.ValidateUnitPriceIsNonNegative(result);
        this.ValidateCreditMemoAmountAndReversesOrderLine(result);
        this.ValidateDimensionAndDimensionValuePair(result);
        this.ValidateParentOrderLineIDNotEqualToID(result);
        this.ValidateParentOrderLineRequiredWhenQuantityOverridden(result);
        this.ValidateRollupParentAmounts(result);
        this.ValidateScheduleReductionAndReversesOrderLine(result);
        this.ValidateServicePeriodEndAfterStart(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Discount amount must be zero or greater to prevent invalid negative values from being applied.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDiscountAmountGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.DiscountAmount != null && this.DiscountAmount < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"DiscountAmount",
    			"Discount amount cannot be negative.",
    			this.DiscountAmount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Discount percentage must be a value between 0 and 1 (inclusive), representing a range of 0% to 100%.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDiscountPctRange(result: ValidationResult) {
    	if (this.DiscountPct != null && (this.DiscountPct < 0 || this.DiscountPct > 1)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"DiscountPct",
    			"Discount percentage must be between 0 and 1 (inclusive).",
    			this.DiscountPct,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The quantity specified for the line item must not be zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateQuantityNotZero(result: ValidationResult) {
    	if (this.Quantity !== null && this.Quantity === 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Quantity",
    			"Quantity cannot be zero. Please specify a positive or negative quantity.",
    			this.Quantity,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If a ship-to address snapshot is provided, it must be formatted as a valid JSON string.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateShipToAddressSnapshotFormat(result: ValidationResult) {
    	if (this.ShipToAddressSnapshot != null && this.ShipToAddressSnapshot.trim() !== "") {
    		try {
    			JSON.parse(this.ShipToAddressSnapshot);
    		} catch (e) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ShipToAddressSnapshot",
    				"Ship to address snapshot must be formatted as a valid JSON string.",
    				this.ShipToAddressSnapshot,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * The unit price for any item must be zero or greater. Negative prices are not allowed.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateUnitPriceIsNonNegative(result: ValidationResult) {
    	if (this.UnitPrice != null && this.UnitPrice < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"UnitPrice",
    			"Unit price must be greater than or equal to 0.",
    			this.UnitPrice,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When a credit memo amount is specified, it must be zero or greater and must reference the order line being reversed.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateCreditMemoAmountAndReversesOrderLine(result: ValidationResult) {
    	if (this.CreditMemoAmount != null) {
    		if (this.CreditMemoAmount < 0) {
    			result.Errors.push(new ValidationErrorInfo(
    				"CreditMemoAmount",
    				"Credit memo amount must be zero or greater.",
    				this.CreditMemoAmount,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.ReversesOrderLineID == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ReversesOrderLineID",
    				"A reversed order line must be specified when a credit memo amount is provided.",
    				this.ReversesOrderLineID,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Dimension and Dimension Value must either both be specified or both be left blank to ensure complete dimension tracking.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDimensionAndDimensionValuePair(result: ValidationResult) {
    	if ((this.DimensionID != null && this.DimensionValueID == null) || (this.DimensionID == null && this.DimensionValueID != null)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"DimensionID",
    			"Dimension and Dimension Value must either both be specified or both be left blank.",
    			this.DimensionID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * An order line cannot be its own parent. If a parent order line is specified, it must refer to a different order line.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateParentOrderLineIDNotEqualToID(result: ValidationResult) {
    	if (this.ParentOrderLineID != null && UUIDsEqual(this.ParentOrderLineID, this.ID)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ParentOrderLineID",
    			"An order line cannot refer to itself as its parent.",
    			this.ParentOrderLineID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If an order line's quantity is marked as overridden, it must be associated with a parent order line.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateParentOrderLineRequiredWhenQuantityOverridden(result: ValidationResult) {
    	if (this.IsQuantityOverridden && this.ParentOrderLineID == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ParentOrderLineID",
    			"A Parent Order Line must be specified when the quantity is overridden.",
    			this.ParentOrderLineID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Rollup parent order lines cannot have discount, charge, or tax amounts; those values must all be zero when IsRollupParent is enabled.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRollupParentAmounts(result: ValidationResult) {
    	if (this.IsRollupParent && (this.DiscountAmount !== 0 || this.ChargeAmount !== 0 || this.LineTax !== 0)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"IsRollupParent",
    			"Rollup parent order lines cannot have discount, charge, or tax amounts.",
    			this.IsRollupParent,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When a schedule reduction is specified, it must be zero or greater and the order line must reference an original order line that it reverses.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateScheduleReductionAndReversesOrderLine(result: ValidationResult) {
    	if (this.ScheduleReduction != null && (this.ScheduleReduction < 0 || this.ReversesOrderLineID == null)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ScheduleReduction",
    			"Schedule reduction must be zero or greater and requires a reversed order line.",
    			this.ScheduleReduction,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If both the service period start and end dates are provided, the end date must be on or after the start date.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateServicePeriodEndAfterStart(result: ValidationResult) {
    	if (this.ServicePeriodStart != null && this.ServicePeriodEnd != null) {
    		if (this.ServicePeriodEnd < this.ServicePeriodStart) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ServicePeriodEnd",
    				"The service period end date must be on or after the service period start date.",
    				this.ServicePeriodEnd,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: ProductID
    * * Display Name: Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get ProductID(): string {
        return this.Get('ProductID');
    }
    set ProductID(value: string) {
        this.Set('ProductID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: Denormalized stamp of the product's company at line save (D6): perf/reporting + temporal integrity — records who owned the product at transaction time. Derived from Product.CompanyID, never authored. FK to __mj.Company.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: LineNumber
    * * Display Name: Line Number
    * * SQL Data Type: int
    * * Description: Order-scoped line sequence (1..n), unique within the order.
    */
    get LineNumber(): number {
        return this.Get('LineNumber');
    }
    set LineNumber(value: number) {
        this.Set('LineNumber', value);
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Quantity ordered (> 0).
    */
    get Quantity(): number {
        return this.Get('Quantity');
    }
    set Quantity(value: number) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: UnitPrice
    * * Display Name: Unit Price
    * * SQL Data Type: decimal(19, 4)
    * * Description: Unit price (>= 0). Multiplied by Quantity to get the line amount booked to revenue.
    */
    get UnitPrice(): number {
        return this.Get('UnitPrice');
    }
    set UnitPrice(value: number) {
        this.Set('UnitPrice', value);
    }

    /**
    * * Field Name: ProductPriceID
    * * Display Name: Product Price Rule
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Prices (vwProductPrices.ID)
    * * Description: Which price RULE produced UnitPrice. UnitPrice still stamps; this records why, so a disputed invoice can be traced back to the rule that priced it. NULL when the caller supplied the price directly, which remains valid.
    */
    get ProductPriceID(): string | null {
        return this.Get('ProductPriceID');
    }
    set ProductPriceID(value: string | null) {
        this.Set('ProductPriceID', value);
    }

    /**
    * * Field Name: DiscountPct
    * * Display Name: Discount Percentage
    * * SQL Data Type: decimal(7, 4)
    * * Default Value: 0
    * * Description: Line discount as a fraction (0 to 1; e.g. 0.10 = ten percent off). Applied in LineTotalNet = Quantity * UnitPrice * (1 - DiscountPct).
    */
    get DiscountPct(): number {
        return this.Get('DiscountPct');
    }
    set DiscountPct(value: number) {
        this.Set('DiscountPct', value);
    }

    /**
    * * Field Name: DiscountAmount
    * * Display Name: Discount Amount
    * * SQL Data Type: decimal(19, 4)
    * * Default Value: 0
    * * Description: Absolute discount on this line, in currency. Separate from DiscountPct because a percentage cannot express an ALLOCATED share exactly - a 50.00 order-level promotion split across a 333.33 line is 0.15000015 as a fraction, and DiscountPct's 4dp scale would round it into a total that no longer sums to the promotion. Promotions and manual discounts land here; DiscountPct stays for a negotiated percentage concession, and a line may carry both.
    */
    get DiscountAmount(): number {
        return this.Get('DiscountAmount');
    }
    set DiscountAmount(value: number) {
        this.Set('DiscountAmount', value);
    }

    /**
    * * Field Name: LineTotalNet
    * * Display Name: Line Total Net
    * * SQL Data Type: decimal(18, 2)
    * * Description: Engine-computed stored net line total = (Quantity * UnitPrice * (1 - DiscountPct)) - DiscountAmount, floored at zero. Frozen after Confirm.
    */
    get LineTotalNet(): number | null {
        return this.Get('LineTotalNet');
    }
    set LineTotalNet(value: number | null) {
        this.Set('LineTotalNet', value);
    }

    /**
    * * Field Name: ChargeAmount
    * * Display Name: Charge Amount
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: Non-tax charges allocated to this line - shipping, handling, surcharges (D71). Tax keeps its own LineTax column because tax is reported, remitted and audited separately everywhere, even though both are charges to the engine that computes them.
    */
    get ChargeAmount(): number {
        return this.Get('ChargeAmount');
    }
    set ChargeAmount(value: number) {
        this.Set('ChargeAmount', value);
    }

    /**
    * * Field Name: LineTax
    * * Display Name: Line Tax
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: Tax amount for this line. 0 until the tax subsystem lands (O4).
    */
    get LineTax(): number {
        return this.Get('LineTax');
    }
    set LineTax(value: number) {
        this.Set('LineTax', value);
    }

    /**
    * * Field Name: LineTotalGross
    * * Display Name: Line Total Gross
    * * SQL Data Type: decimal(18, 2)
    * * Description: Engine-computed stored gross line total = LineTotalNet + LineTax + ChargeAmount. Frozen after Confirm.
    */
    get LineTotalGross(): number | null {
        return this.Get('LineTotalGross');
    }
    set LineTotalGross(value: number | null) {
        this.Set('LineTotalGross', value);
    }

    /**
    * * Field Name: ShipToAddressID
    * * Display Name: Ship To Address
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    */
    get ShipToAddressID(): string | null {
        return this.Get('ShipToAddressID');
    }
    set ShipToAddressID(value: string | null) {
        this.Set('ShipToAddressID', value);
    }

    /**
    * * Field Name: ShipToOrganizationID
    * * Display Name: Ship To Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    */
    get ShipToOrganizationID(): string | null {
        return this.Get('ShipToOrganizationID');
    }
    set ShipToOrganizationID(value: string | null) {
        this.Set('ShipToOrganizationID', value);
    }

    /**
    * * Field Name: ShipToPersonID
    * * Display Name: Ship To Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get ShipToPersonID(): string | null {
        return this.Get('ShipToPersonID');
    }
    set ShipToPersonID(value: string | null) {
        this.Set('ShipToPersonID', value);
    }

    /**
    * * Field Name: RenewsSubscriptionID
    * * Display Name: Renews Subscription
    * * SQL Data Type: uniqueidentifier
    */
    get RenewsSubscriptionID(): string | null {
        return this.Get('RenewsSubscriptionID');
    }
    set RenewsSubscriptionID(value: string | null) {
        this.Set('RenewsSubscriptionID', value);
    }

    /**
    * * Field Name: ServicePeriodStart
    * * Display Name: Service Period Start
    * * SQL Data Type: date
    * * Description: Start of the service period for Deferred products (UPD-2 service-period recognition shape). Nullable.
    */
    get ServicePeriodStart(): Date | null {
        return this.Get('ServicePeriodStart');
    }
    set ServicePeriodStart(value: Date | null) {
        this.Set('ServicePeriodStart', value);
    }

    /**
    * * Field Name: ServicePeriodEnd
    * * Display Name: Service Period End
    * * SQL Data Type: date
    * * Description: End of the service period for Deferred products (>= ServicePeriodStart). Nullable.
    */
    get ServicePeriodEnd(): Date | null {
        return this.Get('ServicePeriodEnd');
    }
    set ServicePeriodEnd(value: Date | null) {
        this.Set('ServicePeriodEnd', value);
    }

    /**
    * * Field Name: FulfillmentStatus
    * * Display Name: Fulfillment Status
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Fulfilled
    *   * Pending
    *   * Returned
    * * Description: Pending | Fulfilled | Returned. NULL when the product type does not require fulfillment. The one line column a Fulfiller may change on Confirmed+ orders (trigger carve-out).
    */
    get FulfillmentStatus(): 'Fulfilled' | 'Pending' | 'Returned' | null {
        return this.Get('FulfillmentStatus');
    }
    set FulfillmentStatus(value: 'Fulfilled' | 'Pending' | 'Returned' | null) {
        this.Set('FulfillmentStatus', value);
    }

    /**
    * * Field Name: ReversesOrderLineID
    * * Display Name: Reverses Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get ReversesOrderLineID(): string | null {
        return this.Get('ReversesOrderLineID');
    }
    set ReversesOrderLineID(value: string | null) {
        this.Set('ReversesOrderLineID', value);
    }

    /**
    * * Field Name: SourceBundleProductID
    * * Display Name: Source Bundle Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get SourceBundleProductID(): string | null {
        return this.Get('SourceBundleProductID');
    }
    set SourceBundleProductID(value: string | null) {
        this.Set('SourceBundleProductID', value);
    }

    /**
    * * Field Name: ParentOrderLineID
    * * Display Name: Parent Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: The bundle line this component was expanded from (D45). NULL on ordinary lines. Distinct from SourceBundleProductID, which names the bundle PRODUCT and therefore cannot tell two instances of the same bundle apart on one order. One level only: a component may not itself be a parent.
    */
    get ParentOrderLineID(): string | null {
        return this.Get('ParentOrderLineID');
    }
    set ParentOrderLineID(value: string | null) {
        this.Set('ParentOrderLineID', value);
    }

    /**
    * * Field Name: IsRollupParent
    * * Display Name: Is Rollup Parent
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: TRUE on an expanded bundle's parent line. The parent is customer-facing and contributes ZERO to every rollup - subtotal, tax base, charge base, discount base, GL - because the bundle price is allocated down to its children. Set by the expansion path, never authored.
    */
    get IsRollupParent(): boolean {
        return this.Get('IsRollupParent');
    }
    set IsRollupParent(value: boolean) {
        this.Set('IsRollupParent', value);
    }

    /**
    * * Field Name: IsQuantityOverridden
    * * Display Name: Is Quantity Overridden
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: TRUE when a child's quantity was hand-edited, detaching it from the parent quantity ripple. Without it, bumping the bundle quantity would silently overwrite a deliberate correction.
    */
    get IsQuantityOverridden(): boolean {
        return this.Get('IsQuantityOverridden');
    }
    set IsQuantityOverridden(value: boolean) {
        this.Set('IsQuantityOverridden', value);
    }

    /**
    * * Field Name: SubscriptionID
    * * Display Name: Subscription
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)
    */
    get SubscriptionID(): string | null {
        return this.Get('SubscriptionID');
    }
    set SubscriptionID(value: string | null) {
        this.Set('SubscriptionID', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(500)
    * * Description: Optional free-text description for the line.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: JournalEntryID
    * * Display Name: Journal Entry
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Journal Entries (vwJournalEntries.ID)
    * * Description: FK to the __mj_BizAppsAccounting.JournalEntry booked for THIS line at Confirm. NULL until booked; NULL->value once, never cleared or replaced (trigger). The order's journal entry is the aggregate of its lines' JEs.
    */
    get JournalEntryID(): string | null {
        return this.Get('JournalEntryID');
    }
    set JournalEntryID(value: string | null) {
        this.Set('JournalEntryID', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PriceOverridden
    * * Display Name: Price Overridden
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: 1 when UnitPrice was set by a staff override (named list pick or typed amount) rather than the pricing engine. 0 is the engine price.
    */
    get PriceOverridden(): boolean {
        return this.Get('PriceOverridden');
    }
    set PriceOverridden(value: boolean) {
        this.Set('PriceOverridden', value);
    }

    /**
    * * Field Name: PriceOverrideReason
    * * Display Name: Override Explanation
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Why this line's price was moved off the default. Required when PriceOverridden is set: a save that flags the price as overridden and gives no reason is refused. NULL when the price is the default.
    */
    get PriceOverrideReason(): string | null {
        return this.Get('PriceOverrideReason');
    }
    set PriceOverrideReason(value: string | null) {
        this.Set('PriceOverrideReason', value);
    }

    /**
    * * Field Name: DimensionID
    * * Display Name: Dimension ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimensions (vwDimensions.ID)
    * * Description: The GL dimension this line is tagged on — the analysis axis, from __mj_BizAppsAccounting.Dimension. NULL leaves the line untagged, which books a valid entry that simply cannot be reported on by dimension. Set together with DimensionValueID (CK_OrderLine_DimensionPair).
    */
    get DimensionID(): string | null {
        return this.Get('DimensionID');
    }
    set DimensionID(value: string | null) {
        this.Set('DimensionID', value);
    }

    /**
    * * Field Name: DimensionValueID
    * * Display Name: Dimension Value ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Dimension Values (vwDimensionValues.ID)
    * * Description: The value of DimensionID this line is tagged with, from __mj_BizAppsAccounting.DimensionValue. Carried with DimensionID onto every journal entry line the order line produces. Set together with DimensionID (CK_OrderLine_DimensionPair).
    */
    get DimensionValueID(): string | null {
        return this.Get('DimensionValueID');
    }
    set DimensionValueID(value: string | null) {
        this.Set('DimensionValueID', value);
    }

    /**
    * * Field Name: BilledToDate
    * * Display Name: Billed To Date
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: Cumulative REVENUE of this line invoiced to the customer — its net, what Deferred Revenue or Sales was credited, NOT net plus tax and charges, which credit their own accounts and never touch Deferred. Advanced by each instalment invoice, and by confirm itself for a line with no payment schedule, inside the same transaction that books the entry (D92). Same basis as RecognizedToDate, or the gap between them overstates Deferred by the tax. With RecognizedToDate it gives the line's balance-sheet position: the excess over RecognizedToDate sits in Deferred Revenue. Never derived at read time — the contra account a recognition entry debits depends on what has been billed by then, which is not knowable at confirm. Signed: negative on a reversal line (Quantity < 0), so an origin and its reversals net to zero.
    */
    get BilledToDate(): number {
        return this.Get('BilledToDate');
    }
    set BilledToDate(value: number) {
        this.Set('BilledToDate', value);
    }

    /**
    * * Field Name: RecognizedToDate
    * * Display Name: Recognized To Date
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: Cumulative revenue recognised on this line, advanced by each recognition entry inside the same transaction that books it (D92). Where it exceeds BilledToDate the difference is a contract asset and sits in Unbilled Receivable — service delivered that the contract does not yet allow us to bill. That is what the standard means by a contract asset, and it is distinct from the future instalments the superseded D89 design parked in the same account. ADVANCED FOR UP-FRONT AND ATTESTED LINES ONLY. A deferred driver stages its monthly releases as forward-dated entries at confirm; those credit Sales on their own dates without passing through rule 2, so they leave this total untouched. A subscription line therefore depends on its instalments being invoiced on time for the gap between the two totals to mean anything. Routing the staged releases through rule 2 is orders #241, parked. Signed: negative on a reversal line (Quantity < 0), so an origin and its reversals net to zero.
    */
    get RecognizedToDate(): number {
        return this.Get('RecognizedToDate');
    }
    set RecognizedToDate(value: number) {
        this.Set('RecognizedToDate', value);
    }

    /**
    * * Field Name: ShipToAddressSnapshot
    * * Display Name: Ship To Address Snapshot
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The line's own ship-to address as it was when the order was first confirmed, in the same JSON shape as OrderHeader.ShipToAddressSnapshot. NULL when the line has no ShipToAddressID of its own, or until the order is confirmed. Written once and never changed (trg_OrderLine_AddressFrozenAfterConfirm, 51016).
    */
    get ShipToAddressSnapshot(): string | null {
        return this.Get('ShipToAddressSnapshot');
    }
    set ShipToAddressSnapshot(value: string | null) {
        this.Set('ShipToAddressSnapshot', value);
    }

    /**
    * * Field Name: SubscriptionAction
    * * Display Name: Subscription Action
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * CreateNew
    *   * ExtendExisting
    * * Description: What to do at confirm when the subscriber already holds an active subscription to this product. ExtendExisting adds a term to that subscription, starting the day after its coverage ends. CreateNew starts a separate subscription on this line's service period. NULL follows the subscription type's ConcurrencyMode. A type that rejects duplicates still refuses CreateNew.
    */
    get SubscriptionAction(): 'CreateNew' | 'ExtendExisting' | null {
        return this.Get('SubscriptionAction');
    }
    set SubscriptionAction(value: 'CreateNew' | 'ExtendExisting' | null) {
        this.Set('SubscriptionAction', value);
    }

    /**
    * * Field Name: AcknowledgesCoverageOverlap
    * * Display Name: Acknowledges Coverage Overlap
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when this line is meant to run alongside coverage the holder already has for another band of the same subscription family. Under ExtendExisting, confirm refuses an overlapping line unless this is set. Ignored under AllowMultiple, which permits the overlap, and under RejectDuplicate, which refuses it regardless.
    */
    get AcknowledgesCoverageOverlap(): boolean {
        return this.Get('AcknowledgesCoverageOverlap');
    }
    set AcknowledgesCoverageOverlap(value: boolean) {
        this.Set('AcknowledgesCoverageOverlap', value);
    }

    /**
    * * Field Name: ExtendedAmount
    * * Display Name: Extended Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: The amount the price rule set for this line before any discount, exactly as the rule computed it. A Flat price that does not divide by the quantity cannot be rebuilt from Quantity x UnitPrice (Flat 100.00 at quantity 3 has a unit price of 33.33), so the line total, the invoice and the journal entry read this instead. NULL when no rule priced the line, such as a stated unit price; Quantity x UnitPrice is then the amount.
    */
    get ExtendedAmount(): number | null {
        return this.Get('ExtendedAmount');
    }
    set ExtendedAmount(value: number | null) {
        this.Set('ExtendedAmount', value);
    }

    /**
    * * Field Name: CoverageOverlapReason
    * * Display Name: Coverage Overlap Reason
    * * SQL Data Type: nvarchar(1000)
    * * Description: Why this line is meant to run alongside coverage the holder already has for another band of the same subscription family. Confirm refuses a line with AcknowledgesCoverageOverlap set when this is blank, and the nightly overlap review shows it beside the acknowledged pair.
    */
    get CoverageOverlapReason(): string | null {
        return this.Get('CoverageOverlapReason');
    }
    set CoverageOverlapReason(value: string | null) {
        this.Set('CoverageOverlapReason', value);
    }

    /**
    * * Field Name: ScheduleReduction
    * * Display Name: Schedule Reduction
    * * SQL Data Type: decimal(18, 2)
    * * Description: On a returning line whose origin is billed by instalment: the returned units' share of what the origin line's instalments had not yet invoiced, tax included. It is taken off those instalments, and the origin's balance and schedule check subtract it from the origin's lines. Set by the server when the return is confirmed. NULL on every other line.
    */
    get ScheduleReduction(): number | null {
        return this.Get('ScheduleReduction');
    }
    set ScheduleReduction(value: number | null) {
        this.Set('ScheduleReduction', value);
    }

    /**
    * * Field Name: CreditMemoAmount
    * * Display Name: Credit Memo Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: On a returning line whose origin is billed by instalment: the credit memo the return booked, the returned units' share of what was invoiced and not yet earned. Zero when nothing was credited. The return order's balance is this, not the value of its lines. Set by the server when the return is confirmed. NULL on every other line.
    */
    get CreditMemoAmount(): number | null {
        return this.Get('CreditMemoAmount');
    }
    set CreditMemoAmount(value: number | null) {
        this.Set('CreditMemoAmount', value);
    }

    /**
    * * Field Name: InvoiceText
    * * Display Name: Invoice Text
    * * SQL Data Type: nvarchar(500)
    * * Description: What the invoice prints for this line, exactly as written, in place of the product name, SKU, description and service period: on our document and as the text of the line sent to the external invoicing rail. Empty means the standard wording. The components of a bundle still print beneath their parent. Credit memos print the product name.
    */
    get InvoiceText(): string | null {
        return this.Get('InvoiceText');
    }
    set InvoiceText(value: string | null) {
        this.Set('InvoiceText', value);
    }

    /**
    * * Field Name: GiftMessage
    * * Display Name: Gift Message
    * * SQL Data Type: nvarchar(1000)
    * * Description: Optional per-line gift message override. When NULL or blank, inherits OrderHeader.GiftMessage.
    */
    get GiftMessage(): string | null {
        return this.Get('GiftMessage');
    }
    set GiftMessage(value: string | null) {
        this.Set('GiftMessage', value);
    }

    /**
    * * Field Name: GiftCardSignature
    * * Display Name: Gift Card Signature
    * * SQL Data Type: nvarchar(250)
    * * Description: Optional per-line gift card signature override. When NULL or blank, inherits OrderHeader.GiftCardSignature.
    */
    get GiftCardSignature(): string | null {
        return this.Get('GiftCardSignature');
    }
    set GiftCardSignature(value: string | null) {
        this.Set('GiftCardSignature', value);
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: Product
    * * Display Name: Product Name
    * * SQL Data Type: nvarchar(200)
    */
    get Product(): string | null {
        return this.Get('Product');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company Name
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: ProductPrice
    * * Display Name: Product Price
    * * SQL Data Type: nvarchar(100)
    */
    get ProductPrice(): string | null {
        return this.Get('ProductPrice');
    }

    /**
    * * Field Name: ShipToOrganization
    * * Display Name: Ship To Organization Name
    * * SQL Data Type: nvarchar(255)
    */
    get ShipToOrganization(): string | null {
        return this.Get('ShipToOrganization');
    }

    /**
    * * Field Name: ShipToPerson
    * * Display Name: Ship To Person Name
    * * SQL Data Type: nvarchar(250)
    */
    get ShipToPerson(): string | null {
        return this.Get('ShipToPerson');
    }

    /**
    * * Field Name: SourceBundleProduct
    * * Display Name: Source Bundle Product Name
    * * SQL Data Type: nvarchar(200)
    */
    get SourceBundleProduct(): string | null {
        return this.Get('SourceBundleProduct');
    }

    /**
    * * Field Name: Subscription
    * * Display Name: Subscription
    * * SQL Data Type: nvarchar(40)
    */
    get Subscription(): string | null {
        return this.Get('Subscription');
    }

    /**
    * * Field Name: JournalEntry
    * * Display Name: Journal Entry Reference
    * * SQL Data Type: nvarchar(40)
    */
    get JournalEntry(): string | null {
        return this.Get('JournalEntry');
    }

    /**
    * * Field Name: Dimension
    * * Display Name: Dimension
    * * SQL Data Type: nvarchar(100)
    */
    get Dimension(): string | null {
        return this.Get('Dimension');
    }

    /**
    * * Field Name: DimensionValue
    * * Display Name: Dimension Value
    * * SQL Data Type: nvarchar(200)
    */
    get DimensionValue(): string | null {
        return this.Get('DimensionValue');
    }

    /**
    * * Field Name: RootParentOrderLineID
    * * Display Name: Root Parent Order Line ID
    * * SQL Data Type: uniqueidentifier
    */
    get RootParentOrderLineID(): string | null {
        return this.Get('RootParentOrderLineID');
    }

    /**
    * * Field Name: ParentOrderLineIDDepth
    * * Display Name: Parent Order Line ID Depth
    * * SQL Data Type: int
    */
    get ParentOrderLineIDDepth(): number | null {
        return this.Get('ParentOrderLineIDDepth');
    }

    /**
    * * Field Name: ParentOrderLineIDPath
    * * Display Name: Parent Order Line ID Path
    * * SQL Data Type: nvarchar(MAX)
    */
    get ParentOrderLineIDPath(): string | null {
        return this.Get('ParentOrderLineIDPath');
    }

    /**
    * * Field Name: ParentOrderLineIDIsLeaf
    * * Display Name: Parent Order Line ID Is Leaf
    * * SQL Data Type: bit
    */
    get ParentOrderLineIDIsLeaf(): boolean | null {
        return this.Get('ParentOrderLineIDIsLeaf');
    }

    /**
    * * Field Name: ParentOrderLineIDChildCount
    * * Display Name: Parent Order Line ID Child Count
    * * SQL Data Type: int
    */
    get ParentOrderLineIDChildCount(): number | null {
        return this.Get('ParentOrderLineIDChildCount');
    }
}


/**
 * MJ_BizApps_Orders: Order Sequences - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderSequence
 * * Base View: vwOrderSequences
 * * @description Global singleton counter (ID=1) minting gap-conscious ORD-{seq} order numbers. Consumed only by the entity server.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Sequences')
export class mjBizAppsOrdersOrderSequenceEntity extends BaseEntity<mjBizAppsOrdersOrderSequenceEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Sequences record from the database
    * @param ID: number - primary key value to load the MJ_BizApps_Orders: Order Sequences record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderSequenceEntity
    * @method
    * @override
    */
    public async Load(ID: number, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Sequences entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * ID: The ID of the record must be exactly 1, ensuring that only a single system configuration record exists in this table.
    * * NextSequenceNumber: The next sequence number must be a positive number greater than zero to ensure proper sequence tracking.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateIdEqualsOne(result);
        this.ValidateNextSequenceNumberGreaterThanZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The ID of the record must be exactly 1, ensuring that only a single system configuration record exists in this table.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    	public ValidateIdEqualsOne(result: ValidationResult) {
    		if (this.ID !== 1) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ID",
    				"The ID for this record must be exactly 1.",
    				this.ID,
    				ValidationErrorType.Failure
    			));
    		}
    	}

    /**
    * The next sequence number must be a positive number greater than zero to ensure proper sequence tracking.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateNextSequenceNumberGreaterThanZero(result: ValidationResult) {
    	if (this.NextSequenceNumber != null && this.NextSequenceNumber <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"NextSequenceNumber",
    			"Next sequence number must be greater than 0.",
    			this.NextSequenceNumber,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: int
    * * Default Value: 1
    */
    get ID(): number {
        return this.Get('ID');
    }
    set ID(value: number) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: NextSequenceNumber
    * * Display Name: Next Sequence Number
    * * SQL Data Type: int
    * * Default Value: 1
    * * Description: The next order sequence number to assign.
    */
    get NextSequenceNumber(): number {
        return this.Get('NextSequenceNumber');
    }
    set NextSequenceNumber(value: number) {
        this.Set('NextSequenceNumber', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Order Shipment Events - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderShipmentEvent
 * * Base View: vwOrderShipmentEvents
 * * @description Deduplicated carrier tracking events ingested from webhooks, polling, manual entry, or system actions.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Shipment Events')
export class mjBizAppsOrdersOrderShipmentEventEntity extends BaseEntity<mjBizAppsOrdersOrderShipmentEventEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Shipment Events record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Shipment Events record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderShipmentEventEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Shipment Events entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * RawPayloadJSON: Raw payload data, when provided, must be valid JSON
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateRawPayloadJSONFormat(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Raw payload data, when provided, must be valid JSON
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRawPayloadJSONFormat(result: ValidationResult) {
    	if (this.RawPayloadJSON != null) {
    		try {
    			JSON.parse(this.RawPayloadJSON);
    		} catch {
    			result.Errors.push(new ValidationErrorInfo(
    				"RawPayloadJSON",
    				"Raw payload must be valid JSON.",
    				this.RawPayloadJSON,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the shipment event.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderShipmentID
    * * Display Name: Order Shipment ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Shipments (vwOrderShipments.ID)
    * * Description: Shipment this tracking event belongs to.
    */
    get OrderShipmentID(): string {
        return this.Get('OrderShipmentID');
    }
    set OrderShipmentID(value: string) {
        this.Set('OrderShipmentID', value);
    }

    /**
    * * Field Name: ShipmentEventTypeID
    * * Display Name: Shipment Event Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Shipment Event Types (vwShipmentEventTypes.ID)
    * * Description: Canonical shipment event type.
    */
    get ShipmentEventTypeID(): string {
        return this.Get('ShipmentEventTypeID');
    }
    set ShipmentEventTypeID(value: string) {
        this.Set('ShipmentEventTypeID', value);
    }

    /**
    * * Field Name: EventAt
    * * Display Name: Event At
    * * SQL Data Type: datetimeoffset
    * * Description: Carrier timestamp of the scan/event.
    */
    get EventAt(): Date {
        return this.Get('EventAt');
    }
    set EventAt(value: Date) {
        this.Set('EventAt', value);
    }

    /**
    * * Field Name: ReceivedAt
    * * Display Name: Received At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: Timestamp when Orders ingested this event.
    */
    get ReceivedAt(): Date {
        return this.Get('ReceivedAt');
    }
    set ReceivedAt(value: Date) {
        this.Set('ReceivedAt', value);
    }

    /**
    * * Field Name: Source
    * * Display Name: Source
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Manual
    *   * Poll
    *   * System
    *   * Webhook
    * * Description: How the event arrived: Webhook, Poll, Manual, or System.
    */
    get Source(): 'Manual' | 'Poll' | 'System' | 'Webhook' {
        return this.Get('Source');
    }
    set Source(value: 'Manual' | 'Poll' | 'System' | 'Webhook') {
        this.Set('Source', value);
    }

    /**
    * * Field Name: CarrierEventKey
    * * Display Name: Carrier Event Key
    * * SQL Data Type: nvarchar(200)
    * * Description: Deterministic deduplication key unique per OrderShipmentID.
    */
    get CarrierEventKey(): string {
        return this.Get('CarrierEventKey');
    }
    set CarrierEventKey(value: string) {
        this.Set('CarrierEventKey', value);
    }

    /**
    * * Field Name: CarrierEventCode
    * * Display Name: Carrier Event Code
    * * SQL Data Type: nvarchar(60)
    * * Description: Raw carrier event code (e.g., FedEx PU, OD, DL, DE).
    */
    get CarrierEventCode(): string | null {
        return this.Get('CarrierEventCode');
    }
    set CarrierEventCode(value: string | null) {
        this.Set('CarrierEventCode', value);
    }

    /**
    * * Field Name: CarrierDescription
    * * Display Name: Carrier Description
    * * SQL Data Type: nvarchar(500)
    * * Description: Carrier human-readable scan description.
    */
    get CarrierDescription(): string | null {
        return this.Get('CarrierDescription');
    }
    set CarrierDescription(value: string | null) {
        this.Set('CarrierDescription', value);
    }

    /**
    * * Field Name: LocationCity
    * * Display Name: Location City
    * * SQL Data Type: nvarchar(100)
    * * Description: Scan location city.
    */
    get LocationCity(): string | null {
        return this.Get('LocationCity');
    }
    set LocationCity(value: string | null) {
        this.Set('LocationCity', value);
    }

    /**
    * * Field Name: LocationStateProvince
    * * Display Name: Location State / Province
    * * SQL Data Type: nvarchar(100)
    * * Description: Scan location state or province.
    */
    get LocationStateProvince(): string | null {
        return this.Get('LocationStateProvince');
    }
    set LocationStateProvince(value: string | null) {
        this.Set('LocationStateProvince', value);
    }

    /**
    * * Field Name: LocationPostalCode
    * * Display Name: Location Postal Code
    * * SQL Data Type: nvarchar(20)
    * * Description: Scan location postal code.
    */
    get LocationPostalCode(): string | null {
        return this.Get('LocationPostalCode');
    }
    set LocationPostalCode(value: string | null) {
        this.Set('LocationPostalCode', value);
    }

    /**
    * * Field Name: LocationCountry
    * * Display Name: Location Country
    * * SQL Data Type: nvarchar(2)
    * * Description: ISO-2 country code of scan location.
    */
    get LocationCountry(): string | null {
        return this.Get('LocationCountry');
    }
    set LocationCountry(value: string | null) {
        this.Set('LocationCountry', value);
    }

    /**
    * * Field Name: SignedBy
    * * Display Name: Signed By
    * * SQL Data Type: nvarchar(200)
    * * Description: Recipient signature name on delivery scan.
    */
    get SignedBy(): string | null {
        return this.Get('SignedBy');
    }
    set SignedBy(value: string | null) {
        this.Set('SignedBy', value);
    }

    /**
    * * Field Name: RawPayloadJSON
    * * Display Name: Raw Payload JSON
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Verbatim secret-free carrier event JSON payload.
    */
    get RawPayloadJSON(): string | null {
        return this.Get('RawPayloadJSON');
    }
    set RawPayloadJSON(value: string | null) {
        this.Set('RawPayloadJSON', value);
    }

    /**
    * * Field Name: RecordedByUserID
    * * Display Name: Recorded By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: User who recorded a Manual event.
    */
    get RecordedByUserID(): string | null {
        return this.Get('RecordedByUserID');
    }
    set RecordedByUserID(value: string | null) {
        this.Set('RecordedByUserID', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderShipment
    * * Display Name: Order Shipment
    * * SQL Data Type: nvarchar(60)
    */
    get OrderShipment(): string | null {
        return this.Get('OrderShipment');
    }

    /**
    * * Field Name: ShipmentEventType
    * * Display Name: Shipment Event Type
    * * SQL Data Type: nvarchar(100)
    */
    get ShipmentEventType(): string | null {
        return this.Get('ShipmentEventType');
    }

    /**
    * * Field Name: RecordedByUser
    * * Display Name: Recorded By User
    * * SQL Data Type: nvarchar(100)
    */
    get RecordedByUser(): string | null {
        return this.Get('RecordedByUser');
    }
}


/**
 * MJ_BizApps_Orders: Order Shipment Lines - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderShipmentLine
 * * Base View: vwOrderShipmentLines
 * * @description Maps quantities of an OrderLine into a specific physical OrderShipment box, supporting multi-box and partial-line fulfillment.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Shipment Lines')
export class mjBizAppsOrdersOrderShipmentLineEntity extends BaseEntity<mjBizAppsOrdersOrderShipmentLineEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Shipment Lines record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Shipment Lines record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderShipmentLineEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Shipment Lines entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Quantity: Quantity must be greater than zero
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateQuantityGreaterThanZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Quantity must be greater than zero
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateQuantityGreaterThanZero(result: ValidationResult) {
    	if (this.Quantity <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Quantity",
    			"Quantity must be greater than zero.",
    			this.Quantity,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the shipment line.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderShipmentID
    * * Display Name: Order Shipment ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Shipments (vwOrderShipments.ID)
    * * Description: Parent physical package.
    */
    get OrderShipmentID(): string {
        return this.Get('OrderShipmentID');
    }
    set OrderShipmentID(value: string) {
        this.Set('OrderShipmentID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: Fulfillable order line packed in this box.
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Quantity of the order line packed in this shipment box (> 0).
    */
    get Quantity(): number {
        return this.Get('Quantity');
    }
    set Quantity(value: number) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderShipment
    * * Display Name: Order Shipment
    * * SQL Data Type: nvarchar(60)
    */
    get OrderShipment(): string | null {
        return this.Get('OrderShipment');
    }
}


/**
 * MJ_BizApps_Orders: Order Shipments - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OrderShipment
 * * Base View: vwOrderShipments
 * * @description A single physical package with one tracking number fulfilling one or more lines of a confirmed order. CarrierChargeAmount is informational only (zero accounting JEs).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Shipments')
export class mjBizAppsOrdersOrderShipmentEntity extends BaseEntity<mjBizAppsOrdersOrderShipmentEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Order Shipments record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Order Shipments record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOrderShipmentEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Order Shipments entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * DimensionsJSON: DimensionsJSON, when provided, must be valid JSON
    * * ShipToAddressSnapshot: The shipping address snapshot must be formatted as valid JSON to ensure address data can be properly parsed.
    * * Table-Level: Attempts and label attempt counts must be zero or greater
    * * Table-Level: When a shipment's status is Delivered, a delivery timestamp must be recorded.
    * * Table-Level: A tracking number is required for all shipments unless the status is Pending, LabelRequested, LabelFailed, CancelRequested, or Cancelled.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateDimensionsJSONIsValidJSON(result);
        this.ValidateShipToAddressSnapshotIsJson(result);
        this.ValidateAttemptsAndLabelAttemptNonNegative(result);
        this.ValidateDeliveredAtWhenStatusIsDelivered(result);
        this.ValidateTrackingNumberRequiredForStatus(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * DimensionsJSON, when provided, must be valid JSON
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDimensionsJSONIsValidJSON(result: ValidationResult) {
    	if (this.DimensionsJSON != null) {
    		try {
    			JSON.parse(this.DimensionsJSON);
    		} catch (e) {
    			result.Errors.push(new ValidationErrorInfo(
    				"DimensionsJSON",
    				"DimensionsJSON must be valid JSON.",
    				this.DimensionsJSON,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * The shipping address snapshot must be formatted as valid JSON to ensure address data can be properly parsed.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateShipToAddressSnapshotIsJson(result: ValidationResult) {
    	if (this.ShipToAddressSnapshot != null) {
    		try {
    			JSON.parse(this.ShipToAddressSnapshot);
    		} catch (e) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ShipToAddressSnapshot",
    				"Ship to address snapshot must be valid JSON.",
    				this.ShipToAddressSnapshot,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Attempts and label attempt counts must be zero or greater
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAttemptsAndLabelAttemptNonNegative(result: ValidationResult) {
    	if (this.Attempts < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Attempts",
    			"Attempts must be zero or greater.",
    			this.Attempts,
    			ValidationErrorType.Failure
    		));
    	}
    	if (this.LabelAttempt < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"LabelAttempt",
    			"Label attempt must be zero or greater.",
    			this.LabelAttempt,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When a shipment's status is Delivered, a delivery timestamp must be recorded.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDeliveredAtWhenStatusIsDelivered(result: ValidationResult) {
    	if (this.Status === 'Delivered' && this.DeliveredAt == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"DeliveredAt",
    			"Delivery timestamp is required when status is Delivered.",
    			this.DeliveredAt,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A tracking number is required for all shipments unless the status is Pending, LabelRequested, LabelFailed, CancelRequested, or Cancelled.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateTrackingNumberRequiredForStatus(result: ValidationResult) {
    	const allowedStatusesWithoutTracking = ["CancelRequested", "Cancelled", "LabelFailed", "LabelRequested", "Pending"];
    	if (!allowedStatusesWithoutTracking.includes(this.Status) && this.TrackingNumber == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"TrackingNumber",
    			"Tracking number is required unless the shipment status is Pending, LabelRequested, LabelFailed, CancelRequested, or Cancelled.",
    			this.TrackingNumber,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the order shipment.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * Description: Confirmed order this package ships for.
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: ShippingProviderAccountID
    * * Display Name: Shipping Provider Account ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Shipping Provider Accounts (vwShippingProviderAccounts.ID)
    * * Description: Company shipping provider account creating and tracking this shipment.
    */
    get ShippingProviderAccountID(): string {
        return this.Get('ShippingProviderAccountID');
    }
    set ShippingProviderAccountID(value: string) {
        this.Set('ShippingProviderAccountID', value);
    }

    /**
    * * Field Name: CarrierCode
    * * Display Name: Carrier Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Actual physical carrier code that moves the box (important when using an aggregator like EasyPost).
    */
    get CarrierCode(): string | null {
        return this.Get('CarrierCode');
    }
    set CarrierCode(value: string | null) {
        this.Set('CarrierCode', value);
    }

    /**
    * * Field Name: PackageSequence
    * * Display Name: Package Sequence
    * * SQL Data Type: int
    * * Description: Stable 1-based box number within the order, printed on packing slips.
    */
    get PackageSequence(): number {
        return this.Get('PackageSequence');
    }
    set PackageSequence(value: number) {
        this.Set('PackageSequence', value);
    }

    /**
    * * Field Name: ServiceLevel
    * * Display Name: Service Level
    * * SQL Data Type: nvarchar(60)
    * * Description: Carrier service code requested for this shipment.
    */
    get ServiceLevel(): string | null {
        return this.Get('ServiceLevel');
    }
    set ServiceLevel(value: string | null) {
        this.Set('ServiceLevel', value);
    }

    /**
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
    * * Description: Current shipment lifecycle status.
    */
    get Status(): 'CancelRequested' | 'Cancelled' | 'Delivered' | 'Exception' | 'InTransit' | 'LabelCreated' | 'LabelFailed' | 'LabelRequested' | 'OutForDelivery' | 'Pending' | 'Returned' {
        return this.Get('Status');
    }
    set Status(value: 'CancelRequested' | 'Cancelled' | 'Delivered' | 'Exception' | 'InTransit' | 'LabelCreated' | 'LabelFailed' | 'LabelRequested' | 'OutForDelivery' | 'Pending' | 'Returned') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: IdempotencyKey
    * * Display Name: Idempotency Key
    * * SQL Data Type: nvarchar(100)
    * * Description: Unique idempotency key (shp:<ID>:<LabelAttempt>) sent to carriers to prevent duplicate labels.
    */
    get IdempotencyKey(): string {
        return this.Get('IdempotencyKey');
    }
    set IdempotencyKey(value: string) {
        this.Set('IdempotencyKey', value);
    }

    /**
    * * Field Name: LabelAttempt
    * * Display Name: Label Attempt
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Increments after a definite carrier refusal so the next attempt uses a new idempotency key.
    */
    get LabelAttempt(): number {
        return this.Get('LabelAttempt');
    }
    set LabelAttempt(value: number) {
        this.Set('LabelAttempt', value);
    }

    /**
    * * Field Name: TrackingNumber
    * * Display Name: Tracking Number
    * * SQL Data Type: nvarchar(60)
    * * Description: Carrier tracking number assigned when the label is created.
    */
    get TrackingNumber(): string | null {
        return this.Get('TrackingNumber');
    }
    set TrackingNumber(value: string | null) {
        this.Set('TrackingNumber', value);
    }

    /**
    * * Field Name: MasterTrackingNumber
    * * Display Name: Master Tracking Number
    * * SQL Data Type: nvarchar(60)
    * * Description: Master tracking number for carrier multi-piece shipments (MPS).
    */
    get MasterTrackingNumber(): string | null {
        return this.Get('MasterTrackingNumber');
    }
    set MasterTrackingNumber(value: string | null) {
        this.Set('MasterTrackingNumber', value);
    }

    /**
    * * Field Name: CarrierShipmentRef
    * * Display Name: Carrier Shipment Ref
    * * SQL Data Type: nvarchar(100)
    * * Description: Carrier-assigned shipment identifier used by CancelLabel / refund APIs.
    */
    get CarrierShipmentRef(): string | null {
        return this.Get('CarrierShipmentRef');
    }
    set CarrierShipmentRef(value: string | null) {
        this.Set('CarrierShipmentRef', value);
    }

    /**
    * * Field Name: LabelFormat
    * * Display Name: Label Format
    * * SQL Data Type: nvarchar(10)
    * * Value List Type: List
    * * Possible Values 
    *   * PDF
    *   * PNG
    *   * ZPL
    * * Description: Format of the generated label: PDF, PNG, or ZPL.
    */
    get LabelFormat(): 'PDF' | 'PNG' | 'ZPL' | null {
        return this.Get('LabelFormat');
    }
    set LabelFormat(value: 'PDF' | 'PNG' | 'ZPL' | null) {
        this.Set('LabelFormat', value);
    }

    /**
    * * Field Name: LabelURL
    * * Display Name: Label URL
    * * SQL Data Type: nvarchar(1000)
    * * Description: Carrier-hosted label download URL when returned by the carrier.
    */
    get LabelURL(): string | null {
        return this.Get('LabelURL');
    }
    set LabelURL(value: string | null) {
        this.Set('LabelURL', value);
    }

    /**
    * * Field Name: LabelFileID
    * * Display Name: Label File ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Files (vwFiles.ID)
    * * Description: MJ: Files record holding the durable stored copy of the shipping label.
    */
    get LabelFileID(): string | null {
        return this.Get('LabelFileID');
    }
    set LabelFileID(value: string | null) {
        this.Set('LabelFileID', value);
    }

    /**
    * * Field Name: PackingSlipFileID
    * * Display Name: Packing Slip File ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Files (vwFiles.ID)
    * * Description: MJ: Files record holding the rendered packing slip.
    */
    get PackingSlipFileID(): string | null {
        return this.Get('PackingSlipFileID');
    }
    set PackingSlipFileID(value: string | null) {
        this.Set('PackingSlipFileID', value);
    }

    /**
    * * Field Name: WeightValue
    * * Display Name: Weight Value
    * * SQL Data Type: decimal(10, 3)
    * * Description: Package weight value.
    */
    get WeightValue(): number | null {
        return this.Get('WeightValue');
    }
    set WeightValue(value: number | null) {
        this.Set('WeightValue', value);
    }

    /**
    * * Field Name: WeightUnit
    * * Display Name: Weight Unit
    * * SQL Data Type: nvarchar(4)
    * * Value List Type: List
    * * Possible Values 
    *   * KG
    *   * LB
    * * Description: Unit of measure for WeightValue: LB or KG.
    */
    get WeightUnit(): 'KG' | 'LB' | null {
        return this.Get('WeightUnit');
    }
    set WeightUnit(value: 'KG' | 'LB' | null) {
        this.Set('WeightUnit', value);
    }

    /**
    * * Field Name: DimensionsJSON
    * * Display Name: Dimensions JSON
    * * SQL Data Type: nvarchar(MAX)
    * * Description: JSON package dimensions {"L":..,"W":..,"H":..,"Unit":"IN"|"CM"}.
    */
    get DimensionsJSON(): string | null {
        return this.Get('DimensionsJSON');
    }
    set DimensionsJSON(value: string | null) {
        this.Set('DimensionsJSON', value);
    }

    /**
    * * Field Name: CarrierChargeAmount
    * * Display Name: Carrier Charge Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: Informational carrier-quoted postage charge; never booked to accounting (per D15).
    */
    get CarrierChargeAmount(): number | null {
        return this.Get('CarrierChargeAmount');
    }
    set CarrierChargeAmount(value: number | null) {
        this.Set('CarrierChargeAmount', value);
    }

    /**
    * * Field Name: ShipToAddressID
    * * Display Name: Ship To Address ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    * * Description: Common Address resolved for this shipment.
    */
    get ShipToAddressID(): string | null {
        return this.Get('ShipToAddressID');
    }
    set ShipToAddressID(value: string | null) {
        this.Set('ShipToAddressID', value);
    }

    /**
    * * Field Name: ShipToAddressSnapshot
    * * Display Name: Ship To Address Snapshot
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Frozen JSON snapshot of the destination address and recipient details; immutable once LabelCreated.
    */
    get ShipToAddressSnapshot(): string {
        return this.Get('ShipToAddressSnapshot');
    }
    set ShipToAddressSnapshot(value: string) {
        this.Set('ShipToAddressSnapshot', value);
    }

    /**
    * * Field Name: ShipToPersonID
    * * Display Name: Ship To Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: Destination recipient Person.
    */
    get ShipToPersonID(): string | null {
        return this.Get('ShipToPersonID');
    }
    set ShipToPersonID(value: string | null) {
        this.Set('ShipToPersonID', value);
    }

    /**
    * * Field Name: ShipToOrganizationID
    * * Display Name: Ship To Organization ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: Destination recipient Organization.
    */
    get ShipToOrganizationID(): string | null {
        return this.Get('ShipToOrganizationID');
    }
    set ShipToOrganizationID(value: string | null) {
        this.Set('ShipToOrganizationID', value);
    }

    /**
    * * Field Name: LabelCreatedAt
    * * Display Name: Label Created At
    * * SQL Data Type: datetimeoffset
    * * Description: Timestamp when the shipping label was created.
    */
    get LabelCreatedAt(): Date | null {
        return this.Get('LabelCreatedAt');
    }
    set LabelCreatedAt(value: Date | null) {
        this.Set('LabelCreatedAt', value);
    }

    /**
    * * Field Name: CarrierAcceptedAt
    * * Display Name: Carrier Accepted At
    * * SQL Data Type: datetimeoffset
    * * Description: First carrier-possession scan timestamp; triggers Orders.FulfillOrderLines.
    */
    get CarrierAcceptedAt(): Date | null {
        return this.Get('CarrierAcceptedAt');
    }
    set CarrierAcceptedAt(value: Date | null) {
        this.Set('CarrierAcceptedAt', value);
    }

    /**
    * * Field Name: ShippedAt
    * * Display Name: Shipped At
    * * SQL Data Type: datetimeoffset
    * * Description: Shipment departure timestamp (CarrierAcceptedAt for carriers, hand-entered for Manual).
    */
    get ShippedAt(): Date | null {
        return this.Get('ShippedAt');
    }
    set ShippedAt(value: Date | null) {
        this.Set('ShippedAt', value);
    }

    /**
    * * Field Name: EstimatedDeliveryAt
    * * Display Name: Estimated Delivery At
    * * SQL Data Type: datetimeoffset
    * * Description: Carrier-estimated delivery timestamp.
    */
    get EstimatedDeliveryAt(): Date | null {
        return this.Get('EstimatedDeliveryAt');
    }
    set EstimatedDeliveryAt(value: Date | null) {
        this.Set('EstimatedDeliveryAt', value);
    }

    /**
    * * Field Name: DeliveredAt
    * * Display Name: Delivered At
    * * SQL Data Type: datetimeoffset
    * * Description: Confirmed delivery timestamp.
    */
    get DeliveredAt(): Date | null {
        return this.Get('DeliveredAt');
    }
    set DeliveredAt(value: Date | null) {
        this.Set('DeliveredAt', value);
    }

    /**
    * * Field Name: SignedBy
    * * Display Name: Signed By
    * * SQL Data Type: nvarchar(200)
    * * Description: Name of the person who signed for delivery.
    */
    get SignedBy(): string | null {
        return this.Get('SignedBy');
    }
    set SignedBy(value: string | null) {
        this.Set('SignedBy', value);
    }

    /**
    * * Field Name: CancelledAt
    * * Display Name: Cancelled At
    * * SQL Data Type: datetimeoffset
    * * Description: Timestamp when the shipment was cancelled or voided.
    */
    get CancelledAt(): Date | null {
        return this.Get('CancelledAt');
    }
    set CancelledAt(value: Date | null) {
        this.Set('CancelledAt', value);
    }

    /**
    * * Field Name: CancelReason
    * * Display Name: Cancel Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Explanation for cancelling this shipment.
    */
    get CancelReason(): string | null {
        return this.Get('CancelReason');
    }
    set CancelReason(value: string | null) {
        this.Set('CancelReason', value);
    }

    /**
    * * Field Name: Attempts
    * * Display Name: Attempts
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Number of carrier label creation attempts.
    */
    get Attempts(): number {
        return this.Get('Attempts');
    }
    set Attempts(value: number) {
        this.Set('Attempts', value);
    }

    /**
    * * Field Name: NextAttemptAt
    * * Display Name: Next Attempt At
    * * SQL Data Type: datetimeoffset
    * * Description: Earliest timestamp for the next automatic retry after a transient carrier error.
    */
    get NextAttemptAt(): Date | null {
        return this.Get('NextAttemptAt');
    }
    set NextAttemptAt(value: Date | null) {
        this.Set('NextAttemptAt', value);
    }

    /**
    * * Field Name: LeaseUntil
    * * Display Name: Lease Until
    * * SQL Data Type: datetimeoffset
    * * Description: Short lease preventing concurrent label/cancel passes from calling the carrier twice.
    */
    get LeaseUntil(): Date | null {
        return this.Get('LeaseUntil');
    }
    set LeaseUntil(value: Date | null) {
        this.Set('LeaseUntil', value);
    }

    /**
    * * Field Name: LastAttemptAt
    * * Display Name: Last Attempt At
    * * SQL Data Type: datetimeoffset
    * * Description: Timestamp of the most recent carrier API attempt.
    */
    get LastAttemptAt(): Date | null {
        return this.Get('LastAttemptAt');
    }
    set LastAttemptAt(value: Date | null) {
        this.Set('LastAttemptAt', value);
    }

    /**
    * * Field Name: LastErrorCode
    * * Display Name: Last Error Code
    * * SQL Data Type: nvarchar(60)
    * * Description: Stable filterable error code (e.g., AddressInvalid, CarrierUnavailable, AuthFailed).
    */
    get LastErrorCode(): string | null {
        return this.Get('LastErrorCode');
    }
    set LastErrorCode(value: string | null) {
        this.Set('LastErrorCode', value);
    }

    /**
    * * Field Name: LastError
    * * Display Name: Last Error
    * * SQL Data Type: nvarchar(2000)
    * * Description: Secret-free diagnostic message from the last failed attempt.
    */
    get LastError(): string | null {
        return this.Get('LastError');
    }
    set LastError(value: string | null) {
        this.Set('LastError', value);
    }

    /**
    * * Field Name: LastTrackedAt
    * * Display Name: Last Tracked At
    * * SQL Data Type: datetimeoffset
    * * Description: Poll watermark recording the last time tracking was polled from the carrier.
    */
    get LastTrackedAt(): Date | null {
        return this.Get('LastTrackedAt');
    }
    set LastTrackedAt(value: Date | null) {
        this.Set('LastTrackedAt', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Internal shipping notes.
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: ShippingProviderAccount
    * * Display Name: Shipping Provider Account
    * * SQL Data Type: nvarchar(200)
    */
    get ShippingProviderAccount(): string | null {
        return this.Get('ShippingProviderAccount');
    }

    /**
    * * Field Name: LabelFile
    * * Display Name: Label File
    * * SQL Data Type: nvarchar(500)
    */
    get LabelFile(): string | null {
        return this.Get('LabelFile');
    }

    /**
    * * Field Name: PackingSlipFile
    * * Display Name: Packing Slip File
    * * SQL Data Type: nvarchar(500)
    */
    get PackingSlipFile(): string | null {
        return this.Get('PackingSlipFile');
    }

    /**
    * * Field Name: ShipToAddress
    * * Display Name: Ship To Address
    * * SQL Data Type: nvarchar(400)
    */
    get ShipToAddress(): string | null {
        return this.Get('ShipToAddress');
    }

    /**
    * * Field Name: ShipToPerson
    * * Display Name: Ship To Person
    * * SQL Data Type: nvarchar(250)
    */
    get ShipToPerson(): string | null {
        return this.Get('ShipToPerson');
    }

    /**
    * * Field Name: ShipToOrganization
    * * Display Name: Ship To Organization
    * * SQL Data Type: nvarchar(255)
    */
    get ShipToOrganization(): string | null {
        return this.Get('ShipToOrganization');
    }
}


/**
 * MJ_BizApps_Orders: Outbound Deliveries - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OutboundDelivery
 * * Base View: vwOutboundDeliveries
 * * @description One outbound event to one registered consumer: whether it has been delivered, and when it will be tried next.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Outbound Deliveries')
export class mjBizAppsOrdersOutboundDeliveryEntity extends BaseEntity<mjBizAppsOrdersOutboundDeliveryEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Outbound Deliveries record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Outbound Deliveries record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOutboundDeliveryEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Outbound Deliveries entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Attempts: The number of attempts must be zero or a positive number.
    * * Table-Level: Ensures that a delivery timestamp is recorded when an event status is 'Delivered', and remains clear when the status is anything else.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAttemptsNonNegative(result);
        this.ValidateDeliveredAtByStatus(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The number of attempts must be zero or a positive number.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAttemptsNonNegative(result: ValidationResult) {
    	if (this.Attempts != null && this.Attempts < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Attempts",
    			"Attempts count cannot be negative.",
    			this.Attempts,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Ensures that a delivery timestamp is recorded when an event status is 'Delivered', and remains clear when the status is anything else.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDeliveredAtByStatus(result: ValidationResult) {
    	if (this.Status === "Delivered" && this.DeliveredAt == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"DeliveredAt",
    			"DeliveredAt timestamp must be provided when Status is 'Delivered'.",
    			this.DeliveredAt,
    			ValidationErrorType.Failure
    		));
    	} else if (this.Status !== "Delivered" && this.DeliveredAt != null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"DeliveredAt",
    			"DeliveredAt timestamp must be empty when Status is not 'Delivered'.",
    			this.DeliveredAt,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: OutboundEventID
    * * Display Name: Outbound Event ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Outbound Events (vwOutboundEvents.ID)
    * * Description: The event being delivered.
    */
    get OutboundEventID(): string {
        return this.Get('OutboundEventID');
    }
    set OutboundEventID(value: string) {
        this.Set('OutboundEventID', value);
    }

    /**
    * * Field Name: ConsumerKey
    * * Display Name: Consumer Key
    * * SQL Data Type: nvarchar(100)
    * * Description: The registration key of the consumer (an OrdersOutboundConsumer subclass).
    */
    get ConsumerKey(): string {
        return this.Get('ConsumerKey');
    }
    set ConsumerKey(value: string) {
        this.Set('ConsumerKey', value);
    }

    /**
    * * Field Name: GatesAccess
    * * Display Name: Gates Access
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when this consumer's delivery decides whether the buyer's access is ready, as declared by the consumer when the event was recorded.
    */
    get GatesAccess(): boolean {
        return this.Get('GatesAccess');
    }
    set GatesAccess(value: boolean) {
        this.Set('GatesAccess', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Pending
    * * Value List Type: List
    * * Possible Values 
    *   * DeadLettered
    *   * Delivered
    *   * Pending
    * * Description: Pending until the consumer accepts it (Delivered), or until DeadlineAt passes without success (DeadLettered). Setting a DeadLettered row back to Pending sends it again.
    */
    get Status(): 'DeadLettered' | 'Delivered' | 'Pending' {
        return this.Get('Status');
    }
    set Status(value: 'DeadLettered' | 'Delivered' | 'Pending') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Attempts
    * * Display Name: Attempts
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: How many times delivery has been tried.
    */
    get Attempts(): number {
        return this.Get('Attempts');
    }
    set Attempts(value: number) {
        this.Set('Attempts', value);
    }

    /**
    * * Field Name: NextAttemptAt
    * * Display Name: Next Attempt At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: The earliest time the dispatcher tries this row again.
    */
    get NextAttemptAt(): Date {
        return this.Get('NextAttemptAt');
    }
    set NextAttemptAt(value: Date) {
        this.Set('NextAttemptAt', value);
    }

    /**
    * * Field Name: DeadlineAt
    * * Display Name: Deadline At
    * * SQL Data Type: datetimeoffset
    * * Description: After this time a failed attempt dead-letters the row instead of scheduling another.
    */
    get DeadlineAt(): Date {
        return this.Get('DeadlineAt');
    }
    set DeadlineAt(value: Date) {
        this.Set('DeadlineAt', value);
    }

    /**
    * * Field Name: LeaseUntil
    * * Display Name: Lease Until
    * * SQL Data Type: datetimeoffset
    * * Description: Set while a dispatcher pass holds the row, so another pass does not send it at the same time. A lease that runs out frees the row.
    */
    get LeaseUntil(): Date | null {
        return this.Get('LeaseUntil');
    }
    set LeaseUntil(value: Date | null) {
        this.Set('LeaseUntil', value);
    }

    /**
    * * Field Name: LastAttemptAt
    * * Display Name: Last Attempt At
    * * SQL Data Type: datetimeoffset
    * * Description: When delivery was last tried.
    */
    get LastAttemptAt(): Date | null {
        return this.Get('LastAttemptAt');
    }
    set LastAttemptAt(value: Date | null) {
        this.Set('LastAttemptAt', value);
    }

    /**
    * * Field Name: LastError
    * * Display Name: Last Error
    * * SQL Data Type: nvarchar(2000)
    * * Description: The consumer's error from the last failed attempt.
    */
    get LastError(): string | null {
        return this.Get('LastError');
    }
    set LastError(value: string | null) {
        this.Set('LastError', value);
    }

    /**
    * * Field Name: DeliveredAt
    * * Display Name: Delivered At
    * * SQL Data Type: datetimeoffset
    * * Description: When the consumer accepted the event.
    */
    get DeliveredAt(): Date | null {
        return this.Get('DeliveredAt');
    }
    set DeliveredAt(value: Date | null) {
        this.Set('DeliveredAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Outbound Events - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: OutboundEvent
 * * Base View: vwOutboundEvents
 * * @description An event Orders tells registered consumers about: an order confirmed, or an entitlement grant's status changed. Written in the same transaction as the change, so it exists exactly when the change committed. Its ID is the stable event id consumers dedupe on.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Outbound Events')
export class mjBizAppsOrdersOutboundEventEntity extends BaseEntity<mjBizAppsOrdersOutboundEventEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Outbound Events record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Outbound Events record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersOutboundEventEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Outbound Events entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: Events must have a valid event type and the required associated records: OrderConfirmed events require an order header, GrantStatusChanged events require an entitlement grant, and ShipmentStatusChanged events require both an order shipment and an order header.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateEventTypeAndRequiredReferences(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Events must have a valid event type and the required associated records: OrderConfirmed events require an order header, GrantStatusChanged events require an entitlement grant, and ShipmentStatusChanged events require both an order shipment and an order header.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEventTypeAndRequiredReferences(result: ValidationResult) {
    	const isOrderConfirmedValid = this.EventType === 'OrderConfirmed' && this.OrderHeaderID != null;
    	const isGrantStatusChangedValid = this.EventType === 'GrantStatusChanged' && this.EntitlementGrantID != null;
    	const isShipmentStatusChangedValid = this.EventType === 'ShipmentStatusChanged' && this.OrderShipmentID != null && this.OrderHeaderID != null;
    
    	if (!isOrderConfirmedValid && !isGrantStatusChangedValid && !isShipmentStatusChangedValid) {
    		result.Errors.push(new ValidationErrorInfo(
    			"EventType",
    			"Event type must be OrderConfirmed (with OrderHeaderID), GrantStatusChanged (with EntitlementGrantID), or ShipmentStatusChanged (with both OrderShipmentID and OrderHeaderID).",
    			this.EventType,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: EventType
    * * Display Name: Event Type
    * * SQL Data Type: nvarchar(40)
    * * Value List Type: List
    * * Possible Values 
    *   * GrantStatusChanged
    *   * OrderConfirmed
    *   * ShipmentStatusChanged
    * * Description: OrderConfirmed (first confirmation of an order, renewals included) or GrantStatusChanged (a grant created, or its Status changed).
    */
    get EventType(): 'GrantStatusChanged' | 'OrderConfirmed' | 'ShipmentStatusChanged' {
        return this.Get('EventType');
    }
    set EventType(value: 'GrantStatusChanged' | 'OrderConfirmed' | 'ShipmentStatusChanged') {
        this.Set('EventType', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * Description: The order the event is about. Set on both event types, so deliveries can be read by order.
    */
    get OrderHeaderID(): string | null {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string | null) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: EntitlementGrantID
    * * Display Name: Entitlement Grant ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Entitlement Grants (vwEntitlementGrants.ID)
    * * Description: The grant a GrantStatusChanged event is about. NULL for OrderConfirmed.
    */
    get EntitlementGrantID(): string | null {
        return this.Get('EntitlementGrantID');
    }
    set EntitlementGrantID(value: string | null) {
        this.Set('EntitlementGrantID', value);
    }

    /**
    * * Field Name: PayloadJSON
    * * Display Name: Payload JSON
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The event as consumers receive it, fixed when the event was recorded.
    */
    get PayloadJSON(): string {
        return this.Get('PayloadJSON');
    }
    set PayloadJSON(value: string) {
        this.Set('PayloadJSON', value);
    }

    /**
    * * Field Name: OccurredAt
    * * Display Name: Occurred At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: When the change that caused the event was saved.
    */
    get OccurredAt(): Date {
        return this.Get('OccurredAt');
    }
    set OccurredAt(value: Date) {
        this.Set('OccurredAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderShipmentID
    * * Display Name: Order Shipment ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Shipments (vwOrderShipments.ID)
    * * Description: The shipment a ShipmentStatusChanged event is about. NULL for OrderConfirmed and GrantStatusChanged.
    */
    get OrderShipmentID(): string | null {
        return this.Get('OrderShipmentID');
    }
    set OrderShipmentID(value: string | null) {
        this.Set('OrderShipmentID', value);
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: OrderShipment
    * * Display Name: Order Shipment
    * * SQL Data Type: nvarchar(60)
    */
    get OrderShipment(): string | null {
        return this.Get('OrderShipment');
    }
}


/**
 * MJ_BizApps_Orders: Payment Details - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentDetail
 * * Base View: vwPaymentDetails
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Details')
export class mjBizAppsOrdersPaymentDetailEntity extends BaseEntity<mjBizAppsOrdersPaymentDetailEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Details record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Details record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentDetailEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Payment Details entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * ExpiryMonth: Expiry month must be a valid month number between 1 and 12 when provided.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateExpiryMonthRange(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Expiry month must be a valid month number between 1 and 12 when provided.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateExpiryMonthRange(result: ValidationResult) {
    	if (this.ExpiryMonth != null && (this.ExpiryMonth < 1 || this.ExpiryMonth > 12)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ExpiryMonth",
    			"Expiry month must be between 1 and 12.",
    			this.ExpiryMonth,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: PaymentTypeID
    * * Display Name: Payment Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Types (vwPaymentTypes.ID)
    */
    get PaymentTypeID(): string {
        return this.Get('PaymentTypeID');
    }
    set PaymentTypeID(value: string) {
        this.Set('PaymentTypeID', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    */
    get PaymentProviderID(): string | null {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string | null) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: SourceCustomerPaymentMethodID
    * * Display Name: Customer Payment Method
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Customer Payment Methods (vwCustomerPaymentMethods.ID)
    */
    get SourceCustomerPaymentMethodID(): string | null {
        return this.Get('SourceCustomerPaymentMethodID');
    }
    set SourceCustomerPaymentMethodID(value: string | null) {
        this.Set('SourceCustomerPaymentMethodID', value);
    }

    /**
    * * Field Name: ProviderCustomerRef
    * * Display Name: Provider Customer Reference
    * * SQL Data Type: nvarchar(100)
    */
    get ProviderCustomerRef(): string | null {
        return this.Get('ProviderCustomerRef');
    }
    set ProviderCustomerRef(value: string | null) {
        this.Set('ProviderCustomerRef', value);
    }

    /**
    * * Field Name: ProviderInstrumentRef
    * * Display Name: Provider Instrument Reference
    * * SQL Data Type: nvarchar(100)
    */
    get ProviderInstrumentRef(): string | null {
        return this.Get('ProviderInstrumentRef');
    }
    set ProviderInstrumentRef(value: string | null) {
        this.Set('ProviderInstrumentRef', value);
    }

    /**
    * * Field Name: Brand
    * * Display Name: Brand
    * * SQL Data Type: nvarchar(40)
    */
    get Brand(): string | null {
        return this.Get('Brand');
    }
    set Brand(value: string | null) {
        this.Set('Brand', value);
    }

    /**
    * * Field Name: Last4
    * * Display Name: Last 4 Digits
    * * SQL Data Type: char(4)
    */
    get Last4(): string | null {
        return this.Get('Last4');
    }
    set Last4(value: string | null) {
        this.Set('Last4', value);
    }

    /**
    * * Field Name: ExpiryMonth
    * * Display Name: Expiry Month
    * * SQL Data Type: int
    */
    get ExpiryMonth(): number | null {
        return this.Get('ExpiryMonth');
    }
    set ExpiryMonth(value: number | null) {
        this.Set('ExpiryMonth', value);
    }

    /**
    * * Field Name: ExpiryYear
    * * Display Name: Expiry Year
    * * SQL Data Type: int
    */
    get ExpiryYear(): number | null {
        return this.Get('ExpiryYear');
    }
    set ExpiryYear(value: number | null) {
        this.Set('ExpiryYear', value);
    }

    /**
    * * Field Name: HolderName
    * * Display Name: Holder Name
    * * SQL Data Type: nvarchar(200)
    */
    get HolderName(): string | null {
        return this.Get('HolderName');
    }
    set HolderName(value: string | null) {
        this.Set('HolderName', value);
    }

    /**
    * * Field Name: BankName
    * * Display Name: Bank Name
    * * SQL Data Type: nvarchar(200)
    */
    get BankName(): string | null {
        return this.Get('BankName');
    }
    set BankName(value: string | null) {
        this.Set('BankName', value);
    }

    /**
    * * Field Name: RoutingLast4
    * * Display Name: Routing Last 4
    * * SQL Data Type: char(4)
    */
    get RoutingLast4(): string | null {
        return this.Get('RoutingLast4');
    }
    set RoutingLast4(value: string | null) {
        this.Set('RoutingLast4', value);
    }

    /**
    * * Field Name: AccountLast4
    * * Display Name: Account Last 4
    * * SQL Data Type: char(4)
    */
    get AccountLast4(): string | null {
        return this.Get('AccountLast4');
    }
    set AccountLast4(value: string | null) {
        this.Set('AccountLast4', value);
    }

    /**
    * * Field Name: BankAccountType
    * * Display Name: Bank Account Type
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Checking
    *   * Savings
    */
    get BankAccountType(): 'Checking' | 'Savings' | null {
        return this.Get('BankAccountType');
    }
    set BankAccountType(value: 'Checking' | 'Savings' | null) {
        this.Set('BankAccountType', value);
    }

    /**
    * * Field Name: ReferenceNumber
    * * Display Name: Reference Number
    * * SQL Data Type: nvarchar(100)
    */
    get ReferenceNumber(): string | null {
        return this.Get('ReferenceNumber');
    }
    set ReferenceNumber(value: string | null) {
        this.Set('ReferenceNumber', value);
    }

    /**
    * * Field Name: InstrumentDate
    * * Display Name: Instrument Date
    * * SQL Data Type: date
    */
    get InstrumentDate(): Date | null {
        return this.Get('InstrumentDate');
    }
    set InstrumentDate(value: Date | null) {
        this.Set('InstrumentDate', value);
    }

    /**
    * * Field Name: StoredValueAccountID
    * * Display Name: Stored Value Account
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Stored Value Accounts (vwStoredValueAccounts.ID)
    */
    get StoredValueAccountID(): string | null {
        return this.Get('StoredValueAccountID');
    }
    set StoredValueAccountID(value: string | null) {
        this.Set('StoredValueAccountID', value);
    }

    /**
    * * Field Name: SourceOrderHeaderID
    * * Display Name: Source Order
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * Description: ACCOUNT CREDIT tender (D68): the order whose NEGATIVE balance this payment draws down. A customer credit is not its own instrument the way a gift card is — it already lives on the over-paid order — so this points at that order rather than duplicating the balance onto a second record. NULL for every other tender type.
    */
    get SourceOrderHeaderID(): string | null {
        return this.Get('SourceOrderHeaderID');
    }
    set SourceOrderHeaderID(value: string | null) {
        this.Set('SourceOrderHeaderID', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company Name
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: PaymentType
    * * Display Name: Payment Type Name
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentType(): string | null {
        return this.Get('PaymentType');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider Name
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: SourceCustomerPaymentMethod
    * * Display Name: Source Customer Payment Method
    * * SQL Data Type: nvarchar(100)
    */
    get SourceCustomerPaymentMethod(): string | null {
        return this.Get('SourceCustomerPaymentMethod');
    }

    /**
    * * Field Name: StoredValueAccount
    * * Display Name: Stored Value Account
    * * SQL Data Type: nvarchar(60)
    */
    get StoredValueAccount(): string | null {
        return this.Get('StoredValueAccount');
    }

    /**
    * * Field Name: SourceOrderHeader
    * * Display Name: Source Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get SourceOrderHeader(): string | null {
        return this.Get('SourceOrderHeader');
    }
}


/**
 * MJ_BizApps_Orders: Payment Headers - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentHeader
 * * Base View: vwPaymentHeaders
 * * @description A money movement: a customer receipt or a reversal (refund/chargeback/bank return). Booked to accounting at capture; applied to orders via PaymentLine.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Headers')
export class mjBizAppsOrdersPaymentHeaderEntity extends BaseEntity<mjBizAppsOrdersPaymentHeaderEntityType> {

  /**
  * Related records: MJ_BizApps_Orders: Payment Lines
  *
  * Loads, validates and persists as one unit with this MJ_BizApps_Orders: Payment Headers record — see
  * guides/TRANSACTIONS_AND_BATCHING_GUIDE.md. Declared by the RelatedRecordCollection metadata on
  * the 'MJ_BizApps_Orders: Payment Headers → MJ_BizApps_Orders: Payment Lines' relationship; edit that row, not this file.
  *
  */
  public readonly Lines = this.DeclareRelatedRecords<mjBizAppsOrdersPaymentLineEntity>({
      Name: 'Lines',
        RelatedEntity: 'MJ_BizApps_Orders: Payment Lines',
        RelatedEntityJoinField: 'PaymentHeaderID',
        OrderBy: 'AllocatedAt ASC',
        Load: 'explicit',
        OnRemove: 'delete',
        Source: 'database',
  });


  /**
  * Embedded record: MJ_BizApps_Orders: Payment Details
  *
  * 1:1 peer joined by this record's PaymentDetailID. Loaded and saved with this
  * MJ_BizApps_Orders: Payment Headers record — see packages/MJCore/docs/embedded-records.md.
  * Declared by EntityField.EmbeddedRecord on 'MJ_BizApps_Orders: Payment Headers.PaymentDetailID'; edit that row, not this file.
  * Null until PaymentDetailID_EnsureObject() or Load() finds a value.
  */
  private readonly __emb_PaymentDetailID = this.DeclareEmbeddedRecord<mjBizAppsOrdersPaymentDetailEntity>({
      ForeignKeyField: 'PaymentDetailID',
        RelatedEntity: 'MJ_BizApps_Orders: Payment Details',
        OnClear: 'delete',
        LoadNested: 'inherit',
  });
  public get PaymentDetailID_Object(): mjBizAppsOrdersPaymentDetailEntity | null {
      return this.__emb_PaymentDetailID.Value;
  }
  public PaymentDetailID_EnsureObject(): mjBizAppsOrdersPaymentDetailEntity {
      return this.__emb_PaymentDetailID.Ensure();
  }

    /**
    * Loads the MJ_BizApps_Orders: Payment Headers record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Headers record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentHeaderEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Payment Headers entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: When reversing a payment, both the reversed payment header ID and the reversal source must be specified together, or both must be left empty.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateReversesPaymentHeaderIDAndReversalSource(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * When reversing a payment, both the reversed payment header ID and the reversal source must be specified together, or both must be left empty.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateReversesPaymentHeaderIDAndReversalSource(result: ValidationResult) {
    	if ((this.ReversesPaymentHeaderID == null && this.ReversalSource != null) || (this.ReversesPaymentHeaderID != null && this.ReversalSource == null)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ReversesPaymentHeaderID",
    			"Both Reverses Payment Header ID and Reversal Source must be provided together when recording a payment reversal.",
    			this.ReversesPaymentHeaderID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentNumber
    * * Display Name: Payment Number
    * * SQL Data Type: nvarchar(40)
    * * Description: Human-readable payment identifier (PAY-{seq}). Unique.
    */
    get PaymentNumber(): string {
        return this.Get('PaymentNumber');
    }
    set PaymentNumber(value: string) {
        this.Set('PaymentNumber', value);
    }

    /**
    * * Field Name: ReceivingCompanyID
    * * Display Name: Receiving Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    */
    get ReceivingCompanyID(): string {
        return this.Get('ReceivingCompanyID');
    }
    set ReceivingCompanyID(value: string) {
        this.Set('ReceivingCompanyID', value);
    }

    /**
    * * Field Name: BillToPersonID
    * * Display Name: Bill To Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get BillToPersonID(): string | null {
        return this.Get('BillToPersonID');
    }
    set BillToPersonID(value: string | null) {
        this.Set('BillToPersonID', value);
    }

    /**
    * * Field Name: BillToOrganizationID
    * * Display Name: Bill To Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: FK to __mj_BizAppsCommon.Organization — the paying organization (D65).
    */
    get BillToOrganizationID(): string | null {
        return this.Get('BillToOrganizationID');
    }
    set BillToOrganizationID(value: string | null) {
        this.Set('BillToOrganizationID', value);
    }

    /**
    * * Field Name: PaymentDate
    * * Display Name: Payment Date
    * * SQL Data Type: date
    * * Description: Date the money moved (bank date, not entry date).
    */
    get PaymentDate(): Date {
        return this.Get('PaymentDate');
    }
    set PaymentDate(value: Date) {
        this.Set('PaymentDate', value);
    }

    /**
    * * Field Name: PaymentTypeID
    * * Display Name: Payment Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Types (vwPaymentTypes.ID)
    */
    get PaymentTypeID(): string {
        return this.Get('PaymentTypeID');
    }
    set PaymentTypeID(value: string) {
        this.Set('PaymentTypeID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: Gross amount received (negative for reversal methods).
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: ProcessingFeeAmount
    * * Display Name: Processing Fee
    * * SQL Data Type: decimal(18, 2)
    * * Default Value: 0
    * * Description: Processor fee withheld from this payment.
    */
    get ProcessingFeeAmount(): number {
        return this.Get('ProcessingFeeAmount');
    }
    set ProcessingFeeAmount(value: number) {
        this.Set('ProcessingFeeAmount', value);
    }

    /**
    * * Field Name: NetAmount
    * * Display Name: Net Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: Net cash = Amount - ProcessingFeeAmount (engine-computed, BO-D47).
    */
    get NetAmount(): number | null {
        return this.Get('NetAmount');
    }
    set NetAmount(value: number | null) {
        this.Set('NetAmount', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    */
    get PaymentProviderID(): string | null {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string | null) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: PaymentIntentID
    * * Display Name: Payment Intent
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Intents (vwPaymentIntents.ID)
    */
    get PaymentIntentID(): string | null {
        return this.Get('PaymentIntentID');
    }
    set PaymentIntentID(value: string | null) {
        this.Set('PaymentIntentID', value);
    }

    /**
    * * Field Name: PaymentDetailID
    * * Display Name: Payment Detail
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Details (vwPaymentDetails.ID)
    */
    get PaymentDetailID(): string | null {
        return this.Get('PaymentDetailID');
    }
    set PaymentDetailID(value: string | null) {
        this.Set('PaymentDetailID', value);
    }

    /**
    * * Field Name: ProviderChargeID
    * * Display Name: Provider Charge ID
    * * SQL Data Type: nvarchar(100)
    * * Description: Provider-side charge identifier (e.g. Stripe ch_...).
    */
    get ProviderChargeID(): string | null {
        return this.Get('ProviderChargeID');
    }
    set ProviderChargeID(value: string | null) {
        this.Set('ProviderChargeID', value);
    }

    /**
    * * Field Name: ProviderRefundID
    * * Display Name: Provider Refund ID
    * * SQL Data Type: nvarchar(100)
    * * Description: Provider-side refund identifier when this payment is a provider refund.
    */
    get ProviderRefundID(): string | null {
        return this.Get('ProviderRefundID');
    }
    set ProviderRefundID(value: string | null) {
        this.Set('ProviderRefundID', value);
    }

    /**
    * * Field Name: ReversesPaymentHeaderID
    * * Display Name: Reverses Payment Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
    */
    get ReversesPaymentHeaderID(): string | null {
        return this.Get('ReversesPaymentHeaderID');
    }
    set ReversesPaymentHeaderID(value: string | null) {
        this.Set('ReversesPaymentHeaderID', value);
    }

    /**
    * * Field Name: ReversalReason
    * * Display Name: Reversal Reason
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Reason this payment reverses another (required by validation when ReversesPaymentHeaderID is set).
    */
    get ReversalReason(): string | null {
        return this.Get('ReversalReason');
    }
    set ReversalReason(value: string | null) {
        this.Set('ReversalReason', value);
    }

    /**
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
    * * Description: Pending | Captured | Failed | Refunded | Disputed. Financial fields freeze at Captured (DB trigger); corrections via reversal payments.
    */
    get Status(): 'Captured' | 'Disputed' | 'Failed' | 'Pending' | 'Refunded' {
        return this.Get('Status');
    }
    set Status(value: 'Captured' | 'Disputed' | 'Failed' | 'Pending' | 'Refunded') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: JournalEntryID
    * * Display Name: Journal Entry
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Accounting: Journal Entries (vwJournalEntries.ID)
    * * Description: FK to the __mj_BizAppsAccounting.JournalEntry booked at capture. Never cleared or replaced once set (trigger).
    */
    get JournalEntryID(): string | null {
        return this.Get('JournalEntryID');
    }
    set JournalEntryID(value: string | null) {
        this.Set('JournalEntryID', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Customer-facing description / memo.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Internal notes.
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: IdempotencyKey
    * * Display Name: Idempotency Key
    * * SQL Data Type: nvarchar(200)
    */
    get IdempotencyKey(): string | null {
        return this.Get('IdempotencyKey');
    }
    set IdempotencyKey(value: string | null) {
        this.Set('IdempotencyKey', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: ReversalSource
    * * Display Name: Reversal Source
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * BankReturn
    *   * Refund
    * * Description: Who took the money back on a reversal: Refund (the seller chose to, via Orders.RefundPayment) or BankReturn (the bank reversed a debit). Set on every reversal and on nothing else. A bank return removes payment-gated access; a refund does not.
    */
    get ReversalSource(): 'BankReturn' | 'Refund' | null {
        return this.Get('ReversalSource');
    }
    set ReversalSource(value: 'BankReturn' | 'Refund' | null) {
        this.Set('ReversalSource', value);
    }

    /**
    * * Field Name: ReceivingCompany
    * * Display Name: Receiving Company Name
    * * SQL Data Type: nvarchar(50)
    */
    get ReceivingCompany(): string | null {
        return this.Get('ReceivingCompany');
    }

    /**
    * * Field Name: BillToPerson
    * * Display Name: Bill To Person Name
    * * SQL Data Type: nvarchar(250)
    */
    get BillToPerson(): string | null {
        return this.Get('BillToPerson');
    }

    /**
    * * Field Name: BillToOrganization
    * * Display Name: Bill To Organization Name
    * * SQL Data Type: nvarchar(255)
    */
    get BillToOrganization(): string | null {
        return this.Get('BillToOrganization');
    }

    /**
    * * Field Name: PaymentType
    * * Display Name: Payment Type Name
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentType(): string | null {
        return this.Get('PaymentType');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider Name
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: PaymentIntent
    * * Display Name: Payment Intent
    * * SQL Data Type: nvarchar(100)
    */
    get PaymentIntent(): string | null {
        return this.Get('PaymentIntent');
    }

    /**
    * * Field Name: PaymentDetail
    * * Display Name: Payment Detail
    * * SQL Data Type: char(4)
    */
    get PaymentDetail(): string | null {
        return this.Get('PaymentDetail');
    }

    /**
    * * Field Name: ReversesPaymentHeader
    * * Display Name: Reverses Payment Header
    * * SQL Data Type: nvarchar(40)
    */
    get ReversesPaymentHeader(): string | null {
        return this.Get('ReversesPaymentHeader');
    }

    /**
    * * Field Name: JournalEntry
    * * Display Name: Journal Entry Name
    * * SQL Data Type: nvarchar(40)
    */
    get JournalEntry(): string | null {
        return this.Get('JournalEntry');
    }
}


/**
 * MJ_BizApps_Orders: Payment Intents - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentIntent
 * * Base View: vwPaymentIntents
 * * @description Provider-side collection state (BO-D26; Stripe-shaped). The Manual provider skips intents entirely.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Intents')
export class mjBizAppsOrdersPaymentIntentEntity extends BaseEntity<mjBizAppsOrdersPaymentIntentEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Intents record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Intents record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentIntentEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    */
    get PaymentProviderID(): string {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: ProviderIntentID
    * * Display Name: Provider Intent ID
    * * SQL Data Type: nvarchar(100)
    * * Description: Provider-side intent identifier (e.g. Stripe pi_...). Unique.
    */
    get ProviderIntentID(): string {
        return this.Get('ProviderIntentID');
    }
    set ProviderIntentID(value: string) {
        this.Set('ProviderIntentID', value);
    }

    /**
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
    * * Description: RequiresPayment | Processing | Succeeded | Canceled | Failed. Mirrors the provider lifecycle.
    */
    get Status(): 'Canceled' | 'Failed' | 'Processing' | 'RequiresPayment' | 'Succeeded' {
        return this.Get('Status');
    }
    set Status(value: 'Canceled' | 'Failed' | 'Processing' | 'RequiresPayment' | 'Succeeded') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: Amount being collected.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get OrderHeaderID(): string | null {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string | null) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: BillToPersonID
    * * Display Name: Bill To Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get BillToPersonID(): string | null {
        return this.Get('BillToPersonID');
    }
    set BillToPersonID(value: string | null) {
        this.Set('BillToPersonID', value);
    }

    /**
    * * Field Name: BillToOrganizationID
    * * Display Name: Bill To Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: FK to __mj_BizAppsCommon.Organization — the organization being collected from (D65).
    */
    get BillToOrganizationID(): string | null {
        return this.Get('BillToOrganizationID');
    }
    set BillToOrganizationID(value: string | null) {
        this.Set('BillToOrganizationID', value);
    }

    /**
    * * Field Name: ProviderEventID
    * * Display Name: Provider Event ID
    * * SQL Data Type: nvarchar(100)
    * * Description: Last processed provider webhook event id — the idempotency key (unique when present).
    */
    get ProviderEventID(): string | null {
        return this.Get('ProviderEventID');
    }
    set ProviderEventID(value: string | null) {
        this.Set('ProviderEventID', value);
    }

    /**
    * * Field Name: LastEventAt
    * * Display Name: Last Event At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp of the last provider event applied to this intent.
    */
    get LastEventAt(): Date | null {
        return this.Get('LastEventAt');
    }
    set LastEventAt(value: Date | null) {
        this.Set('LastEventAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: BillToPerson
    * * Display Name: Bill To Person Name
    * * SQL Data Type: nvarchar(250)
    */
    get BillToPerson(): string | null {
        return this.Get('BillToPerson');
    }

    /**
    * * Field Name: BillToOrganization
    * * Display Name: Bill To Organization Name
    * * SQL Data Type: nvarchar(255)
    */
    get BillToOrganization(): string | null {
        return this.Get('BillToOrganization');
    }
}


/**
 * MJ_BizApps_Orders: Payment Lines - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentLine
 * * Base View: vwPaymentLines
 * * @description Cash application junction (BO-D16/D45): how much of a payment settles which order (optionally which line). Negative Amount applies a credit memo.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Lines')
export class mjBizAppsOrdersPaymentLineEntity extends BaseEntity<mjBizAppsOrdersPaymentLineEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Lines record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Lines record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentLineEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Payment Lines entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Amount: The allocated amount cannot be zero. Every allocation must represent a positive or negative financial value.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAmountNotZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The allocated amount cannot be zero. Every allocation must represent a positive or negative financial value.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAmountNotZero(result: ValidationResult) {
    	if (this.Amount === 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Amount",
    			"The allocation amount cannot be zero.",
    			this.Amount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentHeaderID
    * * Display Name: Payment Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
    */
    get PaymentHeaderID(): string {
        return this.Get('PaymentHeaderID');
    }
    set PaymentHeaderID(value: string) {
        this.Set('PaymentHeaderID', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get OrderHeaderID(): string {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get OrderLineID(): string | null {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string | null) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: Amount of the payment applied to this order (<> 0; negative when applying a credit memo).
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: AllocatedAt
    * * Display Name: Allocated At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp when this application was made.
    */
    get AllocatedAt(): Date {
        return this.Get('AllocatedAt');
    }
    set AllocatedAt(value: Date) {
        this.Set('AllocatedAt', value);
    }

    /**
    * * Field Name: AllocatedByUserID
    * * Display Name: Allocated By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    */
    get AllocatedByUserID(): string | null {
        return this.Get('AllocatedByUserID');
    }
    set AllocatedByUserID(value: string | null) {
        this.Set('AllocatedByUserID', value);
    }

    /**
    * * Field Name: BookedAt
    * * Display Name: Booked At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp when this allocation's journal entries were written; NULL until booked. Not a JournalEntryID: one payment line produces one entry PER COMPANY owning a line on the order it settles, so there is no single entry to point at — the entries are found via accounting's provenance pair (LinkedEntityID = Payment Lines, LinkedRecordID = this row). Idempotency key: checked before booking so a re-save never doubles the cash leg.
    */
    get BookedAt(): Date | null {
        return this.Get('BookedAt');
    }
    set BookedAt(value: Date | null) {
        this.Set('BookedAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: OrderHeaderPaymentScheduleID
    * * Display Name: Order Header Payment Schedule ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Header Payment Schedules (vwOrderHeaderPaymentSchedules.ID)
    * * Description: The instalment this allocation settles, when the payer said which one ("this is for the 2027 payment"). NULL applies the money to the order as a whole, oldest instalment first. Frozen with the rest of the allocation once the payment is Captured.
    */
    get OrderHeaderPaymentScheduleID(): string | null {
        return this.Get('OrderHeaderPaymentScheduleID');
    }
    set OrderHeaderPaymentScheduleID(value: string | null) {
        this.Set('OrderHeaderPaymentScheduleID', value);
    }

    /**
    * * Field Name: PaymentHeader
    * * Display Name: Payment Header
    * * SQL Data Type: nvarchar(40)
    */
    get PaymentHeader(): string | null {
        return this.Get('PaymentHeader');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: AllocatedByUser
    * * Display Name: Allocated By User
    * * SQL Data Type: nvarchar(100)
    */
    get AllocatedByUser(): string | null {
        return this.Get('AllocatedByUser');
    }

    /**
    * * Field Name: OrderHeaderPaymentSchedule
    * * Display Name: Order Header Payment Schedule
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeaderPaymentSchedule(): string | null {
        return this.Get('OrderHeaderPaymentSchedule');
    }
}


/**
 * MJ_BizApps_Orders: Payment Provider Prices - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentProviderPrice
 * * Base View: vwPaymentProviderPrices
 * * @description Which Orders product a payment gateway's price sells, per payment provider. An order created from a charge that matched no order carries the product its checkout's price maps to here; a price with no active row creates no order and stays a finance exception.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Provider Prices')
export class mjBizAppsOrdersPaymentProviderPriceEntity extends BaseEntity<mjBizAppsOrdersPaymentProviderPriceEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Provider Prices record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Provider Prices record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentProviderPriceEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    * * Description: The payment provider (gateway account) the price belongs to.
    */
    get PaymentProviderID(): string {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: ProviderPriceID
    * * Display Name: Provider Price ID
    * * SQL Data Type: nvarchar(255)
    * * Description: The gateway's own price id (for Stripe, price_...). Unique per provider.
    */
    get ProviderPriceID(): string {
        return this.Get('ProviderPriceID');
    }
    set ProviderPriceID(value: string) {
        this.Set('ProviderPriceID', value);
    }

    /**
    * * Field Name: ProductID
    * * Display Name: Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    * * Description: The Orders product an order created from a charge for this price carries.
    */
    get ProductID(): string {
        return this.Get('ProductID');
    }
    set ProductID(value: string) {
        this.Set('ProductID', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(255)
    * * Description: What the price is, in the gateway's or finance's words, for the people maintaining the map. Not read by code.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether the map is used. An inactive row creates no orders, as if the price were unmapped.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: UseForNewSubscriptions
    * * Display Name: Use For New Subscriptions
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: The price a new gateway-billed subscription to this product is created on. At most one active row per provider and product. Other active rows still map charges to the product (unmatched charges) but are never used for new subscriptions.
    */
    get UseForNewSubscriptions(): boolean {
        return this.Get('UseForNewSubscriptions');
    }
    set UseForNewSubscriptions(value: boolean) {
        this.Set('UseForNewSubscriptions', value);
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider Name
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: Product
    * * Display Name: Product Name
    * * SQL Data Type: nvarchar(200)
    */
    get Product(): string | null {
        return this.Get('Product');
    }
}


/**
 * MJ_BizApps_Orders: Payment Provider Sync States - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentProviderSyncState
 * * Base View: vwPaymentProviderSyncStates
 * * @description Poll watermark and last-run outcome per provider row per rail object (e.g. receivable-payments). Advanced only after a pass completes without a fault.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Provider Sync States')
export class mjBizAppsOrdersPaymentProviderSyncStateEntity extends BaseEntity<mjBizAppsOrdersPaymentProviderSyncStateEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Provider Sync States record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Provider Sync States record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentProviderSyncStateEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    * * Description: The provider row (rail + company) this watermark belongs to.
    */
    get PaymentProviderID(): string {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: ObjectName
    * * Display Name: Object Name
    * * SQL Data Type: nvarchar(100)
    * * Description: The rail object polled, e.g. receivable-payments.
    */
    get ObjectName(): string {
        return this.Get('ObjectName');
    }
    set ObjectName(value: string) {
        this.Set('ObjectName', value);
    }

    /**
    * * Field Name: Watermark
    * * Display Name: Watermark
    * * SQL Data Type: nvarchar(100)
    * * Description: The rail's max updatedTime seen on the last clean pass (ISO). The next pass reads from one day before it; dedupe is by payment id.
    */
    get Watermark(): string | null {
        return this.Get('Watermark');
    }
    set Watermark(value: string | null) {
        this.Set('Watermark', value);
    }

    /**
    * * Field Name: LastPolledAt
    * * Display Name: Last Polled At
    * * SQL Data Type: datetimeoffset
    * * Description: When the last pass started.
    */
    get LastPolledAt(): Date | null {
        return this.Get('LastPolledAt');
    }
    set LastPolledAt(value: Date | null) {
        this.Set('LastPolledAt', value);
    }

    /**
    * * Field Name: LastSucceededAt
    * * Display Name: Last Succeeded At
    * * SQL Data Type: datetimeoffset
    * * Description: When the last pass completed without a fault.
    */
    get LastSucceededAt(): Date | null {
        return this.Get('LastSucceededAt');
    }
    set LastSucceededAt(value: Date | null) {
        this.Set('LastSucceededAt', value);
    }

    /**
    * * Field Name: LastError
    * * Display Name: Last Error
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The fault that stopped the last pass, if any.
    */
    get LastError(): string | null {
        return this.Get('LastError');
    }
    set LastError(value: string | null) {
        this.Set('LastError', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }
}


/**
 * MJ_BizApps_Orders: Payment Provider Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentProviderType
 * * Base View: vwPaymentProviderTypes
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Provider Types')
export class mjBizAppsOrdersPaymentProviderTypeEntity extends BaseEntity<mjBizAppsOrdersPaymentProviderTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Provider Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Provider Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentProviderTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: DriverClass
    * * Display Name: Driver Class
    * * SQL Data Type: nvarchar(200)
    */
    get DriverClass(): string | null {
        return this.Get('DriverClass');
    }
    set DriverClass(value: string | null) {
        this.Set('DriverClass', value);
    }

    /**
    * * Field Name: SupportsTokenization
    * * Display Name: Supports Tokenization
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get SupportsTokenization(): boolean {
        return this.Get('SupportsTokenization');
    }
    set SupportsTokenization(value: boolean) {
        this.Set('SupportsTokenization', value);
    }

    /**
    * * Field Name: SupportsRefund
    * * Display Name: Supports Refund
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get SupportsRefund(): boolean {
        return this.Get('SupportsRefund');
    }
    set SupportsRefund(value: boolean) {
        this.Set('SupportsRefund', value);
    }

    /**
    * * Field Name: SupportsWebhooks
    * * Display Name: Supports Webhooks
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get SupportsWebhooks(): boolean {
        return this.Get('SupportsWebhooks');
    }
    set SupportsWebhooks(value: boolean) {
        this.Set('SupportsWebhooks', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: SupportsSubscriptionBilling
    * * Display Name: Supports Subscription Billing
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Whether the gateway can bill a subscription itself: charge the card each period and send its own receipts. Orders creates a gateway subscription only for a provider whose type supports it and whose account has BillsSubscriptions set.
    */
    get SupportsSubscriptionBilling(): boolean {
        return this.Get('SupportsSubscriptionBilling');
    }
    set SupportsSubscriptionBilling(value: boolean) {
        this.Set('SupportsSubscriptionBilling', value);
    }
}


/**
 * MJ_BizApps_Orders: Payment Providers - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentProvider
 * * Base View: vwPaymentProviders
 * * @description A configured payment-processing account (Stripe account, or the built-in Manual provider) owned by one company.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Providers')
export class mjBizAppsOrdersPaymentProviderEntity extends BaseEntity<mjBizAppsOrdersPaymentProviderEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Providers record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Providers record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentProviderEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentProviderTypeID
    * * Display Name: Payment Provider Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Provider Types (vwPaymentProviderTypes.ID)
    */
    get PaymentProviderTypeID(): string {
        return this.Get('PaymentProviderTypeID');
    }
    set PaymentProviderTypeID(value: string) {
        this.Set('PaymentProviderTypeID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Display name of this provider account.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: CredentialsRef
    * * Display Name: Credentials Reference
    * * SQL Data Type: nvarchar(200)
    * * Description: MJ Credentials engine key referencing the provider credentials. NEVER a secret value at rest.
    */
    get CredentialsRef(): string | null {
        return this.Get('CredentialsRef');
    }
    set CredentialsRef(value: string | null) {
        this.Set('CredentialsRef', value);
    }

    /**
    * * Field Name: IsLiveMode
    * * Display Name: Is Live Mode
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Whether this account points at the provider's live environment (vs test/sandbox).
    */
    get IsLiveMode(): boolean {
        return this.Get('IsLiveMode');
    }
    set IsLiveMode(value: boolean) {
        this.Set('IsLiveMode', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether this provider account is active.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: CompanyIntegrationID
    * * Display Name: Company Integration ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Company Integrations (vwCompanyIntegrations.ID)
    * * Description: The MJ Company Integration whose connector and credential this provider uses (Bill.com). NULL for providers that resolve credentials through CredentialsRef. A pointer, never a secret.
    */
    get CompanyIntegrationID(): string | null {
        return this.Get('CompanyIntegrationID');
    }
    set CompanyIntegrationID(value: string | null) {
        this.Set('CompanyIntegrationID', value);
    }

    /**
    * * Field Name: BillsSubscriptions
    * * Display Name: Bills Subscriptions
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Whether this account bills the auto-renewing subscriptions sold through it. When set and the type supports it, Orders creates a gateway subscription after the first payment, and the gateway charges each renewal. Turning it off stops new ones only: a subscription already billed by the gateway keeps being skipped by Orders' renewal jobs.
    */
    get BillsSubscriptions(): boolean {
        return this.Get('BillsSubscriptions');
    }
    set BillsSubscriptions(value: boolean) {
        this.Set('BillsSubscriptions', value);
    }

    /**
    * * Field Name: PaymentProviderType
    * * Display Name: Provider Type
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProviderType(): string | null {
        return this.Get('PaymentProviderType');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: CompanyIntegration
    * * Display Name: Company Integration
    * * SQL Data Type: nvarchar(255)
    */
    get CompanyIntegration(): string | null {
        return this.Get('CompanyIntegration');
    }
}


/**
 * MJ_BizApps_Orders: Payment Sequences - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentSequence
 * * Base View: vwPaymentSequences
 * * @description Global singleton counter (ID=1) minting gap-conscious PAY-{seq} payment numbers. Consumed only by the entity server.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Sequences')
export class mjBizAppsOrdersPaymentSequenceEntity extends BaseEntity<mjBizAppsOrdersPaymentSequenceEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Sequences record from the database
    * @param ID: number - primary key value to load the MJ_BizApps_Orders: Payment Sequences record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentSequenceEntity
    * @method
    * @override
    */
    public async Load(ID: number, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Payment Sequences entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * ID: The ID must be exactly 1 to ensure the table only contains a single configuration or state record.
    * * NextSequenceNumber: The next sequence number must be a positive integer greater than zero to ensure valid sequencing.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateIdIsOne(result);
        this.ValidateNextSequenceNumberGreaterThanZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The ID must be exactly 1 to ensure the table only contains a single configuration or state record.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateIdIsOne(result: ValidationResult) {
    	if (this.ID !== 1) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ID",
    			"The ID must be exactly 1 to ensure this remains a single-row configuration table.",
    			this.ID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The next sequence number must be a positive integer greater than zero to ensure valid sequencing.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateNextSequenceNumberGreaterThanZero(result: ValidationResult) {
    	if (this.NextSequenceNumber != null && this.NextSequenceNumber <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"NextSequenceNumber",
    			"The next sequence number must be greater than zero.",
    			this.NextSequenceNumber,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: int
    * * Default Value: 1
    */
    get ID(): number {
        return this.Get('ID');
    }
    set ID(value: number) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: NextSequenceNumber
    * * Display Name: Next Sequence Number
    * * SQL Data Type: int
    * * Default Value: 1
    * * Description: The next payment sequence number to assign.
    */
    get NextSequenceNumber(): number {
        return this.Get('NextSequenceNumber');
    }
    set NextSequenceNumber(value: number) {
        this.Set('NextSequenceNumber', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Payment Terms Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentTermsType
 * * Base View: vwPaymentTermsTypes
 * * @description Payment terms lookup (Net 30, Due on Receipt, ...). Owned by Orders; NetDays derives Order.DueDate from the posting date. Seed rows via metadata sync.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Terms Types')
export class mjBizAppsOrdersPaymentTermsTypeEntity extends BaseEntity<mjBizAppsOrdersPaymentTermsTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Terms Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Terms Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentTermsTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Payment Terms Types entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * NetDays: Net days must be greater than or equal to zero to ensure valid payment term durations.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateNetDaysGreaterThanOrEqualToZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Net days must be greater than or equal to zero to ensure valid payment term durations.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateNetDaysGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.NetDays != null && this.NetDays < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"NetDays",
    			"Net days must be greater than or equal to 0.",
    			this.NetDays,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Stable machine code (Net30, DueOnReceipt, Prepaid, ...). Unique.
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Display name of the payment terms.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: NetDays
    * * Display Name: Net Days
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Days from the posting date to DueDate (0 = due on receipt).
    */
    get NetDays(): number {
        return this.Get('NetDays');
    }
    set NetDays(value: number) {
        this.Set('NetDays', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Optional description of the terms.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether these terms are active and selectable.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Payment Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentType
 * * Base View: vwPaymentTypes
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Types')
export class mjBizAppsOrdersPaymentTypeEntity extends BaseEntity<mjBizAppsOrdersPaymentTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: IsReversal
    * * Display Name: Is Reversal
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get IsReversal(): boolean {
        return this.Get('IsReversal');
    }
    set IsReversal(value: boolean) {
        this.Set('IsReversal', value);
    }

    /**
    * * Field Name: RequiresProvider
    * * Display Name: Requires Provider
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get RequiresProvider(): boolean {
        return this.Get('RequiresProvider');
    }
    set RequiresProvider(value: boolean) {
        this.Set('RequiresProvider', value);
    }

    /**
    * * Field Name: RequiresInstrument
    * * Display Name: Requires Instrument
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get RequiresInstrument(): boolean {
        return this.Get('RequiresInstrument');
    }
    set RequiresInstrument(value: boolean) {
        this.Set('RequiresInstrument', value);
    }

    /**
    * * Field Name: RequiresReference
    * * Display Name: Requires Reference
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get RequiresReference(): boolean {
        return this.Get('RequiresReference');
    }
    set RequiresReference(value: boolean) {
        this.Set('RequiresReference', value);
    }

    /**
    * * Field Name: DetailExtensionEntity
    * * Display Name: Detail Extension Entity
    * * SQL Data Type: nvarchar(255)
    */
    get DetailExtensionEntity(): string | null {
        return this.Get('DetailExtensionEntity');
    }
    set DetailExtensionEntity(value: string | null) {
        this.Set('DetailExtensionEntity', value);
    }

    /**
    * * Field Name: BookProcessingFeeInline
    * * Display Name: Book Processing Fee Inline
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: When 1, a capture with a processor fee books it as its own journal entry (Dr Processing Fee / Cr Cash). DEFAULT 0: a per-payment fee leg cannot reconcile to a bank statement, because the processor batches into payouts and deducts costs that never attach to any payment - a failed-debit charge, a dispute fee, a monthly platform charge - so the whole processor cost is accrued in the accounting system at month end instead (D82). The fee is still READ from the gateway and still stored on PaymentHeader.ProcessingFeeAmount and NetAmount regardless; this flag decides only whether it becomes a ledger entry. Turn it on only for a tender whose per-payment fee attribution is genuinely needed, and expect to reconcile the difference.
    */
    get BookProcessingFeeInline(): boolean {
        return this.Get('BookProcessingFeeInline');
    }
    set BookProcessingFeeInline(value: boolean) {
        this.Set('BookProcessingFeeInline', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Active
    * * SQL Data Type: bit
    * * Default Value: 1
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Payment Webhook Deliveries - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PaymentWebhookDelivery
 * * Base View: vwPaymentWebhookDeliveries
 * * @description One row per verified webhook delivery from a payment gateway, with what Orders decided to do with it and why. Written after the signature check; a delivery whose signature failed is not recorded. A redelivery of the same event updates its row.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Payment Webhook Deliveries')
export class mjBizAppsOrdersPaymentWebhookDeliveryEntity extends BaseEntity<mjBizAppsOrdersPaymentWebhookDeliveryEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Payment Webhook Deliveries record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Payment Webhook Deliveries record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPaymentWebhookDeliveryEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    * * Description: The configured payment provider whose webhook endpoint received the delivery.
    */
    get PaymentProviderID(): string {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: ProviderEventID
    * * Display Name: Provider Event ID
    * * SQL Data Type: nvarchar(100)
    * * Description: The gateway's own event id (for Stripe, evt_...). Unique per provider. Null only when the verified body could not be read or carried no id.
    */
    get ProviderEventID(): string | null {
        return this.Get('ProviderEventID');
    }
    set ProviderEventID(value: string | null) {
        this.Set('ProviderEventID', value);
    }

    /**
    * * Field Name: EventKind
    * * Display Name: Event Kind
    * * SQL Data Type: nvarchar(100)
    * * Description: The gateway's event type, unmapped (for example payment_intent.succeeded or charge.refunded).
    */
    get EventKind(): string | null {
        return this.Get('EventKind');
    }
    set EventKind(value: string | null) {
        this.Set('EventKind', value);
    }

    /**
    * * Field Name: PaymentIntentID
    * * Display Name: Payment Intent ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Intents (vwPaymentIntents.ID)
    * * Description: The payment intent Orders opened that this event is about. Null when the event names an intent Orders did not open, or no intent at all.
    */
    get PaymentIntentID(): string | null {
        return this.Get('PaymentIntentID');
    }
    set PaymentIntentID(value: string | null) {
        this.Set('PaymentIntentID', value);
    }

    /**
    * * Field Name: ProviderIntentID
    * * Display Name: Provider Intent ID
    * * SQL Data Type: nvarchar(100)
    * * Description: The gateway's intent id as the event reported it (for Stripe, pi_...), kept even when Orders has no intent with that id.
    */
    get ProviderIntentID(): string | null {
        return this.Get('ProviderIntentID');
    }
    set ProviderIntentID(value: string | null) {
        this.Set('ProviderIntentID', value);
    }

    /**
    * * Field Name: ProviderChargeID
    * * Display Name: Provider Charge ID
    * * SQL Data Type: nvarchar(100)
    * * Description: The gateway's charge id as the event reported it (for Stripe, ch_... or py_...), when it named one.
    */
    get ProviderChargeID(): string | null {
        return this.Get('ProviderChargeID');
    }
    set ProviderChargeID(value: string | null) {
        this.Set('ProviderChargeID', value);
    }

    /**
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
    * * Description: What Orders did with the latest delivery of this event. Applied: recorded against the intent. AlreadyApplied: a repeat or out-of-order event, answered without changing anything. Ignored: an event kind Orders does not act on, or an intent it did not open. Rejected: verified but unreadable or without an id. Failed: Orders could not record a valid event and asked the gateway to retry.
    */
    get Outcome(): 'AlreadyApplied' | 'Applied' | 'Failed' | 'Ignored' | 'Rejected' {
        return this.Get('Outcome');
    }
    set Outcome(value: 'AlreadyApplied' | 'Applied' | 'Failed' | 'Ignored' | 'Rejected') {
        this.Set('Outcome', value);
    }

    /**
    * * Field Name: ReasonCode
    * * Display Name: Reason Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Short machine-readable reason for the outcome, for filtering: kind_not_handled, unknown_intent, no_event_id, unreadable, duplicate, out_of_order, apply_failed. Null when the event was applied.
    */
    get ReasonCode(): string | null {
        return this.Get('ReasonCode');
    }
    set ReasonCode(value: string | null) {
        this.Set('ReasonCode', value);
    }

    /**
    * * Field Name: Reason
    * * Display Name: Reason
    * * SQL Data Type: nvarchar(1000)
    * * Description: The reason for the outcome, in words.
    */
    get Reason(): string | null {
        return this.Get('Reason');
    }
    set Reason(value: string | null) {
        this.Set('Reason', value);
    }

    /**
    * * Field Name: OccurredAt
    * * Display Name: Occurred At
    * * SQL Data Type: datetimeoffset
    * * Description: When the gateway says the event happened (Stripe's created time). Null when the event did not say.
    */
    get OccurredAt(): Date | null {
        return this.Get('OccurredAt');
    }
    set OccurredAt(value: Date | null) {
        this.Set('OccurredAt', value);
    }

    /**
    * * Field Name: FirstReceivedAt
    * * Display Name: First Received At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: When Orders first received this event.
    */
    get FirstReceivedAt(): Date {
        return this.Get('FirstReceivedAt');
    }
    set FirstReceivedAt(value: Date) {
        this.Set('FirstReceivedAt', value);
    }

    /**
    * * Field Name: LastReceivedAt
    * * Display Name: Last Received At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: When Orders last received this event. Differs from FirstReceivedAt when the gateway redelivered it.
    */
    get LastReceivedAt(): Date {
        return this.Get('LastReceivedAt');
    }
    set LastReceivedAt(value: Date) {
        this.Set('LastReceivedAt', value);
    }

    /**
    * * Field Name: DeliveryCount
    * * Display Name: Delivery Count
    * * SQL Data Type: int
    * * Default Value: 1
    * * Description: How many times the gateway delivered this event.
    */
    get DeliveryCount(): number {
        return this.Get('DeliveryCount');
    }
    set DeliveryCount(value: number) {
        this.Set('DeliveryCount', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: PaymentIntent
    * * Display Name: Payment Intent
    * * SQL Data Type: nvarchar(100)
    */
    get PaymentIntent(): string | null {
        return this.Get('PaymentIntent');
    }
}


/**
 * MJ_BizApps_Orders: Price List Assignments - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PriceListAssignment
 * * Base View: vwPriceListAssignments
 * * @description Which price list a customer gets - the link nothing in the schema previously provided. PriceListID existed only on ProductPrice, so the schema could say what a product cost ON a list but never WHICH list applied to an order. A customer with no assignment resolves to the product base price, so no default-assignment row is needed.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Price List Assignments')
export class mjBizAppsOrdersPriceListAssignmentEntity extends BaseEntity<mjBizAppsOrdersPriceListAssignmentEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Price List Assignments record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Price List Assignments record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPriceListAssignmentEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Price List Assignments entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: If both a start date and an end date are specified, the end date must be later than the start date.
    * * Table-Level: Each record must be associated with either an organization or a person, but not both.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateEndedAtAfterStartedAt(result);
        this.ValidateOrganizationOrPersonExclusive(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * If both a start date and an end date are specified, the end date must be later than the start date.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEndedAtAfterStartedAt(result: ValidationResult) {
    	if (this.StartedAt != null && this.EndedAt != null) {
    		if (this.EndedAt <= this.StartedAt) {
    			result.Errors.push(new ValidationErrorInfo(
    				"EndedAt",
    				"The end date must be after the start date.",
    				this.EndedAt,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Each record must be associated with either an organization or a person, but not both.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateOrganizationOrPersonExclusive(result: ValidationResult) {
    	const hasOrganization = this.OrganizationID != null;
    	const hasPerson = this.PersonID != null;
    	if (hasOrganization === hasPerson) {
    		result.Errors.push(new ValidationErrorInfo(
    			"OrganizationID",
    			"Either Organization or Person must be specified, but not both.",
    			this.OrganizationID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PriceListID
    * * Display Name: Price List ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Price Lists (vwPriceLists.ID)
    */
    get PriceListID(): string {
        return this.Get('PriceListID');
    }
    set PriceListID(value: string) {
        this.Set('PriceListID', value);
    }

    /**
    * * Field Name: OrganizationID
    * * Display Name: Organization ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    */
    get OrganizationID(): string | null {
        return this.Get('OrganizationID');
    }
    set OrganizationID(value: string | null) {
        this.Set('OrganizationID', value);
    }

    /**
    * * Field Name: PersonID
    * * Display Name: Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    */
    get PersonID(): string | null {
        return this.Get('PersonID');
    }
    set PersonID(value: string | null) {
        this.Set('PersonID', value);
    }

    /**
    * * Field Name: Priority
    * * Display Name: Priority
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Breaks the tie when a person's own assignment and their organization's both apply. Higher wins.
    */
    get Priority(): number {
        return this.Get('Priority');
    }
    set Priority(value: number) {
        this.Set('Priority', value);
    }

    /**
    * * Field Name: StartedAt
    * * Display Name: Started At
    * * SQL Data Type: datetimeoffset
    */
    get StartedAt(): Date | null {
        return this.Get('StartedAt');
    }
    set StartedAt(value: Date | null) {
        this.Set('StartedAt', value);
    }

    /**
    * * Field Name: EndedAt
    * * Display Name: Ended At
    * * SQL Data Type: datetimeoffset
    */
    get EndedAt(): Date | null {
        return this.Get('EndedAt');
    }
    set EndedAt(value: Date | null) {
        this.Set('EndedAt', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(10)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
    */
    get Status(): 'Active' | 'Inactive' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Inactive') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Comments
    * * Display Name: Comments
    * * SQL Data Type: nvarchar(MAX)
    */
    get Comments(): string | null {
        return this.Get('Comments');
    }
    set Comments(value: string | null) {
        this.Set('Comments', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PriceList
    * * Display Name: Price List
    * * SQL Data Type: nvarchar(200)
    */
    get PriceList(): string | null {
        return this.Get('PriceList');
    }

    /**
    * * Field Name: Organization
    * * Display Name: Organization
    * * SQL Data Type: nvarchar(255)
    */
    get Organization(): string | null {
        return this.Get('Organization');
    }

    /**
    * * Field Name: Person
    * * Display Name: Person
    * * SQL Data Type: nvarchar(250)
    */
    get Person(): string | null {
        return this.Get('Person');
    }
}


/**
 * MJ_BizApps_Orders: Price Lists - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PriceList
 * * Base View: vwPriceLists
 * * @description Pricing segmentation container (BO-D33): region/channel/customer-tier scope, effective-dated. Currency column deferred with FX (MOD-4).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Price Lists')
export class mjBizAppsOrdersPriceListEntity extends BaseEntity<mjBizAppsOrdersPriceListEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Price Lists record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Price Lists record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPriceListEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Price Lists entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: The effective end date must be on or after the effective start date when both dates are provided.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateEffectiveToAfterEffectiveFrom(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The effective end date must be on or after the effective start date when both dates are provided.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEffectiveToAfterEffectiveFrom(result: ValidationResult) {
    	if (this.EffectiveFrom != null && this.EffectiveTo != null) {
    		if (this.EffectiveTo < this.EffectiveFrom) {
    			result.Errors.push(new ValidationErrorInfo(
    				"EffectiveTo",
    				"The Effective To date must be on or after the Effective From date.",
    				this.EffectiveTo,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Stable machine code. Unique.
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Display name.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: EffectiveFrom
    * * Display Name: Effective From
    * * SQL Data Type: date
    * * Description: List validity start.
    */
    get EffectiveFrom(): Date | null {
        return this.Get('EffectiveFrom');
    }
    set EffectiveFrom(value: Date | null) {
        this.Set('EffectiveFrom', value);
    }

    /**
    * * Field Name: EffectiveTo
    * * Display Name: Effective To
    * * SQL Data Type: date
    * * Description: List validity end.
    */
    get EffectiveTo(): Date | null {
        return this.Get('EffectiveTo');
    }
    set EffectiveTo(value: Date | null) {
        this.Set('EffectiveTo', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(10)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
    * * Description: Active | Inactive. Deliberately NO CompanyID on this table: every price in a list points at a Product that already carries its company, so a column here would only be an administrative guardrail - and it would force a group-wide member rate to be duplicated per company.
    */
    get Status(): 'Active' | 'Inactive' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Inactive') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Price Tiers - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PriceTier
 * * Base View: vwPriceTiers
 * * @description Volume/quantity break under a Tiered or Volume ProductPrice (BO-D33).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Price Tiers')
export class mjBizAppsOrdersPriceTierEntity extends BaseEntity<mjBizAppsOrdersPriceTierEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Price Tiers record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Price Tiers record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPriceTierEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Price Tiers entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: The maximum quantity must be greater than or equal to the minimum quantity when a maximum quantity is specified.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateMaxQuantityGreaterThanOrEqualToMinQuantity(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The maximum quantity must be greater than or equal to the minimum quantity when a maximum quantity is specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxQuantityGreaterThanOrEqualToMinQuantity(result: ValidationResult) {
    	if (this.MaxQuantity != null && this.MaxQuantity < this.MinQuantity) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxQuantity",
    			"The maximum quantity (" + this.MaxQuantity + ") cannot be less than the minimum quantity (" + this.MinQuantity + ").",
    			this.MaxQuantity,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: ProductPriceID
    * * Display Name: Product Price
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Prices (vwProductPrices.ID)
    */
    get ProductPriceID(): string {
        return this.Get('ProductPriceID');
    }
    set ProductPriceID(value: string) {
        this.Set('ProductPriceID', value);
    }

    /**
    * * Field Name: MinQuantity
    * * Display Name: Minimum Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Tier lower bound (inclusive).
    */
    get MinQuantity(): number {
        return this.Get('MinQuantity');
    }
    set MinQuantity(value: number) {
        this.Set('MinQuantity', value);
    }

    /**
    * * Field Name: MaxQuantity
    * * Display Name: Maximum Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Tier upper bound. NULL = unbounded top tier.
    */
    get MaxQuantity(): number | null {
        return this.Get('MaxQuantity');
    }
    set MaxQuantity(value: number | null) {
        this.Set('MaxQuantity', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(19, 4)
    * * Description: Per-unit (or flat) price within this tier.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: SortOrder
    * * Display Name: Sort Order
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Display order of tiers.
    */
    get SortOrder(): number {
        return this.Get('SortOrder');
    }
    set SortOrder(value: number) {
        this.Set('SortOrder', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: ProductPrice
    * * Display Name: Product Price
    * * SQL Data Type: nvarchar(100)
    */
    get ProductPrice(): string | null {
        return this.Get('ProductPrice');
    }
}


/**
 * MJ_BizApps_Orders: Product Bundle Items - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ProductBundleItem
 * * Base View: vwProductBundleItems
 * * @description Component membership of a bundle product (BO-D32/D41): one structure powering bundle-line ordering and fast-path expansion.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Product Bundle Items')
export class mjBizAppsOrdersProductBundleItemEntity extends BaseEntity<mjBizAppsOrdersProductBundleItemEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Product Bundle Items record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Product Bundle Items record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersProductBundleItemEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Product Bundle Items entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Quantity: The quantity of a component product in a bundle must be greater than zero to ensure valid bundle definitions.
    * * Table-Level: A bundle product cannot have itself as a component. The bundle product and the component product must be different to prevent invalid self-referencing product configurations.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateQuantityGreaterThanZero(result);
        this.ValidateBundleProductAndComponentProductAreDifferent(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The quantity of a component product in a bundle must be greater than zero to ensure valid bundle definitions.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateQuantityGreaterThanZero(result: ValidationResult) {
    	if (this.Quantity != null && this.Quantity <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Quantity",
    			"Quantity must be greater than zero.",
    			this.Quantity,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A bundle product cannot have itself as a component. The bundle product and the component product must be different to prevent invalid self-referencing product configurations.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateBundleProductAndComponentProductAreDifferent(result: ValidationResult) {
    	if (this.BundleProductID != null && this.ComponentProductID != null && UUIDsEqual(this.BundleProductID, this.ComponentProductID)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ComponentProductID",
    			"The component product cannot be the same as the bundle product.",
    			this.ComponentProductID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: BundleProductID
    * * Display Name: Bundle Product ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get BundleProductID(): string {
        return this.Get('BundleProductID');
    }
    set BundleProductID(value: string) {
        this.Set('BundleProductID', value);
    }

    /**
    * * Field Name: ComponentProductID
    * * Display Name: Component Product ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get ComponentProductID(): string {
        return this.Get('ComponentProductID');
    }
    set ComponentProductID(value: string) {
        this.Set('ComponentProductID', value);
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Default Value: 1
    * * Description: Quantity of the component per one bundle.
    */
    get Quantity(): number {
        return this.Get('Quantity');
    }
    set Quantity(value: number) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: PricingMode
    * * Display Name: Pricing Mode
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Bundled
    * * Value List Type: List
    * * Possible Values 
    *   * Bundled
    *   * SumOfParts
    * * Description: Bundled (fixed bundle price, SSP-allocated) | SumOfParts (components price individually).
    */
    get PricingMode(): 'Bundled' | 'SumOfParts' {
        return this.Get('PricingMode');
    }
    set PricingMode(value: 'Bundled' | 'SumOfParts') {
        this.Set('PricingMode', value);
    }

    /**
    * * Field Name: SortOrder
    * * Display Name: Sort Order
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Display order of components within the bundle.
    */
    get SortOrder(): number {
        return this.Get('SortOrder');
    }
    set SortOrder(value: number) {
        this.Set('SortOrder', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: BundleProduct
    * * Display Name: Bundle Product
    * * SQL Data Type: nvarchar(200)
    */
    get BundleProduct(): string | null {
        return this.Get('BundleProduct');
    }

    /**
    * * Field Name: ComponentProduct
    * * Display Name: Component Product
    * * SQL Data Type: nvarchar(200)
    */
    get ComponentProduct(): string | null {
        return this.Get('ComponentProduct');
    }
}


/**
 * MJ_BizApps_Orders: Product Categories - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ProductCategory
 * * Base View: vwProductCategories
 * * @description PER-COMPANY hierarchical grouping of products (D7): each company owns its own category tree; identical names across companies display-collapse in the UI. The account resolver walks the ParentProductCategoryID tree upward within the company.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Product Categories')
export class mjBizAppsOrdersProductCategoryEntity extends BaseEntity<mjBizAppsOrdersProductCategoryEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Product Categories record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Product Categories record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersProductCategoryEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Product Categories entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * RenewalIncreasePercent: Renewal increase percentage must be between 0 and 100 when provided.
    * * Table-Level: A product category cannot be its own parent category to prevent circular references in the category hierarchy.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateRenewalIncreasePercentRange(result);
        this.ValidateParentProductCategoryIDNotEqualToID(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Renewal increase percentage must be between 0 and 100 when provided.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRenewalIncreasePercentRange(result: ValidationResult) {
    	if (this.RenewalIncreasePercent != null && (this.RenewalIncreasePercent < 0 || this.RenewalIncreasePercent > 100)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"RenewalIncreasePercent",
    			"Renewal increase percentage must be between 0 and 100.",
    			this.RenewalIncreasePercent,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A product category cannot be its own parent category to prevent circular references in the category hierarchy.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateParentProductCategoryIDNotEqualToID(result: ValidationResult) {
        if (this.ParentProductCategoryID != null && UUIDsEqual(this.ParentProductCategoryID, this.ID)) {
            result.Errors.push(new ValidationErrorInfo(
                "ParentProductCategoryID",
                "A product category cannot be its own parent category.",
                this.ParentProductCategoryID,
                ValidationErrorType.Failure
            ));
        }
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: The company that owns this category tree (D7). No shared/global categories. FK to __mj.Company.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Stable machine code for the category. Unique when present.
    */
    get Code(): string | null {
        return this.Get('Code');
    }
    set Code(value: string | null) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Display name of the category.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: ParentProductCategoryID
    * * Display Name: Parent Category ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)
    */
    get ParentProductCategoryID(): string | null {
        return this.Get('ParentProductCategoryID');
    }
    set ParentProductCategoryID(value: string | null) {
        this.Set('ParentProductCategoryID', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Optional description of the category.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether this category is active and selectable.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: DefaultIsTaxable
    * * Display Name: Default Is Taxable
    * * SQL Data Type: bit
    * * Description: Default taxability for products in this category (D73). NULL means the walk continues to this category's PARENT, then upward to the root, and only then to the product type. Taxability resolves product -> category -> ancestors -> type, most specific wins - the same walk GL accounts use.
    */
    get DefaultIsTaxable(): boolean | null {
        return this.Get('DefaultIsTaxable');
    }
    set DefaultIsTaxable(value: boolean | null) {
        this.Set('DefaultIsTaxable', value);
    }

    /**
    * * Field Name: DefaultTaxCategory
    * * Display Name: Default Tax Category
    * * SQL Data Type: nvarchar(50)
    * * Description: Default taxability key for products in this category, matched against accounting's TaxRate.TaxCategory. NULL means the walk continues up the category tree and then to the product type.
    */
    get DefaultTaxCategory(): string | null {
        return this.Get('DefaultTaxCategory');
    }
    set DefaultTaxCategory(value: string | null) {
        this.Set('DefaultTaxCategory', value);
    }

    /**
    * * Field Name: DefaultEntitlementGrantTiming
    * * Display Name: Default Entitlement Grant Timing
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * OnActivation
    *   * OnConfirm
    *   * OnFirstPayment
    *   * OnPaidInFull
    */
    get DefaultEntitlementGrantTiming(): 'OnActivation' | 'OnConfirm' | 'OnFirstPayment' | 'OnPaidInFull' | null {
        return this.Get('DefaultEntitlementGrantTiming');
    }
    set DefaultEntitlementGrantTiming(value: 'OnActivation' | 'OnConfirm' | 'OnFirstPayment' | 'OnPaidInFull' | null) {
        this.Set('DefaultEntitlementGrantTiming', value);
    }

    /**
    * * Field Name: DefaultEntitlementQuantityMode
    * * Display Name: Default Entitlement Quantity Mode
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Flat
    *   * PerUnit
    */
    get DefaultEntitlementQuantityMode(): 'Flat' | 'PerUnit' | null {
        return this.Get('DefaultEntitlementQuantityMode');
    }
    set DefaultEntitlementQuantityMode(value: 'Flat' | 'PerUnit' | null) {
        this.Set('DefaultEntitlementQuantityMode', value);
    }

    /**
    * * Field Name: DefaultEntitlementValidityMode
    * * Display Name: Default Entitlement Validity Mode
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm
    */
    get DefaultEntitlementValidityMode(): 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' | null {
        return this.Get('DefaultEntitlementValidityMode');
    }
    set DefaultEntitlementValidityMode(value: 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' | null) {
        this.Set('DefaultEntitlementValidityMode', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PricingDriverClass
    * * Display Name: Pricing Driver Class
    * * SQL Data Type: nvarchar(255)
    * * Description: ClassFactory key of a BasePriceResolver subclass for every product in this category (and, unless overridden, its child categories), or NULL. See Product.PricingDriverClass for the resolution order.
    */
    get PricingDriverClass(): string | null {
        return this.Get('PricingDriverClass');
    }
    set PricingDriverClass(value: string | null) {
        this.Set('PricingDriverClass', value);
    }

    /**
    * * Field Name: RenewalIncreasePercent
    * * Display Name: Renewal Increase Percent
    * * SQL Data Type: decimal(7, 4)
    * * Description: Percent added to a subscription's price when it renews, for every product in this category and its child categories. NULL means inherit from the parent category, then the company's OrderCompanyPolicy. A subscription or product value overrides it.
    */
    get RenewalIncreasePercent(): number | null {
        return this.Get('RenewalIncreasePercent');
    }
    set RenewalIncreasePercent(value: number | null) {
        this.Set('RenewalIncreasePercent', value);
    }

    /**
    * * Field Name: RequiresSaleApproval
    * * Display Name: Requires Sale Approval
    * * SQL Data Type: bit
    * * Description: When true, every line for a product in this category holds its order at confirm until an approved concession, decided by the ConcessionLimit rule's approving role, covers it. NULL means inherit from the next level: the parent category, then the product type. A product's own value overrides this.
    */
    get RequiresSaleApproval(): boolean | null {
        return this.Get('RequiresSaleApproval');
    }
    set RequiresSaleApproval(value: boolean | null) {
        this.Set('RequiresSaleApproval', value);
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: ParentProductCategory
    * * Display Name: Parent Category
    * * SQL Data Type: nvarchar(200)
    */
    get ParentProductCategory(): string | null {
        return this.Get('ParentProductCategory');
    }

    /**
    * * Field Name: RootParentProductCategoryID
    * * Display Name: Root Parent Product Category ID
    * * SQL Data Type: uniqueidentifier
    */
    get RootParentProductCategoryID(): string | null {
        return this.Get('RootParentProductCategoryID');
    }

    /**
    * * Field Name: ParentProductCategoryIDDepth
    * * Display Name: Parent Product Category ID Depth
    * * SQL Data Type: int
    */
    get ParentProductCategoryIDDepth(): number | null {
        return this.Get('ParentProductCategoryIDDepth');
    }

    /**
    * * Field Name: ParentProductCategoryIDPath
    * * Display Name: Parent Product Category ID Path
    * * SQL Data Type: nvarchar(MAX)
    */
    get ParentProductCategoryIDPath(): string | null {
        return this.Get('ParentProductCategoryIDPath');
    }

    /**
    * * Field Name: ParentProductCategoryIDIsLeaf
    * * Display Name: Parent Product Category ID Is Leaf
    * * SQL Data Type: bit
    */
    get ParentProductCategoryIDIsLeaf(): boolean | null {
        return this.Get('ParentProductCategoryIDIsLeaf');
    }

    /**
    * * Field Name: ParentProductCategoryIDChildCount
    * * Display Name: Parent Product Category ID Child Count
    * * SQL Data Type: int
    */
    get ParentProductCategoryIDChildCount(): number | null {
        return this.Get('ParentProductCategoryIDChildCount');
    }
}


/**
 * MJ_BizApps_Orders: Product Entitlements - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ProductEntitlement
 * * Base View: vwProductEntitlements
 * * @description The DEFINITION of what purchasing a product grants (BO-D34): feature, access level, or resource quantity. EntitlementGrant is the per-purchase instance.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Product Entitlements')
export class mjBizAppsOrdersProductEntitlementEntity extends BaseEntity<mjBizAppsOrdersProductEntitlementEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Product Entitlements record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Product Entitlements record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersProductEntitlementEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Product Entitlements entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * AccessLagHours: Access lag hours, if specified, must be a non-negative number (0 or greater).
    * * AccessLeadHours: Access lead hours must be zero or a positive number when specified.
    * * Table-Level: Choice group key and choice option value must either both be specified or both be left blank.
    * * Table-Level: When Validity Mode is set to FixedDuration, Validity Duration Days must be greater than 0.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAccessLagHoursGreaterThanOrEqualToZero(result);
        this.ValidateAccessLeadHours(result);
        this.ValidateChoiceGroupKeyAndChoiceOptionValueCoexistence(result);
        this.ValidateValidityDurationDaysForFixedDuration(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Access lag hours, if specified, must be a non-negative number (0 or greater).
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAccessLagHoursGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.AccessLagHours != null && this.AccessLagHours < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"AccessLagHours",
    			"Access lag hours must be greater than or equal to 0.",
    			this.AccessLagHours,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Access lead hours must be zero or a positive number when specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAccessLeadHours(result: ValidationResult) {
    	if (this.AccessLeadHours != null && this.AccessLeadHours < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"AccessLeadHours",
    			"Access lead hours must be greater than or equal to 0.",
    			this.AccessLeadHours,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Choice group key and choice option value must either both be specified or both be left blank.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateChoiceGroupKeyAndChoiceOptionValueCoexistence(result: ValidationResult) {
    	const hasGroupKey = this.ChoiceGroupKey != null && this.ChoiceGroupKey !== "";
    	const hasOptionValue = this.ChoiceOptionValue != null && this.ChoiceOptionValue !== "";
    
    	if (hasGroupKey !== hasOptionValue) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ChoiceGroupKey",
    			"Choice Group Key and Choice Option Value must either both be provided or both be left empty.",
    			this.ChoiceGroupKey,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When Validity Mode is set to FixedDuration, Validity Duration Days must be greater than 0.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateValidityDurationDaysForFixedDuration(result: ValidationResult) {
    	if (this.ValidityMode === 'FixedDuration' && (this.ValidityDurationDays == null || this.ValidityDurationDays <= 0)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ValidityDurationDays",
    			"Validity Duration Days must be greater than 0 when Validity Mode is FixedDuration.",
    			this.ValidityDurationDays,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: ProductID
    * * Display Name: Product ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get ProductID(): string {
        return this.Get('ProductID');
    }
    set ProductID(value: string) {
        this.Set('ProductID', value);
    }

    /**
    * * Field Name: EntitlementType
    * * Display Name: Entitlement Type
    * * SQL Data Type: nvarchar(40)
    * * Value List Type: List
    * * Possible Values 
    *   * AccessLevel
    *   * Custom
    *   * Feature
    *   * ResourceQuantity
    * * Description: Feature | AccessLevel | ResourceQuantity | Custom.
    */
    get EntitlementType(): 'AccessLevel' | 'Custom' | 'Feature' | 'ResourceQuantity' {
        return this.Get('EntitlementType');
    }
    set EntitlementType(value: 'AccessLevel' | 'Custom' | 'Feature' | 'ResourceQuantity') {
        this.Set('EntitlementType', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Entitlement Code
    * * SQL Data Type: nvarchar(80)
    * * Description: Machine key consumed by downstream apps (unique per product).
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Display name of the entitlement.
    */
    get Name(): string | null {
        return this.Get('Name');
    }
    set Name(value: string | null) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Granted quantity for ResourceQuantity entitlements (e.g. 100 GB, 5 seats).
    */
    get Quantity(): number | null {
        return this.Get('Quantity');
    }
    set Quantity(value: number | null) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: UnitOfMeasure
    * * Display Name: Unit of Measure
    * * SQL Data Type: nvarchar(40)
    * * Description: Unit for Quantity (GB, seats, hours, ...).
    */
    get UnitOfMeasure(): string | null {
        return this.Get('UnitOfMeasure');
    }
    set UnitOfMeasure(value: string | null) {
        this.Set('UnitOfMeasure', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether this entitlement is currently granted by new purchases.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: ValidityMode
    * * Display Name: Validity Mode
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm
    */
    get ValidityMode(): 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' | null {
        return this.Get('ValidityMode');
    }
    set ValidityMode(value: 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' | null) {
        this.Set('ValidityMode', value);
    }

    /**
    * * Field Name: ValidityDurationDays
    * * Display Name: Validity Duration (Days)
    * * SQL Data Type: int
    */
    get ValidityDurationDays(): number | null {
        return this.Get('ValidityDurationDays');
    }
    set ValidityDurationDays(value: number | null) {
        this.Set('ValidityDurationDays', value);
    }

    /**
    * * Field Name: AccessLeadHours
    * * Display Name: Access Lead Hours
    * * SQL Data Type: int
    */
    get AccessLeadHours(): number | null {
        return this.Get('AccessLeadHours');
    }
    set AccessLeadHours(value: number | null) {
        this.Set('AccessLeadHours', value);
    }

    /**
    * * Field Name: AccessLagHours
    * * Display Name: Access Lag Hours
    * * SQL Data Type: int
    */
    get AccessLagHours(): number | null {
        return this.Get('AccessLagHours');
    }
    set AccessLagHours(value: number | null) {
        this.Set('AccessLagHours', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: ChoiceGroupKey
    * * Display Name: Choice Group Key
    * * SQL Data Type: nvarchar(100)
    * * Description: With ChoiceOptionValue, makes this entitlement conditional: it is granted only on an order line that carries this choice (an OrderLineChoice row with this GroupKey and OptionValue). NULL grants it on every line of the product.
    */
    get ChoiceGroupKey(): string | null {
        return this.Get('ChoiceGroupKey');
    }
    set ChoiceGroupKey(value: string | null) {
        this.Set('ChoiceGroupKey', value);
    }

    /**
    * * Field Name: ChoiceOptionValue
    * * Display Name: Choice Option Value
    * * SQL Data Type: nvarchar(100)
    * * Description: The option value, within ChoiceGroupKey, that the line must carry for this entitlement to be granted. Set together with ChoiceGroupKey or not at all.
    */
    get ChoiceOptionValue(): string | null {
        return this.Get('ChoiceOptionValue');
    }
    set ChoiceOptionValue(value: string | null) {
        this.Set('ChoiceOptionValue', value);
    }

    /**
    * * Field Name: Product
    * * Display Name: Product Name
    * * SQL Data Type: nvarchar(200)
    */
    get Product(): string | null {
        return this.Get('Product');
    }
}


/**
 * MJ_BizApps_Orders: Product Prices - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ProductPrice
 * * Base View: vwProductPrices
 * * @description ONE ROW IS ONE PRICE RULE. Several rows per product and list express quantity bands, seasons, promotional windows and time-of-day rates; Priority disambiguates. The row carries both the applicability predicates and the outcome, so there is no separate rule table to keep in step. Ties on Priority are refused when WRITTEN, not resolved when read - an arbitrary winner between two applicable rules is stable in test and liable to flip in production.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Product Prices')
export class mjBizAppsOrdersProductPriceEntity extends BaseEntity<mjBizAppsOrdersProductPriceEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Product Prices record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Product Prices record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersProductPriceEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Product Prices entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Applicability: Applicability settings must be in a valid JSON format when provided.
    * * Table-Level: The end date (Effective To) must be on or after the start date (Effective From) if an end date is specified.
    * * Table-Level: If both a minimum and maximum quantity are specified, the maximum quantity must be greater than or equal to the minimum quantity to ensure a valid range.
    * * Table-Level: If the pricing model is set to 'Package', a package quantity greater than zero must be specified.
    * * Table-Level: Each record must be associated with either a product or a product category, but not both.
    * * Table-Level: The maximum recurrence day of the month must be greater than or equal to the minimum recurrence day of the month when both are specified.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateApplicabilityJsonFormat(result);
        this.ValidateEffectiveToGreaterThanOrEqualToEffectiveFrom(result);
        this.ValidateMaxQuantityGreaterThanOrEqualToMinQuantity(result);
        this.ValidatePackageQuantityForPackagePricingModel(result);
        this.ValidateProductOrProductCategory(result);
        this.ValidateRecurrenceDayOfMonthRange(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Applicability settings must be in a valid JSON format when provided.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateApplicabilityJsonFormat(result: ValidationResult) {
    	if (this.Applicability != null && this.Applicability.trim() !== "") {
    		try {
    			JSON.parse(this.Applicability);
    		} catch (e) {
    			result.Errors.push(new ValidationErrorInfo(
    				"Applicability",
    				"Applicability must be a valid JSON formatted string.",
    				this.Applicability,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * The end date (Effective To) must be on or after the start date (Effective From) if an end date is specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEffectiveToGreaterThanOrEqualToEffectiveFrom(result: ValidationResult) {
    	if (this.EffectiveTo != null && this.EffectiveFrom != null) {
    		if (this.EffectiveTo < this.EffectiveFrom) {
    			result.Errors.push(new ValidationErrorInfo(
    				"EffectiveTo",
    				"The Effective To date must be on or after the Effective From date.",
    				this.EffectiveTo,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * If both a minimum and maximum quantity are specified, the maximum quantity must be greater than or equal to the minimum quantity to ensure a valid range.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxQuantityGreaterThanOrEqualToMinQuantity(result: ValidationResult) {
    	if (this.MinQuantity != null && this.MaxQuantity != null) {
    		if (this.MaxQuantity < this.MinQuantity) {
    			result.Errors.push(new ValidationErrorInfo(
    				"MaxQuantity",
    				"The maximum quantity must be greater than or equal to the minimum quantity.",
    				this.MaxQuantity,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * If the pricing model is set to 'Package', a package quantity greater than zero must be specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePackageQuantityForPackagePricingModel(result: ValidationResult) {
        if (this.PricingModel === "Package") {
            if (this.PackageQuantity == null || this.PackageQuantity <= 0) {
                result.Errors.push(new ValidationErrorInfo(
                    "PackageQuantity",
                    "Package Quantity must be greater than 0 when the Pricing Model is set to 'Package'.",
                    this.PackageQuantity,
                    ValidationErrorType.Failure
                ));
            }
        }
    }

    /**
    * Each record must be associated with either a product or a product category, but not both.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateProductOrProductCategory(result: ValidationResult) {
    	const hasProduct = this.ProductID != null;
    	const hasCategory = this.ProductCategoryID != null;
    	if (hasProduct === hasCategory) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ProductID",
    			"Either a Product or a Product Category must be specified, but not both.",
    			this.ProductID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The maximum recurrence day of the month must be greater than or equal to the minimum recurrence day of the month when both are specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRecurrenceDayOfMonthRange(result: ValidationResult) {
    	if (this.RecurrenceDayOfMonthMin != null && this.RecurrenceDayOfMonthMax != null) {
    		if (this.RecurrenceDayOfMonthMax < this.RecurrenceDayOfMonthMin) {
    			result.Errors.push(new ValidationErrorInfo(
    				"RecurrenceDayOfMonthMax",
    				"The maximum recurrence day of the month (" + this.RecurrenceDayOfMonthMax + ") cannot be less than the minimum recurrence day of the month (" + this.RecurrenceDayOfMonthMin + ").",
    				this.RecurrenceDayOfMonthMax,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: ProductID
    * * Display Name: Product ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get ProductID(): string | null {
        return this.Get('ProductID');
    }
    set ProductID(value: string | null) {
        this.Set('ProductID', value);
    }

    /**
    * * Field Name: PriceListID
    * * Display Name: Price List ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Price Lists (vwPriceLists.ID)
    * * Description: The list this rule belongs to. NULL means the product's BASE price, which is what a customer with no price-list assignment resolves to.
    */
    get PriceListID(): string | null {
        return this.Get('PriceListID');
    }
    set PriceListID(value: string | null) {
        this.Set('PriceListID', value);
    }

    /**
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
    * * Description: Flat | PerUnit | Tiered | Volume | Package | Usage.
    */
    get PricingModel(): 'Flat' | 'Package' | 'PerUnit' | 'Tiered' | 'Usage' | 'Volume' {
        return this.Get('PricingModel');
    }
    set PricingModel(value: 'Flat' | 'Package' | 'PerUnit' | 'Tiered' | 'Usage' | 'Volume') {
        this.Set('PricingModel', value);
    }

    /**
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
    * * Description: Standard | Setup | Recurring | Overage.
    */
    get FeeType(): 'Overage' | 'Recurring' | 'Setup' | 'Standard' {
        return this.Get('FeeType');
    }
    set FeeType(value: 'Overage' | 'Recurring' | 'Setup' | 'Standard') {
        this.Set('FeeType', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(19, 4)
    * * Description: Base/flat amount; tier detail lives in PriceTier.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: UnitOfMeasure
    * * Display Name: Unit Of Measure
    * * SQL Data Type: nvarchar(40)
    * * Description: Pricing unit (each, month, hour, GB, seat, ...).
    */
    get UnitOfMeasure(): string | null {
        return this.Get('UnitOfMeasure');
    }
    set UnitOfMeasure(value: string | null) {
        this.Set('UnitOfMeasure', value);
    }

    /**
    * * Field Name: PackageQuantity
    * * Display Name: Package Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Package model only: this many units for Amount (twelve for the price of ten).
    */
    get PackageQuantity(): number | null {
        return this.Get('PackageQuantity');
    }
    set PackageQuantity(value: number | null) {
        this.Set('PackageQuantity', value);
    }

    /**
    * * Field Name: MinQuantity
    * * Display Name: Minimum Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Minimum quantity this price applies to.
    */
    get MinQuantity(): number | null {
        return this.Get('MinQuantity');
    }
    set MinQuantity(value: number | null) {
        this.Set('MinQuantity', value);
    }

    /**
    * * Field Name: MaxQuantity
    * * Display Name: Maximum Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Maximum quantity this price applies to.
    */
    get MaxQuantity(): number | null {
        return this.Get('MaxQuantity');
    }
    set MaxQuantity(value: number | null) {
        this.Set('MaxQuantity', value);
    }

    /**
    * * Field Name: EffectiveFrom
    * * Display Name: Effective From
    * * SQL Data Type: date
    * * Description: Price validity start.
    */
    get EffectiveFrom(): Date {
        return this.Get('EffectiveFrom');
    }
    set EffectiveFrom(value: Date) {
        this.Set('EffectiveFrom', value);
    }

    /**
    * * Field Name: EffectiveTo
    * * Display Name: Effective To
    * * SQL Data Type: date
    * * Description: Price validity end.
    */
    get EffectiveTo(): Date | null {
        return this.Get('EffectiveTo');
    }
    set EffectiveTo(value: Date | null) {
        this.Set('EffectiveTo', value);
    }

    /**
    * * Field Name: RecurrenceMonths
    * * Display Name: Recurrence Months
    * * SQL Data Type: nvarchar(40)
    * * Description: Comma-separated month numbers this rule applies in, e.g. '11,12' for a winter rate. Evaluated in TypeScript and never filtered in SQL, which is why it is a string rather than a child table.
    */
    get RecurrenceMonths(): string | null {
        return this.Get('RecurrenceMonths');
    }
    set RecurrenceMonths(value: string | null) {
        this.Set('RecurrenceMonths', value);
    }

    /**
    * * Field Name: RecurrenceDaysOfWeek
    * * Display Name: Recurrence Days Of Week
    * * SQL Data Type: nvarchar(20)
    * * Description: Comma-separated ISO day numbers (Monday=1) this rule applies on.
    */
    get RecurrenceDaysOfWeek(): string | null {
        return this.Get('RecurrenceDaysOfWeek');
    }
    set RecurrenceDaysOfWeek(value: string | null) {
        this.Set('RecurrenceDaysOfWeek', value);
    }

    /**
    * * Field Name: RecurrenceDayOfMonthMin
    * * Display Name: Recurrence Day Of Month Min
    * * SQL Data Type: tinyint
    * * Description: Start of a day-of-month window, for rules like 'the first week of any month'.
    */
    get RecurrenceDayOfMonthMin(): number | null {
        return this.Get('RecurrenceDayOfMonthMin');
    }
    set RecurrenceDayOfMonthMin(value: number | null) {
        this.Set('RecurrenceDayOfMonthMin', value);
    }

    /**
    * * Field Name: RecurrenceDayOfMonthMax
    * * Display Name: Recurrence Day Of Month Max
    * * SQL Data Type: tinyint
    * * Description: End of the day-of-month window.
    */
    get RecurrenceDayOfMonthMax(): number | null {
        return this.Get('RecurrenceDayOfMonthMax');
    }
    set RecurrenceDayOfMonthMax(value: number | null) {
        this.Set('RecurrenceDayOfMonthMax', value);
    }

    /**
    * * Field Name: TimeOfDayStart
    * * Display Name: Time Of Day Start
    * * SQL Data Type: time
    * * Description: Start of a daily window, in the OWNING COMPANY's timezone. Left unstated, a happy-hour rate would run at the wrong hour for every entity but one.
    */
    get TimeOfDayStart(): Date | null {
        return this.Get('TimeOfDayStart');
    }
    set TimeOfDayStart(value: Date | null) {
        this.Set('TimeOfDayStart', value);
    }

    /**
    * * Field Name: TimeOfDayEnd
    * * Display Name: Time Of Day End
    * * SQL Data Type: time
    * * Description: End of the daily window, in the owning company's timezone.
    */
    get TimeOfDayEnd(): Date | null {
        return this.Get('TimeOfDayEnd');
    }
    set TimeOfDayEnd(value: Date | null) {
        this.Set('TimeOfDayEnd', value);
    }

    /**
    * * Field Name: Priority
    * * Display Name: Priority
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Disambiguates overlapping rules; highest wins. Two applicable rules sharing a priority are refused at write time.
    */
    get Priority(): number {
        return this.Get('Priority');
    }
    set Priority(value: number) {
        this.Set('Priority', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(10)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
    * * Description: Active | Inactive. Only Active rules resolve.
    */
    get Status(): 'Active' | 'Inactive' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Inactive') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Why this rule exists, in words - the thing nobody can reconstruct from the predicates a year later.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(100)
    * * Description: Staff-facing name of this price (Member, Non-member, Early bird). Unique per product or per category.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: ProductCategoryID
    * * Display Name: Product Category ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)
    * * Description: When set, this price hangs on a Product Category and is inherited by products in that tree unless a same-Name row exists on the product. Exactly one of ProductID or ProductCategoryID.
    */
    get ProductCategoryID(): string | null {
        return this.Get('ProductCategoryID');
    }
    set ProductCategoryID(value: string | null) {
        this.Set('ProductCategoryID', value);
    }

    /**
    * * Field Name: Applicability
    * * Display Name: Applicability
    * * SQL Data Type: nvarchar(MAX)
    * * Description: CompositeFilterDescriptor JSON (Kendo / mj-filter-builder). Null = always applies. Field names are Source.Field (e.g. BillToOrganization.Type). Evaluated in memory against Order, Product, bill-to/ship-to Person/Organization/Address.
    */
    get Applicability(): string | null {
        return this.Get('Applicability');
    }
    set Applicability(value: string | null) {
        this.Set('Applicability', value);
    }

    /**
    * * Field Name: Product
    * * Display Name: Product
    * * SQL Data Type: nvarchar(200)
    */
    get Product(): string | null {
        return this.Get('Product');
    }

    /**
    * * Field Name: PriceList
    * * Display Name: Price List
    * * SQL Data Type: nvarchar(200)
    */
    get PriceList(): string | null {
        return this.Get('PriceList');
    }

    /**
    * * Field Name: ProductCategory
    * * Display Name: Product Category
    * * SQL Data Type: nvarchar(200)
    */
    get ProductCategory(): string | null {
        return this.Get('ProductCategory');
    }
}


/**
 * MJ_BizApps_Orders: Product Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ProductType
 * * Base View: vwProductTypes
 * * @description Classifies products (e.g. Physical Good, Service, Subscription).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Product Types')
export class mjBizAppsOrdersProductTypeEntity extends BaseEntity<mjBizAppsOrdersProductTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Product Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Product Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersProductTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Stable machine code (Event, Membership, PhysicalGood, ...). Unique when present; seeded types carry codes.
    */
    get Code(): string | null {
        return this.Get('Code');
    }
    set Code(value: string | null) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(100)
    * * Description: Display name of the product type. Unique.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Optional description of the product type.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: RequiresFulfillment
    * * Display Name: Requires Fulfillment
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: When 1, orders containing products of this type hold at Posted until a fulfiller marks every such line Fulfilled; when no line requires fulfillment the order auto-advances to Fulfilled.
    */
    get RequiresFulfillment(): boolean {
        return this.Get('RequiresFulfillment');
    }
    set RequiresFulfillment(value: boolean) {
        this.Set('RequiresFulfillment', value);
    }

    /**
    * * Field Name: DefaultRevenueRecognitionTypeID
    * * Display Name: Default Revenue Recognition Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Revenue Recognition Types (vwRevenueRecognitionTypes.ID)
    */
    get DefaultRevenueRecognitionTypeID(): string | null {
        return this.Get('DefaultRevenueRecognitionTypeID');
    }
    set DefaultRevenueRecognitionTypeID(value: string | null) {
        this.Set('DefaultRevenueRecognitionTypeID', value);
    }

    /**
    * * Field Name: DefaultIsTaxable
    * * Display Name: Default Is Taxable
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Default taxability stamped onto new products of this type.
    */
    get DefaultIsTaxable(): boolean {
        return this.Get('DefaultIsTaxable');
    }
    set DefaultIsTaxable(value: boolean) {
        this.Set('DefaultIsTaxable', value);
    }

    /**
    * * Field Name: DefaultTaxCategory
    * * Display Name: Default Tax Category
    * * SQL Data Type: nvarchar(50)
    * * Description: Default taxability key for products of this type - the backstop of the taxability walk, used when neither the product nor its category names one.
    */
    get DefaultTaxCategory(): string | null {
        return this.Get('DefaultTaxCategory');
    }
    set DefaultTaxCategory(value: string | null) {
        this.Set('DefaultTaxCategory', value);
    }

    /**
    * * Field Name: DefaultSubscriptionTypeID
    * * Display Name: Default Subscription Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Types (vwSubscriptionTypes.ID)
    */
    get DefaultSubscriptionTypeID(): string | null {
        return this.Get('DefaultSubscriptionTypeID');
    }
    set DefaultSubscriptionTypeID(value: string | null) {
        this.Set('DefaultSubscriptionTypeID', value);
    }

    /**
    * * Field Name: ProductExtensionEntity
    * * Display Name: Product Extension Entity
    * * SQL Data Type: nvarchar(255)
    * * Description: MJ entity name of the IsA Product-level extension for this type (e.g. MJ_BizApps_Orders: Event Products). NULL = no extension (BO-D37).
    */
    get ProductExtensionEntity(): string | null {
        return this.Get('ProductExtensionEntity');
    }
    set ProductExtensionEntity(value: string | null) {
        this.Set('ProductExtensionEntity', value);
    }

    /**
    * * Field Name: OrderLineExtensionEntity
    * * Display Name: Order Line Extension Entity
    * * SQL Data Type: nvarchar(255)
    * * Description: MJ entity name of the IsA OrderLine-level extension for this type (e.g. MJ_BizApps_Orders: Event Order Lines). NULL = no extension (BO-D37).
    */
    get OrderLineExtensionEntity(): string | null {
        return this.Get('OrderLineExtensionEntity');
    }
    set OrderLineExtensionEntity(value: string | null) {
        this.Set('OrderLineExtensionEntity', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether this type is active and selectable.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: DefaultEntitlementGrantTiming
    * * Display Name: Default Entitlement Grant Timing
    * * SQL Data Type: nvarchar(20)
    * * Default Value: OnConfirm
    * * Value List Type: List
    * * Possible Values 
    *   * OnActivation
    *   * OnConfirm
    *   * OnFirstPayment
    *   * OnPaidInFull
    */
    get DefaultEntitlementGrantTiming(): 'OnActivation' | 'OnConfirm' | 'OnFirstPayment' | 'OnPaidInFull' {
        return this.Get('DefaultEntitlementGrantTiming');
    }
    set DefaultEntitlementGrantTiming(value: 'OnActivation' | 'OnConfirm' | 'OnFirstPayment' | 'OnPaidInFull') {
        this.Set('DefaultEntitlementGrantTiming', value);
    }

    /**
    * * Field Name: DefaultEntitlementQuantityMode
    * * Display Name: Default Entitlement Quantity Mode
    * * SQL Data Type: nvarchar(20)
    * * Default Value: PerUnit
    * * Value List Type: List
    * * Possible Values 
    *   * Flat
    *   * PerUnit
    */
    get DefaultEntitlementQuantityMode(): 'Flat' | 'PerUnit' {
        return this.Get('DefaultEntitlementQuantityMode');
    }
    set DefaultEntitlementQuantityMode(value: 'Flat' | 'PerUnit') {
        this.Set('DefaultEntitlementQuantityMode', value);
    }

    /**
    * * Field Name: DefaultEntitlementValidityMode
    * * Display Name: Default Entitlement Validity Mode
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Perpetual
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm
    */
    get DefaultEntitlementValidityMode(): 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' {
        return this.Get('DefaultEntitlementValidityMode');
    }
    set DefaultEntitlementValidityMode(value: 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm') {
        this.Set('DefaultEntitlementValidityMode', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PricingDriverClass
    * * Display Name: Pricing Driver Class
    * * SQL Data Type: nvarchar(255)
    * * Description: ClassFactory key of a BasePriceResolver subclass for every product of this type, or NULL. The natural home for behaviour-wide pricing such as usage metering.
    */
    get PricingDriverClass(): string | null {
        return this.Get('PricingDriverClass');
    }
    set PricingDriverClass(value: string | null) {
        this.Set('PricingDriverClass', value);
    }

    /**
    * * Field Name: Configuration
    * * Display Name: Configuration
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Extensible JSON configuration for this product type including customUI (js, css, theme, componentOverrideKey), unitMode, allowQuantity, and fieldOverrides.
    */
    get Configuration(): string | null {
        return this.Get('Configuration');
    }
    set Configuration(value: string | null) {
        this.Set('Configuration', value);
    }

    /**
    * * Field Name: RequiresSaleApproval
    * * Display Name: Requires Sale Approval
    * * SQL Data Type: bit
    * * Description: When true, every line for a product of this type holds its order at confirm until an approved concession, decided by the ConcessionLimit rule's approving role, covers it: the requester's own Sales Authority never approves it. For products priced per engagement, such as professional services or custom scope. NULL means not required. A product category or the product itself overrides this.
    */
    get RequiresSaleApproval(): boolean | null {
        return this.Get('RequiresSaleApproval');
    }
    set RequiresSaleApproval(value: boolean | null) {
        this.Set('RequiresSaleApproval', value);
    }

    /**
    * * Field Name: DefaultRevenueRecognitionType
    * * Display Name: Default Revenue Recognition Type
    * * SQL Data Type: nvarchar(200)
    */
    get DefaultRevenueRecognitionType(): string | null {
        return this.Get('DefaultRevenueRecognitionType');
    }

    /**
    * * Field Name: DefaultSubscriptionType
    * * Display Name: Default Subscription Type
    * * SQL Data Type: nvarchar(200)
    */
    get DefaultSubscriptionType(): string | null {
        return this.Get('DefaultSubscriptionType');
    }
}


/**
 * MJ_BizApps_Orders: Products - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: Product
 * * Base View: vwProducts
 * * @description A catalog item that can be ordered. GL accounts are NOT stored here — accounting's GLAccountLink points at Product rows (role-mapped, date-effective).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Products')
export class mjBizAppsOrdersProductEntity extends BaseEntity<mjBizAppsOrdersProductEntityType> {

  /**
  * Related records: MJ_BizApps_Orders: Product Prices
  *
  * Loads, validates and persists as one unit with this MJ_BizApps_Orders: Products record — see
  * guides/TRANSACTIONS_AND_BATCHING_GUIDE.md. Declared by the RelatedRecordCollection metadata on
  * the 'MJ_BizApps_Orders: Products → MJ_BizApps_Orders: Product Prices' relationship; edit that row, not this file.
  *
  */
  public readonly Prices = this.DeclareRelatedRecords<mjBizAppsOrdersProductPriceEntity>({
      Name: 'Prices',
        RelatedEntity: 'MJ_BizApps_Orders: Product Prices',
        RelatedEntityJoinField: 'ProductID',
        OrderBy: 'MinQuantity ASC, __mj_CreatedAt ASC',
        Load: 'explicit',
        OnRemove: 'delete',
        Source: 'database',
  });

    /**
    * Loads the MJ_BizApps_Orders: Products record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Products record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersProductEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Products entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * EditionNumber: Edition number must be greater than 0 when provided
    * * MaxQuantityPerLine: Maximum quantity per line must be at least 1 if specified.
    * * RenewalIncreasePercent: Renewal increase percentage must be between 0 and 100.
    * * Table-Level: The availability end date must be on or after the availability start date when both dates are provided.
    * * Table-Level: A product cannot be its own successor. If a successor product is specified, it must be a different product to prevent circular references.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateEditionNumberPositive(result);
        this.ValidateMaxQuantityPerLineMinimum(result);
        this.ValidateRenewalIncreasePercentRange(result);
        this.ValidateAvailableToOnOrAfterAvailableFrom(result);
        this.ValidateSuccessorProductIDNotEqualToID(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Edition number must be greater than 0 when provided
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEditionNumberPositive(result: ValidationResult) {
    	if (this.EditionNumber != null && this.EditionNumber <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"EditionNumber",
    			"Edition number must be greater than 0.",
    			this.EditionNumber,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Maximum quantity per line must be at least 1 if specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxQuantityPerLineMinimum(result: ValidationResult) {
    	if (this.MaxQuantityPerLine != null && this.MaxQuantityPerLine < 1) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxQuantityPerLine",
    			"Maximum quantity per line must be at least 1.",
    			this.MaxQuantityPerLine,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Renewal increase percentage must be between 0 and 100.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRenewalIncreasePercentRange(result: ValidationResult) {
    	if (this.RenewalIncreasePercent != null && (this.RenewalIncreasePercent < 0 || this.RenewalIncreasePercent > 100)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"RenewalIncreasePercent",
    			"Renewal increase percentage must be between 0 and 100.",
    			this.RenewalIncreasePercent,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The availability end date must be on or after the availability start date when both dates are provided.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAvailableToOnOrAfterAvailableFrom(result: ValidationResult) {
    	if (this.AvailableFrom != null && this.AvailableTo != null) {
    		const fromDate = new Date(this.AvailableFrom).getTime();
    		const toDate = new Date(this.AvailableTo).getTime();
    		if (toDate < fromDate) {
    			result.Errors.push(new ValidationErrorInfo(
    				"AvailableTo",
    				"The availability end date (AvailableTo) must be on or after the availability start date (AvailableFrom).",
    				this.AvailableTo,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * A product cannot be its own successor. If a successor product is specified, it must be a different product to prevent circular references.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateSuccessorProductIDNotEqualToID(result: ValidationResult) {
    	if (this.SuccessorProductID != null && UUIDsEqual(this.SuccessorProductID, this.ID)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"SuccessorProductID",
    			"A product cannot be its own successor. Please select a different successor product.",
    			this.SuccessorProductID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Display name of the product.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: SKU
    * * Display Name: SKU
    * * SQL Data Type: nvarchar(80)
    * * Description: Stock-keeping unit / product code. Unique when present.
    */
    get SKU(): string | null {
        return this.Get('SKU');
    }
    set SKU(value: string | null) {
        this.Set('SKU', value);
    }

    /**
    * * Field Name: ProductTypeID
    * * Display Name: Product Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Types (vwProductTypes.ID)
    */
    get ProductTypeID(): string {
        return this.Get('ProductTypeID');
    }
    set ProductTypeID(value: string) {
        this.Set('ProductTypeID', value);
    }

    /**
    * * Field Name: ProductCategoryID
    * * Display Name: Product Category
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)
    */
    get ProductCategoryID(): string {
        return this.Get('ProductCategoryID');
    }
    set ProductCategoryID(value: string) {
        this.Set('ProductCategoryID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: The company whose revenue this product accrues to — the SOURCE OF TRUTH for order-line ownership (D6). Stamped onto OrderLine.CompanyID at line save. GL routing is via accounting's GLAccountLink, anchored at this company (D5).
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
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
    * * Description: Draft | Active | Discontinued | EOL — catalog lifecycle. Data-only until the catalog engine gates ordering on it.
    */
    get Status(): 'Active' | 'Discontinued' | 'Draft' | 'EOL' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Discontinued' | 'Draft' | 'EOL') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: SuccessorProductID
    * * Display Name: Successor Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get SuccessorProductID(): string | null {
        return this.Get('SuccessorProductID');
    }
    set SuccessorProductID(value: string | null) {
        this.Set('SuccessorProductID', value);
    }

    /**
    * * Field Name: AvailableFrom
    * * Display Name: Available From
    * * SQL Data Type: date
    * * Description: First date the product may be sold.
    */
    get AvailableFrom(): Date | null {
        return this.Get('AvailableFrom');
    }
    set AvailableFrom(value: Date | null) {
        this.Set('AvailableFrom', value);
    }

    /**
    * * Field Name: AvailableTo
    * * Display Name: Available To
    * * SQL Data Type: date
    * * Description: Last date the product may be sold.
    */
    get AvailableTo(): Date | null {
        return this.Get('AvailableTo');
    }
    set AvailableTo(value: Date | null) {
        this.Set('AvailableTo', value);
    }

    /**
    * * Field Name: RevenueRecognitionTypeID
    * * Display Name: Revenue Recognition Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Revenue Recognition Types (vwRevenueRecognitionTypes.ID)
    * * Description: HOW revenue for this product is earned (plan D43). Resolves to a pluggable driver via RevenueRecognitionType.DriverClass; the driver returns a schedule and the order entity turns it into forward-dated journal entries.
    */
    get RevenueRecognitionTypeID(): string {
        return this.Get('RevenueRecognitionTypeID');
    }
    set RevenueRecognitionTypeID(value: string) {
        this.Set('RevenueRecognitionTypeID', value);
    }

    /**
    * * Field Name: StandaloneSellingPrice
    * * Display Name: Standalone Selling Price
    * * 
    * * @deprecated This field is deprecated and will be removed in a future version. Using it will result in console warnings.SQL Data Type: decimal(19, 4)
    * * Description: DEPRECATED — do not use as a list price or quote. What someone pays is MJ_BizApps_Orders: Product Prices (Name, Amount, Applicability). Bundle SSP allocation already reads those rows. Column retained so historical SPs and existing data still validate; do not populate it for new products.
    */
    get StandaloneSellingPrice(): number | null {
        return this.Get('StandaloneSellingPrice');
    }
    set StandaloneSellingPrice(value: number | null) {
        this.Set('StandaloneSellingPrice', value);
    }

    /**
    * * Field Name: SubscriptionTypeID
    * * Display Name: Subscription Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Types (vwSubscriptionTypes.ID)
    */
    get SubscriptionTypeID(): string | null {
        return this.Get('SubscriptionTypeID');
    }
    set SubscriptionTypeID(value: string | null) {
        this.Set('SubscriptionTypeID', value);
    }

    /**
    * * Field Name: IsTaxable
    * * Display Name: Is Taxable
    * * SQL Data Type: bit
    * * Description: Whether this product is subject to tax (tax subsystem lands at O4).
    */
    get IsTaxable(): boolean | null {
        return this.Get('IsTaxable');
    }
    set IsTaxable(value: boolean | null) {
        this.Set('IsTaxable', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Optional description of the product.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: TaxCategory
    * * Display Name: Tax Category
    * * SQL Data Type: nvarchar(50)
    * * Description: Taxability key, matched against accounting's TaxRate.TaxCategory. A string rather than a lookup table because accounting already keys taxability by string, and a table here would need syncing to it and could drift.
    */
    get TaxCategory(): string | null {
        return this.Get('TaxCategory');
    }
    set TaxCategory(value: string | null) {
        this.Set('TaxCategory', value);
    }

    /**
    * * Field Name: EntitlementGrantTiming
    * * Display Name: Entitlement Grant Timing
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * OnActivation
    *   * OnConfirm
    *   * OnFirstPayment
    *   * OnPaidInFull
    */
    get EntitlementGrantTiming(): 'OnActivation' | 'OnConfirm' | 'OnFirstPayment' | 'OnPaidInFull' | null {
        return this.Get('EntitlementGrantTiming');
    }
    set EntitlementGrantTiming(value: 'OnActivation' | 'OnConfirm' | 'OnFirstPayment' | 'OnPaidInFull' | null) {
        this.Set('EntitlementGrantTiming', value);
    }

    /**
    * * Field Name: EntitlementQuantityMode
    * * Display Name: Entitlement Quantity Mode
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Flat
    *   * PerUnit
    */
    get EntitlementQuantityMode(): 'Flat' | 'PerUnit' | null {
        return this.Get('EntitlementQuantityMode');
    }
    set EntitlementQuantityMode(value: 'Flat' | 'PerUnit' | null) {
        this.Set('EntitlementQuantityMode', value);
    }

    /**
    * * Field Name: EntitlementValidityMode
    * * Display Name: Entitlement Validity Mode
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * EventWindow
    *   * FixedDuration
    *   * Perpetual
    *   * SubscriptionTerm
    */
    get EntitlementValidityMode(): 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' | null {
        return this.Get('EntitlementValidityMode');
    }
    set EntitlementValidityMode(value: 'EventWindow' | 'FixedDuration' | 'Perpetual' | 'SubscriptionTerm' | null) {
        this.Set('EntitlementValidityMode', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PricingDriverClass
    * * Display Name: Pricing Driver Class
    * * SQL Data Type: nvarchar(255)
    * * Description: ClassFactory key of a BasePriceResolver subclass that prices this, or NULL for the standard metadata-driven walk. Resolved most-specific-first: product, then up the category chain, then the type, then the company policy. A client may price LOCALLY only when every level is NULL; anything else escalates to the server, because a plugin's answer cannot be reproduced from metadata.
    */
    get PricingDriverClass(): string | null {
        return this.Get('PricingDriverClass');
    }
    set PricingDriverClass(value: string | null) {
        this.Set('PricingDriverClass', value);
    }

    /**
    * * Field Name: MaxQuantityPerLine
    * * Display Name: Max Quantity Per Line
    * * SQL Data Type: decimal(18, 4)
    * * Description: Maximum quantity allowed on a single order line. NULL = no cap. Set to 1 for products that are one person / one unit per line (e.g. conference tickets).
    */
    get MaxQuantityPerLine(): number | null {
        return this.Get('MaxQuantityPerLine');
    }
    set MaxQuantityPerLine(value: number | null) {
        this.Set('MaxQuantityPerLine', value);
    }

    /**
    * * Field Name: SubscriptionFamilyID
    * * Display Name: Subscription Family ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Families (vwSubscriptionFamilies.ID)
    * * Description: The subscription family this product is a band of. At confirm, a line for this product is checked against the holder's subscriptions to the family's other products. NULL means the product has no other bands. Must belong to the product's company.
    */
    get SubscriptionFamilyID(): string | null {
        return this.Get('SubscriptionFamilyID');
    }
    set SubscriptionFamilyID(value: string | null) {
        this.Set('SubscriptionFamilyID', value);
    }

    /**
    * * Field Name: RenewalIncreasePercent
    * * Display Name: Renewal Increase Percent
    * * SQL Data Type: decimal(7, 4)
    * * Description: Percent added to a subscription's price when it renews onto this product. Overrides the product's category and the company. NULL means inherit from the category and its ancestors, then the company's OrderCompanyPolicy. A subscription's own value overrides it.
    */
    get RenewalIncreasePercent(): number | null {
        return this.Get('RenewalIncreasePercent');
    }
    set RenewalIncreasePercent(value: number | null) {
        this.Set('RenewalIncreasePercent', value);
    }

    /**
    * * Field Name: RequiresSaleApproval
    * * Display Name: Requires Sale Approval
    * * SQL Data Type: bit
    * * Description: When true, every line for this product holds its order at confirm until an approved concession, decided by the ConcessionLimit rule's approving role, covers it: the requester's own Sales Authority never approves it. Overrides the product's category and type. NULL means inherit from the next level: the product category and its ancestors, then the product type.
    */
    get RequiresSaleApproval(): boolean | null {
        return this.Get('RequiresSaleApproval');
    }
    set RequiresSaleApproval(value: boolean | null) {
        this.Set('RequiresSaleApproval', value);
    }

    /**
    * * Field Name: IsSellableNew
    * * Display Name: Is Sellable New
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: 0 = kept for existing orders, imports and renewals, and not offered by the add-product pickers for a new sale. Pricing ignores it.
    */
    get IsSellableNew(): boolean {
        return this.Get('IsSellableNew');
    }
    set IsSellableNew(value: boolean) {
        this.Set('IsSellableNew', value);
    }

    /**
    * * Field Name: EditionNumber
    * * Display Name: Edition Number
    * * SQL Data Type: int
    * * Description: Ordinal edition number within a physical product SuccessorProductID series (strictly increasing along the chain).
    */
    get EditionNumber(): number | null {
        return this.Get('EditionNumber');
    }
    set EditionNumber(value: number | null) {
        this.Set('EditionNumber', value);
    }

    /**
    * * Field Name: ProductType
    * * Display Name: Product Type Name
    * * SQL Data Type: nvarchar(100)
    */
    get ProductType(): string | null {
        return this.Get('ProductType');
    }

    /**
    * * Field Name: ProductCategory
    * * Display Name: Product Category Name
    * * SQL Data Type: nvarchar(200)
    */
    get ProductCategory(): string | null {
        return this.Get('ProductCategory');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company Name
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: SuccessorProduct
    * * Display Name: Successor Product Name
    * * SQL Data Type: nvarchar(200)
    */
    get SuccessorProduct(): string | null {
        return this.Get('SuccessorProduct');
    }

    /**
    * * Field Name: RevenueRecognitionType
    * * Display Name: Revenue Recognition Type Name
    * * SQL Data Type: nvarchar(200)
    */
    get RevenueRecognitionType(): string | null {
        return this.Get('RevenueRecognitionType');
    }

    /**
    * * Field Name: SubscriptionType
    * * Display Name: Subscription Type Name
    * * SQL Data Type: nvarchar(200)
    */
    get SubscriptionType(): string | null {
        return this.Get('SubscriptionType');
    }

    /**
    * * Field Name: SubscriptionFamily
    * * Display Name: Subscription Family
    * * SQL Data Type: nvarchar(200)
    */
    get SubscriptionFamily(): string | null {
        return this.Get('SubscriptionFamily');
    }
}


/**
 * MJ_BizApps_Orders: Promotion Codes - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PromotionCode
 * * Base View: vwPromotionCodes
 * * @description A redeemable string pointing at a Promotion. Deliberately carries NO redemption counter: a stored count drifts the first time anything is voided, so redemptions are counted from OrderAdjustment - the record of what actually happened.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Promotion Codes')
export class mjBizAppsOrdersPromotionCodeEntity extends BaseEntity<mjBizAppsOrdersPromotionCodeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Promotion Codes record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Promotion Codes record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPromotionCodeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PromotionID
    * * Display Name: Promotion ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotions (vwPromotions.ID)
    */
    get PromotionID(): string {
        return this.Get('PromotionID');
    }
    set PromotionID(value: string) {
        this.Set('PromotionID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(60)
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: MaxRedemptions
    * * Display Name: Max Redemptions
    * * SQL Data Type: int
    * * Description: Cap for THIS code, distinct from the promotion's overall cap.
    */
    get MaxRedemptions(): number | null {
        return this.Get('MaxRedemptions');
    }
    set MaxRedemptions(value: number | null) {
        this.Set('MaxRedemptions', value);
    }

    /**
    * * Field Name: AssignedOrganizationID
    * * Display Name: Assigned Organization ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: Restricts the code to one organization. NULL means anyone may use it.
    */
    get AssignedOrganizationID(): string | null {
        return this.Get('AssignedOrganizationID');
    }
    set AssignedOrganizationID(value: string | null) {
        this.Set('AssignedOrganizationID', value);
    }

    /**
    * * Field Name: AssignedPersonID
    * * Display Name: Assigned Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: Restricts the code to one individual. NULL means anyone may use it.
    */
    get AssignedPersonID(): string | null {
        return this.Get('AssignedPersonID');
    }
    set AssignedPersonID(value: string | null) {
        this.Set('AssignedPersonID', value);
    }

    /**
    * * Field Name: EffectiveFrom
    * * Display Name: Effective From
    * * SQL Data Type: datetimeoffset
    */
    get EffectiveFrom(): Date | null {
        return this.Get('EffectiveFrom');
    }
    set EffectiveFrom(value: Date | null) {
        this.Set('EffectiveFrom', value);
    }

    /**
    * * Field Name: EffectiveTo
    * * Display Name: Effective To
    * * SQL Data Type: datetimeoffset
    */
    get EffectiveTo(): Date | null {
        return this.Get('EffectiveTo');
    }
    set EffectiveTo(value: Date | null) {
        this.Set('EffectiveTo', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(10)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Expired
    *   * Inactive
    */
    get Status(): 'Active' | 'Expired' | 'Inactive' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Expired' | 'Inactive') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Promotion
    * * Display Name: Promotion
    * * SQL Data Type: nvarchar(200)
    */
    get Promotion(): string | null {
        return this.Get('Promotion');
    }

    /**
    * * Field Name: AssignedOrganization
    * * Display Name: Assigned Organization
    * * SQL Data Type: nvarchar(255)
    */
    get AssignedOrganization(): string | null {
        return this.Get('AssignedOrganization');
    }

    /**
    * * Field Name: AssignedPerson
    * * Display Name: Assigned Person
    * * SQL Data Type: nvarchar(250)
    */
    get AssignedPerson(): string | null {
        return this.Get('AssignedPerson');
    }
}


/**
 * MJ_BizApps_Orders: Promotion Targets - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PromotionTarget
 * * Base View: vwPromotionTargets
 * * @description What a promotion applies to. NO ROWS MEANS IT APPLIES TO EVERYTHING - absence as 'global' avoids a Scope enum whose values would have to stay in sync with which columns are populated, two facts that drift apart.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Promotion Targets')
export class mjBizAppsOrdersPromotionTargetEntity extends BaseEntity<mjBizAppsOrdersPromotionTargetEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Promotion Targets record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Promotion Targets record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPromotionTargetEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Promotion Targets entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Table-Level: A record must be associated with either a product or a product category, but cannot have both or neither.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateProductIDOrProductCategoryID(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * A record must be associated with either a product or a product category, but cannot have both or neither.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateProductIDOrProductCategoryID(result: ValidationResult) {
    	const hasProductID = this.ProductID != null;
    	const hasProductCategoryID = this.ProductCategoryID != null;
    
    	if (hasProductID === hasProductCategoryID) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ProductID",
    			"Specify either a Product or a Product Category, but not both or neither.",
    			this.ProductID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PromotionID
    * * Display Name: Promotion
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotions (vwPromotions.ID)
    */
    get PromotionID(): string {
        return this.Get('PromotionID');
    }
    set PromotionID(value: string) {
        this.Set('PromotionID', value);
    }

    /**
    * * Field Name: ProductID
    * * Display Name: Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get ProductID(): string | null {
        return this.Get('ProductID');
    }
    set ProductID(value: string | null) {
        this.Set('ProductID', value);
    }

    /**
    * * Field Name: ProductCategoryID
    * * Display Name: Product Category
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Product Categories (vwProductCategories.ID)
    */
    get ProductCategoryID(): string | null {
        return this.Get('ProductCategoryID');
    }
    set ProductCategoryID(value: string | null) {
        this.Set('ProductCategoryID', value);
    }

    /**
    * * Field Name: IncludeDescendants
    * * Display Name: Include Child Categories
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: For a category target, whether child categories are included.
    */
    get IncludeDescendants(): boolean {
        return this.Get('IncludeDescendants');
    }
    set IncludeDescendants(value: boolean) {
        this.Set('IncludeDescendants', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Promotion
    * * Display Name: Promotion Name
    * * SQL Data Type: nvarchar(200)
    */
    get Promotion(): string | null {
        return this.Get('Promotion');
    }

    /**
    * * Field Name: Product
    * * Display Name: Product Name
    * * SQL Data Type: nvarchar(200)
    */
    get Product(): string | null {
        return this.Get('Product');
    }

    /**
    * * Field Name: ProductCategory
    * * Display Name: Product Category Name
    * * SQL Data Type: nvarchar(200)
    */
    get ProductCategory(): string | null {
        return this.Get('ProductCategory');
    }
}


/**
 * MJ_BizApps_Orders: Promotion Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: PromotionType
 * * Base View: vwPromotionTypes
 * * @description The discount shape a promotion takes: percent off, amount off, override price, free shipping. A lookup rather than a CHECK so types are additive at runtime, and so Code can key a ClassFactory registration for custom behaviour.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Promotion Types')
export class mjBizAppsOrdersPromotionTypeEntity extends BaseEntity<mjBizAppsOrdersPromotionTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Promotion Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Promotion Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPromotionTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Active
    * * SQL Data Type: bit
    * * Default Value: 1
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Promotions - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: Promotion
 * * Base View: vwPromotions
 * * @description A promotional OFFER and its rules. Distinct from PromotionCode, which is a redeemable string pointing here - one promotion can have many codes (public, per-campaign, per-customer) without duplicating the offer. Follows Stripe's Coupon / Promotion Code split, which is the launch provider, so the mapping is one-to-one.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Promotions')
export class mjBizAppsOrdersPromotionEntity extends BaseEntity<mjBizAppsOrdersPromotionEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Promotions record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Promotions record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersPromotionEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Promotions entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Value: The promotion or discount value must be greater than or equal to zero.
    * * Table-Level: The effective end date must be after the effective start date when both dates are specified.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateValueGreaterThanOrEqualToZero(result);
        this.ValidateEffectiveToAfterEffectiveFrom(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The promotion or discount value must be greater than or equal to zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateValueGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.Value != null && this.Value < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Value",
    			"The value must be greater than or equal to 0.",
    			this.Value,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The effective end date must be after the effective start date when both dates are specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEffectiveToAfterEffectiveFrom(result: ValidationResult) {
    	if (this.EffectiveFrom != null && this.EffectiveTo != null) {
    		if (this.EffectiveTo <= this.EffectiveFrom) {
    			result.Errors.push(new ValidationErrorInfo(
    				"EffectiveTo",
    				"The Effective To date must be after the Effective From date.",
    				this.EffectiveTo,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Internal handle for this offer. NOT the redeemable code - those live on PromotionCode.
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: PromotionTypeID
    * * Display Name: Promotion Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Promotion Types (vwPromotionTypes.ID)
    */
    get PromotionTypeID(): string {
        return this.Get('PromotionTypeID');
    }
    set PromotionTypeID(value: string) {
        this.Set('PromotionTypeID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    */
    get CompanyID(): string | null {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string | null) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: Value
    * * Display Name: Value
    * * SQL Data Type: decimal(19, 4)
    * * Description: Magnitude, interpreted by the type: 0.10 for ten percent off, or a currency amount.
    */
    get Value(): number {
        return this.Get('Value');
    }
    set Value(value: number) {
        this.Set('Value', value);
    }

    /**
    * * Field Name: AppliesAt
    * * Display Name: Applies At
    * * SQL Data Type: nvarchar(10)
    * * Default Value: Either
    * * Value List Type: List
    * * Possible Values 
    *   * Either
    *   * Line
    *   * Order
    * * Description: Line | Order | Either. An order-level promotion is always allocated down to lines, because tax and GL are per line.
    */
    get AppliesAt(): 'Either' | 'Line' | 'Order' {
        return this.Get('AppliesAt');
    }
    set AppliesAt(value: 'Either' | 'Line' | 'Order') {
        this.Set('AppliesAt', value);
    }

    /**
    * * Field Name: AllowsStacking
    * * Display Name: Allows Stacking
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Whether this may combine with others. Defaults OFF - a promotion must opt in. When two non-stacking promotions collide the HIGHER VALUE wins, and the loser is recorded as offered-not-applied so 'why didn''t my code work?' has an answer.
    */
    get AllowsStacking(): boolean {
        return this.Get('AllowsStacking');
    }
    set AllowsStacking(value: boolean) {
        this.Set('AllowsStacking', value);
    }

    /**
    * * Field Name: StackSequence
    * * Display Name: Stack Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Order of application when several stack.
    */
    get StackSequence(): number {
        return this.Get('StackSequence');
    }
    set StackSequence(value: number) {
        this.Set('StackSequence', value);
    }

    /**
    * * Field Name: MaxRedemptions
    * * Display Name: Max Redemptions
    * * SQL Data Type: int
    * * Description: Total redemptions across all customers. NULL is unlimited. Counted from OrderAdjustment rather than a stored counter, which would drift the first time anything was voided.
    */
    get MaxRedemptions(): number | null {
        return this.Get('MaxRedemptions');
    }
    set MaxRedemptions(value: number | null) {
        this.Set('MaxRedemptions', value);
    }

    /**
    * * Field Name: MaxRedemptionsPerCustomer
    * * Display Name: Max Redemptions Per Customer
    * * SQL Data Type: int
    * * Description: Redemptions allowed per customer. NULL is unlimited.
    */
    get MaxRedemptionsPerCustomer(): number | null {
        return this.Get('MaxRedemptionsPerCustomer');
    }
    set MaxRedemptionsPerCustomer(value: number | null) {
        this.Set('MaxRedemptionsPerCustomer', value);
    }

    /**
    * * Field Name: MinimumOrderAmount
    * * Display Name: Minimum Order Amount
    * * SQL Data Type: decimal(19, 4)
    * * Description: Order must reach this value for the promotion to apply.
    */
    get MinimumOrderAmount(): number | null {
        return this.Get('MinimumOrderAmount');
    }
    set MinimumOrderAmount(value: number | null) {
        this.Set('MinimumOrderAmount', value);
    }

    /**
    * * Field Name: MinimumQuantity
    * * Display Name: Minimum Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Line must reach this quantity for the promotion to apply.
    */
    get MinimumQuantity(): number | null {
        return this.Get('MinimumQuantity');
    }
    set MinimumQuantity(value: number | null) {
        this.Set('MinimumQuantity', value);
    }

    /**
    * * Field Name: EffectiveFrom
    * * Display Name: Effective From
    * * SQL Data Type: datetimeoffset
    */
    get EffectiveFrom(): Date | null {
        return this.Get('EffectiveFrom');
    }
    set EffectiveFrom(value: Date | null) {
        this.Set('EffectiveFrom', value);
    }

    /**
    * * Field Name: EffectiveTo
    * * Display Name: Effective To
    * * SQL Data Type: datetimeoffset
    */
    get EffectiveTo(): Date | null {
        return this.Get('EffectiveTo');
    }
    set EffectiveTo(value: Date | null) {
        this.Set('EffectiveTo', value);
    }

    /**
    * * Field Name: RecurrenceMonths
    * * Display Name: Recurrence Months
    * * SQL Data Type: nvarchar(40)
    */
    get RecurrenceMonths(): string | null {
        return this.Get('RecurrenceMonths');
    }
    set RecurrenceMonths(value: string | null) {
        this.Set('RecurrenceMonths', value);
    }

    /**
    * * Field Name: RecurrenceDaysOfWeek
    * * Display Name: Recurrence Days Of Week
    * * SQL Data Type: nvarchar(20)
    */
    get RecurrenceDaysOfWeek(): string | null {
        return this.Get('RecurrenceDaysOfWeek');
    }
    set RecurrenceDaysOfWeek(value: string | null) {
        this.Set('RecurrenceDaysOfWeek', value);
    }

    /**
    * * Field Name: TimeOfDayStart
    * * Display Name: Time Of Day Start
    * * SQL Data Type: time
    */
    get TimeOfDayStart(): Date | null {
        return this.Get('TimeOfDayStart');
    }
    set TimeOfDayStart(value: Date | null) {
        this.Set('TimeOfDayStart', value);
    }

    /**
    * * Field Name: TimeOfDayEnd
    * * Display Name: Time Of Day End
    * * SQL Data Type: time
    */
    get TimeOfDayEnd(): Date | null {
        return this.Get('TimeOfDayEnd');
    }
    set TimeOfDayEnd(value: Date | null) {
        this.Set('TimeOfDayEnd', value);
    }

    /**
    * * Field Name: QualifierKey
    * * Display Name: Qualifier Key
    * * SQL Data Type: nvarchar(100)
    * * Description: ClassFactory key for a BasePromotionQualifier plugin implementing arbitrary eligibility - member for two years, first-time buyer, holds an active subscription - without a schema change.
    */
    get QualifierKey(): string | null {
        return this.Get('QualifierKey');
    }
    set QualifierKey(value: string | null) {
        this.Set('QualifierKey', value);
    }

    /**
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
    * * Description: Draft | Active | Paused | Expired. Only Active promotions resolve.
    */
    get Status(): 'Active' | 'Draft' | 'Expired' | 'Paused' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Draft' | 'Expired' | 'Paused') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: AppliesToRenewals
    * * Display Name: Applies To Renewals
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: When set, the automatic renewal of a subscription bought with this promotion's code carries the code onto the renewal order, and the pricing engine applies it again if it still qualifies. Off: the promotion discounts the first term only.
    */
    get AppliesToRenewals(): boolean {
        return this.Get('AppliesToRenewals');
    }
    set AppliesToRenewals(value: boolean) {
        this.Set('AppliesToRenewals', value);
    }

    /**
    * * Field Name: PromotionType
    * * Display Name: Promotion Type Name
    * * SQL Data Type: nvarchar(200)
    */
    get PromotionType(): string | null {
        return this.Get('PromotionType');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company Name
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }
}


/**
 * MJ_BizApps_Orders: Referral Programs - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ReferralProgram
 * * Base View: vwReferralPrograms
 * * @description A program that grants a customer extra subscription time for a referral. The time is applied on the renewal order, as a Duration concession on the renewed term, never to the current term, and lapses if the customer does not renew.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Referral Programs')
export class mjBizAppsOrdersReferralProgramEntity extends BaseEntity<mjBizAppsOrdersReferralProgramEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Referral Programs record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Referral Programs record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersReferralProgramEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Referral Programs entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * DaysPerReferral: Days per referral must be a positive number greater than zero.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateDaysPerReferralGreaterThanZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Days per referral must be a positive number greater than zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDaysPerReferralGreaterThanZero(result: ValidationResult) {
    	if (this.DaysPerReferral != null && this.DaysPerReferral <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"DaysPerReferral",
    			"Days per referral must be greater than 0.",
    			this.DaysPerReferral,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: The company that runs the program. A concession may name the program only on that company's orders.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: The program's name, unique within its company.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: The program's terms as the customer was told them.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: DaysPerReferral
    * * Display Name: Days Per Referral
    * * SQL Data Type: int
    * * Description: Days one referral earns. A Duration concession naming this program is approved by the program when it adds no more than this to a term bought by a renewal line; a larger one is routed for approval like any other concession. Must be a whole number above zero.
    */
    get DaysPerReferral(): number {
        return this.Get('DaysPerReferral');
    }
    set DaysPerReferral(value: number) {
        this.Set('DaysPerReferral', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Only an active program approves a concession. Deactivate a program rather than deleting it: approved concessions keep naming it.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }
}


/**
 * MJ_BizApps_Orders: Refund Requests - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: RefundRequest
 * * Base View: vwRefundRequests
 * * @description A request to refund a captured payment, approved through Tasks by someone other than the requester before the requester may issue it. Needed only while the RefundApprovalThreshold setting is set.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Refund Requests')
export class mjBizAppsOrdersRefundRequestEntity extends BaseEntity<mjBizAppsOrdersRefundRequestEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Refund Requests record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Refund Requests record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersRefundRequestEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Refund Requests entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Amount: Refund amount must be greater than zero.
    * * Reason: Reason must not be empty or consist only of whitespace characters.
    * * Table-Level: Approval task ID and approval task raised date must either both be provided or both be empty.
    * * Table-Level: Refunds marked with a status of 'Issued' must have both a refund payment header ID and an issued timestamp, while refunds in any other status cannot have either of these values set.
    * * Table-Level: Ensures decision details match the refund status: Requested items cannot have decision details, Withdrawn items must include a decision date, and Issued, Rejected, or Approved items must include both the deciding user and decision date.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAmountGreaterThanZero(result);
        this.ValidateReasonNotEmpty(result);
        this.ValidateApprovalTaskIDAndApprovalTaskRaisedAt(result);
        this.ValidateRefundIssuedFields(result);
        this.ValidateStatusDecisionDetails(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Refund amount must be greater than zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAmountGreaterThanZero(result: ValidationResult) {
    	if (this.Amount != null && this.Amount <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Amount",
    			"Amount must be greater than zero.",
    			this.Amount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Reason must not be empty or consist only of whitespace characters.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    	public ValidateReasonNotEmpty(result: ValidationResult) {
    		if (this.Reason == null || this.Reason.trim().length === 0) {
    			result.Errors.push(new ValidationErrorInfo(
    				"Reason",
    				"Reason cannot be blank or contain only whitespace.",
    				this.Reason,
    				ValidationErrorType.Failure
    			));
    		}
    	}

    /**
    * Approval task ID and approval task raised date must either both be provided or both be empty.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateApprovalTaskIDAndApprovalTaskRaisedAt(result: ValidationResult) {
    	const hasTaskID = this.ApprovalTaskID != null;
    	const hasRaisedAt = this.ApprovalTaskRaisedAt != null;
    
    	if (hasTaskID !== hasRaisedAt) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ApprovalTaskID",
    			"Approval Task ID and Approval Task Raised At must either both be set or both be empty.",
    			this.ApprovalTaskID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Refunds marked with a status of 'Issued' must have both a refund payment header ID and an issued timestamp, while refunds in any other status cannot have either of these values set.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRefundIssuedFields(result: ValidationResult): void {
    	const isIssued = this.Status === 'Issued';
    	const hasRefundPaymentHeaderID = this.RefundPaymentHeaderID != null;
    	const hasIssuedAt = this.IssuedAt != null;
    
    	if (isIssued) {
    		if (!hasRefundPaymentHeaderID || !hasIssuedAt) {
    			result.Errors.push(new ValidationErrorInfo(
    				"Status",
    				"Refunds with status 'Issued' must include both a Refund Payment Header ID and an Issued At timestamp.",
    				this.Status,
    				ValidationErrorType.Failure
    			));
    		}
    	} else {
    		if (hasRefundPaymentHeaderID || hasIssuedAt) {
    			result.Errors.push(new ValidationErrorInfo(
    				"Status",
    				"Refund Payment Header ID and Issued At timestamp must only be set when the refund status is 'Issued'.",
    				this.Status,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Ensures decision details match the refund status: Requested items cannot have decision details, Withdrawn items must include a decision date, and Issued, Rejected, or Approved items must include both the deciding user and decision date.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateStatusDecisionDetails(result: ValidationResult) {
    	if (this.Status == null) {
    		return;
    	}
    
    	const isRequested = this.Status === 'Requested' && this.DecidedByUserID == null && this.DecidedAt == null;
    	const isWithdrawn = this.Status === 'Withdrawn' && this.DecidedAt != null;
    	const isDecided = (this.Status === 'Issued' || this.Status === 'Rejected' || this.Status === 'Approved') &&
    		this.DecidedByUserID != null &&
    		this.DecidedAt != null;
    
    	if (!isRequested && !isWithdrawn && !isDecided) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Status",
    			"Decision details must match the status: 'Requested' requires no decision info, 'Withdrawn' requires a decision date, and 'Issued', 'Rejected', or 'Approved' require both a deciding user and decision date.",
    			this.Status,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: PaymentHeaderID
    * * Display Name: Payment Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
    * * Description: The captured payment to refund.
    */
    get PaymentHeaderID(): string {
        return this.Get('PaymentHeaderID');
    }
    set PaymentHeaderID(value: string) {
        this.Set('PaymentHeaderID', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: The amount to refund. The refund issued against an approved request must be this amount.
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: Reason
    * * Display Name: Reason
    * * SQL Data Type: nvarchar(1000)
    * * Description: Why the refund is needed. Required.
    */
    get Reason(): string {
        return this.Get('Reason');
    }
    set Reason(value: string) {
        this.Set('Reason', value);
    }

    /**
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
    * * Description: Requested (awaiting approval), Approved (the requester may issue it), Rejected, Withdrawn (closed without being issued), or Issued (the refund was made).
    */
    get Status(): 'Approved' | 'Issued' | 'Rejected' | 'Requested' | 'Withdrawn' {
        return this.Get('Status');
    }
    set Status(value: 'Approved' | 'Issued' | 'Rejected' | 'Requested' | 'Withdrawn') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: RequestedByUserID
    * * Display Name: Requested By User
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: The user who requested the refund, and the only one who may issue it once approved.
    */
    get RequestedByUserID(): string {
        return this.Get('RequestedByUserID');
    }
    set RequestedByUserID(value: string) {
        this.Set('RequestedByUserID', value);
    }

    /**
    * * Field Name: RequestedAt
    * * Display Name: Requested At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: When the refund was requested.
    */
    get RequestedAt(): Date {
        return this.Get('RequestedAt');
    }
    set RequestedAt(value: Date) {
        this.Set('RequestedAt', value);
    }

    /**
    * * Field Name: ApprovalTaskID
    * * Display Name: Approval Task
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Tasks: Tasks (vwTasks.ID)
    * * Description: The Tasks approval request for this refund.
    */
    get ApprovalTaskID(): string | null {
        return this.Get('ApprovalTaskID');
    }
    set ApprovalTaskID(value: string | null) {
        this.Set('ApprovalTaskID', value);
    }

    /**
    * * Field Name: ApprovalTaskRaisedAt
    * * Display Name: Approval Task Raised At
    * * SQL Data Type: datetimeoffset
    * * Description: When the approval task was raised. Set together with ApprovalTaskID.
    */
    get ApprovalTaskRaisedAt(): Date | null {
        return this.Get('ApprovalTaskRaisedAt');
    }
    set ApprovalTaskRaisedAt(value: Date | null) {
        this.Set('ApprovalTaskRaisedAt', value);
    }

    /**
    * * Field Name: DecidedByUserID
    * * Display Name: Decided By User
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: The user whose decision on the approval task approved or rejected the request.
    */
    get DecidedByUserID(): string | null {
        return this.Get('DecidedByUserID');
    }
    set DecidedByUserID(value: string | null) {
        this.Set('DecidedByUserID', value);
    }

    /**
    * * Field Name: DecidedAt
    * * Display Name: Decided At
    * * SQL Data Type: datetimeoffset
    * * Description: When the request was approved, rejected or withdrawn.
    */
    get DecidedAt(): Date | null {
        return this.Get('DecidedAt');
    }
    set DecidedAt(value: Date | null) {
        this.Set('DecidedAt', value);
    }

    /**
    * * Field Name: DecisionNotes
    * * Display Name: Decision Notes
    * * SQL Data Type: nvarchar(1000)
    * * Description: The notes recorded with the decision, or why a request closed without being issued.
    */
    get DecisionNotes(): string | null {
        return this.Get('DecisionNotes');
    }
    set DecisionNotes(value: string | null) {
        this.Set('DecisionNotes', value);
    }

    /**
    * * Field Name: RefundPaymentHeaderID
    * * Display Name: Refund Payment Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
    * * Description: The refund payment issued against this request. Set when the request is Issued.
    */
    get RefundPaymentHeaderID(): string | null {
        return this.Get('RefundPaymentHeaderID');
    }
    set RefundPaymentHeaderID(value: string | null) {
        this.Set('RefundPaymentHeaderID', value);
    }

    /**
    * * Field Name: IssuedAt
    * * Display Name: Issued At
    * * SQL Data Type: datetimeoffset
    * * Description: When the refund was issued.
    */
    get IssuedAt(): Date | null {
        return this.Get('IssuedAt');
    }
    set IssuedAt(value: Date | null) {
        this.Set('IssuedAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: PaymentHeader
    * * Display Name: Payment Header Details
    * * SQL Data Type: nvarchar(40)
    */
    get PaymentHeader(): string | null {
        return this.Get('PaymentHeader');
    }

    /**
    * * Field Name: RequestedByUser
    * * Display Name: Requested By User Details
    * * SQL Data Type: nvarchar(100)
    */
    get RequestedByUser(): string | null {
        return this.Get('RequestedByUser');
    }

    /**
    * * Field Name: ApprovalTask
    * * Display Name: Approval Task Details
    * * SQL Data Type: nvarchar(255)
    */
    get ApprovalTask(): string | null {
        return this.Get('ApprovalTask');
    }

    /**
    * * Field Name: DecidedByUser
    * * Display Name: Decided By User Details
    * * SQL Data Type: nvarchar(100)
    */
    get DecidedByUser(): string | null {
        return this.Get('DecidedByUser');
    }

    /**
    * * Field Name: RefundPaymentHeader
    * * Display Name: Refund Payment Header Details
    * * SQL Data Type: nvarchar(40)
    */
    get RefundPaymentHeader(): string | null {
        return this.Get('RefundPaymentHeader');
    }
}


/**
 * MJ_BizApps_Orders: Revenue Recognition Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: RevenueRecognitionType
 * * Base View: vwRevenueRecognitionTypes
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Revenue Recognition Types')
export class mjBizAppsOrdersRevenueRecognitionTypeEntity extends BaseEntity<mjBizAppsOrdersRevenueRecognitionTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Revenue Recognition Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Revenue Recognition Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersRevenueRecognitionTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: DriverClass
    * * Display Name: Driver Class
    * * SQL Data Type: nvarchar(200)
    */
    get DriverClass(): string {
        return this.Get('DriverClass');
    }
    set DriverClass(value: string) {
        this.Set('DriverClass', value);
    }

    /**
    * * Field Name: IsDeferred
    * * Display Name: Is Deferred
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get IsDeferred(): boolean {
        return this.Get('IsDeferred');
    }
    set IsDeferred(value: boolean) {
        this.Set('IsDeferred', value);
    }

    /**
    * * Field Name: RequiresServicePeriod
    * * Display Name: Requires Service Period
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get RequiresServicePeriod(): boolean {
        return this.Get('RequiresServicePeriod');
    }
    set RequiresServicePeriod(value: boolean) {
        this.Set('RequiresServicePeriod', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: ScheduleBasis
    * * Display Name: Schedule Basis
    * * SQL Data Type: nvarchar(20)
    * * Default Value: AtBooking
    * * Value List Type: List
    * * Possible Values 
    *   * AtBooking
    *   * OnMeasurement
    * * Description: AtBooking: the driver computes the whole schedule at booking and every release entry is written forward-dated then. OnMeasurement: nothing is staged at booking; revenue is recognised by cumulative catch-up as progress observations are recorded (Orders.RecordProgress). A POC type is IsDeferred = 1 with OnMeasurement.
    */
    get ScheduleBasis(): 'AtBooking' | 'OnMeasurement' {
        return this.Get('ScheduleBasis');
    }
    set ScheduleBasis(value: 'AtBooking' | 'OnMeasurement') {
        this.Set('ScheduleBasis', value);
    }
}


/**
 * MJ_BizApps_Orders: Sales Authorities - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: SalesAuthority
 * * Base View: vwSalesAuthorities
 * * @description Per-rep authority limits (§4.8): the caps within which a sales rep confirms without approval.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Sales Authorities')
export class mjBizAppsOrdersSalesAuthorityEntity extends BaseEntity<mjBizAppsOrdersSalesAuthorityEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Sales Authorities record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Sales Authorities record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSalesAuthorityEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Sales Authorities entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * MaxConcessionPctOfContract: Maximum concession percentage of contract must be between 0 and 1 (representing 0% to 100%).
    * * MaxConcessionValue: Max concession value must be a non-negative amount.
    * * MaxDiscountPct: The maximum discount percentage, if specified, must be a value between 0 and 1 (inclusive) to represent a valid percentage range from 0% to 100%.
    * * MaxOrderValue: The maximum order value must be greater than or equal to 0, if it is specified.
    * * MaxTermExtensionDays: Maximum term extension days must be greater than or equal to 0.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateMaxConcessionPctOfContractRange(result);
        this.ValidateMaxConcessionValueMinimum(result);
        this.ValidateMaxDiscountPctRange(result);
        this.ValidateMaxOrderValueGreaterThanOrEqualToZero(result);
        this.ValidateMaxTermExtensionDaysMinimum(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Maximum concession percentage of contract must be between 0 and 1 (representing 0% to 100%).
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxConcessionPctOfContractRange(result: ValidationResult) {
    	if (this.MaxConcessionPctOfContract != null && (this.MaxConcessionPctOfContract < 0 || this.MaxConcessionPctOfContract > 1)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxConcessionPctOfContract",
    			"Maximum concession percentage of contract must be between 0 and 1 (0% to 100%).",
    			this.MaxConcessionPctOfContract,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Max concession value must be a non-negative amount.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxConcessionValueMinimum(result: ValidationResult) {
    	if (this.MaxConcessionValue != null && this.MaxConcessionValue < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxConcessionValue",
    			"Max Concession Value must be greater than or equal to 0.",
    			this.MaxConcessionValue,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The maximum discount percentage, if specified, must be a value between 0 and 1 (inclusive) to represent a valid percentage range from 0% to 100%.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxDiscountPctRange(result: ValidationResult) {
    	if (this.MaxDiscountPct != null && (this.MaxDiscountPct < 0 || this.MaxDiscountPct > 1)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxDiscountPct",
    			"The maximum discount percentage must be between 0 and 1 (inclusive).",
    			this.MaxDiscountPct,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The maximum order value must be greater than or equal to 0, if it is specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxOrderValueGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.MaxOrderValue != null && this.MaxOrderValue < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxOrderValue",
    			"Maximum order value must be greater than or equal to 0.",
    			this.MaxOrderValue,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Maximum term extension days must be greater than or equal to 0.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxTermExtensionDaysMinimum(result: ValidationResult) {
    	if (this.MaxTermExtensionDays != null && this.MaxTermExtensionDays < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxTermExtensionDays",
    			"Maximum term extension days must be greater than or equal to 0.",
    			this.MaxTermExtensionDays,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: SalesRepUserID
    * * Display Name: Sales Rep User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    */
    get SalesRepUserID(): string {
        return this.Get('SalesRepUserID');
    }
    set SalesRepUserID(value: string) {
        this.Set('SalesRepUserID', value);
    }

    /**
    * * Field Name: MaxDiscountPct
    * * Display Name: Max Discount Percentage
    * * SQL Data Type: decimal(7, 4)
    * * Description: Maximum discount fraction (0-1) this rep may grant unaided.
    */
    get MaxDiscountPct(): number | null {
        return this.Get('MaxDiscountPct');
    }
    set MaxDiscountPct(value: number | null) {
        this.Set('MaxDiscountPct', value);
    }

    /**
    * * Field Name: MaxOrderValue
    * * Display Name: Max Order Value
    * * SQL Data Type: decimal(18, 2)
    * * Description: Maximum order value this rep may confirm unaided.
    */
    get MaxOrderValue(): number | null {
        return this.Get('MaxOrderValue');
    }
    set MaxOrderValue(value: number | null) {
        this.Set('MaxOrderValue', value);
    }

    /**
    * * Field Name: AllowedPaymentTermsTypeIDs
    * * Display Name: Allowed Payment Terms
    * * SQL Data Type: nvarchar(MAX)
    * * Description: JSON array of PaymentTermsType IDs this rep may offer. NULL = all.
    */
    get AllowedPaymentTermsTypeIDs(): string | null {
        return this.Get('AllowedPaymentTermsTypeIDs');
    }
    set AllowedPaymentTermsTypeIDs(value: string | null) {
        this.Set('AllowedPaymentTermsTypeIDs', value);
    }

    /**
    * * Field Name: AllowedProductCategoryIDs
    * * Display Name: Allowed Product Categories
    * * SQL Data Type: nvarchar(MAX)
    * * Description: JSON array of ProductCategory IDs this rep may sell. NULL = all.
    */
    get AllowedProductCategoryIDs(): string | null {
        return this.Get('AllowedProductCategoryIDs');
    }
    set AllowedProductCategoryIDs(value: string | null) {
        this.Set('AllowedProductCategoryIDs', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether this authority row is in force.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: MaxConcessionValue
    * * Display Name: Max Concession Value
    * * SQL Data Type: decimal(18, 2)
    * * Description: Largest concession value, in currency, this rep may grant unaided, whatever form it takes. For a manual discount NULL leaves only MaxDiscountPct in force; for a concession delivered as duration, seats or scope NULL means no authority, so it goes to approval.
    */
    get MaxConcessionValue(): number | null {
        return this.Get('MaxConcessionValue');
    }
    set MaxConcessionValue(value: number | null) {
        this.Set('MaxConcessionValue', value);
    }

    /**
    * * Field Name: MaxTermExtensionDays
    * * Display Name: Max Term Extension Days
    * * SQL Data Type: int
    * * Description: Term extension, in days, at or above which a no-charge extension needs approval; shorter ones this rep may grant unaided. NULL means no authority to extend, so every extension goes to approval.
    */
    get MaxTermExtensionDays(): number | null {
        return this.Get('MaxTermExtensionDays');
    }
    set MaxTermExtensionDays(value: number | null) {
        this.Set('MaxTermExtensionDays', value);
    }

    /**
    * * Field Name: MaxConcessionPctOfContract
    * * Display Name: Max Concession Pct Of Contract
    * * SQL Data Type: decimal(7, 4)
    * * Description: Share of the order's net total, as a fraction (0.05 = 5%), at or above which the order's concessions need approval. Every concession on the order that is not Rejected counts toward it, whatever form it takes. NULL sets no limit on the share.
    */
    get MaxConcessionPctOfContract(): number | null {
        return this.Get('MaxConcessionPctOfContract');
    }
    set MaxConcessionPctOfContract(value: number | null) {
        this.Set('MaxConcessionPctOfContract', value);
    }

    /**
    * * Field Name: SalesRepUser
    * * Display Name: Sales Rep
    * * SQL Data Type: nvarchar(100)
    */
    get SalesRepUser(): string | null {
        return this.Get('SalesRepUser');
    }
}


/**
 * MJ_BizApps_Orders: Sales Authority Mix Tiers - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: SalesAuthorityMixTier
 * * Base View: vwSalesAuthorityMixTiers
 * * @description A tier of a rep's Sales Authority that raises its share limit (MaxConcessionPctOfContract) on an order whose lines span several product types, a product type being a product family. The highest tier the order meets applies. Bundle components and reversals are not counted.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Sales Authority Mix Tiers')
export class mjBizAppsOrdersSalesAuthorityMixTierEntity extends BaseEntity<mjBizAppsOrdersSalesAuthorityMixTierEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Sales Authority Mix Tiers record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Sales Authority Mix Tiers record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSalesAuthorityMixTierEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Sales Authority Mix Tiers entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * MaxConcessionPctOfContract: Maximum concession percentage of contract must be between 0 and 1 (inclusive), representing a percentage from 0% to 100%.
    * * MinProductTypes: Minimum product types must be at least 2.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateMaxConcessionPctOfContractRange(result);
        this.ValidateMinProductTypesMinimum(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Maximum concession percentage of contract must be between 0 and 1 (inclusive), representing a percentage from 0% to 100%.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxConcessionPctOfContractRange(result: ValidationResult) {
    	if (this.MaxConcessionPctOfContract != null && (this.MaxConcessionPctOfContract < 0 || this.MaxConcessionPctOfContract > 1)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxConcessionPctOfContract",
    			"Maximum concession percentage of contract must be between 0 and 1.",
    			this.MaxConcessionPctOfContract,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Minimum product types must be at least 2.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMinProductTypesMinimum(result: ValidationResult) {
    	if (this.MinProductTypes != null && this.MinProductTypes < 2) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MinProductTypes",
    			"Minimum product types must be at least 2.",
    			this.MinProductTypes,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: SalesAuthorityID
    * * Display Name: Sales Authority
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Sales Authorities (vwSalesAuthorities.ID)
    * * Description: The Sales Authority whose share limit this tier raises.
    */
    get SalesAuthorityID(): string {
        return this.Get('SalesAuthorityID');
    }
    set SalesAuthorityID(value: string) {
        this.Set('SalesAuthorityID', value);
    }

    /**
    * * Field Name: MinProductTypes
    * * Display Name: Min Product Types
    * * SQL Data Type: int
    * * Description: The fewest distinct product types the order's lines must span for this tier to apply. Two or more, unique per authority.
    */
    get MinProductTypes(): number {
        return this.Get('MinProductTypes');
    }
    set MinProductTypes(value: number) {
        this.Set('MinProductTypes', value);
    }

    /**
    * * Field Name: MaxConcessionPctOfContract
    * * Display Name: Max Concession Pct Of Contract
    * * SQL Data Type: decimal(7, 4)
    * * Description: The share limit, as a fraction from 0 to 1, on an order that meets this tier: the order's concessions as a share of its net total at or above it need approval, as for SalesAuthority.MaxConcessionPctOfContract. Only raises that limit; a value at or below it changes nothing.
    */
    get MaxConcessionPctOfContract(): number {
        return this.Get('MaxConcessionPctOfContract');
    }
    set MaxConcessionPctOfContract(value: number) {
        this.Set('MaxConcessionPctOfContract', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Sales Rules - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: SalesRule
 * * Base View: vwSalesRules
 * * @description Metadata-driven sales constraint evaluated at Confirm (BO-D17/D18). Violations raise an Approval Request Task routed to ApprovalRequiredRoleID; golden path confirms instantly.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Sales Rules')
export class mjBizAppsOrdersSalesRuleEntity extends BaseEntity<mjBizAppsOrdersSalesRuleEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Sales Rules record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Sales Rules record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSalesRuleEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Sales Rules entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * ConcessionTier: Concession tier must be greater than or equal to 0 to ensure that negative tier values are not entered.
    * * MinConcessionPctOfContract: The minimum concession percentage of the contract must be a value between 0 and 1 (inclusive), representing a valid percentage from 0% to 100%.
    * * MinConcessionValue: The minimum concession value must be greater than or equal to zero to prevent negative concession amounts from being entered.
    * * MinTermExtensionDays: The minimum term extension days must be a non-negative number (0 or greater) to ensure valid extension periods.
    * * Table-Level: Ensures that concession-specific parameters (such as Concession Tier, Min Concession Value, Min Concession % of Contract, Min Term Extension Days, and Requires Decision Within Authority) are only specified when the Rule Type is 'ConcessionLimit'.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateConcessionTierGreaterThanOrEqualToZero(result);
        this.ValidateMinConcessionPctOfContractRange(result);
        this.ValidateMinConcessionValueGreaterThanOrEqualToZero(result);
        this.ValidateMinTermExtensionDaysGreaterThanOrEqualToZero(result);
        this.ValidateConcessionFieldsByRuleType(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Concession tier must be greater than or equal to 0 to ensure that negative tier values are not entered.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateConcessionTierGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.ConcessionTier != null && this.ConcessionTier < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ConcessionTier",
    			"Concession tier must be greater than or equal to 0.",
    			this.ConcessionTier,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The minimum concession percentage of the contract must be a value between 0 and 1 (inclusive), representing a valid percentage from 0% to 100%.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMinConcessionPctOfContractRange(result: ValidationResult) {
    	if (this.MinConcessionPctOfContract != null && (this.MinConcessionPctOfContract < 0 || this.MinConcessionPctOfContract > 1)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MinConcessionPctOfContract",
    			"The minimum concession percentage of the contract must be between 0 and 1 (inclusive).",
    			this.MinConcessionPctOfContract,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The minimum concession value must be greater than or equal to zero to prevent negative concession amounts from being entered.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMinConcessionValueGreaterThanOrEqualToZero(result: ValidationResult) {
        if (this.MinConcessionValue != null && this.MinConcessionValue < 0) {
            result.Errors.push(new ValidationErrorInfo(
                "MinConcessionValue",
                "Minimum concession value must be greater than or equal to 0.",
                this.MinConcessionValue,
                ValidationErrorType.Failure
            ));
        }
    }

    /**
    * The minimum term extension days must be a non-negative number (0 or greater) to ensure valid extension periods.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMinTermExtensionDaysGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.MinTermExtensionDays != null && this.MinTermExtensionDays < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MinTermExtensionDays",
    			"Minimum term extension days must be greater than or equal to 0.",
    			this.MinTermExtensionDays,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Ensures that concession-specific parameters (such as Concession Tier, Min Concession Value, Min Concession % of Contract, Min Term Extension Days, and Requires Decision Within Authority) are only specified when the Rule Type is 'ConcessionLimit'.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateConcessionFieldsByRuleType(result: ValidationResult) {
    	if (this.RuleType !== "ConcessionLimit") {
    		if (this.ConcessionTier != null ||
    			this.MinConcessionValue != null ||
    			this.MinConcessionPctOfContract != null ||
    			this.MinTermExtensionDays != null ||
    			this.RequiresDecisionWithinAuthority === true) {
    			
    			result.Errors.push(new ValidationErrorInfo(
    				"RuleType",
    				"Concession-specific fields and 'Requires Decision Within Authority' can only be defined when Rule Type is 'ConcessionLimit'.",
    				this.RuleType,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Rule Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Display name of the rule.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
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
    * * Description: DiscountLimit | ConcessionLimit | PaymentTiming | PaymentTermsRequired | ProductAuthorization | CreditLimit | Custom. ConcessionLimit names the role that approves a concession outside a rep's SalesAuthority. PaymentTiming names the role that approves a new sale's payment timing when it departs from due on receipt at confirm (a Timing concession); with no active PaymentTiming rule that confirm check is off.
    */
    get RuleType(): 'ConcessionLimit' | 'CreditLimit' | 'Custom' | 'DiscountLimit' | 'PaymentTermsRequired' | 'PaymentTiming' | 'ProductAuthorization' {
        return this.Get('RuleType');
    }
    set RuleType(value: 'ConcessionLimit' | 'CreditLimit' | 'Custom' | 'DiscountLimit' | 'PaymentTermsRequired' | 'PaymentTiming' | 'ProductAuthorization') {
        this.Set('RuleType', value);
    }

    /**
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
    * * Description: Global | PerProduct | PerCustomer | PerSalesRep — what ScopeReferenceID points at.
    */
    get Scope(): 'Global' | 'PerCustomer' | 'PerProduct' | 'PerSalesRep' {
        return this.Get('Scope');
    }
    set Scope(value: 'Global' | 'PerCustomer' | 'PerProduct' | 'PerSalesRep') {
        this.Set('Scope', value);
    }

    /**
    * * Field Name: ScopeReferenceID
    * * Display Name: Scope Reference
    * * SQL Data Type: uniqueidentifier
    * * Description: Soft reference (no FK) to the scoped Product / Customer Organization / Sales Rep User when Scope is not Global.
    */
    get ScopeReferenceID(): string | null {
        return this.Get('ScopeReferenceID');
    }
    set ScopeReferenceID(value: string | null) {
        this.Set('ScopeReferenceID', value);
    }

    /**
    * * Field Name: PredicateJson
    * * Display Name: Predicate Logic
    * * SQL Data Type: nvarchar(MAX)
    * * Description: JSON rule expression (admin-editable; evaluated by the F8 engine).
    */
    get PredicateJson(): string | null {
        return this.Get('PredicateJson');
    }
    set PredicateJson(value: string | null) {
        this.Set('PredicateJson', value);
    }

    /**
    * * Field Name: ApprovalRequiredRoleID
    * * Display Name: Approval Role ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Roles (vwRoles.ID)
    */
    get ApprovalRequiredRoleID(): string | null {
        return this.Get('ApprovalRequiredRoleID');
    }
    set ApprovalRequiredRoleID(value: string | null) {
        this.Set('ApprovalRequiredRoleID', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether this rule participates in Confirm evaluation.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: ConcessionTier
    * * Display Name: Concession Tier
    * * SQL Data Type: int
    * * Description: ConcessionLimit rules only: this tier's rank. A concession goes to the highest-ranked active ConcessionLimit rule whose thresholds it meets; two active rules may not share a rank. NULL ranks as 0.
    */
    get ConcessionTier(): number | null {
        return this.Get('ConcessionTier');
    }
    set ConcessionTier(value: number | null) {
        this.Set('ConcessionTier', value);
    }

    /**
    * * Field Name: MinConcessionValue
    * * Display Name: Minimum Concession Value
    * * SQL Data Type: decimal(18, 2)
    * * Description: ConcessionLimit rules only: a concession valued at or above this, in currency, meets this tier. NULL sets no value threshold.
    */
    get MinConcessionValue(): number | null {
        return this.Get('MinConcessionValue');
    }
    set MinConcessionValue(value: number | null) {
        this.Set('MinConcessionValue', value);
    }

    /**
    * * Field Name: MinConcessionPctOfContract
    * * Display Name: Minimum Concession % of Contract
    * * SQL Data Type: decimal(7, 4)
    * * Description: ConcessionLimit rules only: a concession whose order's concessions, as a share of its net total (0.05 = 5%), are at or above this meets this tier. NULL sets no share threshold.
    */
    get MinConcessionPctOfContract(): number | null {
        return this.Get('MinConcessionPctOfContract');
    }
    set MinConcessionPctOfContract(value: number | null) {
        this.Set('MinConcessionPctOfContract', value);
    }

    /**
    * * Field Name: MinTermExtensionDays
    * * Display Name: Minimum Term Extension (Days)
    * * SQL Data Type: int
    * * Description: ConcessionLimit rules only: a concession that changes a term's dates by this many days or more meets this tier. NULL sets no term-date threshold.
    */
    get MinTermExtensionDays(): number | null {
        return this.Get('MinTermExtensionDays');
    }
    set MinTermExtensionDays(value: number | null) {
        this.Set('MinTermExtensionDays', value);
    }

    /**
    * * Field Name: RequiresDecisionWithinAuthority
    * * Display Name: Requires Decision Within Authority
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: ConcessionLimit rules only: when 1, a concession routed to this tier is Pending even when the requester's SalesAuthority covers it, and the requester cannot decide it. When 0, a concession within authority is Approved on save.
    */
    get RequiresDecisionWithinAuthority(): boolean {
        return this.Get('RequiresDecisionWithinAuthority');
    }
    set RequiresDecisionWithinAuthority(value: boolean) {
        this.Set('RequiresDecisionWithinAuthority', value);
    }

    /**
    * * Field Name: ApprovalRequiredRole
    * * Display Name: Approval Required Role
    * * SQL Data Type: nvarchar(50)
    */
    get ApprovalRequiredRole(): string | null {
        return this.Get('ApprovalRequiredRole');
    }
}


/**
 * MJ_BizApps_Orders: Shipment Event Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ShipmentEventType
 * * Base View: vwShipmentEventTypes
 * * @description Carrier-neutral canonical tracking milestone catalog controlling monotonic status transitions, carrier-possession fulfillment trigger, and outbound event emission.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Shipment Event Types')
export class mjBizAppsOrdersShipmentEventTypeEntity extends BaseEntity<mjBizAppsOrdersShipmentEventTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Shipment Event Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Shipment Event Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersShipmentEventTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the shipment event type.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Canonical code: LabelCreated, DroppedOff, InTransit, OutForDelivery, Delivered, Exception, Cancelled, Returned.
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(100)
    * * Description: Human-readable event type name.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Description of when this canonical event applies.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Description: Monotonic progress sequence; shipment status does not regress to an earlier sequence.
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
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
    * * Description: OrderShipment.Status this event advances the shipment to.
    */
    get ResultingStatus(): 'Cancelled' | 'Delivered' | 'Exception' | 'InTransit' | 'LabelCreated' | 'OutForDelivery' | 'Returned' {
        return this.Get('ResultingStatus');
    }
    set ResultingStatus(value: 'Cancelled' | 'Delivered' | 'Exception' | 'InTransit' | 'LabelCreated' | 'OutForDelivery' | 'Returned') {
        this.Set('ResultingStatus', value);
    }

    /**
    * * Field Name: IsCarrierPossession
    * * Display Name: Is Carrier Possession
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when this event proves the carrier has physical possession (triggers Orders.FulfillOrderLines).
    */
    get IsCarrierPossession(): boolean {
        return this.Get('IsCarrierPossession');
    }
    set IsCarrierPossession(value: boolean) {
        this.Set('IsCarrierPossession', value);
    }

    /**
    * * Field Name: IsTerminal
    * * Display Name: Is Terminal
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True for terminal statuses (Delivered, Cancelled, Returned).
    */
    get IsTerminal(): boolean {
        return this.Get('IsTerminal');
    }
    set IsTerminal(value: boolean) {
        this.Set('IsTerminal', value);
    }

    /**
    * * Field Name: IsException
    * * Display Name: Is Exception
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True for exception or return events.
    */
    get IsException(): boolean {
        return this.Get('IsException');
    }
    set IsException(value: boolean) {
        this.Set('IsException', value);
    }

    /**
    * * Field Name: RaisesOutboundEvent
    * * Display Name: Raises Outbound Event
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: True when this event emits a ShipmentStatusChanged OutboundEvent.
    */
    get RaisesOutboundEvent(): boolean {
        return this.Get('RaisesOutboundEvent');
    }
    set RaisesOutboundEvent(value: boolean) {
        this.Set('RaisesOutboundEvent', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: True when this event type is active.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Shipping Provider Accounts - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ShippingProviderAccount
 * * Base View: vwShippingProviderAccounts
 * * @description A company account with a shipping carrier or aggregator. References MJ: Credentials for secrets and supports effective date windows, priority routing, and weekly label throttles.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Shipping Provider Accounts')
export class mjBizAppsOrdersShippingProviderAccountEntity extends BaseEntity<mjBizAppsOrdersShippingProviderAccountEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Shipping Provider Accounts record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Shipping Provider Accounts record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersShippingProviderAccountEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Shipping Provider Accounts entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * ConfigJSON: Configuration JSON must be valid JSON format when provided
    * * WeeklyLabelLimit: Weekly label limit must be zero or greater when specified
    * * Table-Level: A default shipping configuration must have an Active status.
    * * Table-Level: End date must be after start date when both dates are specified
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateConfigJSONIsValidJSON(result);
        this.ValidateWeeklyLabelLimitNonNegative(result);
        this.ValidateDefaultStatusIsActive(result);
        this.ValidateEndsAtAfterStartsAt(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Configuration JSON must be valid JSON format when provided
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateConfigJSONIsValidJSON(result: ValidationResult) {
    	if (this.ConfigJSON != null) {
    		try {
    			JSON.parse(this.ConfigJSON);
    		} catch {
    			result.Errors.push(new ValidationErrorInfo(
    				"ConfigJSON",
    				"ConfigJSON must be valid JSON.",
    				this.ConfigJSON,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Weekly label limit must be zero or greater when specified
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateWeeklyLabelLimitNonNegative(result: ValidationResult) {
    	if (this.WeeklyLabelLimit != null && this.WeeklyLabelLimit < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"WeeklyLabelLimit",
    			"Weekly label limit must be 0 or greater.",
    			this.WeeklyLabelLimit,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A default shipping configuration must have an Active status.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateDefaultStatusIsActive(result: ValidationResult) {
    	if (this.IsDefault && this.Status !== "Active") {
    		result.Errors.push(new ValidationErrorInfo(
    			"Status",
    			"A default shipping configuration must have an Active status.",
    			this.Status,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * End date must be after start date when both dates are specified
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEndsAtAfterStartsAt(result: ValidationResult) {
    	if (this.EndsAt != null && this.StartsAt != null && this.EndsAt <= this.StartsAt) {
    		result.Errors.push(new ValidationErrorInfo(
    			"EndsAt",
    			"End date must be after start date.",
    			this.EndsAt,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the shipping provider account.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: ShippingProviderID
    * * Display Name: Shipping Provider ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Shipping Providers (vwShippingProviders.ID)
    * * Description: Carrier catalog entry this account uses.
    */
    get ShippingProviderID(): string {
        return this.Get('ShippingProviderID');
    }
    set ShippingProviderID(value: string) {
        this.Set('ShippingProviderID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: Selling/shipping company that owns this carrier account.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Descriptive name for this carrier account (e.g., ICF FedEx - Madison warehouse).
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: CredentialID
    * * Display Name: Credential ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Credentials (vwCredentials.ID)
    * * Description: Pointer to an MJ: Credentials row holding encrypted carrier secrets; NULL for Manual.
    */
    get CredentialID(): string | null {
        return this.Get('CredentialID');
    }
    set CredentialID(value: string | null) {
        this.Set('CredentialID', value);
    }

    /**
    * * Field Name: CarrierAccountNumber
    * * Display Name: Carrier Account Number
    * * SQL Data Type: nvarchar(50)
    * * Description: Non-secret carrier account number printed on labels and bills of lading.
    */
    get CarrierAccountNumber(): string | null {
        return this.Get('CarrierAccountNumber');
    }
    set CarrierAccountNumber(value: string | null) {
        this.Set('CarrierAccountNumber', value);
    }

    /**
    * * Field Name: IsLiveMode
    * * Display Name: Is Live Mode
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when this account talks to production carrier APIs; false for sandbox/test.
    */
    get IsLiveMode(): boolean {
        return this.Get('IsLiveMode');
    }
    set IsLiveMode(value: boolean) {
        this.Set('IsLiveMode', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Pending
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Inactive
    *   * Pending
    * * Description: Lifecycle state: Active, Pending, or Inactive.
    */
    get Status(): 'Active' | 'Inactive' | 'Pending' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Inactive' | 'Pending') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: Priority
    * * Display Name: Priority
    * * SQL Data Type: int
    * * Default Value: 100
    * * Description: Selection priority among eligible accounts (lower number wins).
    */
    get Priority(): number {
        return this.Get('Priority');
    }
    set Priority(value: number) {
        this.Set('Priority', value);
    }

    /**
    * * Field Name: StartsAt
    * * Display Name: Starts At
    * * SQL Data Type: datetimeoffset
    * * Description: Optional inclusive start timestamp when this account becomes eligible.
    */
    get StartsAt(): Date | null {
        return this.Get('StartsAt');
    }
    set StartsAt(value: Date | null) {
        this.Set('StartsAt', value);
    }

    /**
    * * Field Name: EndsAt
    * * Display Name: Ends At
    * * SQL Data Type: datetimeoffset
    * * Description: Optional exclusive end timestamp after which this account stops being eligible.
    */
    get EndsAt(): Date | null {
        return this.Get('EndsAt');
    }
    set EndsAt(value: Date | null) {
        this.Set('EndsAt', value);
    }

    /**
    * * Field Name: IsDefault
    * * Display Name: Is Default
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when this is the default shipping account for the company (at most one active default per company).
    */
    get IsDefault(): boolean {
        return this.Get('IsDefault');
    }
    set IsDefault(value: boolean) {
        this.Set('IsDefault', value);
    }

    /**
    * * Field Name: WeeklyLabelLimit
    * * Display Name: Weekly Label Limit
    * * SQL Data Type: int
    * * Description: Optional per-account weekly label batch throttle overriding OrdersSettings.ShippingWeeklyLabelLimit.
    */
    get WeeklyLabelLimit(): number | null {
        return this.Get('WeeklyLabelLimit');
    }
    set WeeklyLabelLimit(value: number | null) {
        this.Set('WeeklyLabelLimit', value);
    }

    /**
    * * Field Name: ShipFromAddressID
    * * Display Name: Ship From Address ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    * * Description: Default origin warehouse address for labels created on this account.
    */
    get ShipFromAddressID(): string | null {
        return this.Get('ShipFromAddressID');
    }
    set ShipFromAddressID(value: string | null) {
        this.Set('ShipFromAddressID', value);
    }

    /**
    * * Field Name: DefaultServiceLevel
    * * Display Name: Default Service Level
    * * SQL Data Type: nvarchar(60)
    * * Description: Default carrier service level code (e.g., FEDEX_GROUND, PRIORITY_MAIL).
    */
    get DefaultServiceLevel(): string | null {
        return this.Get('DefaultServiceLevel');
    }
    set DefaultServiceLevel(value: string | null) {
        this.Set('DefaultServiceLevel', value);
    }

    /**
    * * Field Name: LabelFormat
    * * Display Name: Label Format
    * * SQL Data Type: nvarchar(10)
    * * Default Value: PDF
    * * Value List Type: List
    * * Possible Values 
    *   * PDF
    *   * PNG
    *   * ZPL
    * * Description: Default label output format: PDF, PNG, or ZPL.
    */
    get LabelFormat(): 'PDF' | 'PNG' | 'ZPL' {
        return this.Get('LabelFormat');
    }
    set LabelFormat(value: 'PDF' | 'PNG' | 'ZPL') {
        this.Set('LabelFormat', value);
    }

    /**
    * * Field Name: ConfigJSON
    * * Display Name: Config JSON
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Non-secret driver settings only (package defaults, poll cadence, webhook subscription id).
    */
    get ConfigJSON(): string | null {
        return this.Get('ConfigJSON');
    }
    set ConfigJSON(value: string | null) {
        this.Set('ConfigJSON', value);
    }

    /**
    * * Field Name: Comments
    * * Display Name: Comments
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Internal administrative notes for this carrier account.
    */
    get Comments(): string | null {
        return this.Get('Comments');
    }
    set Comments(value: string | null) {
        this.Set('Comments', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: ShippingProvider
    * * Display Name: Shipping Provider
    * * SQL Data Type: nvarchar(100)
    */
    get ShippingProvider(): string | null {
        return this.Get('ShippingProvider');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: Credential
    * * Display Name: Credential
    * * SQL Data Type: nvarchar(200)
    */
    get Credential(): string | null {
        return this.Get('Credential');
    }

    /**
    * * Field Name: ShipFromAddress
    * * Display Name: Ship From Address
    * * SQL Data Type: nvarchar(400)
    */
    get ShipFromAddress(): string | null {
        return this.Get('ShipFromAddress');
    }
}


/**
 * MJ_BizApps_Orders: Shipping Providers - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: ShippingProvider
 * * Base View: vwShippingProviders
 * * @description Catalog of supported shipping carrier drivers (FedEx, UPS, USPS, DHL Express, EasyPost, Manual) and their capabilities.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Shipping Providers')
export class mjBizAppsOrdersShippingProviderEntity extends BaseEntity<mjBizAppsOrdersShippingProviderEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Shipping Providers record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Shipping Providers record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersShippingProviderEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the shipping provider.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Stable driver registration code (@RegisterClass(BaseShippingProvider, Code)): FedEx, UPS, USPS, DHLExpress, EasyPost, Manual.
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(100)
    * * Description: Human-readable display name of the shipping carrier or aggregator.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Description of the shipping carrier integration and its notes.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: CredentialTypeID
    * * Display Name: Credential Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Credential Types (vwCredentialTypes.ID)
    * * Description: MJ Credential Type that accounts for this carrier must reference; NULL for Manual.
    */
    get CredentialTypeID(): string | null {
        return this.Get('CredentialTypeID');
    }
    set CredentialTypeID(value: string | null) {
        this.Set('CredentialTypeID', value);
    }

    /**
    * * Field Name: IsAggregator
    * * Display Name: Is Aggregator
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when this provider is a multi-carrier aggregator (such as EasyPost).
    */
    get IsAggregator(): boolean {
        return this.Get('IsAggregator');
    }
    set IsAggregator(value: boolean) {
        this.Set('IsAggregator', value);
    }

    /**
    * * Field Name: SupportsLabels
    * * Display Name: Supports Labels
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: True when the driver can generate shipping labels via API.
    */
    get SupportsLabels(): boolean {
        return this.Get('SupportsLabels');
    }
    set SupportsLabels(value: boolean) {
        this.Set('SupportsLabels', value);
    }

    /**
    * * Field Name: SupportsVoid
    * * Display Name: Supports Void
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: True when the driver supports voiding or refunding untendered labels.
    */
    get SupportsVoid(): boolean {
        return this.Get('SupportsVoid');
    }
    set SupportsVoid(value: boolean) {
        this.Set('SupportsVoid', value);
    }

    /**
    * * Field Name: SupportsWebhooks
    * * Display Name: Supports Webhooks
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when the carrier supports inbound tracking webhook pushes.
    */
    get SupportsWebhooks(): boolean {
        return this.Get('SupportsWebhooks');
    }
    set SupportsWebhooks(value: boolean) {
        this.Set('SupportsWebhooks', value);
    }

    /**
    * * Field Name: SupportsAddressValidation
    * * Display Name: Supports Address Validation
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when the carrier exposes an address validation or serviceability endpoint.
    */
    get SupportsAddressValidation(): boolean {
        return this.Get('SupportsAddressValidation');
    }
    set SupportsAddressValidation(value: boolean) {
        this.Set('SupportsAddressValidation', value);
    }

    /**
    * * Field Name: TrackingUrlTemplate
    * * Display Name: Tracking URL Template
    * * SQL Data Type: nvarchar(500)
    * * Description: URL template containing {TrackingNumber} for customer-facing tracking links.
    */
    get TrackingUrlTemplate(): string | null {
        return this.Get('TrackingUrlTemplate');
    }
    set TrackingUrlTemplate(value: string | null) {
        this.Set('TrackingUrlTemplate', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    * * Description: Display sort order in carrier pickers.
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: True when this carrier catalog entry is active and available for new accounts.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: CredentialType
    * * Display Name: Credential Type
    * * SQL Data Type: nvarchar(100)
    */
    get CredentialType(): string | null {
        return this.Get('CredentialType');
    }
}


/**
 * MJ_BizApps_Orders: Standing Order Fulfillments - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: StandingOrderFulfillment
 * * Base View: vwStandingOrderFulfillments
 * * @description Records the single permanent decision (Ordered, Held, Skipped, Cancelled) per (StandingOrderLineID, FulfilledProductID) inside the order-creation transaction so no edition is ever shipped twice.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Standing Order Fulfillments')
export class mjBizAppsOrdersStandingOrderFulfillmentEntity extends BaseEntity<mjBizAppsOrdersStandingOrderFulfillmentEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Standing Order Fulfillments record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Standing Order Fulfillments record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersStandingOrderFulfillmentEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Standing Order Fulfillments entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Quantity: Quantity must be greater than zero
    * * Table-Level: A hold reason must be provided whenever the status is set to Held
    * * Table-Level: When the status is Ordered, both an Order Header and an Order Line must be specified to ensure the order reference is complete
    * * Table-Level: A skip reason must be provided whenever the status is set to Skipped.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateQuantityGreaterThanZero(result);
        this.ValidateHoldReasonRequiredWhenHeld(result);
        this.ValidateOrderFieldsWhenStatusIsOrdered(result);
        this.ValidateSkipReasonRequiredWhenSkipped(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Quantity must be greater than zero
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateQuantityGreaterThanZero(result: ValidationResult) {
    	if (this.Quantity <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Quantity",
    			"Quantity must be greater than zero.",
    			this.Quantity,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A hold reason must be provided whenever the status is set to Held
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateHoldReasonRequiredWhenHeld(result: ValidationResult) {
    	if (this.Status === 'Held' && this.HoldReason == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"HoldReason",
    			"Hold reason is required when status is Held.",
    			this.HoldReason,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When the status is Ordered, both an Order Header and an Order Line must be specified to ensure the order reference is complete
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateOrderFieldsWhenStatusIsOrdered(result: ValidationResult) {
    	if (this.Status === 'Ordered' && (this.OrderHeaderID == null || this.OrderLineID == null)) {
    		if (this.OrderHeaderID == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"OrderHeaderID",
    				"Order Header is required when Status is Ordered.",
    				this.OrderHeaderID,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.OrderLineID == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"OrderLineID",
    				"Order Line is required when Status is Ordered.",
    				this.OrderLineID,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * A skip reason must be provided whenever the status is set to Skipped.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateSkipReasonRequiredWhenSkipped(result: ValidationResult) {
    	if (this.Status === 'Skipped' && this.SkipReason == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"SkipReason",
    			"A skip reason is required when the status is Skipped.",
    			this.SkipReason,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the standing order fulfillment.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: StandingOrderLineID
    * * Display Name: Standing Order Line ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Standing Order Lines (vwStandingOrderLines.ID)
    * * Description: Standing order line being decided.
    */
    get StandingOrderLineID(): string {
        return this.Get('StandingOrderLineID');
    }
    set StandingOrderLineID(value: string) {
        this.Set('StandingOrderLineID', value);
    }

    /**
    * * Field Name: FulfilledProductID
    * * Display Name: Fulfilled Product ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    * * Description: Specific product edition decided.
    */
    get FulfilledProductID(): string {
        return this.Get('FulfilledProductID');
    }
    set FulfilledProductID(value: string) {
        this.Set('FulfilledProductID', value);
    }

    /**
    * * Field Name: EditionNumber
    * * Display Name: Edition Number
    * * SQL Data Type: int
    * * Description: Product.EditionNumber stamped at write time.
    */
    get EditionNumber(): number | null {
        return this.Get('EditionNumber');
    }
    set EditionNumber(value: number | null) {
        this.Set('EditionNumber', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Cancelled
    *   * Held
    *   * Ordered
    *   * Skipped
    * * Description: Decision state: Ordered, Held, Skipped, or Cancelled.
    */
    get Status(): 'Cancelled' | 'Held' | 'Ordered' | 'Skipped' {
        return this.Get('Status');
    }
    set Status(value: 'Cancelled' | 'Held' | 'Ordered' | 'Skipped') {
        this.Set('Status', value);
    }

    /**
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
    * * Description: Reason the edition is held for human action.
    */
    get HoldReason(): 'PriceCapExceeded' | 'PaymentDeclined' | 'AuthenticationRequired' | 'PaymentOutcomeUnknown' | 'NoShipToAddress' | 'CardInactive' | 'OrderConfirmFailed' | null {
        return this.Get('HoldReason');
    }
    set HoldReason(value: 'PriceCapExceeded' | 'PaymentDeclined' | 'AuthenticationRequired' | 'PaymentOutcomeUnknown' | 'NoShipToAddress' | 'CardInactive' | 'OrderConfirmFailed' | null) {
        this.Set('HoldReason', value);
    }

    /**
    * * Field Name: SkipReason
    * * Display Name: Skip Reason
    * * SQL Data Type: nvarchar(30)
    * * Value List Type: List
    * * Possible Values 
    *   * SupersededByNewerEdition
    *   * MaxEditionsReached
    *   * ManualSkip
    * * Description: Reason the edition was permanently skipped.
    */
    get SkipReason(): 'SupersededByNewerEdition' | 'MaxEditionsReached' | 'ManualSkip' | null {
        return this.Get('SkipReason');
    }
    set SkipReason(value: 'SupersededByNewerEdition' | 'MaxEditionsReached' | 'ManualSkip' | null) {
        this.Set('SkipReason', value);
    }

    /**
    * * Field Name: OrderHeaderID
    * * Display Name: Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    * * Description: Generated (possibly combined) OrderHeader for Ordered or Draft-Held rows.
    */
    get OrderHeaderID(): string | null {
        return this.Get('OrderHeaderID');
    }
    set OrderHeaderID(value: string | null) {
        this.Set('OrderHeaderID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    * * Description: Generated OrderLine.
    */
    get OrderLineID(): string | null {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string | null) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Quantity ordered or held.
    */
    get Quantity(): number {
        return this.Get('Quantity');
    }
    set Quantity(value: number) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: UnitPrice
    * * Display Name: Unit Price
    * * SQL Data Type: decimal(19, 4)
    * * Description: Engine unit price observed at run time (evidence for PriceCapExceeded holds).
    */
    get UnitPrice(): number | null {
        return this.Get('UnitPrice');
    }
    set UnitPrice(value: number | null) {
        this.Set('UnitPrice', value);
    }

    /**
    * * Field Name: RunAsOfDate
    * * Display Name: Run As Of Date
    * * SQL Data Type: date
    * * Description: Business as-of date of the run that created this row.
    */
    get RunAsOfDate(): Date {
        return this.Get('RunAsOfDate');
    }
    set RunAsOfDate(value: Date) {
        this.Set('RunAsOfDate', value);
    }

    /**
    * * Field Name: ProcessedAt
    * * Display Name: Processed At
    * * SQL Data Type: datetimeoffset
    * * Default Value: sysdatetimeoffset()
    * * Description: Timestamp when this decision row was recorded.
    */
    get ProcessedAt(): Date {
        return this.Get('ProcessedAt');
    }
    set ProcessedAt(value: Date) {
        this.Set('ProcessedAt', value);
    }

    /**
    * * Field Name: ResolvedAt
    * * Display Name: Resolved At
    * * SQL Data Type: datetimeoffset
    * * Description: Timestamp when a Held row was resolved.
    */
    get ResolvedAt(): Date | null {
        return this.Get('ResolvedAt');
    }
    set ResolvedAt(value: Date | null) {
        this.Set('ResolvedAt', value);
    }

    /**
    * * Field Name: ResolvedByUserID
    * * Display Name: Resolved By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: User who resolved a Held row.
    */
    get ResolvedByUserID(): string | null {
        return this.Get('ResolvedByUserID');
    }
    set ResolvedByUserID(value: string | null) {
        this.Set('ResolvedByUserID', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Internal resolution notes.
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: FulfilledProduct
    * * Display Name: Fulfilled Product
    * * SQL Data Type: nvarchar(200)
    */
    get FulfilledProduct(): string | null {
        return this.Get('FulfilledProduct');
    }

    /**
    * * Field Name: OrderHeader
    * * Display Name: Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get OrderHeader(): string | null {
        return this.Get('OrderHeader');
    }

    /**
    * * Field Name: ResolvedByUser
    * * Display Name: Resolved By User
    * * SQL Data Type: nvarchar(100)
    */
    get ResolvedByUser(): string | null {
        return this.Get('ResolvedByUser');
    }
}


/**
 * MJ_BizApps_Orders: Standing Order Lines - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: StandingOrderLine
 * * Base View: vwStandingOrderLines
 * * @description Tracks one product edition series on a standing order with optional nullable line-level overrides (Status, Pause*, StartDate, EndDate, MaxEditions).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Standing Order Lines')
export class mjBizAppsOrdersStandingOrderLineEntity extends BaseEntity<mjBizAppsOrdersStandingOrderLineEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Standing Order Lines record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Standing Order Lines record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersStandingOrderLineEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Standing Order Lines entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * MaxEditions: Maximum editions, when specified, must be greater than zero
    * * MaxUnitPrice: Maximum unit price must be zero or greater when specified.
    * * Quantity: Quantity must be greater than zero to ensure valid order quantities
    * * Table-Level: When both a start date and an end date are provided, the end date must be on or after the start date.
    * * Table-Level: When a standing order item has a status of Paused, both a pause reason and a paused timestamp must be provided to document why and when it was paused.
    * * Table-Level: If specified, minimum quantity must be greater than zero and no more than the order quantity, and maximum quantity must be at least the order quantity
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateMaxEditionsGreaterThanZero(result);
        this.ValidateMaxUnitPriceNonNegative(result);
        this.ValidateQuantityGreaterThanZero(result);
        this.ValidateEndDateOnOrAfterStartDate(result);
        this.ValidatePausedStatusRequiresReasonAndTimestamp(result);
        this.ValidateQuantityBounds(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Maximum editions, when specified, must be greater than zero
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxEditionsGreaterThanZero(result: ValidationResult) {
    	if (this.MaxEditions != null && this.MaxEditions <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxEditions",
    			"Max editions must be greater than 0.",
    			this.MaxEditions,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Maximum unit price must be zero or greater when specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxUnitPriceNonNegative(result: ValidationResult) {
    	if (this.MaxUnitPrice != null && this.MaxUnitPrice < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxUnitPrice",
    			"Max unit price must be zero or greater.",
    			this.MaxUnitPrice,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Quantity must be greater than zero to ensure valid order quantities
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateQuantityGreaterThanZero(result: ValidationResult) {
    	if (this.Quantity <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Quantity",
    			"Quantity must be greater than 0.",
    			this.Quantity,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When both a start date and an end date are provided, the end date must be on or after the start date.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEndDateOnOrAfterStartDate(result: ValidationResult) {
    	if (this.EndDate != null && this.StartDate != null && this.EndDate < this.StartDate) {
    		result.Errors.push(new ValidationErrorInfo(
    			"EndDate",
    			"End date must be on or after the start date.",
    			this.EndDate,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When a standing order item has a status of Paused, both a pause reason and a paused timestamp must be provided to document why and when it was paused.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePausedStatusRequiresReasonAndTimestamp(result: ValidationResult) {
    	if (this.Status === 'Paused' && (this.PauseReason == null || this.PausedAt == null)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Status",
    			"When Status is Paused, both PauseReason and PausedAt must be provided.",
    			this.Status,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If specified, minimum quantity must be greater than zero and no more than the order quantity, and maximum quantity must be at least the order quantity
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateQuantityBounds(result: ValidationResult) {
    	if (this.MinQuantity != null && (this.MinQuantity <= 0 || this.MinQuantity > this.Quantity)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MinQuantity",
    			"Minimum quantity must be greater than 0 and less than or equal to the quantity.",
    			this.MinQuantity,
    			ValidationErrorType.Failure
    		));
    	}
    	if (this.MaxQuantity != null && this.MaxQuantity < this.Quantity) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxQuantity",
    			"Maximum quantity must be greater than or equal to the quantity.",
    			this.MaxQuantity,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the standing order line.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: StandingOrderID
    * * Display Name: Standing Order ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Standing Orders (vwStandingOrders.ID)
    * * Description: Parent standing order.
    */
    get StandingOrderID(): string {
        return this.Get('StandingOrderID');
    }
    set StandingOrderID(value: string) {
        this.Set('StandingOrderID', value);
    }

    /**
    * * Field Name: LineNumber
    * * Display Name: Line Number
    * * SQL Data Type: int
    * * Description: Line position within the standing order.
    */
    get LineNumber(): number {
        return this.Get('LineNumber');
    }
    set LineNumber(value: number) {
        this.Set('LineNumber', value);
    }

    /**
    * * Field Name: TrackedProductID
    * * Display Name: Tracked Product ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    * * Description: Baseline product edition at signup; editions along its SuccessorProductID chain qualify.
    */
    get TrackedProductID(): string {
        return this.Get('TrackedProductID');
    }
    set TrackedProductID(value: string) {
        this.Set('TrackedProductID', value);
    }

    /**
    * * Field Name: IncludeCurrentEdition
    * * Display Name: Include Current Edition
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when TrackedProductID itself should also ship on the first eligible run.
    */
    get IncludeCurrentEdition(): boolean {
        return this.Get('IncludeCurrentEdition');
    }
    set IncludeCurrentEdition(value: boolean) {
        this.Set('IncludeCurrentEdition', value);
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Quantity to ship per qualifying edition.
    */
    get Quantity(): number {
        return this.Get('Quantity');
    }
    set Quantity(value: number) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: MinQuantity
    * * Display Name: Min Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Optional lower bound for Quantity edits.
    */
    get MinQuantity(): number | null {
        return this.Get('MinQuantity');
    }
    set MinQuantity(value: number | null) {
        this.Set('MinQuantity', value);
    }

    /**
    * * Field Name: MaxQuantity
    * * Display Name: Max Quantity
    * * SQL Data Type: decimal(18, 4)
    * * Description: Optional upper bound for Quantity edits.
    */
    get MaxQuantity(): number | null {
        return this.Get('MaxQuantity');
    }
    set MaxQuantity(value: number | null) {
        this.Set('MaxQuantity', value);
    }

    /**
    * * Field Name: MaxUnitPrice
    * * Display Name: Max Unit Price
    * * SQL Data Type: decimal(19, 4)
    * * Description: Optional unit price cap; engine price above this holds the line with PriceCapExceeded.
    */
    get MaxUnitPrice(): number | null {
        return this.Get('MaxUnitPrice');
    }
    set MaxUnitPrice(value: number | null) {
        this.Set('MaxUnitPrice', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Ended
    *   * Paused
    * * Description: Optional line-level status override; NULL inherits from header (header always gates).
    */
    get Status(): 'Active' | 'Ended' | 'Paused' | null {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Ended' | 'Paused' | null) {
        this.Set('Status', value);
    }

    /**
    * * Field Name: PauseReason
    * * Display Name: Pause Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Required reason when line Status is Paused.
    */
    get PauseReason(): string | null {
        return this.Get('PauseReason');
    }
    set PauseReason(value: string | null) {
        this.Set('PauseReason', value);
    }

    /**
    * * Field Name: PauseSource
    * * Display Name: Pause Source
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * CRMSignal
    *   * Customer
    *   * Manual
    *   * PaymentFailure
    * * Description: Origin of a line-level pause.
    */
    get PauseSource(): 'CRMSignal' | 'Customer' | 'Manual' | 'PaymentFailure' | null {
        return this.Get('PauseSource');
    }
    set PauseSource(value: 'CRMSignal' | 'Customer' | 'Manual' | 'PaymentFailure' | null) {
        this.Set('PauseSource', value);
    }

    /**
    * * Field Name: PausedAt
    * * Display Name: Paused At
    * * SQL Data Type: datetimeoffset
    * * Description: Timestamp when this line was paused.
    */
    get PausedAt(): Date | null {
        return this.Get('PausedAt');
    }
    set PausedAt(value: Date | null) {
        this.Set('PausedAt', value);
    }

    /**
    * * Field Name: PausedByUserID
    * * Display Name: Paused By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: User who paused this line.
    */
    get PausedByUserID(): string | null {
        return this.Get('PausedByUserID');
    }
    set PausedByUserID(value: string | null) {
        this.Set('PausedByUserID', value);
    }

    /**
    * * Field Name: StartDate
    * * Display Name: Start Date
    * * SQL Data Type: date
    * * Description: Optional line-level start date narrowing the header StartDate.
    */
    get StartDate(): Date | null {
        return this.Get('StartDate');
    }
    set StartDate(value: Date | null) {
        this.Set('StartDate', value);
    }

    /**
    * * Field Name: EndDate
    * * Display Name: End Date
    * * SQL Data Type: date
    * * Description: Optional line-level end date narrowing the header EndDate.
    */
    get EndDate(): Date | null {
        return this.Get('EndDate');
    }
    set EndDate(value: Date | null) {
        this.Set('EndDate', value);
    }

    /**
    * * Field Name: MaxEditions
    * * Display Name: Max Editions
    * * SQL Data Type: int
    * * Description: Optional line-level edition cap overriding StandingOrder.MaxEditions.
    */
    get MaxEditions(): number | null {
        return this.Get('MaxEditions');
    }
    set MaxEditions(value: number | null) {
        this.Set('MaxEditions', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Internal line notes.
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: GiftMessage
    * * Display Name: Gift Message
    * * SQL Data Type: nvarchar(1000)
    * * Description: Optional per-line gift message override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftMessage.
    */
    get GiftMessage(): string | null {
        return this.Get('GiftMessage');
    }
    set GiftMessage(value: string | null) {
        this.Set('GiftMessage', value);
    }

    /**
    * * Field Name: GiftCardSignature
    * * Display Name: Gift Card Signature
    * * SQL Data Type: nvarchar(250)
    * * Description: Optional per-line gift card signature override propagated to generated OrderLine records on follow-up edition shipments. When NULL or blank, inherits StandingOrder.GiftCardSignature.
    */
    get GiftCardSignature(): string | null {
        return this.Get('GiftCardSignature');
    }
    set GiftCardSignature(value: string | null) {
        this.Set('GiftCardSignature', value);
    }

    /**
    * * Field Name: StandingOrder
    * * Display Name: Standing Order
    * * SQL Data Type: nvarchar(40)
    */
    get StandingOrder(): string | null {
        return this.Get('StandingOrder');
    }

    /**
    * * Field Name: TrackedProduct
    * * Display Name: Tracked Product
    * * SQL Data Type: nvarchar(200)
    */
    get TrackedProduct(): string | null {
        return this.Get('TrackedProduct');
    }

    /**
    * * Field Name: PausedByUser
    * * Display Name: Paused By User
    * * SQL Data Type: nvarchar(100)
    */
    get PausedByUser(): string | null {
        return this.Get('PausedByUser');
    }
}


/**
 * MJ_BizApps_Orders: Standing Orders - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: StandingOrder
 * * Base View: vwStandingOrders
 * * @description Standing commitment to ship future editions of tracked physical product series automatically under one of three mutually exclusive payment modes (Free, Saved Card/ACH, or Invoice Terms).
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Standing Orders')
export class mjBizAppsOrdersStandingOrderEntity extends BaseEntity<mjBizAppsOrdersStandingOrderEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Standing Orders record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Standing Orders record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersStandingOrderEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Standing Orders entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * MaxEditions: Maximum editions must be greater than zero when specified
    * * Table-Level: A standing order must have either a Bill-To Person or a Bill-To Organization specified.
    * * Table-Level: End date must be on or after the start date when an end date is provided
    * * Table-Level: When a standing order's status is Paused, both the pause reason and the paused date/time must be provided
    * * Table-Level: Free orders must include a free order reason and cannot have a customer payment method or payment terms specified; paid orders must specify either a customer payment method or payment terms type, but not both
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateMaxEditionsGreaterThanZero(result);
        this.ValidateBillToPersonOrOrganization(result);
        this.ValidateEndDateOnOrAfterStartDate(result);
        this.ValidatePauseReasonAndPausedAtWhenPaused(result);
        this.ValidatePaymentAndFreeOrderDetails(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Maximum editions must be greater than zero when specified
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMaxEditionsGreaterThanZero(result: ValidationResult) {
    	if (this.MaxEditions != null && this.MaxEditions <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MaxEditions",
    			"Maximum editions must be greater than zero.",
    			this.MaxEditions,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A standing order must have either a Bill-To Person or a Bill-To Organization specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateBillToPersonOrOrganization(result: ValidationResult) {
    	if (this.BillToPersonID == null && this.BillToOrganizationID == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"BillToPersonID",
    			"Either Bill-To Person or Bill-To Organization must be specified.",
    			this.BillToPersonID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * End date must be on or after the start date when an end date is provided
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEndDateOnOrAfterStartDate(result: ValidationResult) {
    	if (this.EndDate != null && this.StartDate != null && this.EndDate < this.StartDate) {
    		result.Errors.push(new ValidationErrorInfo(
    			"EndDate",
    			"End date must be on or after the start date.",
    			this.EndDate,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * When a standing order's status is Paused, both the pause reason and the paused date/time must be provided
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePauseReasonAndPausedAtWhenPaused(result: ValidationResult) {
    	if (this.Status === 'Paused') {
    		if (this.PauseReason == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"PauseReason",
    				"Pause reason is required when the status is Paused.",
    				this.PauseReason,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.PausedAt == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"PausedAt",
    				"Paused date and time is required when the status is Paused.",
    				this.PausedAt,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * Free orders must include a free order reason and cannot have a customer payment method or payment terms specified; paid orders must specify either a customer payment method or payment terms type, but not both
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidatePaymentAndFreeOrderDetails(result: ValidationResult) {
    	if (this.IsFreeOrder) {
    		if (this.FreeOrderReason == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"FreeOrderReason",
    				"A free order reason must be provided when the order is marked as free.",
    				this.FreeOrderReason,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.CustomerPaymentMethodID != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"CustomerPaymentMethodID",
    				"Customer payment method cannot be set when the order is marked as free.",
    				this.CustomerPaymentMethodID,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.PaymentTermsTypeID != null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"PaymentTermsTypeID",
    				"Payment terms type cannot be set when the order is marked as free.",
    				this.PaymentTermsTypeID,
    				ValidationErrorType.Failure
    			));
    		}
    	} else {
    		const hasPaymentMethod = this.CustomerPaymentMethodID != null;
    		const hasPaymentTerms = this.PaymentTermsTypeID != null;
    		if (hasPaymentMethod === hasPaymentTerms) {
    			result.Errors.push(new ValidationErrorInfo(
    				"CustomerPaymentMethodID",
    				"Paid orders must specify either a customer payment method or payment terms type, but not both.",
    				this.CustomerPaymentMethodID,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    * * Description: Unique identifier for the standing order.
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: StandingOrderNumber
    * * Display Name: Standing Order Number
    * * SQL Data Type: nvarchar(40)
    * * Description: Human-readable standing order number (e.g., SO-000123).
    */
    get StandingOrderNumber(): string {
        return this.Get('StandingOrderNumber');
    }
    set StandingOrderNumber(value: string) {
        this.Set('StandingOrderNumber', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: Selling company for generated orders.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: BillToPersonID
    * * Display Name: Bill To Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: Individual billed for generated orders.
    */
    get BillToPersonID(): string | null {
        return this.Get('BillToPersonID');
    }
    set BillToPersonID(value: string | null) {
        this.Set('BillToPersonID', value);
    }

    /**
    * * Field Name: BillToOrganizationID
    * * Display Name: Bill To Organization ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: Organization billed for generated orders.
    */
    get BillToOrganizationID(): string | null {
        return this.Get('BillToOrganizationID');
    }
    set BillToOrganizationID(value: string | null) {
        this.Set('BillToOrganizationID', value);
    }

    /**
    * * Field Name: ShipToPersonID
    * * Display Name: Ship To Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: Recipient Person when different from Bill-To.
    */
    get ShipToPersonID(): string | null {
        return this.Get('ShipToPersonID');
    }
    set ShipToPersonID(value: string | null) {
        this.Set('ShipToPersonID', value);
    }

    /**
    * * Field Name: ShipToOrganizationID
    * * Display Name: Ship To Organization ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: Recipient Organization when different from Bill-To.
    */
    get ShipToOrganizationID(): string | null {
        return this.Get('ShipToOrganizationID');
    }
    set ShipToOrganizationID(value: string | null) {
        this.Set('ShipToOrganizationID', value);
    }

    /**
    * * Field Name: ShipToAddressID
    * * Display Name: Ship To Address ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    * * Description: Optional pinned shipping address; NULL resolves the recipient current default address at run time.
    */
    get ShipToAddressID(): string | null {
        return this.Get('ShipToAddressID');
    }
    set ShipToAddressID(value: string | null) {
        this.Set('ShipToAddressID', value);
    }

    /**
    * * Field Name: BillToAddressID
    * * Display Name: Bill To Address ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Addresses (vwAddresses.ID)
    * * Description: Optional pinned billing address; NULL resolves the bill-to current default address at run time.
    */
    get BillToAddressID(): string | null {
        return this.Get('BillToAddressID');
    }
    set BillToAddressID(value: string | null) {
        this.Set('BillToAddressID', value);
    }

    /**
    * * Field Name: IsFreeOrder
    * * Display Name: Is Free Order
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Payment Mode 1: generates complimentary free orders (100% giveaway discount, $0 AR).
    */
    get IsFreeOrder(): boolean {
        return this.Get('IsFreeOrder');
    }
    set IsFreeOrder(value: boolean) {
        this.Set('IsFreeOrder', value);
    }

    /**
    * * Field Name: FreeOrderReason
    * * Display Name: Free Order Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Required reason copied to generated free orders when IsFreeOrder = 1.
    */
    get FreeOrderReason(): string | null {
        return this.Get('FreeOrderReason');
    }
    set FreeOrderReason(value: string | null) {
        this.Set('FreeOrderReason', value);
    }

    /**
    * * Field Name: CustomerPaymentMethodID
    * * Display Name: Customer Payment Method ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Customer Payment Methods (vwCustomerPaymentMethods.ID)
    * * Description: Payment Mode 2: saved tokenized card or ACH method charged off-session before confirm.
    */
    get CustomerPaymentMethodID(): string | null {
        return this.Get('CustomerPaymentMethodID');
    }
    set CustomerPaymentMethodID(value: string | null) {
        this.Set('CustomerPaymentMethodID', value);
    }

    /**
    * * Field Name: PaymentTermsTypeID
    * * Display Name: Payment Terms Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Terms Types (vwPaymentTermsTypes.ID)
    * * Description: Payment Mode 3: invoice terms (e.g., Net 30) booking AR and issuing an invoice at confirm.
    */
    get PaymentTermsTypeID(): string | null {
        return this.Get('PaymentTermsTypeID');
    }
    set PaymentTermsTypeID(value: string | null) {
        this.Set('PaymentTermsTypeID', value);
    }

    /**
    * * Field Name: MaxEditions
    * * Display Name: Max Editions
    * * SQL Data Type: int
    * * Description: Optional default cap on ordered editions per line; overridden by StandingOrderLine.MaxEditions.
    */
    get MaxEditions(): number | null {
        return this.Get('MaxEditions');
    }
    set MaxEditions(value: number | null) {
        this.Set('MaxEditions', value);
    }

    /**
    * * Field Name: StartDate
    * * Display Name: Start Date
    * * SQL Data Type: date
    * * Description: Inclusive date when this standing order becomes eligible to run.
    */
    get StartDate(): Date {
        return this.Get('StartDate');
    }
    set StartDate(value: Date) {
        this.Set('StartDate', value);
    }

    /**
    * * Field Name: EndDate
    * * Display Name: End Date
    * * SQL Data Type: date
    * * Description: Optional inclusive end date after which the standing order auto-ends.
    */
    get EndDate(): Date | null {
        return this.Get('EndDate');
    }
    set EndDate(value: Date | null) {
        this.Set('EndDate', value);
    }

    /**
    * * Field Name: Status
    * * Display Name: Status
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Active
    * * Value List Type: List
    * * Possible Values 
    *   * Active
    *   * Ended
    *   * Paused
    * * Description: Header lifecycle state gating all lines: Active, Paused, or Ended.
    */
    get Status(): 'Active' | 'Ended' | 'Paused' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Ended' | 'Paused') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: PauseReason
    * * Display Name: Pause Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Required explanation when Status is Paused.
    */
    get PauseReason(): string | null {
        return this.Get('PauseReason');
    }
    set PauseReason(value: string | null) {
        this.Set('PauseReason', value);
    }

    /**
    * * Field Name: PauseSource
    * * Display Name: Pause Source
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * CRMSignal
    *   * Customer
    *   * Manual
    *   * PaymentFailure
    * * Description: Origin of pause: Manual, CRMSignal, PaymentFailure, or Customer.
    */
    get PauseSource(): 'CRMSignal' | 'Customer' | 'Manual' | 'PaymentFailure' | null {
        return this.Get('PauseSource');
    }
    set PauseSource(value: 'CRMSignal' | 'Customer' | 'Manual' | 'PaymentFailure' | null) {
        this.Set('PauseSource', value);
    }

    /**
    * * Field Name: PausedAt
    * * Display Name: Paused At
    * * SQL Data Type: datetimeoffset
    * * Description: Timestamp when the standing order was paused.
    */
    get PausedAt(): Date | null {
        return this.Get('PausedAt');
    }
    set PausedAt(value: Date | null) {
        this.Set('PausedAt', value);
    }

    /**
    * * Field Name: PausedByUserID
    * * Display Name: Paused By User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: User who paused the standing order.
    */
    get PausedByUserID(): string | null {
        return this.Get('PausedByUserID');
    }
    set PausedByUserID(value: string | null) {
        this.Set('PausedByUserID', value);
    }

    /**
    * * Field Name: EndedAt
    * * Display Name: Ended At
    * * SQL Data Type: datetimeoffset
    * * Description: Timestamp when the standing order ended.
    */
    get EndedAt(): Date | null {
        return this.Get('EndedAt');
    }
    set EndedAt(value: Date | null) {
        this.Set('EndedAt', value);
    }

    /**
    * * Field Name: EndReason
    * * Display Name: End Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Reason the standing order ended.
    */
    get EndReason(): string | null {
        return this.Get('EndReason');
    }
    set EndReason(value: string | null) {
        this.Set('EndReason', value);
    }

    /**
    * * Field Name: OwnerUserID
    * * Display Name: Owner User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: Account director or owner assigned review Tasks; falls back to StandingOrderReviewRole.
    */
    get OwnerUserID(): string | null {
        return this.Get('OwnerUserID');
    }
    set OwnerUserID(value: string | null) {
        this.Set('OwnerUserID', value);
    }

    /**
    * * Field Name: SalesRepUserID
    * * Display Name: Sales Rep User ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Users (vwUsers.ID)
    * * Description: Sales rep copied to generated OrderHeader.SalesRepUserID.
    */
    get SalesRepUserID(): string | null {
        return this.Get('SalesRepUserID');
    }
    set SalesRepUserID(value: string | null) {
        this.Set('SalesRepUserID', value);
    }

    /**
    * * Field Name: LastRunAt
    * * Display Name: Last Run At
    * * SQL Data Type: datetimeoffset
    * * Description: Watermark timestamp of the last non-preview run.
    */
    get LastRunAt(): Date | null {
        return this.Get('LastRunAt');
    }
    set LastRunAt(value: Date | null) {
        this.Set('LastRunAt', value);
    }

    /**
    * * Field Name: Notes
    * * Display Name: Notes
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Internal notes.
    */
    get Notes(): string | null {
        return this.Get('Notes');
    }
    set Notes(value: string | null) {
        this.Set('Notes', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: GiftMessage
    * * Display Name: Gift Message
    * * SQL Data Type: nvarchar(1000)
    * * Description: Optional standing-order-level default gift message propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.
    */
    get GiftMessage(): string | null {
        return this.Get('GiftMessage');
    }
    set GiftMessage(value: string | null) {
        this.Set('GiftMessage', value);
    }

    /**
    * * Field Name: GiftCardSignature
    * * Display Name: Gift Card Signature
    * * SQL Data Type: nvarchar(250)
    * * Description: Optional standing-order-level default gift card signature propagated to generated OrderHeader records on follow-up edition shipments unless overridden on a StandingOrderLine.
    */
    get GiftCardSignature(): string | null {
        return this.Get('GiftCardSignature');
    }
    set GiftCardSignature(value: string | null) {
        this.Set('GiftCardSignature', value);
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: BillToPerson
    * * Display Name: Bill To Person
    * * SQL Data Type: nvarchar(250)
    */
    get BillToPerson(): string | null {
        return this.Get('BillToPerson');
    }

    /**
    * * Field Name: BillToOrganization
    * * Display Name: Bill To Organization
    * * SQL Data Type: nvarchar(255)
    */
    get BillToOrganization(): string | null {
        return this.Get('BillToOrganization');
    }

    /**
    * * Field Name: ShipToPerson
    * * Display Name: Ship To Person
    * * SQL Data Type: nvarchar(250)
    */
    get ShipToPerson(): string | null {
        return this.Get('ShipToPerson');
    }

    /**
    * * Field Name: ShipToOrganization
    * * Display Name: Ship To Organization
    * * SQL Data Type: nvarchar(255)
    */
    get ShipToOrganization(): string | null {
        return this.Get('ShipToOrganization');
    }

    /**
    * * Field Name: ShipToAddress
    * * Display Name: Ship To Address
    * * SQL Data Type: nvarchar(400)
    */
    get ShipToAddress(): string | null {
        return this.Get('ShipToAddress');
    }

    /**
    * * Field Name: BillToAddress
    * * Display Name: Bill To Address
    * * SQL Data Type: nvarchar(400)
    */
    get BillToAddress(): string | null {
        return this.Get('BillToAddress');
    }

    /**
    * * Field Name: CustomerPaymentMethod
    * * Display Name: Customer Payment Method
    * * SQL Data Type: nvarchar(100)
    */
    get CustomerPaymentMethod(): string | null {
        return this.Get('CustomerPaymentMethod');
    }

    /**
    * * Field Name: PaymentTermsType
    * * Display Name: Payment Terms Type
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentTermsType(): string | null {
        return this.Get('PaymentTermsType');
    }

    /**
    * * Field Name: PausedByUser
    * * Display Name: Paused By User
    * * SQL Data Type: nvarchar(100)
    */
    get PausedByUser(): string | null {
        return this.Get('PausedByUser');
    }

    /**
    * * Field Name: OwnerUser
    * * Display Name: Owner User
    * * SQL Data Type: nvarchar(100)
    */
    get OwnerUser(): string | null {
        return this.Get('OwnerUser');
    }

    /**
    * * Field Name: SalesRepUser
    * * Display Name: Sales Rep User
    * * SQL Data Type: nvarchar(100)
    */
    get SalesRepUser(): string | null {
        return this.Get('SalesRepUser');
    }
}


/**
 * MJ_BizApps_Orders: Stored Value Accounts - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: StoredValueAccount
 * * Base View: vwStoredValueAccounts
 * * @description Gift-card / stored-value instrument (BO-D44). Selling one books a LIABILITY (not revenue); redemption is a Payment with Method=GiftCard relieving the liability.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Stored Value Accounts')
export class mjBizAppsOrdersStoredValueAccountEntity extends BaseEntity<mjBizAppsOrdersStoredValueAccountEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Stored Value Accounts record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Stored Value Accounts record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersStoredValueAccountEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Stored Value Accounts entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * InitialAmount: Initial amount must be greater than zero to ensure valid financial record initialization.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateInitialAmountGreaterThanZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Initial amount must be greater than zero to ensure valid financial record initialization.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateInitialAmountGreaterThanZero(result: ValidationResult) {
    	if (this.InitialAmount != null && this.InitialAmount <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"InitialAmount",
    			"Initial amount must be greater than zero.",
    			this.InitialAmount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Gift Card Number
    * * SQL Data Type: nvarchar(60)
    * * Description: The gift-card number / instrument code. Unique.
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: IssuingCompanyID
    * * Display Name: Issuing Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    */
    get IssuingCompanyID(): string {
        return this.Get('IssuingCompanyID');
    }
    set IssuingCompanyID(value: string) {
        this.Set('IssuingCompanyID', value);
    }

    /**
    * * Field Name: InitialAmount
    * * Display Name: Initial Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: Face value at issuance.
    */
    get InitialAmount(): number {
        return this.Get('InitialAmount');
    }
    set InitialAmount(value: number) {
        this.Set('InitialAmount', value);
    }

    /**
    * * Field Name: CurrentBalance
    * * Display Name: Current Balance
    * * SQL Data Type: decimal(18, 2)
    * * Description: Current remaining balance (ledger-maintained via StoredValueTransaction).
    */
    get CurrentBalance(): number {
        return this.Get('CurrentBalance');
    }
    set CurrentBalance(value: number) {
        this.Set('CurrentBalance', value);
    }

    /**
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
    * * Description: Active | Depleted | Expired | Suspended | Voided.
    */
    get Status(): 'Active' | 'Depleted' | 'Expired' | 'Suspended' | 'Voided' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Depleted' | 'Expired' | 'Suspended' | 'Voided') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: IssuedFromOrderLineID
    * * Display Name: Issued From Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get IssuedFromOrderLineID(): string | null {
        return this.Get('IssuedFromOrderLineID');
    }
    set IssuedFromOrderLineID(value: string | null) {
        this.Set('IssuedFromOrderLineID', value);
    }

    /**
    * * Field Name: BeneficiaryPersonID
    * * Display Name: Beneficiary Person ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: FK to __mj_BizAppsCommon.Person — the card recipient.
    */
    get BeneficiaryPersonID(): string | null {
        return this.Get('BeneficiaryPersonID');
    }
    set BeneficiaryPersonID(value: string | null) {
        this.Set('BeneficiaryPersonID', value);
    }

    /**
    * * Field Name: BeneficiaryOrganizationID
    * * Display Name: Beneficiary Organization ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: FK to __mj_BizAppsCommon.Organization — the benefiting organization.
    */
    get BeneficiaryOrganizationID(): string | null {
        return this.Get('BeneficiaryOrganizationID');
    }
    set BeneficiaryOrganizationID(value: string | null) {
        this.Set('BeneficiaryOrganizationID', value);
    }

    /**
    * * Field Name: ExpiresAt
    * * Display Name: Expires At
    * * SQL Data Type: date
    * * Description: Expiration date where legally permitted. NULL = never.
    */
    get ExpiresAt(): Date | null {
        return this.Get('ExpiresAt');
    }
    set ExpiresAt(value: Date | null) {
        this.Set('ExpiresAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: IssuingCompany
    * * Display Name: Issuing Company
    * * SQL Data Type: nvarchar(50)
    */
    get IssuingCompany(): string | null {
        return this.Get('IssuingCompany');
    }

    /**
    * * Field Name: BeneficiaryPerson
    * * Display Name: Beneficiary Person
    * * SQL Data Type: nvarchar(250)
    */
    get BeneficiaryPerson(): string | null {
        return this.Get('BeneficiaryPerson');
    }

    /**
    * * Field Name: BeneficiaryOrganization
    * * Display Name: Beneficiary Organization
    * * SQL Data Type: nvarchar(255)
    */
    get BeneficiaryOrganization(): string | null {
        return this.Get('BeneficiaryOrganization');
    }
}


/**
 * MJ_BizApps_Orders: Stored Value Transactions - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: StoredValueTransaction
 * * Base View: vwStoredValueTransactions
 * * @description Stored-value balance ledger (BO-D44): every issue/redeem/refund/adjust/expire with the running balance.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Stored Value Transactions')
export class mjBizAppsOrdersStoredValueTransactionEntity extends BaseEntity<mjBizAppsOrdersStoredValueTransactionEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Stored Value Transactions record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Stored Value Transactions record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersStoredValueTransactionEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Stored Value Transactions entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Amount: Transaction amount cannot be zero.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAmountNotZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Transaction amount cannot be zero.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAmountNotZero(result: ValidationResult) {
    	if (this.Amount === 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Amount",
    			"Transaction amount cannot be zero.",
    			this.Amount,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: StoredValueAccountID
    * * Display Name: Stored Value Account ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Stored Value Accounts (vwStoredValueAccounts.ID)
    */
    get StoredValueAccountID(): string {
        return this.Get('StoredValueAccountID');
    }
    set StoredValueAccountID(value: string) {
        this.Set('StoredValueAccountID', value);
    }

    /**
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
    * * Description: Issue | Redeem | Refund | Adjust | Expire.
    */
    get TransactionType(): 'Adjust' | 'Expire' | 'Issue' | 'Redeem' | 'Refund' {
        return this.Get('TransactionType');
    }
    set TransactionType(value: 'Adjust' | 'Expire' | 'Issue' | 'Redeem' | 'Refund') {
        this.Set('TransactionType', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    * * Description: Signed amount (+issue/refund, -redeem/expire).
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: BalanceAfter
    * * Display Name: Balance After
    * * SQL Data Type: decimal(18, 2)
    * * Description: Account balance after applying this transaction.
    */
    get BalanceAfter(): number {
        return this.Get('BalanceAfter');
    }
    set BalanceAfter(value: number) {
        this.Set('BalanceAfter', value);
    }

    /**
    * * Field Name: RelatedPaymentID
    * * Display Name: Related Payment ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
    */
    get RelatedPaymentID(): string | null {
        return this.Get('RelatedPaymentID');
    }
    set RelatedPaymentID(value: string | null) {
        this.Set('RelatedPaymentID', value);
    }

    /**
    * * Field Name: RelatedOrderHeaderID
    * * Display Name: Related Order Header ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get RelatedOrderHeaderID(): string | null {
        return this.Get('RelatedOrderHeaderID');
    }
    set RelatedOrderHeaderID(value: string | null) {
        this.Set('RelatedOrderHeaderID', value);
    }

    /**
    * * Field Name: OccurredAt
    * * Display Name: Occurred At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp of the transaction.
    */
    get OccurredAt(): Date {
        return this.Get('OccurredAt');
    }
    set OccurredAt(value: Date) {
        this.Set('OccurredAt', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: StoredValueAccount
    * * Display Name: Stored Value Account
    * * SQL Data Type: nvarchar(60)
    */
    get StoredValueAccount(): string | null {
        return this.Get('StoredValueAccount');
    }

    /**
    * * Field Name: RelatedPayment
    * * Display Name: Related Payment
    * * SQL Data Type: nvarchar(40)
    */
    get RelatedPayment(): string | null {
        return this.Get('RelatedPayment');
    }

    /**
    * * Field Name: RelatedOrderHeader
    * * Display Name: Related Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get RelatedOrderHeader(): string | null {
        return this.Get('RelatedOrderHeader');
    }
}


/**
 * MJ_BizApps_Orders: Subscription Events - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: SubscriptionEvent
 * * Base View: vwSubscriptionEvents
 * * @description Immutable subscription lifecycle log (§4.4). One row per event; EventData carries the JSON payload.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Subscription Events')
export class mjBizAppsOrdersSubscriptionEventEntity extends BaseEntity<mjBizAppsOrdersSubscriptionEventEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Subscription Events record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Subscription Events record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSubscriptionEventEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: SubscriptionID
    * * Display Name: Subscription
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)
    */
    get SubscriptionID(): string {
        return this.Get('SubscriptionID');
    }
    set SubscriptionID(value: string) {
        this.Set('SubscriptionID', value);
    }

    /**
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
    * * Description: The lifecycle event kind (Created ... RenewalOrderSpawned).
    */
    get EventType(): 'Activated' | 'AmountChanged' | 'Canceled' | 'CancellationRequested' | 'Created' | 'Extended' | 'Migrated' | 'Paused' | 'PaymentFailed' | 'PaymentSucceeded' | 'RenewalOrderSpawned' | 'Rescheduled' | 'Resumed' | 'Shortened' | 'TrialEnded' | 'TrialStarted' {
        return this.Get('EventType');
    }
    set EventType(value: 'Activated' | 'AmountChanged' | 'Canceled' | 'CancellationRequested' | 'Created' | 'Extended' | 'Migrated' | 'Paused' | 'PaymentFailed' | 'PaymentSucceeded' | 'RenewalOrderSpawned' | 'Rescheduled' | 'Resumed' | 'Shortened' | 'TrialEnded' | 'TrialStarted') {
        this.Set('EventType', value);
    }

    /**
    * * Field Name: OccurredAt
    * * Display Name: Occurred At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp the event occurred.
    */
    get OccurredAt(): Date {
        return this.Get('OccurredAt');
    }
    set OccurredAt(value: Date) {
        this.Set('OccurredAt', value);
    }

    /**
    * * Field Name: EventData
    * * Display Name: Event Data
    * * SQL Data Type: nvarchar(MAX)
    * * Description: JSON event payload (provider webhook body or internal context).
    */
    get EventData(): string | null {
        return this.Get('EventData');
    }
    set EventData(value: string | null) {
        this.Set('EventData', value);
    }

    /**
    * * Field Name: ProviderEventID
    * * Display Name: Provider Event ID
    * * SQL Data Type: nvarchar(100)
    * * Description: Provider webhook event id — the idempotency key (unique when present).
    */
    get ProviderEventID(): string | null {
        return this.Get('ProviderEventID');
    }
    set ProviderEventID(value: string | null) {
        this.Set('ProviderEventID', value);
    }

    /**
    * * Field Name: RelatedPaymentID
    * * Display Name: Related Payment
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Headers (vwPaymentHeaders.ID)
    */
    get RelatedPaymentID(): string | null {
        return this.Get('RelatedPaymentID');
    }
    set RelatedPaymentID(value: string | null) {
        this.Set('RelatedPaymentID', value);
    }

    /**
    * * Field Name: RelatedOrderHeaderID
    * * Display Name: Related Order Header
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Headers (vwOrderHeaders.ID)
    */
    get RelatedOrderHeaderID(): string | null {
        return this.Get('RelatedOrderHeaderID');
    }
    set RelatedOrderHeaderID(value: string | null) {
        this.Set('RelatedOrderHeaderID', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Subscription
    * * Display Name: Subscription
    * * SQL Data Type: nvarchar(40)
    */
    get Subscription(): string | null {
        return this.Get('Subscription');
    }

    /**
    * * Field Name: RelatedPayment
    * * Display Name: Related Payment
    * * SQL Data Type: nvarchar(40)
    */
    get RelatedPayment(): string | null {
        return this.Get('RelatedPayment');
    }

    /**
    * * Field Name: RelatedOrderHeader
    * * Display Name: Related Order Header
    * * SQL Data Type: nvarchar(40)
    */
    get RelatedOrderHeader(): string | null {
        return this.Get('RelatedOrderHeader');
    }
}


/**
 * MJ_BizApps_Orders: Subscription Families - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: SubscriptionFamily
 * * Base View: vwSubscriptionFamilies
 * * @description The products that are bands of one subscription offering (for example a standard and a premium tier), within one selling company. At confirm, a line for one band is checked against the holder's subscriptions to the family's other bands, and overlapping coverage is refused or allowed according to the subscription types' ConcurrencyMode.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Subscription Families')
export class mjBizAppsOrdersSubscriptionFamilyEntity extends BaseEntity<mjBizAppsOrdersSubscriptionFamilyEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Subscription Families record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Subscription Families record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSubscriptionFamilyEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Subscription Families entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * Code: Code cannot be empty or consist solely of whitespace characters to ensure every entity has a valid identifier.
    * * Name: Name cannot be empty or consist only of whitespace characters.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateCodeNotEmpty(result);
        this.ValidateNameNotEmpty(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Code cannot be empty or consist solely of whitespace characters to ensure every entity has a valid identifier.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateCodeNotEmpty(result: ValidationResult) {
    	if (this.Code != null && this.Code.trim().length === 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Code",
    			"Code cannot be empty or contain only whitespace.",
    			this.Code,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Name cannot be empty or consist only of whitespace characters.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateNameNotEmpty(result: ValidationResult) {
    	if (this.Name != null && this.Name.trim().length === 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"Name",
    			"Name cannot be blank or contain only whitespace.",
    			this.Name,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: The selling company that owns the family. Only that company's products can belong to it.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    * * Description: Short code for the family, unique within its company.
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    * * Description: Display name of the offering the family's bands belong to.
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    * * Description: Optional notes on the offering and its bands.
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: False retires the family from new product assignments. Products already in it keep it, and the overlap check still applies to them.
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Company
    * * Display Name: Company
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }
}


/**
 * MJ_BizApps_Orders: Subscription Sequences - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: SubscriptionSequence
 * * Base View: vwSubscriptionSequences
 * * @description Global singleton counter (ID=1) minting gap-conscious SUB-{seq} subscription numbers. Consumed only by the entity server.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Subscription Sequences')
export class mjBizAppsOrdersSubscriptionSequenceEntity extends BaseEntity<mjBizAppsOrdersSubscriptionSequenceEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Subscription Sequences record from the database
    * @param ID: number - primary key value to load the MJ_BizApps_Orders: Subscription Sequences record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSubscriptionSequenceEntity
    * @method
    * @override
    */
    public async Load(ID: number, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Subscription Sequences entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * ID: The ID of the record must be exactly 1 to ensure that only a single configuration or system record exists in this table.
    * * NextSequenceNumber: The next sequence number must be a positive integer greater than zero to ensure sequence integrity.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateIdEqualsOne(result);
        this.ValidateNextSequenceNumberGreaterThanZero(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The ID of the record must be exactly 1 to ensure that only a single configuration or system record exists in this table.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateIdEqualsOne(result: ValidationResult) {
    	if (this.ID !== 1) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ID",
    			"The ID for this record must be exactly 1.",
    			this.ID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The next sequence number must be a positive integer greater than zero to ensure sequence integrity.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateNextSequenceNumberGreaterThanZero(result: ValidationResult) {
    	if (this.NextSequenceNumber != null && this.NextSequenceNumber <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"NextSequenceNumber",
    			"The next sequence number must be greater than zero.",
    			this.NextSequenceNumber,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: int
    * * Default Value: 1
    */
    get ID(): number {
        return this.Get('ID');
    }
    set ID(value: number) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: NextSequenceNumber
    * * Display Name: Next Sequence Number
    * * SQL Data Type: int
    * * Default Value: 1
    * * Description: The next subscription sequence number to assign.
    */
    get NextSequenceNumber(): number {
        return this.Get('NextSequenceNumber');
    }
    set NextSequenceNumber(value: number) {
        this.Set('NextSequenceNumber', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Subscription Terms - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: SubscriptionTerm
 * * Base View: vwSubscriptionTerms
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Subscription Terms')
export class mjBizAppsOrdersSubscriptionTermEntity extends BaseEntity<mjBizAppsOrdersSubscriptionTermEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Subscription Terms record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Subscription Terms record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSubscriptionTermEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Subscription Terms entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * TermNumber: Term number must be greater than zero to ensure valid sequence tracking for subscription terms.
    * * Table-Level: The subscription term's end date must be on or after its start date to ensure a valid active period.
    * * Table-Level: If an item is marked as prorated, a proration factor must be provided to ensure accurate financial calculations.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateTermNumberGreaterThanZero(result);
        this.ValidateEndDateAfterOrEqualStartDate(result);
        this.ValidateProrationFactorWhenProrated(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Term number must be greater than zero to ensure valid sequence tracking for subscription terms.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateTermNumberGreaterThanZero(result: ValidationResult) {
    	if (this.TermNumber !== null && this.TermNumber <= 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"TermNumber",
    			"Term number must be greater than 0.",
    			this.TermNumber,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The subscription term's end date must be on or after its start date to ensure a valid active period.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateEndDateAfterOrEqualStartDate(result: ValidationResult) {
    	if (this.StartDate && this.EndDate) {
    		const start = new Date(this.StartDate);
    		const end = new Date(this.EndDate);
    		if (end < start) {
    			result.Errors.push(new ValidationErrorInfo(
    				"EndDate",
    				"The End Date must be on or after the Start Date.",
    				this.EndDate,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * If an item is marked as prorated, a proration factor must be provided to ensure accurate financial calculations.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateProrationFactorWhenProrated(result: ValidationResult) {
    	if (this.IsProrated && this.ProrationFactor == null) {
    		result.Errors.push(new ValidationErrorInfo(
    			"ProrationFactor",
    			"A proration factor must be provided when the item is marked as prorated.",
    			this.ProrationFactor,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: SubscriptionID
    * * Display Name: Subscription
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)
    */
    get SubscriptionID(): string {
        return this.Get('SubscriptionID');
    }
    set SubscriptionID(value: string) {
        this.Set('SubscriptionID', value);
    }

    /**
    * * Field Name: TermNumber
    * * Display Name: Term Number
    * * SQL Data Type: int
    */
    get TermNumber(): number {
        return this.Get('TermNumber');
    }
    set TermNumber(value: number) {
        this.Set('TermNumber', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: StartDate
    * * Display Name: Start Date
    * * SQL Data Type: date
    */
    get StartDate(): Date {
        return this.Get('StartDate');
    }
    set StartDate(value: Date) {
        this.Set('StartDate', value);
    }

    /**
    * * Field Name: EndDate
    * * Display Name: End Date
    * * SQL Data Type: date
    */
    get EndDate(): Date {
        return this.Get('EndDate');
    }
    set EndDate(value: Date) {
        this.Set('EndDate', value);
    }

    /**
    * * Field Name: Amount
    * * Display Name: Amount
    * * SQL Data Type: decimal(18, 2)
    */
    get Amount(): number {
        return this.Get('Amount');
    }
    set Amount(value: number) {
        this.Set('Amount', value);
    }

    /**
    * * Field Name: IsProrated
    * * Display Name: Is Prorated
    * * SQL Data Type: bit
    * * Default Value: 0
    */
    get IsProrated(): boolean {
        return this.Get('IsProrated');
    }
    set IsProrated(value: boolean) {
        this.Set('IsProrated', value);
    }

    /**
    * * Field Name: ProrationFactor
    * * Display Name: Proration Factor
    * * SQL Data Type: decimal(9, 6)
    */
    get ProrationFactor(): number | null {
        return this.Get('ProrationFactor');
    }
    set ProrationFactor(value: number | null) {
        this.Set('ProrationFactor', value);
    }

    /**
    * * Field Name: RevenueRecognitionTypeID
    * * Display Name: Revenue Recognition Type ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Revenue Recognition Types (vwRevenueRecognitionTypes.ID)
    */
    get RevenueRecognitionTypeID(): string {
        return this.Get('RevenueRecognitionTypeID');
    }
    set RevenueRecognitionTypeID(value: string) {
        this.Set('RevenueRecognitionTypeID', value);
    }

    /**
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
    *   * Scheduled
    */
    get Status(): 'Active' | 'Canceled' | 'Completed' | 'Lapsed' | 'Scheduled' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Canceled' | 'Completed' | 'Lapsed' | 'Scheduled') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: CanceledAt
    * * Display Name: Canceled At
    * * SQL Data Type: datetimeoffset
    */
    get CanceledAt(): Date | null {
        return this.Get('CanceledAt');
    }
    set CanceledAt(value: Date | null) {
        this.Set('CanceledAt', value);
    }

    /**
    * * Field Name: CancellationEffectiveDate
    * * Display Name: Cancellation Effective Date
    * * SQL Data Type: date
    */
    get CancellationEffectiveDate(): Date | null {
        return this.Get('CancellationEffectiveDate');
    }
    set CancellationEffectiveDate(value: Date | null) {
        this.Set('CancellationEffectiveDate', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: Quantity
    * * Display Name: Quantity
    * * SQL Data Type: int
    * * Default Value: 1
    * * Description: How many seats this term covers: the quantity the order line bought, before any proration. A prorated first period scales the order line's Quantity to price the short period, so the line cannot be read for the seat count; entitlement grants and renewals read this instead. Whole seats only, at least 1.
    */
    get Quantity(): number {
        return this.Get('Quantity');
    }
    set Quantity(value: number) {
        this.Set('Quantity', value);
    }

    /**
    * * Field Name: Subscription
    * * Display Name: Subscription
    * * SQL Data Type: nvarchar(40)
    */
    get Subscription(): string | null {
        return this.Get('Subscription');
    }

    /**
    * * Field Name: RevenueRecognitionType
    * * Display Name: Revenue Recognition Type
    * * SQL Data Type: nvarchar(200)
    */
    get RevenueRecognitionType(): string | null {
        return this.Get('RevenueRecognitionType');
    }
}


/**
 * MJ_BizApps_Orders: Subscription Types - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: SubscriptionType
 * * Base View: vwSubscriptionTypes
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Subscription Types')
export class mjBizAppsOrdersSubscriptionTypeEntity extends BaseEntity<mjBizAppsOrdersSubscriptionTypeEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Subscription Types record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Subscription Types record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSubscriptionTypeEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Subscription Types entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * AnchorDay: The anchor day, if specified, must be a valid day of the month between 1 and 31.
    * * AnchorMonth: The anchor month, if specified, must be a valid month of the year between 1 (January) and 12 (December).
    * * GracePeriodDays: Grace period days must be a non-negative number (0 or greater).
    * * TrialDays: Trial days must be a non-negative number (0 or greater) to ensure a trial period cannot have a negative duration.
    * * Table-Level: If the start mode is set to 'CalendarAnchored', both the anchor month and anchor day must be specified to establish the calendar anchor point.
    * * Table-Level: An organization benefit model cannot be applied to an individual person subscriber scope.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateAnchorDayRange(result);
        this.ValidateAnchorMonthRange(result);
        this.ValidateGracePeriodDaysNotNegative(result);
        this.ValidateTrialDaysMin(result);
        this.ValidateAnchorDateForCalendarAnchoredStartMode(result);
        this.ValidateBenefitModelAndSubscriberScope(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * The anchor day, if specified, must be a valid day of the month between 1 and 31.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAnchorDayRange(result: ValidationResult) {
    	if (this.AnchorDay != null && (this.AnchorDay < 1 || this.AnchorDay > 31)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"AnchorDay",
    			"Anchor Day must be a valid day of the month between 1 and 31.",
    			this.AnchorDay,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * The anchor month, if specified, must be a valid month of the year between 1 (January) and 12 (December).
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateAnchorMonthRange(result: ValidationResult) {
    	if (this.AnchorMonth != null && (this.AnchorMonth < 1 || this.AnchorMonth > 12)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"AnchorMonth",
    			"Anchor Month must be a valid month of the year between 1 and 12.",
    			this.AnchorMonth,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Grace period days must be a non-negative number (0 or greater).
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    	public ValidateGracePeriodDaysNotNegative(result: ValidationResult) {
    		if (this.GracePeriodDays != null && this.GracePeriodDays < 0) {
    			result.Errors.push(new ValidationErrorInfo(
    				"GracePeriodDays",
    				"Grace period days must be 0 or greater.",
    				this.GracePeriodDays,
    				ValidationErrorType.Failure
    			));
    		}
    	}

    /**
    * Trial days must be a non-negative number (0 or greater) to ensure a trial period cannot have a negative duration.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateTrialDaysMin(result: ValidationResult) {
    	if (this.TrialDays != null && this.TrialDays < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"TrialDays",
    			"Trial days must be 0 or greater.",
    			this.TrialDays,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If the start mode is set to 'CalendarAnchored', both the anchor month and anchor day must be specified to establish the calendar anchor point.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    	public ValidateAnchorDateForCalendarAnchoredStartMode(result: ValidationResult) {
    		if (this.StartMode === "CalendarAnchored") {
    			if (this.AnchorMonth == null || this.AnchorDay == null) {
    				result.Errors.push(new ValidationErrorInfo(
    					"StartMode",
    					"When StartMode is 'CalendarAnchored', both AnchorMonth and AnchorDay must be specified.",
    					this.StartMode,
    					ValidationErrorType.Failure
    				));
    			}
    		}
    	}

    /**
    * An organization benefit model cannot be applied to an individual person subscriber scope.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateBenefitModelAndSubscriberScope(result: ValidationResult) {
    	if (this.BenefitModel === "Organization" && this.SubscriberScope === "Person") {
    		result.Errors.push(new ValidationErrorInfo(
    			"BenefitModel",
    			"An organization benefit model cannot be applied to a person subscriber scope.",
    			this.BenefitModel,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: Code
    * * Display Name: Code
    * * SQL Data Type: nvarchar(40)
    */
    get Code(): string {
        return this.Get('Code');
    }
    set Code(value: string) {
        this.Set('Code', value);
    }

    /**
    * * Field Name: Name
    * * Display Name: Name
    * * SQL Data Type: nvarchar(200)
    */
    get Name(): string {
        return this.Get('Name');
    }
    set Name(value: string) {
        this.Set('Name', value);
    }

    /**
    * * Field Name: Description
    * * Display Name: Description
    * * SQL Data Type: nvarchar(MAX)
    */
    get Description(): string | null {
        return this.Get('Description');
    }
    set Description(value: string | null) {
        this.Set('Description', value);
    }

    /**
    * * Field Name: DriverClass
    * * Display Name: Driver Class
    * * SQL Data Type: nvarchar(200)
    */
    get DriverClass(): string | null {
        return this.Get('DriverClass');
    }
    set DriverClass(value: string | null) {
        this.Set('DriverClass', value);
    }

    /**
    * * Field Name: SubscriberScope
    * * Display Name: Subscriber Scope
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Either
    * * Value List Type: List
    * * Possible Values 
    *   * Either
    *   * Organization
    *   * Person
    */
    get SubscriberScope(): 'Either' | 'Organization' | 'Person' {
        return this.Get('SubscriberScope');
    }
    set SubscriberScope(value: 'Either' | 'Organization' | 'Person') {
        this.Set('SubscriberScope', value);
    }

    /**
    * * Field Name: BenefitModel
    * * Display Name: Benefit Model
    * * SQL Data Type: nvarchar(30)
    * * Default Value: Holder
    * * Value List Type: List
    * * Possible Values 
    *   * Holder
    *   * Individual
    *   * Organization
    */
    get BenefitModel(): 'Holder' | 'Individual' | 'Organization' {
        return this.Get('BenefitModel');
    }
    set BenefitModel(value: 'Holder' | 'Individual' | 'Organization') {
        this.Set('BenefitModel', value);
    }

    /**
    * * Field Name: StartMode
    * * Display Name: Start Mode
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Immediate
    * * Value List Type: List
    * * Possible Values 
    *   * CalendarAnchored
    *   * Deferred
    *   * Immediate
    */
    get StartMode(): 'CalendarAnchored' | 'Deferred' | 'Immediate' {
        return this.Get('StartMode');
    }
    set StartMode(value: 'CalendarAnchored' | 'Deferred' | 'Immediate') {
        this.Set('StartMode', value);
    }

    /**
    * * Field Name: DeferredStartDays
    * * Display Name: Deferred Start Days
    * * SQL Data Type: int
    */
    get DeferredStartDays(): number | null {
        return this.Get('DeferredStartDays');
    }
    set DeferredStartDays(value: number | null) {
        this.Set('DeferredStartDays', value);
    }

    /**
    * * Field Name: AnchorMonth
    * * Display Name: Anchor Month
    * * SQL Data Type: tinyint
    */
    get AnchorMonth(): number | null {
        return this.Get('AnchorMonth');
    }
    set AnchorMonth(value: number | null) {
        this.Set('AnchorMonth', value);
    }

    /**
    * * Field Name: AnchorDay
    * * Display Name: Anchor Day
    * * SQL Data Type: tinyint
    */
    get AnchorDay(): number | null {
        return this.Get('AnchorDay');
    }
    set AnchorDay(value: number | null) {
        this.Set('AnchorDay', value);
    }

    /**
    * * Field Name: PartialPeriodMode
    * * Display Name: Partial Period Mode
    * * SQL Data Type: nvarchar(20)
    * * Value List Type: List
    * * Possible Values 
    *   * ChargeFull
    *   * ExtendToNextAnchor
    *   * Prorate
    */
    get PartialPeriodMode(): 'ChargeFull' | 'ExtendToNextAnchor' | 'Prorate' | null {
        return this.Get('PartialPeriodMode');
    }
    set PartialPeriodMode(value: 'ChargeFull' | 'ExtendToNextAnchor' | 'Prorate' | null) {
        this.Set('PartialPeriodMode', value);
    }

    /**
    * * Field Name: DefaultTermMonths
    * * Display Name: Default Term (Months)
    * * SQL Data Type: int
    */
    get DefaultTermMonths(): number | null {
        return this.Get('DefaultTermMonths');
    }
    set DefaultTermMonths(value: number | null) {
        this.Set('DefaultTermMonths', value);
    }

    /**
    * * Field Name: BillingCadence
    * * Display Name: Billing Cadence
    * * SQL Data Type: nvarchar(20)
    * * Default Value: Annual
    * * Value List Type: List
    * * Possible Values 
    *   * Annual
    *   * Custom
    *   * Monthly
    *   * Quarterly
    */
    get BillingCadence(): 'Annual' | 'Custom' | 'Monthly' | 'Quarterly' {
        return this.Get('BillingCadence');
    }
    set BillingCadence(value: 'Annual' | 'Custom' | 'Monthly' | 'Quarterly') {
        this.Set('BillingCadence', value);
    }

    /**
    * * Field Name: RecognitionCadence
    * * Display Name: Recognition Cadence
    * * SQL Data Type: nvarchar(20)
    * * Default Value: MatchBilling
    * * Value List Type: List
    * * Possible Values 
    *   * Annual
    *   * MatchBilling
    *   * Monthly
    *   * Quarterly
    */
    get RecognitionCadence(): 'Annual' | 'MatchBilling' | 'Monthly' | 'Quarterly' {
        return this.Get('RecognitionCadence');
    }
    set RecognitionCadence(value: 'Annual' | 'MatchBilling' | 'Monthly' | 'Quarterly') {
        this.Set('RecognitionCadence', value);
    }

    /**
    * * Field Name: CustomCycleDays
    * * Display Name: Custom Cycle Days
    * * SQL Data Type: int
    */
    get CustomCycleDays(): number | null {
        return this.Get('CustomCycleDays');
    }
    set CustomCycleDays(value: number | null) {
        this.Set('CustomCycleDays', value);
    }

    /**
    * * Field Name: TrialDays
    * * Display Name: Trial Days
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get TrialDays(): number {
        return this.Get('TrialDays');
    }
    set TrialDays(value: number) {
        this.Set('TrialDays', value);
    }

    /**
    * * Field Name: ConcurrencyMode
    * * Display Name: Concurrency Mode
    * * SQL Data Type: nvarchar(20)
    * * Default Value: ExtendExisting
    * * Value List Type: List
    * * Possible Values 
    *   * AllowMultiple
    *   * ExtendExisting
    *   * RejectDuplicate
    */
    get ConcurrencyMode(): 'AllowMultiple' | 'ExtendExisting' | 'RejectDuplicate' {
        return this.Get('ConcurrencyMode');
    }
    set ConcurrencyMode(value: 'AllowMultiple' | 'ExtendExisting' | 'RejectDuplicate') {
        this.Set('ConcurrencyMode', value);
    }

    /**
    * * Field Name: ReactivationMode
    * * Display Name: Reactivation Mode
    * * SQL Data Type: nvarchar(30)
    * * Default Value: AlwaysCreateNew
    * * Value List Type: List
    * * Possible Values 
    *   * AlwaysCreateNew
    *   * ReactivateExisting
    *   * ReactivateWithinWindow
    */
    get ReactivationMode(): 'AlwaysCreateNew' | 'ReactivateExisting' | 'ReactivateWithinWindow' {
        return this.Get('ReactivationMode');
    }
    set ReactivationMode(value: 'AlwaysCreateNew' | 'ReactivateExisting' | 'ReactivateWithinWindow') {
        this.Set('ReactivationMode', value);
    }

    /**
    * * Field Name: ReactivationWindowDays
    * * Display Name: Reactivation Window (Days)
    * * SQL Data Type: int
    */
    get ReactivationWindowDays(): number | null {
        return this.Get('ReactivationWindowDays');
    }
    set ReactivationWindowDays(value: number | null) {
        this.Set('ReactivationWindowDays', value);
    }

    /**
    * * Field Name: AutoRenewDefault
    * * Display Name: Auto Renew Default
    * * SQL Data Type: bit
    * * Default Value: 1
    */
    get AutoRenewDefault(): boolean {
        return this.Get('AutoRenewDefault');
    }
    set AutoRenewDefault(value: boolean) {
        this.Set('AutoRenewDefault', value);
    }

    /**
    * * Field Name: RenewalLeadDays
    * * Display Name: Renewal Lead Days
    * * SQL Data Type: int
    */
    get RenewalLeadDays(): number | null {
        return this.Get('RenewalLeadDays');
    }
    set RenewalLeadDays(value: number | null) {
        this.Set('RenewalLeadDays', value);
    }

    /**
    * * Field Name: CancellationMode
    * * Display Name: Cancellation Mode
    * * SQL Data Type: nvarchar(20)
    * * Default Value: EndOfTerm
    * * Value List Type: List
    * * Possible Values 
    *   * EndOfBillingPeriod
    *   * EndOfTerm
    *   * Immediate
    */
    get CancellationMode(): 'EndOfBillingPeriod' | 'EndOfTerm' | 'Immediate' {
        return this.Get('CancellationMode');
    }
    set CancellationMode(value: 'EndOfBillingPeriod' | 'EndOfTerm' | 'Immediate') {
        this.Set('CancellationMode', value);
    }

    /**
    * * Field Name: CancellationRefundMode
    * * Display Name: Cancellation Refund Mode
    * * SQL Data Type: nvarchar(30)
    * * Default Value: NoRefund
    * * Value List Type: List
    * * Possible Values 
    *   * FullRefundWithinWindow
    *   * NoRefund
    *   * ProrateUnused
    */
    get CancellationRefundMode(): 'FullRefundWithinWindow' | 'NoRefund' | 'ProrateUnused' {
        return this.Get('CancellationRefundMode');
    }
    set CancellationRefundMode(value: 'FullRefundWithinWindow' | 'NoRefund' | 'ProrateUnused') {
        this.Set('CancellationRefundMode', value);
    }

    /**
    * * Field Name: CancellationWindowDays
    * * Display Name: Cancellation Window (Days)
    * * SQL Data Type: int
    */
    get CancellationWindowDays(): number | null {
        return this.Get('CancellationWindowDays');
    }
    set CancellationWindowDays(value: number | null) {
        this.Set('CancellationWindowDays', value);
    }

    /**
    * * Field Name: GracePeriodDays
    * * Display Name: Grace Period (Days)
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get GracePeriodDays(): number {
        return this.Get('GracePeriodDays');
    }
    set GracePeriodDays(value: number) {
        this.Set('GracePeriodDays', value);
    }

    /**
    * * Field Name: Sequence
    * * Display Name: Sequence
    * * SQL Data Type: int
    * * Default Value: 0
    */
    get Sequence(): number {
        return this.Get('Sequence');
    }
    set Sequence(value: number) {
        this.Set('Sequence', value);
    }

    /**
    * * Field Name: IsActive
    * * Display Name: Is Active
    * * SQL Data Type: bit
    * * Default Value: 1
    */
    get IsActive(): boolean {
        return this.Get('IsActive');
    }
    set IsActive(value: boolean) {
        this.Set('IsActive', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }
}


/**
 * MJ_BizApps_Orders: Subscriptions - strongly typed entity sub-class
 * * Schema: __mj_BizAppsOrders
 * * Base Table: Subscription
 * * Base View: vwSubscriptions
 * * @description A recurring (Product, Customer, Beneficiary) relationship born from an order line (D20/D27). Renewal cycles spawn new Orders under it (Draft at launch, D20); schedules hang off order lines, not here.
 * * Primary Key: ID
 * @extends {BaseEntity}
 * @class
 * @public
 */
@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Subscriptions')
export class mjBizAppsOrdersSubscriptionEntity extends BaseEntity<mjBizAppsOrdersSubscriptionEntityType> {
    /**
    * Loads the MJ_BizApps_Orders: Subscriptions record from the database
    * @param ID: string - primary key value to load the MJ_BizApps_Orders: Subscriptions record.
    * @param EntityRelationshipsToLoad - (optional) the relationships to load
    * @returns {Promise<boolean>} - true if successful, false otherwise
    * @public
    * @async
    * @memberof mjBizAppsOrdersSubscriptionEntity
    * @method
    * @override
    */
    public async Load(ID: string, EntityRelationshipsToLoad?: string[]) : Promise<boolean> {
        const compositeKey: CompositeKey = new CompositeKey();
        compositeKey.KeyValuePairs.push({ FieldName: 'ID', Value: ID });
        return await super.InnerLoad(compositeKey, EntityRelationshipsToLoad);
    }

    /**
    * Validate() method override for MJ_BizApps_Orders: Subscriptions entity. This is an auto-generated method that invokes the generated validators for this entity for the following fields:
    * * RenewalIncreasePercent: Renewal increase percentage must be between 0 and 100 when specified.
    * * RenewalLeadDays: Renewal lead days must be a non-negative number (0 or greater) if specified.
    * * Table-Level: A subscription cannot migrate from itself; if a source subscription is specified, it must be different from the current subscription.
    * * Table-Level: A subscription cannot migrate to itself. This prevents logical errors where a subscription's migration destination is set as its own record.
    * * Table-Level: If a provider subscription ID is specified, it cannot be blank and a payment provider must also be assigned to the subscription.
    * @public
    * @method
    * @override
    */
    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.ValidateRenewalIncreasePercentRange(result);
        this.ValidateRenewalLeadDaysGreaterThanOrEqualToZero(result);
        this.ValidateMigratesFromSubscriptionIDNotEqualToID(result);
        this.ValidateMigratesToSubscriptionIDNotEqualToID(result);
        this.ValidateProviderSubscriptionIDAndPaymentProviderID(result);
        result.Success = result.Success && (result.Errors.length === 0);

        return result;
    }

    /**
    * Renewal increase percentage must be between 0 and 100 when specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRenewalIncreasePercentRange(result: ValidationResult) {
    	if (this.RenewalIncreasePercent != null && (this.RenewalIncreasePercent < 0 || this.RenewalIncreasePercent > 100)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"RenewalIncreasePercent",
    			"Renewal increase percentage must be between 0 and 100.",
    			this.RenewalIncreasePercent,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * Renewal lead days must be a non-negative number (0 or greater) if specified.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateRenewalLeadDaysGreaterThanOrEqualToZero(result: ValidationResult) {
    	if (this.RenewalLeadDays != null && this.RenewalLeadDays < 0) {
    		result.Errors.push(new ValidationErrorInfo(
    			"RenewalLeadDays",
    			"Renewal lead days must be 0 or greater.",
    			this.RenewalLeadDays,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A subscription cannot migrate from itself; if a source subscription is specified, it must be different from the current subscription.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMigratesFromSubscriptionIDNotEqualToID(result: ValidationResult) {
    	if (this.MigratesFromSubscriptionID != null && UUIDsEqual(this.MigratesFromSubscriptionID, this.ID)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MigratesFromSubscriptionID",
    			"A subscription cannot migrate from itself.",
    			this.MigratesFromSubscriptionID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * A subscription cannot migrate to itself. This prevents logical errors where a subscription's migration destination is set as its own record.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateMigratesToSubscriptionIDNotEqualToID(result: ValidationResult) {
    	if (this.MigratesToSubscriptionID != null && UUIDsEqual(this.MigratesToSubscriptionID, this.ID)) {
    		result.Errors.push(new ValidationErrorInfo(
    			"MigratesToSubscriptionID",
    			"A subscription cannot migrate to itself. Please select a different subscription for the migration destination.",
    			this.MigratesToSubscriptionID,
    			ValidationErrorType.Failure
    		));
    	}
    }

    /**
    * If a provider subscription ID is specified, it cannot be blank and a payment provider must also be assigned to the subscription.
    * @param result - the ValidationResult object to add any errors or warnings to
    * @public
    * @method
    */
    public ValidateProviderSubscriptionIDAndPaymentProviderID(result: ValidationResult) {
    	if (this.ProviderSubscriptionID != null) {
    		if (this.ProviderSubscriptionID.trim().length === 0) {
    			result.Errors.push(new ValidationErrorInfo(
    				"ProviderSubscriptionID",
    				"Provider Subscription ID cannot be blank when provided.",
    				this.ProviderSubscriptionID,
    				ValidationErrorType.Failure
    			));
    		}
    		if (this.PaymentProviderID == null) {
    			result.Errors.push(new ValidationErrorInfo(
    				"PaymentProviderID",
    				"Payment Provider is required when a Provider Subscription ID is specified.",
    				this.PaymentProviderID,
    				ValidationErrorType.Failure
    			));
    		}
    	}
    }

    /**
    * * Field Name: ID
    * * Display Name: ID
    * * SQL Data Type: uniqueidentifier
    * * Default Value: newsequentialid()
    */
    get ID(): string {
        return this.Get('ID');
    }
    set ID(value: string) {
        this.Set('ID', value);
    }

    /**
    * * Field Name: SubscriptionNumber
    * * Display Name: Subscription Number
    * * SQL Data Type: nvarchar(40)
    * * Description: Human-readable subscription identifier. Unique.
    */
    get SubscriptionNumber(): string {
        return this.Get('SubscriptionNumber');
    }
    set SubscriptionNumber(value: string) {
        this.Set('SubscriptionNumber', value);
    }

    /**
    * * Field Name: CompanyID
    * * Display Name: Company
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ: Companies (vwCompanies.ID)
    * * Description: The company whose product this subscription continues — stamped from Product.CompanyID at creation (D6). FK to __mj.Company.
    */
    get CompanyID(): string {
        return this.Get('CompanyID');
    }
    set CompanyID(value: string) {
        this.Set('CompanyID', value);
    }

    /**
    * * Field Name: OrderLineID
    * * Display Name: Order Line
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Order Lines (vwOrderLines.ID)
    */
    get OrderLineID(): string {
        return this.Get('OrderLineID');
    }
    set OrderLineID(value: string) {
        this.Set('OrderLineID', value);
    }

    /**
    * * Field Name: SubscriptionTypeID
    * * Display Name: Subscription Type
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscription Types (vwSubscriptionTypes.ID)
    */
    get SubscriptionTypeID(): string {
        return this.Get('SubscriptionTypeID');
    }
    set SubscriptionTypeID(value: string) {
        this.Set('SubscriptionTypeID', value);
    }

    /**
    * * Field Name: ProductID
    * * Display Name: Product
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Products (vwProducts.ID)
    */
    get ProductID(): string {
        return this.Get('ProductID');
    }
    set ProductID(value: string) {
        this.Set('ProductID', value);
    }

    /**
    * * Field Name: HolderOrganizationID
    * * Display Name: Holder Organization
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: Organizations (vwOrganizations.ID)
    * * Description: FK to __mj_BizAppsCommon.Organization — the organization HOLDING this subscription (D65), fed from the order line's ship-to and possibly different from whoever paid.
    */
    get HolderOrganizationID(): string | null {
        return this.Get('HolderOrganizationID');
    }
    set HolderOrganizationID(value: string | null) {
        this.Set('HolderOrganizationID', value);
    }

    /**
    * * Field Name: BeneficiaryPersonID
    * * Display Name: Beneficiary Person
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Common: People (vwPeople.ID)
    * * Description: FK to __mj_BizAppsCommon.Person — who benefits (the member/seat), when distinct from the payer (BO-D39).
    */
    get BeneficiaryPersonID(): string | null {
        return this.Get('BeneficiaryPersonID');
    }
    set BeneficiaryPersonID(value: string | null) {
        this.Set('BeneficiaryPersonID', value);
    }

    /**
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
    * * Description: Active | Paused | Canceled | Migrated | Trialing.
    */
    get Status(): 'Active' | 'Canceled' | 'Migrated' | 'Paused' | 'Trialing' {
        return this.Get('Status');
    }
    set Status(value: 'Active' | 'Canceled' | 'Migrated' | 'Paused' | 'Trialing') {
        this.Set('Status', value);
    }

    /**
    * * Field Name: StartDate
    * * Display Name: Start Date
    * * SQL Data Type: date
    * * Description: Date the subscription began.
    */
    get StartDate(): Date {
        return this.Get('StartDate');
    }
    set StartDate(value: Date) {
        this.Set('StartDate', value);
    }

    /**
    * * Field Name: TrialEndDate
    * * Display Name: Trial End Date
    * * SQL Data Type: date
    * * Description: When the trial ends (Trialing status).
    */
    get TrialEndDate(): Date | null {
        return this.Get('TrialEndDate');
    }
    set TrialEndDate(value: Date | null) {
        this.Set('TrialEndDate', value);
    }

    /**
    * * Field Name: CanceledAt
    * * Display Name: Canceled At
    * * SQL Data Type: datetimeoffset
    * * Description: UTC timestamp the cancellation was recorded.
    */
    get CanceledAt(): Date | null {
        return this.Get('CanceledAt');
    }
    set CanceledAt(value: Date | null) {
        this.Set('CanceledAt', value);
    }

    /**
    * * Field Name: EndDate
    * * Display Name: End Date
    * * SQL Data Type: date
    * * Description: Final service date after cancellation/migration.
    */
    get EndDate(): Date | null {
        return this.Get('EndDate');
    }
    set EndDate(value: Date | null) {
        this.Set('EndDate', value);
    }

    /**
    * * Field Name: AutoRenew
    * * Display Name: Auto Renew
    * * SQL Data Type: bit
    * * Default Value: 1
    * * Description: Whether renewal orders spawn automatically (Jeremy: auto-renew flag).
    */
    get AutoRenew(): boolean {
        return this.Get('AutoRenew');
    }
    set AutoRenew(value: boolean) {
        this.Set('AutoRenew', value);
    }

    /**
    * * Field Name: RenewalLeadDays
    * * Display Name: Renewal Lead Days
    * * SQL Data Type: int
    * * Description: How many days before CurrentPeriodEnd the renewal order is raised (Jeremy: invoice about three months ahead).
    */
    get RenewalLeadDays(): number | null {
        return this.Get('RenewalLeadDays');
    }
    set RenewalLeadDays(value: number | null) {
        this.Set('RenewalLeadDays', value);
    }

    /**
    * * Field Name: PaymentProviderID
    * * Display Name: Payment Provider
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Payment Providers (vwPaymentProviders.ID)
    * * Description: The payment provider that bills this subscription. Required when ProviderSubscriptionID is set.
    */
    get PaymentProviderID(): string | null {
        return this.Get('PaymentProviderID');
    }
    set PaymentProviderID(value: string | null) {
        this.Set('PaymentProviderID', value);
    }

    /**
    * * Field Name: ProviderSubscriptionID
    * * Display Name: Provider Subscription ID
    * * SQL Data Type: nvarchar(100)
    * * Description: The gateway's id for a subscription it bills (for Stripe, sub_...). When set, the gateway named by PaymentProviderID charges every renewal and Orders' renewal jobs skip the subscription; NULL means Orders renews it.
    */
    get ProviderSubscriptionID(): string | null {
        return this.Get('ProviderSubscriptionID');
    }
    set ProviderSubscriptionID(value: string | null) {
        this.Set('ProviderSubscriptionID', value);
    }

    /**
    * * Field Name: MigratesFromSubscriptionID
    * * Display Name: Migrates From Subscription
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)
    */
    get MigratesFromSubscriptionID(): string | null {
        return this.Get('MigratesFromSubscriptionID');
    }
    set MigratesFromSubscriptionID(value: string | null) {
        this.Set('MigratesFromSubscriptionID', value);
    }

    /**
    * * Field Name: MigratesToSubscriptionID
    * * Display Name: Migrates To Subscription
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Subscriptions (vwSubscriptions.ID)
    */
    get MigratesToSubscriptionID(): string | null {
        return this.Get('MigratesToSubscriptionID');
    }
    set MigratesToSubscriptionID(value: string | null) {
        this.Set('MigratesToSubscriptionID', value);
    }

    /**
    * * Field Name: __mj_CreatedAt
    * * Display Name: Created At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_CreatedAt(): Date {
        return this.Get('__mj_CreatedAt');
    }

    /**
    * * Field Name: __mj_UpdatedAt
    * * Display Name: Updated At
    * * SQL Data Type: datetimeoffset
    * * Default Value: getutcdate()
    */
    get __mj_UpdatedAt(): Date {
        return this.Get('__mj_UpdatedAt');
    }

    /**
    * * Field Name: DefaultCustomerPaymentMethodID
    * * Display Name: Default Customer Payment Method ID
    * * SQL Data Type: uniqueidentifier
    * * Related Entity/Foreign Key: MJ_BizApps_Orders: Customer Payment Methods (vwCustomerPaymentMethods.ID)
    * * Description: The saved card (wallet entry) this subscription is charged with at renewal. Set when the checkout that created the subscription kept the buyer's card. NULL means there is no renewal card and an automatic renewal cannot be charged.
    */
    get DefaultCustomerPaymentMethodID(): string | null {
        return this.Get('DefaultCustomerPaymentMethodID');
    }
    set DefaultCustomerPaymentMethodID(value: string | null) {
        this.Set('DefaultCustomerPaymentMethodID', value);
    }

    /**
    * * Field Name: RenewalIncreasePercent
    * * Display Name: Renewal Increase Percent
    * * SQL Data Type: decimal(7, 4)
    * * Description: Percent added to this subscription's price when it renews: the contract's negotiated annual increase. Overrides the product, its category and the company. NULL means inherit from the product, then its category and ancestors, then the company's OrderCompanyPolicy; NULL everywhere means no increase. Set 0 to renew with no increase where a default would apply.
    */
    get RenewalIncreasePercent(): number | null {
        return this.Get('RenewalIncreasePercent');
    }
    set RenewalIncreasePercent(value: number | null) {
        this.Set('RenewalIncreasePercent', value);
    }

    /**
    * * Field Name: CarryDiscountOnRenewal
    * * Display Name: Carry Discount On Renewal
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: Whether the discount on the term being renewed carries into the renewal. Off by default: a first-term discount lapses and the renewal starts from the undiscounted price. Set it for a discount agreed to continue, such as a multi-year concession.
    */
    get CarryDiscountOnRenewal(): boolean {
        return this.Get('CarryDiscountOnRenewal');
    }
    set CarryDiscountOnRenewal(value: boolean) {
        this.Set('CarryDiscountOnRenewal', value);
    }

    /**
    * * Field Name: CancelAtPeriodEnd
    * * Display Name: Cancel At Period End
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when the customer has given notice that this subscription will cancel at the end of its current term. Keeps the subscription active through its paid term while preventing automated renewal spawning and excluding future renewals from cash forecasts.
    */
    get CancelAtPeriodEnd(): boolean {
        return this.Get('CancelAtPeriodEnd');
    }
    set CancelAtPeriodEnd(value: boolean) {
        this.Set('CancelAtPeriodEnd', value);
    }

    /**
    * * Field Name: CancelNoticeDate
    * * Display Name: Cancel Notice Date
    * * SQL Data Type: date
    * * Description: Date the customer gave notice to cancel at period end.
    */
    get CancelNoticeDate(): Date | null {
        return this.Get('CancelNoticeDate');
    }
    set CancelNoticeDate(value: Date | null) {
        this.Set('CancelNoticeDate', value);
    }

    /**
    * * Field Name: CancelNoticeReason
    * * Display Name: Cancel Notice Reason
    * * SQL Data Type: nvarchar(500)
    * * Description: Optional reason recorded when a subscription is marked Cancel at Period End.
    */
    get CancelNoticeReason(): string | null {
        return this.Get('CancelNoticeReason');
    }
    set CancelNoticeReason(value: string | null) {
        this.Set('CancelNoticeReason', value);
    }

    /**
    * * Field Name: RetainPaymentScheduleOnRenewal
    * * Display Name: Retain Payment Schedule On Renewal
    * * SQL Data Type: bit
    * * Default Value: 0
    * * Description: True when renewals of this subscription should retain the prior order's multi-installment payment schedule proportions and timing.
    */
    get RetainPaymentScheduleOnRenewal(): boolean {
        return this.Get('RetainPaymentScheduleOnRenewal');
    }
    set RetainPaymentScheduleOnRenewal(value: boolean) {
        this.Set('RetainPaymentScheduleOnRenewal', value);
    }

    /**
    * * Field Name: Company
    * * Display Name: Company Name
    * * SQL Data Type: nvarchar(50)
    */
    get Company(): string | null {
        return this.Get('Company');
    }

    /**
    * * Field Name: SubscriptionType
    * * Display Name: Subscription Type Name
    * * SQL Data Type: nvarchar(200)
    */
    get SubscriptionType(): string | null {
        return this.Get('SubscriptionType');
    }

    /**
    * * Field Name: Product
    * * Display Name: Product Name
    * * SQL Data Type: nvarchar(200)
    */
    get Product(): string | null {
        return this.Get('Product');
    }

    /**
    * * Field Name: HolderOrganization
    * * Display Name: Holder Organization Name
    * * SQL Data Type: nvarchar(255)
    */
    get HolderOrganization(): string | null {
        return this.Get('HolderOrganization');
    }

    /**
    * * Field Name: BeneficiaryPerson
    * * Display Name: Beneficiary Person Name
    * * SQL Data Type: nvarchar(250)
    */
    get BeneficiaryPerson(): string | null {
        return this.Get('BeneficiaryPerson');
    }

    /**
    * * Field Name: PaymentProvider
    * * Display Name: Payment Provider Name
    * * SQL Data Type: nvarchar(200)
    */
    get PaymentProvider(): string | null {
        return this.Get('PaymentProvider');
    }

    /**
    * * Field Name: MigratesFromSubscription
    * * Display Name: Migrates From Subscription
    * * SQL Data Type: nvarchar(40)
    */
    get MigratesFromSubscription(): string | null {
        return this.Get('MigratesFromSubscription');
    }

    /**
    * * Field Name: MigratesToSubscription
    * * Display Name: Migrates To Subscription
    * * SQL Data Type: nvarchar(40)
    */
    get MigratesToSubscription(): string | null {
        return this.Get('MigratesToSubscription');
    }

    /**
    * * Field Name: DefaultCustomerPaymentMethod
    * * Display Name: Default Customer Payment Method
    * * SQL Data Type: nvarchar(100)
    */
    get DefaultCustomerPaymentMethod(): string | null {
        return this.Get('DefaultCustomerPaymentMethod');
    }
}
