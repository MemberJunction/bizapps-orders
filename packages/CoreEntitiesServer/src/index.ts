/**
 * @mj-biz-apps/orders-core-entities-server
 *
 * Server-only entity subclasses and booking machinery for BizApps Orders. Imported by the orders
 * server bootstrap AFTER `@mj-biz-apps/orders-entities`, so @RegisterClass auto-increment gives
 * these subclasses higher priority than the generated ones.
 */
export { GLAccountResolver, GLAccountResolutionError, GL_ROLE } from './GLAccountResolver.js';
export type { GLRole, GLRoleExplanation, GLWalkLevel, GLWalkStep, ResolverEntityIDs } from './GLAccountResolver.js';

export { GetOverdueWorklistOperation, LoadGetOverdueWorklistOperation } from './GetOverdueWorklistOperation.js';

// Payment schedules (AIDP-24, plan D85–D88): instalments on the order, the tie invariant, the
// invoicing act, the billing worklist, and the AR reclass seam AIDP-25 fills.
export { GetBillingWorklistOperation, LoadGetBillingWorklistOperation } from './GetBillingWorklistOperation.js';
export { IssueInstalmentInvoiceOperation, LoadIssueInstalmentInvoiceOperation } from './IssueInstalmentInvoiceOperation.js';
export { ReplacePaymentScheduleOperation, LoadReplacePaymentScheduleOperation } from './ReplacePaymentScheduleOperation.js';
export {
    NormaliseReplacementRows,
    PlanScheduleReplacement,
    type ExistingScheduleRow,
    type PlannedScheduleRow,
    type ScheduleReplacementPlan,
    type ScheduleReplacementRefusal,
    type ScheduleReplacementRefusalCode,
    type ScheduleReplacementRow,
} from './PaymentScheduleReplacement.js';
export { OrderHeaderPaymentScheduleEntityServer, LoadOrderHeaderPaymentScheduleEntityServer } from './OrderHeaderPaymentScheduleEntityServer.js';
export { OrderConcessionEntityServer, LoadOrderConcessionEntityServer } from './OrderConcessionEntityServer.js';
export { OrderAdjustmentEntityServer, LoadOrderAdjustmentEntityServer } from './OrderAdjustmentEntityServer.js';
export { SubscriptionTermEntityServer, LoadSubscriptionTermEntityServer } from './SubscriptionTermEntityServer.js';
export {
    SubscriptionEntityServer,
    LoadSubscriptionEntityServer,
    SanctionProviderBilledChange,
} from './SubscriptionEntityServer.js';
export { ApplyTermExtension, CheckTermExtension } from './TermExtension.js';
export type { ApprovedDurationConcession, CheckedTermExtension, TermExtensionRequest } from './TermExtension.js';
export { NetRelease, PlanTermExtension } from './TermExtensionPlan.js';
export { CheckAmountChange } from './AmountChange.js';
export type { AmountChangeRequest, CheckedAmountChange } from './AmountChange.js';
export { PlanAmountChange, PlanReduction } from './AmountChangePlan.js';
export type { AmountChangeInput, AmountChangePlan, CreditApplication, InstalmentChange, ReductionInput, ReductionInstalment, ReductionPlan } from './AmountChangePlan.js';
export type { StagedEntry, StagedLine, TermExtensionInput, TermExtensionPlan } from './TermExtensionPlan.js';
// Each Pending concession is routed to its approvers as its own tasks-app approval task (golive #274).
export {
    APPROVAL_TASK_TYPE_CODE,
    ApprovalTaskName,
    ApproverAssignees,
    ChooseEscalationApprovers,
    CloseConcessionTasks,
    COMPANY_CFO_ESCALATION,
    ConcessionStatusForOutcome,
    ConcessionSummary,
    IsOpenApprovalTask,
    LinkedConcessionIDs,
    RaiseConcessionApprovalAgain,
    ReleaseOrderFromTasks,
    RouteConcessionToApproval,
    SelfApprovalEscalation,
    UnlinkConcession,
    type ApprovalTaskContext,
    type ConcessionDecision,
    type ConcessionForApproval,
    type ConcessionSummaryFacts,
    type ConcessionTaskClosing,
    type EscalationCandidate,
    type RoleHolder,
    type SelfApprovalEscalationResult,
} from './ConcessionApprovalTask.js';
export {
    ApplyTaskDecisionToConcessions,
    InitConcessionApprovalListener,
    type ConcessionDecisionResult,
} from './ConcessionApprovalListener.js';
export {
    ApplyShareLimitMixTiers,
    FindConcessionTier,
    LoadConcessionTiers,
    FindUnapprovedConcessions,
    FindUncoveredLinePrices,
    HeldManualDiscounts,
    LineConcessionTerms,
    LinePriceConcessionFor,
    LoadConcessionAuthority,
    LoadShareLimitMixTiers,
    OrderConcessionTotal,
    OrderCatalogTotal,
    OrderNetTotal,
    OrderProductTypeCount,
    type ConcessionLineFacts,
    type LineConcessionFacts,
    type LinePriceConcession,
    type UncoveredLinePrice,
} from './ConcessionGate.js';
export {
    PRICE_BELOW_ENGINE_TYPE_CODE,
    RaisePriceBelowEngineExceptions,
    type BookedLineFacts,
    type PriceBelowEngineBooking,
    type PriceBelowEngineOutcome,
} from './PriceBelowEngineExceptions.js';
export { EmitInstalmentInvoiceEntry } from './InstalmentInvoiceEntry.js';
export type { InstalmentInvoiceContext, InstalmentLineFacts, InstalmentSibling } from './InstalmentInvoiceEntry.js';
export { BeginInstalmentIssue, EndInstalmentIssue, IsInstalmentIssueInProgress } from './instalmentIssueGuard.js';
// Percentage-of-completion (AIDP-26, plan D90): the attestation, the catch-up entry, the worklist.
export { RecordProgressOperation, LoadRecordProgressOperation } from './RecordProgressOperation.js';
export {
    OrderLineProgressMeasurementEntityServer,
    LoadOrderLineProgressMeasurementEntityServer,
} from './OrderLineProgressMeasurementEntityServer.js';
export { GetProgressWorklistOperation, LoadGetProgressWorklistOperation } from './GetProgressWorklistOperation.js';
// Finance exception review for progress (golive #279): the judgment call raised at attestation, and
// the nightly pass for lines left unattested.
export {
    JudgmentCallReasons,
    PROGRESS_JUDGMENT_CALL,
    RaiseProgressJudgmentCall,
    ReadJudgmentCallConfig,
} from './ProgressJudgmentCall.js';
export type { JudgmentCallConfig, JudgmentCallFacts, JudgmentCallOutcome, PostedObservation } from './ProgressJudgmentCall.js';
export {
    DetectUnattestedProgressOperation,
    LoadDetectUnattestedProgressOperation,
    PROGRESS_UNATTESTED,
    ReadMaxDaysWithoutAttestation,
    SelectUnattestedLines,
    UnattestedDedupeKey,
    UnattestedException,
} from './DetectUnattestedProgressOperation.js';

export { InstalmentsToCancel, RefuseCancellingPaidInstalments, ProratedCreditMemo, RefuseEarnedNotBilled, StagedEarnedThrough } from './ContractBalance.js';
export type { ContractLineBalance, DatedRelease, ReversalPosition, ReversalScheduleRow } from './ContractBalance.js';
export {
    BackDatedWarning,
    EffectiveObservations,
    FutureDateWarning,
    MonthEnd,
    PlanSupersede,
    PROGRESS_SUPERSEDE_AUTH,
    SupersedeRefusal,
    type ObservationLink,
    type SupersedePlan,
} from './ProgressSupersede.js';
export {
    AddMonths,
    BuildPaymentSchedule,
    CompanySlices,
    DefaultScheduleWeights,
    ExplainShortfalls,
    SCHEDULE_DEFAULTS,
    ScheduleCoverage,
    ScheduleShortfalls,
    ScheduledCompanyIDs,
} from './PaymentScheduleBehavior.js';
export type {
    ScheduleCadence,
    ScheduleLineFacts,
    ScheduleRowDraft,
    ScheduleRowFacts,
    ScheduleShortfall,
    ScheduleTimingFacts,
    SliceableScheduleRow,
} from './PaymentScheduleBehavior.js';

// Fulfilment (D15) — a logistics fact, deliberately disconnected from revenue.
export {
    AutoAdvances,
    AwaitingFulfillment,
    ExplainRefusal,
    GroupForQueue,
    InitialFulfillmentStatus,
    IsAwaitingFulfillment,
    RefuseFlip,
    ShouldAdvanceToFulfilled,
} from './FulfillmentBehavior.js';
export type { FulfillableLine, FulfillmentStatus, FlipRefusal, QueueGrouping } from './FulfillmentBehavior.js';
export { GetFulfillmentQueueOperation, LoadGetFulfillmentQueueOperation } from './GetFulfillmentQueueOperation.js';
export { GetPriorReturnsOperation, LoadGetPriorReturnsOperation } from './GetPriorReturnsOperation.js';
export { CheckCoverageOverlapOperation, LoadCheckCoverageOverlapOperation } from './CheckCoverageOverlapOperation.js';
export { ConfirmReadinessOperation, LoadConfirmReadinessOperation, ConcessionProblemSentence } from './ConfirmReadinessOperation.js';
export {
    ExplainProductGLAccountsOperation,
    LoadExplainProductGLAccountsOperation,
    PRODUCT_GL_ROLES,
    RequireGLRoles,
    ShapeRoleExplanation,
} from './ExplainProductGLAccountsOperation.js';
export { FulfillOrderLinesOperation, LoadFulfillOrderLinesOperation } from './FulfillOrderLinesOperation.js';

export { ORDER_HEADER_ENTITY, ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, ORDER_LINE_ENTITY, ORDER_LINE_PROGRESS_MEASUREMENT_ENTITY } from './entity-names.js';

export { MergeOrderRollups, ORDER_ROLLUP_FIELDS } from './OrderRollupBehavior.js';
export type { OrderRollupField, OrderRollups, ResolvedOrderRollups } from './OrderRollupBehavior.js';

export { OrderJournalEntryFactory, BuildValueEntryLines, LineAmounts } from './OrderJournalEntryFactory.js';
export type { JEDraft, JELineDraft, OrderLineDraft, ValueEntryAmounts, ValueEntryAccounts } from './OrderJournalEntryFactory.js';
export { MergeLineDimensions, MergeDerivedTags } from './LineDimensionMerge.js';
export { DimensionDefaultResolver } from './DimensionDefaultResolver.js';
export type { DimensionDefaultEntityIDs, ResolvedDefault } from './DimensionDefaultResolver.js';
export { DeriveARRType, DeriveVintage, DeriveLineDimensions, DIMENSION_CODE, ARR_TYPE_VALUE_CODE } from './LineDimensionRules.js';
export type { DimensionVocabulary, LineDimensionFacts } from './LineDimensionRules.js';
export type { LineDimensionColumns, LineDimensionTag } from './LineDimensionMerge.js';

export {
    RevenueRecognitionDriver,
    UpFrontDriver,
    EvenOverTimeDriver,
    AllBackEndDriver,
    LoadRevenueRecognitionDrivers,
    ProgressRecognitionDriver,
    ManualAttestationDriver,
    ComputeCatchUp,
} from './RevenueRecognition.js';
export type { RevRecContext, RevRecEntry, RevRecSchedule, ProgressMeasurement, CatchUp } from './RevenueRecognition.js';

export {
    VerifyRevRecScheduleExact,
    BuildBridgeFromRevRecSchedule,
    BuildOrderBridgeFromLines,
} from './DeferredRevenueBridge.js';
export type {
    RevRecScheduleVerification,
    RevRecScheduleBridgeLine,
    BuildBridgeFromRevRecScheduleInput,
    BuiltInRevRecDriverCode,
    OrderLineBridgeSpec,
    BuildOrderBridgeFromLinesInput,
} from './DeferredRevenueBridge.js';

export {
    SubscriptionBehavior,
    LoadSubscriptionBehavior,
    ResolveSubscriptionTypeID,
    SubscriptionTypeRulesFrom,
} from './SubscriptionBehavior.js';
export type {
    SubscriptionTypeRules,
    SubscriptionPurchaseContext,
    SubscriptionDecision,
    ExistingSubscription,
    CancellableTerm,
    CancellationContext,
    CancellationDecision,
    LaterTermBilling,
    LaterTermCancellationContext,
} from './SubscriptionBehavior.js';

export { CancelSubscriptionOperation, LoadCancelSubscriptionOperation } from './CancelSubscriptionOperation.js';
export { AmendArrangementOperation, LoadAmendArrangementOperation } from './AmendArrangementOperation.js';
export type { AmendArrangementInput, AmendArrangementOutput } from '@mj-biz-apps/orders-entities';
export type { CancelSubscriptionInput, CancelSubscriptionOutput } from './CancelSubscriptionOperation.js';

export { SpawnRenewalsOperation, LoadSpawnRenewalsOperation, SelectedRenewalRefusal, RenewalGroupKey } from './SpawnRenewalsOperation.js';
export type { SpawnRenewalsInput, SpawnRenewalsOutput, RenewalCandidate, RenewalPlacement } from './SpawnRenewalsOperation.js';
export { RenewalPricer, NonSubscriptionSuccessorRefusal, DayAfter, EffectiveLeadDays } from './RenewalPricing.js';
export type { RenewalSubjectRow, RenewalSourceLineRow, PricedRenewal, RenewalPriceOptions } from './RenewalPricing.js';
export { GetRenewalWorklistOperation, LoadGetRenewalWorklistOperation } from './GetRenewalWorklistOperation.js';
export { SetRenewalSettingsOperation, LoadSetRenewalSettingsOperation, RequireIncreasePercent } from './SetRenewalSettingsOperation.js';
export { ChangeSubscriptionProductOperation, LoadChangeSubscriptionProductOperation } from './ChangeSubscriptionProductOperation.js';
export { LoadRenewalPass, ReadPassMode, RENEWAL_JOB_ID, RENEWAL_PREVIEW_PARAM_ID, type RenewalPass, type RenewalPassMode } from './RenewalPassMode.js';
export { ContractIncreaseForOrder, ContractIncreaseForOrderLine, ContractsReadable, ApplyContractIncreaseOnCreate, DEALS_ENTITY, CONTRACTS_ENTITY, type ContractIncrease, type IncreaseOnCreateSubject } from './ContractIncrease.js';

// Which subscriptions Orders renews and which a gateway bills (option E): the renewal jobs' one shared rule.
export { NotProviderBilledSql, ProviderBilledPurchaseVerdict } from './ProviderBilledSubscriptions.js';
export type { ProviderBilledPurchaseVerdictResult } from './ProviderBilledSubscriptions.js';

// Carrying an Orders cancel to the gateway that bills the subscription (E2b).
export {
    CANCEL_BLOCKING_ALERT_CODES,
    CancelAtGateway,
    CancelBlockingAlerts,
    GatewayCancelIdempotencyKey,
    GatewayCancelPreview,
    PlanGatewayCancel,
    GateGatewayCancel,
    ReadGatewaySubscription,
} from './ProviderSubscriptionCancel.js';
export type { GatewayCancelGate, GatewayCancelPlan, GatewayCancelResult, GatewayCancelSummary } from './ProviderSubscriptionCancel.js';

// Handing a new auto-renewing subscription to the gateway that will bill it (option E, E2).
export {
    EnsureProviderSubscriptions,
    EnsureProviderSubscriptionsOnOwnProvider,
    GatewayIntervalMonths,
    ORDERS_SUBSCRIPTION_METADATA_KEY,
    PlanProviderSubscriptionCharge,
    PROVIDER_SUBSCRIPTION_ALERT_CODES,
    PROVIDER_SUBSCRIPTION_PARKED_CODES,
    ProviderBillsNewSubscriptions,
    ProviderSubscriptionFirstChargeAt,
    ProviderSubscriptionIdempotencyKey,
    RetiredGatewayIDsFromEvents,
} from './ProviderSubscriptions.js';
export type {
    EnsureProviderSubscriptionsInput,
    EnsureProviderSubscriptionsResult,
    ProviderSubscriptionChargePlan,
    ProviderSubscriptionOutcome,
    ProviderSubscriptionOutcomeCode,
} from './ProviderSubscriptions.js';

// Hearing the gateway that bills a subscription and booking what it does (option E, E3 + E4 + E6).
export {
    CoverageEndsAt,
    PlanProviderSubscriptionSync,
    RENEWAL_BILLING_REASON,
    RETRY_ACCESS_CAP_DAYS,
} from './ProviderSubscriptionSyncPlan.js';
export type { SyncGatewayFacts, SyncNoticeCode, SyncOrdersFacts, SyncPlan, SyncStep } from './ProviderSubscriptionSyncPlan.js';
export { SYNC_CANCELLED_LOOKBACK_DAYS, SyncProviderSubscription, SyncProviderSubscriptions } from './ProviderSubscriptionSync.js';
export type {
    SyncOutcome,
    SyncProviderSubscriptionOptions,
    SyncProviderSubscriptionResult,
    SyncProviderSubscriptionsInput,
    SyncProviderSubscriptionsResult,
} from './ProviderSubscriptionSync.js';
export { BookProviderRenewal } from './ProviderRenewalBooking.js';
export type { RenewalBookingOutcome, RenewalSubscription } from './ProviderRenewalBooking.js';
export { LinkProviderSubscription } from './LinkProviderSubscription.js';
export type { LinkProviderSubscriptionCode, LinkProviderSubscriptionInput, LinkProviderSubscriptionResult } from './LinkProviderSubscription.js';
export { raiseUnknownGatewaySubscriptionAlert } from './checkoutCaptureAlert.js';
export { IsGatewayRenewal, SanctionGatewayRenewal } from './SubscriptionEntityServer.js';
export { StripeEventSubscriptionID, StripeInvoiceFacts, StripeSubscriptionDetails } from './StripePaymentProvider.js';

export { DetectOverlappingSubscriptionsOperation, LoadDetectOverlappingSubscriptionsOperation } from './DetectOverlappingSubscriptionsOperation.js';

export {
    ACCOUNTING_CREATE_JOURNAL_ENTRIES_CAPABILITY,
    ACCOUNTING_GET_FINANCE_EXCEPTION_TYPES_CAPABILITY,
    ACCOUNTING_RAISE_FINANCE_EXCEPTIONS_CAPABILITY,
    BuildGLAccountResolver,
    EntityIDFor,
    LoadAccountingEngine,
    ResolveAccountingOperation,
    ResolverEntities,
    SubmitJournalEntryDrafts,
    GetActiveFinanceExceptionType,
    RaiseFinanceExceptions,
} from './AccountingBridge.js';
export type {
    AccountingEngineSurface,
    CreateJournalEntriesCapabilityInput,
    CreateJournalEntriesOutcome,
    FinanceExceptionToRaise,
    FinanceExceptionTypeInfo,
    GetFinanceExceptionTypesCapabilityInput,
    GetFinanceExceptionTypesCapabilityOutput,
    RaiseFinanceExceptionsCapabilityInput,
    RaiseFinanceExceptionsOutcome,
} from './AccountingBridge.js';

export { PaymentJournalEntryFactory } from './PaymentJournalEntryFactory.js';
export type {
    PaymentJEDraft,
    PaymentJELine,
    PaymentCaptureContext,
    PaymentCaptureResult,
} from './PaymentJournalEntryFactory.js';

// The intercompany half of D13 — one journal entry per (payment line × company).
export {
    PaymentAllocationFactory,
    AllocateByCompany,
    SliceByDimensions,
    IntercompanyPairMissingError,
} from './PaymentAllocationFactory.js';
export type {
    OrderLineShare,
    CompanyShare,
    DimensionSlice,
    IntercompanyPair,
    IntercompanyLookup,
    LegalEntityLookup,
    PaymentLineAllocationContext,
    PaymentAllocationResult,
} from './PaymentAllocationFactory.js';
export { LoadOrderLineShares } from './PaymentAllocationInputs.js';

export { PaymentHeaderEntityServer, LoadPaymentHeaderEntityServer } from './PaymentHeaderEntityServer.js';
export { PaymentLineEntityServer, LoadPaymentLineEntityServer } from './PaymentLineEntityServer.js';

export { RefundPaymentOperation, LoadRefundPaymentOperation } from './RefundPaymentOperation.js';
export { CapturePaymentOperation, LoadCapturePaymentOperation } from './CapturePaymentOperation.js';
export { AdvanceOrderStateOperation, LoadAdvanceOrderStateOperation } from './AdvanceOrderStateOperation.js';
export type { RefundPaymentInput, RefundPaymentOutput } from './RefundPaymentOperation.js';
// Refund requests (bc-aidp-next-golive#355): no one approves their own refund.
export {
    IsProviderOriginatedRefund,
    RefundApprovers,
    RefundIssueRefusal,
} from './RefundAuthority.js';
export type { IssuableRefundRequest, RefundApproverBasis, RefundApproverFacts, RefundApproverResult, RefundIssueFacts } from './RefundAuthority.js';
export {
    ApplyRefundRequestDecision,
    MarkRefundRequestIssued,
    OpenRefundRequestFor,
    RecordRefundRequestDecision,
    REFUND_REQUEST_TASK_TYPE_CODE,
    RefundDecisionRefusalFor,
    RefundRequestOutcome,
    RequestRefund,
    WithdrawRefundRequest,
} from './RefundRequest.js';
export type {
    RecordRefundRequestDecisionInput,
    RefundRequestDecisionOutput,
    RequestRefundInput,
    RequestRefundOutput,
    WithdrawRefundRequestInput,
} from './RefundRequest.js';
export {
    LoadRefundRequestOperations,
    RecordRefundRequestDecisionOperation,
    RequestRefundOperation,
    WithdrawRefundRequestOperation,
} from './RefundRequestOperations.js';
export { LoadRefundRequestEntityServer, RefundRequestEntityServer } from './RefundRequestEntityServer.js';
export { ApplyAccountCreditOperation, LoadApplyAccountCreditOperation } from './ApplyAccountCreditOperation.js';
// Pricing (D69): the pure engine, the resolver walk + its plugin seam, the dry run, and the
// write-time guard that stops an ambiguous rule set reaching an order.
export { PreviewPriceOperation, LoadPreviewPriceOperation } from './PreviewPriceOperation.js';
export { PriceOrderOperation, LoadPriceOrderOperation } from './PriceOrderOperation.js';
export type { PreviewPriceInput, PreviewPriceOutput, PreviewComponent } from './PreviewPriceOperation.js';
export { ProductPriceEntityServer, LoadProductPriceEntityServer } from './ProductPriceEntityServer.js';
export {
    ProductEntityServer,
    SubscriptionFamilyEntityServer,
    LoadSubscriptionFamilyRules,
} from './SubscriptionFamilyRules.js';
export {
    BasePriceResolver,
    DefaultPriceResolver,
    LoadDefaultPriceResolver,
    PriceResolutionError,
    ResolvePrice,
    ResolvePriceListForCustomer,
    ResolvePriceListsForCustomer,
} from '@mj-biz-apps/orders-entities';
export type { PriceResolutionContext, ResolvedPrice, PriceComponentDraft } from '@mj-biz-apps/orders-entities';
export {
    AllocateProRata,
    ComputeAmount,
    IsRuleApplicable,
    Money,
    PickPriceRule,
} from '@mj-biz-apps/orders-entities';
export type { PriceRule, PriceTierRule, PriceContext, PricingModel, InapplicableReason, RulePick } from '@mj-biz-apps/orders-entities';

// Reversals (D16) — the pure judgement and the lookups it needs. Same split as pricing.
export { RemainingReturnable, ValidateReversal, InheritedTerms } from './ReversalBehavior.js';
export type { ReversalOrigin, ReversalRequest } from './ReversalBehavior.js';
export { LoadReversalContext } from './ReversalResolver.js';
export type { PriorReversal, ReversalContext } from './ReversalResolver.js';

// Entitlements (D27/D76) — the pure policy resolution and the engine that applies it.
export {
    ResolveEntitlementPolicy,
    ResolveGrantQuantity,
    ResolveValidityWindow,
    InitialGrantStatus,
    DecideGrantStatus,
    FirstPaymentAmount,
    ReconcileGrantStatus,
    IsPaymentSuspension,
    IsSuspensionReason,
    ReadTimeAccessCutoffDay,
    ReadTimeCutoffSuspension,
    ReadTimeWaiverExpirySuspension,
    PAYMENT_GATED_TIMINGS,
    ReduceGrantForReturn,
    EvaluateGrantAccess,
    PickWinningAccess,
    CacheUntilFor,
    ShouldRevokeGrantsOnCancel,
    ENTITLEMENT_CHECK_TTL_MS,
    AccessOverrideApprovers,
} from './EntitlementBehavior.js';
export type {
    GrantTiming,
    SuspensionReason,
    OrderPaymentFacts,
    FirstPaymentScheduleRow,
    GrantStatusDecision,
    GrantStatusFacts,
    QuantityMode,
    ValidityMode,
    PolicyLevel,
    EntitlementPolicySource,
    PolicyCategoryLevel,
    PolicyTypeDefaults,
    ResolvedEntitlementPolicy,
    ValidityContext,
    ResolvedValidity,
    EntitlementDecision,
    GrantAccessFacts,
    SubscriptionAccessFacts,
    TermAccessFacts,
    GrantAccessEvaluation,
    RankableAccess,
    AccessOverrideApproverFacts,
    AccessOverrideApproverResult,
} from './EntitlementBehavior.js';
export {
    CreateEntitlementGrants,
    RevokeGrantsForReturn,
    RevokeGrantsForCanceledSubscription,
} from './EntitlementEngine.js';
export type { CancelAccessEnd, GrantableLine, GrantableOrder, TermForLine, GrantOutcome } from './EntitlementEngine.js';
// Payment-gated access (bc-aidp-next-golive#223) — grant status kept in step with the order's cash.
export {
    LoadApprovedAccessOverrides,
    LoadOrderPaymentFacts,
    ReconcilePaymentGatedGrants,
    EnforcePaymentGatedAccess,
} from './PaymentGatedAccess.js';
export type {
    OrderAccessFacts,
    GrantStatusChange,
    ReconcileOptions,
    EnforcePaymentGatedAccessInput,
    EnforcePaymentGatedAccessOutput,
} from './PaymentGatedAccess.js';
// Paying a renewal through the checkout — the update-card link (#289).
export {
    ConfigureRenewalPaymentLinks,
    LoadRenewalPaymentOrder,
    PayerOwnsRenewalCustomer,
    RENEWAL_LINK_DAYS_WITHOUT_CUTOFF,
    RENEWAL_LINK_GRACE_DAYS,
    RENEWAL_LINK_MIN_SECRET_LENGTH,
    RenewalPayer,
    RenewalPaymentAlreadyConfirmed,
    RenewalPaymentLinkExpiresAt,
    RenewalPaymentLinkSecret,
    RenewalPaymentLinkUrl,
    RenewalPaymentRefusal,
    RenewalPaymentTokenMessage,
    SignRenewalPaymentToken,
    VerifyRenewalPaymentToken,
} from './CheckoutRenewalPayment.js';
export type {
    RenewalPaymentOrder,
    RenewalPaymentTokenAccepted,
    RenewalPaymentTokenCheck,
    RenewalPaymentTokenClaims,
    RenewalPaymentTokenFailure,
    RenewalPaymentTokenRefused,
} from './CheckoutRenewalPayment.js';
// Charging the renewal card (#289) — the daily pass that collects a renewal order off-session.
export {
    ChargeRenewals,
    ClassifyRenewalCharge,
    DecideRenewalCharge,
    NextRenewalChargeDay,
    RENEWAL_CHARGE_SOURCE,
    RenewalCaptureDay,
    RenewalCaptureIdempotencyKey,
    RenewalChargeDays,
    RenewalChargeIdempotencyKey,
} from './RenewalCharging.js';
export type {
    ChargeRenewalsHooks,
    ChargeRenewalsInput,
    ChargeRenewalsOutput,
    RenewalChargeAttempt,
    RenewalChargeDecision,
    RenewalChargeFacts,
    RenewalChargeOutcome,
    RenewalChargeResultKind,
} from './RenewalCharging.js';
// Approved exceptions to payment-gated access (bizapps-orders#268).
export {
    ACCESS_OVERRIDE_AUTH,
    ACCESS_OVERRIDE_TASK_TYPE_CODE,
    AccessOverrideNotAppliedNote,
    ApplyAccessOverrideDecision,
    RecordAccessOverrideDecision,
    RequestAccessOverride,
    UserMayRequestAccessOverride,
} from './AccessOverride.js';
export type {
    AccessOverrideDecisionOutput,
    RecordAccessOverrideDecisionInput,
    RequestAccessOverrideInput,
    RequestAccessOverrideOutput,
} from './AccessOverride.js';
export {
    RecordAccessOverrideDecisionOperation,
    RequestAccessOverrideOperation,
    LoadAccessOverrideOperations,
} from './AccessOverrideOperations.js';
export {
    EntitlementAccessOverrideEntityServer,
    LoadEntitlementAccessOverrideEntityServer,
} from './EntitlementAccessOverrideEntityServer.js';
export { CheckEntitlementOperation, LoadCheckEntitlementOperation } from './CheckEntitlementOperation.js';
export { ListEntitlementsOperation, LoadListEntitlementsOperation } from './ListEntitlementsOperation.js';
export { CheckPersonEntitlement, ListPersonEntitlements, ASOF_FUTURE_TOLERANCE_MS } from './EntitlementRead.js';
export type {
    CheckEntitlementInput,
    CheckEntitlementOutput,
    ListEntitlementsInput,
    ListEntitlementsOutput,
    ListedEntitlement,
} from './EntitlementRead.js';

export {
    FormatGiftCardCode,
    GIFT_CARD_ALPHABET,
    GIFT_CARD_PRODUCT_TYPE_CODE,
    GiftCardLiability,
    IsGiftCardCode,
    IsGiftCardLine,
    PlanGiftCardIssuance,
    PlanGiftCardVoid,
    GiftCardReturnRefusal,
} from './GiftCardBehavior.js';
export type {
    GiftCardLineFacts,
    GiftCardOrderFacts,
    GiftCardPlan,
    GiftCardRefusal,
    PlannedGiftCard,
} from './GiftCardBehavior.js';
export { IssueGiftCards } from './GiftCardEngine.js';

export {
    AllocateBundlePrice,
    ChildQuantity,
    PlanBundleExpansion,
    PlanQuantityRipple,
    RollupTotal,
    SplitExactly,
} from './BundleBehavior.js';
export type {
    BundleComponent,
    BundleLineFacts,
    BundlePlan,
    BundlePricingMode,
    BundleRefusal,
    PlannedBundleChild,
    RippleChange,
    RippleChild,
} from './BundleBehavior.js';
export { ExpandBundleLines, RippleBundleQuantity } from './BundleEngine.js';
export type { BundleExpansionOutcome, ExpandableLine } from './BundleEngine.js';
export type { GiftCardOrder, GiftCardOrderLine, GiftCardOutcome } from './GiftCardEngine.js';

// Payment providers (D19/D37) — the pure edge arithmetic, the driver seam, and the drivers.
export {
    CurrencyExponent,
    ToMinorUnits,
    FromMinorUnits,
    VerifyWebhookSignature,
    HmacSha256Hex,
    SignaturesMatch,
    MapStripeIntentStatus,
    DecideWebhookAction,
    IsOutOfOrderIntentEvent,
    SETTLED_INTENT_STATUSES,
    SplitCapturedAmount,
    AchFeeEstimate,
    DecideSettlement,
} from './PaymentProviderBehavior.js';
export type {
    IntentStatus,
    SignatureVerification,
    WebhookAction,
    WebhookDecision,
    WebhookReasonCode,
    SettlementAction,
    SettlementDecision,
} from './PaymentProviderBehavior.js';

export { BasePaymentProvider, LoadBasePaymentProvider } from './BasePaymentProvider.js';
export type {
    PaymentProviderConfig,
    PaymentCredentials,
    CreateIntentRequest,
    CreateIntentResult,
    CaptureRequest,
    CaptureResult,
    RetrieveIntentRequest,
    RetrieveIntentResult,
    RefundRequest,
    RefundResult,
    UpdateIntentRequest,
    UpdateIntentResult,
    WebhookEvent,
    GatewayRefund,
    ListRefundsRequest,
    ListRefundsResult,
    GatewayCharge,
    GatewayChargeItem,
    ListChargeItemsRequest,
    ListChargeItemsResult,
    ListChargesRequest,
    ListChargesResult,
    RetrieveChargeRequest,
    RetrieveChargeResult,
    GatewayWebhookEndpoint,
    ListWebhookEndpointsResult,
    CreateProviderSubscriptionRequest,
    CreateProviderSubscriptionResult,
    CancelProviderSubscriptionRequest,
    CancelProviderSubscriptionResult,
    DescribeProviderSubscriptionResult,
    GatewaySubscriptionInvoice,
    ListProviderSubscriptionInvoicesResult,
    ProviderSubscriptionBillingState,
    CancelProviderSubscriptionOutcome,
    FindProviderSubscriptionsRequest,
    FindProviderSubscriptionsResult,
    GatewaySubscription,
    DescribeProviderPriceResult,
    GatewayPriceInterval,
} from './BasePaymentProvider.js';

export {
    StripePaymentProvider,
    LoadStripePaymentProvider,
    ToFormBody,
    AddCreatedRange,
    StripeRefundFromObject,
    StripeChargeFromObject,
    StripeChargeRefusal,
    StubDigest,
    OneIntervalLaterAsStripeCounts,
    OneYearLaterAsStripeCounts,
    StripePriceInterval,
    StripeSubscriptionFromObject,
    StripeCancelState,
    PlanStripeCancel,
    StripeSubscriptionBilling,
} from './StripePaymentProvider.js';
export {
    CheckPaymentWebhookEndpoints,
    CheckWebhookEndpointDrift,
    EndpointServesProvider,
} from './PaymentWebhookEndpointCheck.js';
export type { WebhookEndpointCheckResult } from './PaymentWebhookEndpointCheck.js';
export {
    FindChargeMismatches,
    ChargeMismatchDedupeKey,
    GatewayWindow,
    CreatedInWindow,
} from './ChargeReconciliation.js';
export type { ChargeMismatch, ChargeMismatchKind, ReconcilablePayment } from './ChargeReconciliation.js';
export {
    ReconcilePaymentProviderChargesOperation,
    LoadReconcilePaymentProviderChargesOperation,
    PROVIDER_CHARGE_MISMATCH_TYPE_CODE,
} from './ReconcilePaymentProviderChargesOperation.js';
export {
    CheckChargeForOrder,
    CheckProviderPaymentInput,
    ProviderPaymentIdempotencyKey,
    ProviderPaymentLineReason,
    PROVIDER_PAYMENT_ORDER_ORIGIN,
    MAX_PROVIDER_CHARGE_ID_LENGTH,
} from './ProviderPaymentOrder.js';
export type { ProviderPaymentRefusal, ProviderPaymentRefusalCode, ProviderPaymentOrderRequest, CheckedProviderPaymentRequest } from './ProviderPaymentOrder.js';
export {
    CreateOrderFromProviderPaymentOperation,
    CreateOrderFromGatewayCharge,
    LoadCreateOrderFromProviderPaymentOperation,
} from './CreateOrderFromProviderPaymentOperation.js';
export {
    ParseChargeMismatchDedupeKey,
    CheckChargeExceptionForOrder,
    CheckResolveChargeExceptionInput,
    ChargeExceptionResolutionNote,
} from './ChargeExceptionResolution.js';
export type {
    ChargeExceptionRow,
    ChargeExceptionTarget,
    ChargeExceptionRefusal,
    ChargeExceptionRefusalCode,
    ParsedChargeMismatchKey,
    ResolveChargeExceptionRequest,
    CheckedResolveChargeExceptionRequest,
} from './ChargeExceptionResolution.js';
export {
    ResolveChargeExceptionOperation,
    ResolveChargeException,
    UserCanClearFinanceExceptions,
    FINANCE_EXCEPTIONS_CLEAR_AUTH,
    LoadResolveChargeExceptionOperation,
} from './ResolveChargeExceptionOperation.js';
export type { BookExceptionCharge } from './ResolveChargeExceptionOperation.js';
export {
    BuyerFromCharge,
    ChooseProductForCharge,
    PriceMapLookup,
    SplitBuyerName,
    UnitPriceForCharge,
} from './UnmatchedChargeRules.js';
export type { ChargeBuyer, ProviderPriceMapRow, UnmatchedChargeUnresolved, UnmatchedChargeUnresolvedCode } from './UnmatchedChargeRules.js';
export {
    CreateOrderForUnmatchedCharge,
    IsUnmatchedCharge,
    LoadProviderPriceMap,
    PAYMENT_PROVIDER_PRICE_ENTITY,
} from './UnmatchedChargeOrders.js';
export type { UnmatchedChargeOutcome } from './UnmatchedChargeOrders.js';
export {
    BookProviderRefunds,
    PlanProviderRefundBooking,
    UnmatchedGatewayRefunds,
    PROVIDER_REFUND_NOT_BOOKED_TYPE_CODE,
} from './ProviderRefundBooking.js';
export type { HeldRefund, RefundBookingPlan, ProviderRefundOutcome } from './ProviderRefundBooking.js';
export { StripeACHPaymentProvider, LoadStripeACHPaymentProvider } from './StripeACHPaymentProvider.js';
export { BillComPaymentProvider, LoadBillComPaymentProvider } from './BillComPaymentProvider.js';
export { HubSpotPaymentsProvider, LoadHubSpotPaymentsProvider } from './HubSpotPaymentsProvider.js';
export { BaseInvoiceRail, LoadBaseInvoiceRail } from './BaseInvoiceRail.js';
export type {
    RailCustomerFacts,
    RailInvoiceLine,
    RailInvoiceFacts,
    RailInvoiceSnapshot,
    RailPaymentRecord,
    RailResult,
    InvoiceRailConfig,
} from './BaseInvoiceRail.js';
export {
    BuildInvoiceRail,
    ResolveInvoiceRail,
    FindInvoiceRailForCompany,
    FindInvoiceRailProviderID,
    ListInvoiceRailProviderIDs,
    ListPaymentSourceProviderIDs,
    InvoiceRailNotConfiguredError,
    INVOICE_RAIL_TYPE_CODES,
    PAYMENT_SOURCE_TYPE_CODES,
} from './InvoiceRailResolver.js';
export { BillComInvoiceRail, LoadBillComInvoiceRail, NormalizeReceivablePayment, BILLCOM_TRANSIENT } from './BillComInvoiceRail.js';
export {
    HubSpotPaymentsRail,
    LoadHubSpotPaymentsRail,
    NormalizeHubSpotPayment,
    HubSpotSetAsideReason,
    HUBSPOT_PAYMENT_PROPERTIES,
    HUBSPOT_TRANSIENT,
} from './HubSpotPaymentsRail.js';
export {
    HubSpotPaymentsGateway,
    UseHubSpotPaymentsGatewaySeams,
    DefaultHubSpotPaymentsGateway,
    HUBSPOT_PAYMENTS_OBJECT,
    HUBSPOT_PAYMENTS_FIRST_WATERMARK,
    type HubSpotPaymentsGatewaySeams,
} from './HubSpotPaymentsGateway.js';
export { BillComGateway, DefaultBillComGateway, UseBillComGatewaySeams, CurrentBillComGatewaySeams } from './BillComGateway.js';
export type { BillComGatewaySeams } from './BillComGateway.js';
export { BILLCOM_SIGNATURE_HEADER, SignBillComPayload, VerifyBillComSignature, ParseBillComWebhookEvent, IsPaymentRelevant } from './BillComWebhook.js';
export type { BillComWebhookEvent } from './BillComWebhook.js';
export {
    BuildExternalInvoicePayload,
    DecideInvoiceable,
    DecideCancel,
    ClassifyIssueFailure,
} from './ExternalInvoiceBehavior.js';
export type {
    BillingUnitKey,
    ExternalInvoiceStatus,
    ExternalInvoiceUnitFacts,
    ExternalInvoiceLine,
    ExternalInvoicePayload,
    InvoiceableDecision,
    InvoiceableCode,
    CancelCode,
} from './ExternalInvoiceBehavior.js';
export {
    IssueExternalInvoiceOperation,
    LoadIssueExternalInvoiceOperation,
    IssueOneUnit,
    ScheduleSupported,
    LoadExternalInvoiceForUnit,
    LoadExternalInvoicesByRef,
} from './IssueExternalInvoiceOperation.js';
export type { ExternalInvoiceRow, IssueUnitOptions } from './IssueExternalInvoiceOperation.js';
export { AdoptExternalInvoiceOperation, LoadAdoptExternalInvoiceOperation } from './AdoptExternalInvoiceOperation.js';
export { CancelExternalInvoiceOperation, LoadCancelExternalInvoiceOperation, paidOnUnit } from './CancelExternalInvoiceOperation.js';
export {
    GetExternalInvoicingWorklistOperation,
    LoadGetExternalInvoicingWorklistOperation,
    BuildExternalInvoicingWorklist,
} from './GetExternalInvoicingWorklistOperation.js';
export { SendExternalInvoicesOperation, LoadSendExternalInvoicesOperation } from './SendExternalInvoicesOperation.js';
export { PollExternalPaymentsOperation, LoadPollExternalPaymentsOperation } from './PollExternalPaymentsOperation.js';
export { ManualPaymentProvider, LoadManualPaymentProvider } from './ManualPaymentProvider.js';
export {
    StoredValuePaymentProvider,
    LoadStoredValuePaymentProvider,
} from './StoredValuePaymentProvider.js';
export type { StoredValueTarget } from './StoredValuePaymentProvider.js';

export {
    BaseSecretResolver,
    EnvironmentSecretResolver,
    LoadEnvironmentSecretResolver,
    PaymentProviderNotConfiguredError,
    ResolvePaymentProvider,
    LoadPaymentProviderConfig,
    BuildPaymentProvider,
    ResolvePaymentCredentials,
} from './PaymentProviderResolver.js';
export {
    ResolveCheckoutPublishableKey,
    ChooseCheckoutPublishableKey,
    StripeKeyModeOf,
} from './CheckoutPublishableKey.js';
export type {
    CheckoutPublishableKey,
    CheckoutPublishableKeyInputs,
    CheckoutPublishableKeySource,
    StripeKeyMode,
} from './CheckoutPublishableKey.js';

// Document delivery (§4.4) — the pure decisions, the channel seam, and the one shipped channel.
// Document-AGNOSTIC: nothing below knows what an invoice is, which is what makes it reusable for
// statements, dunning notices, order confirmations and receipts.
export { DecideDelivery, ResolveRecipients, BuildSubject, DeliveryIdempotencyKey } from './DeliveryBehavior.js';
export type {
    DeliveryChannelCode,
    DeliveryContact,
    DeliverableFacts,
    DeliveryVerdict,
    DeliveryDecision,
} from './DeliveryBehavior.js';
export { BaseDeliveryChannel, LoadBaseDeliveryChannel } from './BaseDeliveryChannel.js';
export type {
    DeliverableDocument,
    DeliveryAddressing,
    DeliveryResult,
    DeliveryContext,
} from './BaseDeliveryChannel.js';
export { EmailDeliveryChannel, LoadEmailDeliveryChannel } from './EmailDeliveryChannel.js';
export { ResolveDeliveryChannel, DeliveryChannelNotConfiguredError } from './DeliveryResolver.js';
export {
    LoadOrderDeliveryContacts,
    LoadOrderDeliveryHeader,
    LoadOrderStatus,
    LoadExternallyInvoiced,
    type OrderDeliveryHeader,
} from './DeliveryRecipientResolver.js';

export { HandlePaymentWebhook, MountPaymentWebhook } from './PaymentWebhookHandler.js';
export { DeliveryOutcomeFor, FindPriorDelivery, RecordWebhookDelivery } from './PaymentWebhookDeliveryLog.js';
export type {
    PriorDelivery,
    WebhookDeliveryOutcome,
    WebhookDeliveryReasonCode,
    WebhookDeliveryRecord,
} from './PaymentWebhookDeliveryLog.js';
export { OpenPaymentIntent, SUPPORTED_PAYMENT_CURRENCY } from './PaymentIntentService.js';
export type { OpenIntentRequest, OpenIntentResult } from './PaymentIntentService.js';
export { SettlePaymentForEvent } from './PaymentSettlement.js';
export type { SettlementOutcome } from './PaymentSettlement.js';
export {
    LoadAppliedAllocations,
    BuildUnapplyLines,
    CopyPaymentDetail,
    NextPaymentNumber,
    CreateReversingPayment,
} from './PaymentReversalFactory.js';
export type {
    ReversiblePayment,
    AppliedAllocation,
    PaymentReversalRequest,
    PaymentReversalResult,
} from './PaymentReversalFactory.js';
export type {
    WebhookRequest,
    WebhookResponse,
    WebhookHttpRequest,
    WebhookHttpResponse,
} from './PaymentWebhookHandler.js';

// Promotions (D70): the pure engine, the DB-backed resolution, and the qualifier plugin seam.
export { ApplyPromotions, ScreenPromotion, ValuePromotion } from '@mj-biz-apps/orders-entities';
export type {
    PromotionRule,
    PromotionContext,
    PromotionOutcome,
    RejectedPromotion,
    ApplyPromotionsResult,
    PromotionRejection,
    PromotionValueKind,
    StackingMode,
} from '@mj-biz-apps/orders-entities';
export {
    AuthorizeManualDiscount,
    BasePromotionQualifier,
    ManualDiscountAmount,
    LoadPromotionEngine,
    PromotionError,
    RunPromotions,
    WriteAdjustments,
} from '@mj-biz-apps/orders-entities';
// Charges (D71): the pure engine and the DB-backed resolution. Tax is a CHARGE, which is what
// makes multi-layer tax several rows rather than a special case.
export { ComputeCharges } from '@mj-biz-apps/orders-entities';
export type {
    ChargeBasis,
    ChargeCategory,
    ChargeRequest,
    ChargeAllocation,
    ComputedCharge,
    ChargeableLine,
    ComputeChargesResult,
} from '@mj-biz-apps/orders-entities';
export { ChargeError, RunCharges, SplitChargesByLine, WriteCharges } from '@mj-biz-apps/orders-entities';
export type { RequestedCharge } from '@mj-biz-apps/orders-entities';

// Tax resolution (D73, exemptions D72): address -> jurisdictions -> rates, minus the buyer's exemptions. The
// jurisdiction step is a SEAM — postal/city matching is enough for many deployments and is not
// rooftop-accurate, which is where a commercial provider earns its money.
export { BaseTaxJurisdictionResolver, DefaultTaxJurisdictionResolver, LoadTaxResolver, ResolveTax } from '@mj-biz-apps/orders-entities';
export type { TaxAddress, ResolvedTaxLayer, TaxResolutionResult } from '@mj-biz-apps/orders-entities';

export type {
    ManualDiscountRequest,
    PromotableLine,
    PromotionApplication,
    PromotionQualificationContext,
    PromotionRunResult,
    RunPromotionsInput,
} from '@mj-biz-apps/orders-entities';
export type { ApplyAccountCreditInput, ApplyAccountCreditOutput } from './ApplyAccountCreditOperation.js';

export { OrdersSettings, ORDERS_SETTING } from './OrdersSettings.js';

export { OrderEntityServer, LoadOrderEntityServer } from './OrderEntityServer.js';
export { EntitlementGrantEntityServer, GrantChangedFields, LoadEntitlementGrantEntityServer, type GrantChangedField } from './EntitlementGrantEntityServer.js';
// A term's days, each covered in full in the business zone: the instants a term grant and the evaluator read.
export { TermDayEnd, TermDayStart, TermGrantWindow, type TermDay } from './TermGrantWindow.js';
// Every Orders alert Task is assigned to the holders of the AlertTaskRole role.
export {
    ALERT_SWEEP_BATCH,
    ALERT_SWEEP_EVERY_MINUTES,
    AlertSweepDue,
    AssignAlertTask,
    AssignUnassignedAlertTasks,
    ORDERS_ALERT_TASK_PREFIX,
    type AlertTaskAssignmentOutcome,
} from './AlertTaskAssignment.js';
export {
    GetCheckoutAccessStatus,
    SummarizeAccessDeliveries,
    type CheckoutAccessState,
    type CheckoutAccessStatusResult,
} from './CheckoutAccessStatus.js';
export {
    OrdersOutboundConsumer,
    RecordOutboundEvent,
    DispatchOutboundDeliveries,
    RegisteredOutboundConsumers,
    HasOutboundConsumers,
    NextOutboundAttempt,
    EnvelopeFor,
    OUTBOUND_EVENT_ENTITY,
    OUTBOUND_DELIVERY_ENTITY,
    OUTBOUND_DELIVERY_DEADLINE_MS,
    OUTBOUND_RETRY_MINUTES,
    OUTBOUND_LEASE_MS,
    type OutboundEventType,
    type OutboundEventEnvelope,
    type RecordOutboundEventInput,
    type DispatchOutboundInput,
    type DispatchOutboundOutput,
} from './OutboundEvents.js';
export {
    OrderLineEntityServer,
    LoadOrderLineEntityServer,
    ORDER_LINE_CROSS_ENTITY_POLICY,
    registerOrderLineCrossEntityPolicy,
    type OrderLineParentOrderFact,
} from './OrderLineEntityServer.js';

// Invoicing (D-INV): an invoice is a PRESENTATION of an order, never a record. The decisions are in
// InvoiceBehavior, the reads in InvoiceBuilder, the strings in InvoiceDisplay, and the markup lives
// in an MJ Template so it can be changed without a deploy.
export {
    AttributeByLine,
    BuildAmountChangeCreditMemo,
    BuildDocuments,
    BuildLadder,
    BuildRows,
    CanRender,
    DaysBetween,
    DeriveDocumentKind,
    DiscountTotalOf,
    DocumentNumber,
    DueDateFor,
    ImplicitInstalment,
    InstalmentDocumentNumber,
    LineDiscountOf,
    ListAmountOf,
    ListSubtotalOf,
    PaymentStatusLabel,
    SpreadAcrossCompanies,
    TermsLabel,
} from './InvoiceBehavior.js';
export type {
    AmountChangeMemoFacts,
    CreditMemoApplicationFacts,
    DocumentKind,
    InvoiceAdjustmentFacts,
    InvoiceChargeFacts,
    InvoiceCreditFacts,
    InvoiceDocument,
    InvoiceInstalmentFacts,
    InvoiceIssuerFacts,
    InvoiceLineFacts,
    InvoiceOrderFacts,
    InvoicePartyFacts,
    InvoicePaymentFacts,
    InvoiceRow,
    LadderRow,
} from './InvoiceBehavior.js';

export { BuildCreditMemoDocuments, BuildInvoiceDocuments, OrderCredits, ReturnScheduleCredits } from './InvoiceBuilder.js';
export type { InvoiceBuildResult } from './InvoiceBuilder.js';

export { DecorateInvoice, DuePhrase, FormatDate, FormatMoney, FormatQuantity } from './InvoiceDisplay.js';
export type { DisplayInvoice, DisplayLadderRow, DisplayOptions, DisplayRow } from './InvoiceDisplay.js';
export { ToISODate } from './InvoiceBuilder.js';

// The app's lookup cache (D36/D37). Payment types, provider types, terms and charge types are read
// on nearly every write path and change a few times a year — a per-call RunView naming one column
// looks careful and is really a silent dependency on CodeGen having run.
export { OrdersEngine, LoadOrdersEngine } from '@mj-biz-apps/orders-entities';

// The order lifecycle (D8/D53): the legal statuses, the legal MOVES between them, and what each one
// permits. The DB CHECK enforces the set and never enforced the moves.
// The lifecycle table moved DOWN to @mj-biz-apps/orders-entities so the browser enforces the same
// moves the server does — it is pure logic with no database and no provider, and a hand-copied
// approximation in the UI is exactly how the two ends drift. Re-exported here unchanged so every
// existing server-side importer keeps working.
export {
    CanTransition,
    CountsTowardReceivable,
    IsBooked,
    IsDeliverable,
    IsEditable,
    IsOrderStatus,
    IsTerminal,
    NextStatuses,
    ORDER_STATUSES,
} from '@mj-biz-apps/orders-entities';
export type { OrderStatus, TransitionVerdict } from '@mj-biz-apps/orders-entities';

// Payment terms (D83): when an order is due, resolved once at confirm and STORED — nothing
// populated OrderHeader.DueDate before, so the collections worklist returned nothing, ever.
export { AddDays, BestCustomerTerms, CustomerTermsApply, ResolveDueDate } from './PaymentTermsBehavior.js';
export type { CustomerTermsFacts, TermsFacts, TermsResolution, TermsResolutionInput, TermsSource } from './PaymentTermsBehavior.js';

export { EntitlementGrantClaimDriver, LoadEntitlementGrantClaimDriver } from './EntitlementGrantClaimDriver.js';
export { GuestOrderClaimDriver, LoadGuestOrderClaimDriver } from './GuestOrderClaimDriver.js';
export { resolvePersonID } from './claimDriverHelpers.js';
export { ResolvePersonByEmail, ChoosePersonForEmail, NormalizePersonEmail, MAX_PERSON_EMAIL_LENGTH, type PersonCandidate, type ResolvePersonByEmailResult } from './PersonByEmail.js';
export { CheckoutSessionService } from './CheckoutSessionService.js';
export {
    CheckoutAccountStep,
    EnsureCheckoutAccount,
    SetCheckoutAccountPassword,
    ResolveCheckoutAccountStep,
    HasCheckoutAccountStep,
    MAX_CHECKOUT_PASSWORD_ATTEMPTS,
    MAX_CHECKOUT_PASSWORD_LENGTH,
    DEFAULT_CHECKOUT_PASSWORD_WINDOW_MINUTES,
    DEFAULT_CHECKOUT_ACCOUNT_HOST_TIMEOUT_SECONDS,
    type CheckoutAccountContext,
    type CheckoutAccountOutcome,
    type CheckoutAccountHostOutcome,
    type CheckoutAccountResult,
    type CheckoutAccountStatus,
    type CheckoutAccountResponse,
    type CheckoutConfirmationView,
    type CheckoutPasswordResult,
} from './CheckoutAccountStep.js';
export {
    BaseCheckoutMemberDiscountResolver,
    CheckoutMemberDiscountNotConfiguredError,
    ResolveCheckoutMemberDiscountResolver,
    IsRegisteredMemberPromotionCode,
    DEFAULT_TYPED_CODE_PRECEDENCE,
} from './CheckoutMemberDiscountResolver.js';
export type {
    CheckoutMemberDiscountContext,
    CheckoutMemberDiscountDecision,
    CheckoutTypedCodePrecedence,
    CheckoutTypedPromotionCodeContext,
} from './CheckoutMemberDiscountResolver.js';
export {
    CHECKOUT_CAPTURE_RETRY_WINDOW_MS,
    CHECKOUT_CAPTURE_TERMINAL_LOG_MARKER,
    isCaptureRefusalRetryable,
    isTerminalCapturePrecheck,
    webhookEventExceedsRetryWindow,
} from './checkoutCaptureRetry.js';
export {
    OUTBOUND_DEAD_LETTER_LOG_MARKER,
    OpenProviderSubscriptionAlerts,
    ReadOpenProviderSubscriptionAlerts,
    PROVIDER_SUBSCRIPTION_ALERT_LOG_MARKER,
    ProviderSubscriptionAlertName,
    raiseCheckoutCaptureTerminalAlert,
    raiseCheckoutSettledNotBookedAlert,
    raiseOutboundDeadLetterAlert,
    raiseProviderSubscriptionAlert,
} from './checkoutCaptureAlert.js';
// The post-payment step record, its review queue and operator replay (#326).
export { CheckoutStepLog, STALE_RUNNING_MINUTES } from './CheckoutStepLog.js';
export type { CheckoutStepAttempt, CheckoutStepName, CheckoutStepSource, CheckoutStepStatus } from './CheckoutStepLog.js';
export { ReplayCheckoutStepOperation, LoadReplayCheckoutStepOperation, CHECKOUT_REPLAY_AUTH } from './ReplayCheckoutStepOperation.js';
export { FreeOrderGate, IsSystemFreeOrderWrite, MarkSystemFreeOrder, WithSystemFreeOrder } from './FreeOrderAuthority.js';
export type {
    AttendeeInput,
    CheckoutAttendeeInput,
    CheckoutBillingAddressInput,
    CheckoutLineExtensionData,
    CheckoutLineInput,
    CheckoutLineSummary,
    InitSessionResult,
    RenewalPaymentSummary,
    UpdateDraftResult,
    CompleteCheckoutResult,
    OpenSessionPaymentIntentResult,
    BookCheckoutPaymentResult,
} from './CheckoutSessionService.js';
export { ToIsoCountryCode } from './VatLocationEvidence.js';
export type { CheckoutLocationEvidence } from './VatLocationEvidence.js';
// The host seam for refusing a checkout (#323): subclass and register `CheckoutPrePurchaseCheck`.
export { ALREADY_SUBSCRIBED_REASON, CheckoutPrePurchaseCheck, RunPrePurchaseChecks } from './CheckoutPrePurchaseCheck.js';
export type {
    CheckoutRefusal,
    PrePurchaseContext,
    PrePurchaseLine,
    PrePurchaseRefusal,
    PrePurchaseVerdict,
} from './CheckoutPrePurchaseCheck.js';

// SQL boundary guards — the sanctioned escaping/validation helpers for remote-caller input
// (see the repo CLAUDE.md "SQL Safety" rule). Exported so the Server package's edge can use
// the same audited helpers rather than hand-rolling its own.
export { EscapeText, InvalidOperationInputError, RequireDate, RequireOptionalUUID, RequireUUID, RequireUUIDs } from './sql-guards.js';

// The calendar-day rule for records that carry a `date` column (#209). Exported for the same
// reason as the guards above: the edge should reach for the audited helper, not re-derive it.
export { CalendarDayOrToday } from './calendar-day.js';

// The integration harness's test seam (#947) is NOT exported here: it lives on the `./testing` subpath.

// ═══ Shipping Engine (v2 Omnibus: 6 tables, 6 carrier drivers, MJ: Credentials, OutboundEvent) ═══
export {
    BaseShippingProvider,
    ClearCarrierTokenCache,
    GetCachedCarrierToken,
    SetCachedCarrierToken,
    ShippingFetch,
    UseShippingHttpFetch,
} from './BaseShippingProvider.js';
export type {
    AddressValidationResult,
    CancelLabelRequest,
    CancelLabelResult,
    CanonicalShipmentEventCode,
    CarrierTrackingEvent,
    CreateLabelRequest,
    CreateLabelResult,
    DHLExpressCredentialValues,
    EasyPostCredentialValues,
    FedExCredentialValues,
    ParsedShippingWebhook,
    ReferenceLookupResult,
    ShipmentPackage,
    ShippingCredentialValues,
    ShippingDriverCapabilities,
    ShippingEnvironment,
    ShippingErrorCode,
    ShippingHttpFetch,
    ShippingLabelFormat,
    ShippingProviderAccountConfig,
    ShippingWeightUnit,
    TrackingResult,
    UPSCredentialValues,
    USPSCredentialValues,
} from './BaseShippingProvider.js';
export {
    BuildClaimLabelLeaseSQL,
    BuildTrackingUrl,
    ComputeHmacSha256Base64,
    ComputeHmacSha256Hex,
    ComputeWeeklyRemaining,
    DefaultLabelFormatForCarrier,
    DeterministicEventKey,
    EnvironmentMismatchReason,
    FindSecretKeyInConfigJSON,
    LinesNowFulfilled,
    NextShipmentStatus,
    SanitizeShippingError,
    SHIPMENT_STATUS_SEQUENCE,
    ShippingAccountSelector,
    StartOfISOWeekUTC,
    SummarizeLineShipmentQuantities,
    SupportedLabelFormatsForCarrier,
    TERMINAL_SHIPMENT_STATUSES,
    TimingSafeStringEqual,
    VerifyHmacSha256,
} from './ShippingBehavior.js';
export type {
    FulfillableOrderLineFacts,
    OrderShipmentStatus,
    SelectableShippingAccount,
    SelectableShippingProvider,
    ShipmentEventTypeTransitionFacts,
    ShipmentLineQuantityFacts,
    ShipmentPossessionFacts,
} from './ShippingBehavior.js';
export { FedExShippingProvider, LoadFedExShippingProvider } from './FedExShippingProvider.js';
export { UPSShippingProvider, LoadUPSShippingProvider } from './UPSShippingProvider.js';
export { USPSShippingProvider, LoadUSPSShippingProvider } from './USPSShippingProvider.js';
export { DHLExpressShippingProvider, LoadDHLExpressShippingProvider } from './DHLExpressShippingProvider.js';
export { EasyPostShippingProvider, LoadEasyPostShippingProvider } from './EasyPostShippingProvider.js';
export { ManualShippingProvider, LoadManualShippingProvider } from './ManualShippingProvider.js';
export {
    ResolveShippingDriver,
    ShippingProviderNotConfiguredError,
    UseShippingCredentialLoader,
    type ResolvedShippingDriver,
    type ShippingCredentialLoader,
} from './ShippingProviderResolver.js';
export {
    LoadShippingEntityServers,
    ORDER_SHIPMENT_ENTITY,
    ORDER_SHIPMENT_LINE_ENTITY,
    OrderShipmentEntityServer,
    OrderShipmentLineEntityServer,
    SHIPPING_PROVIDER_ACCOUNT_ENTITY,
    ShippingProviderAccountEntityServer,
} from './ShippingEntityServers.js';
export {
    CancelOrderShipments,
    CancelShipment,
    CreateShipmentLabels,
    GetShipmentDocuments,
    IngestCarrierEvents,
    PACKING_SLIP_TEMPLATE_NAME,
    PlanShipments,
    PlanShipmentsOnConfirm,
    PollShipmentTracking,
    RaiseShipmentExceptionTask,
    RecordManualShipmentEvent,
    RenderPackingSlipTemplate,
    type PackingSlipLineView,
    RetryShipmentLabels,
    SHIPMENT_EXCEPTION_TASK_TYPE_CODE,
    UseShippingFileStorage,
    type ShippingFileStorageAdapter,
    type StoredShippingFile,
} from './ShipmentService.js';
export {
    HandleShippingWebhook,
    MountShippingWebhook,
    type HandleShippingWebhookResult,
    type ShippingWebhookRequest,
    type ShippingWebhookResponse,
} from './ShippingWebhookHandler.js';
export {
    CancelShipmentOperation,
    CreateShipmentLabelsOperation,
    GetShipmentDocumentsOperation,
    LoadShippingOperations,
    PlanShipmentsOperation,
    PollShipmentTrackingOperation,
    RecordShipmentEventOperation,
    RetryShipmentLabelsOperation,
} from './ShippingOperations.js';

// ═══ Standing Orders (v2 Omnibus: Product.EditionNumber, 3 tables, line overrides, 3 payment modes) ═══
export {
    StandingOrderBehavior,
    ValidateLineDateNarrowing,
    ValidateStandingOrderPaymentMode,
} from './StandingOrderBehavior.js';
export type {
    EditionProductFacts,
    EffectiveStandingOrderLine,
    ExistingFulfillmentFacts,
    QualifyingEditionsOutcome,
    StandingOrderGroupKeyFacts,
    StandingOrderHeaderWindowFacts,
    StandingOrderHoldReason,
    StandingOrderLineOverrideFacts,
    StandingOrderPauseSource,
    StandingOrderPaymentFacts,
    StandingOrderPaymentMode,
    StandingOrderSkipReason,
    StandingOrderStatus,
} from './StandingOrderBehavior.js';
export {
    LoadStandingOrderEntityServers,
    STANDING_ORDER_ENTITY,
    STANDING_ORDER_FULFILLMENT_ENTITY,
    STANDING_ORDER_LINE_ENTITY,
    StandingOrderEntityServer,
    StandingOrderLineEntityServer,
} from './StandingOrderEntityServers.js';
export {
    GIFT_CARD_SIGNATURE_MAX_LENGTH,
    GIFT_MESSAGE_MAX_LENGTH,
    NormalizeGiftText,
    PropagateStandingOrderGiftNotes,
    ResolveEffectiveGiftNote,
} from '@mj-biz-apps/orders-entities';
export type {
    EffectiveGiftNote,
    GiftNoteFields,
    PropagatedOrderGiftNotes,
    StandingOrderGiftPropagationItem,
} from '@mj-biz-apps/orders-entities';

export {
    LoadStandingOrderOperations,
    PauseStandingOrdersForSignalOperation,
    RaiseStandingOrderReviewTask,
    ResolveStandingOrderHoldOperation,
    RunStandingOrdersOperation,
    STANDING_ORDER_REVIEW_TASK_TYPE_CODE,
} from './StandingOrderOperations.js';

// ═══ Unified Inbox Notifications (Wave 4) ═══
export {
    IsNewlyWaiting,
    IsWaitingDisposition,
    ORDERS_APPLICATION_ID,
    PAYMENT_NEEDS_REVIEW_NOTIFICATION_TYPE,
    PAYMENT_REVIEW_LOCATION,
    PaymentReviewNotification,
    SendPaymentReviewNotices,
} from './PaymentReviewNotices.js';
export type {
    ExtendedSendNotificationParams,
    OrdersNotificationPriority,
    PaymentReviewItem,
    PaymentReviewSend,
    WaitingDisposition,
} from './PaymentReviewNotices.js';
export {
    APPROVAL_OUTCOME_NOTIFICATION_TYPE,
    BuildApprovalOutcomeNotification,
    SendApprovalOutcomeNotice,
} from './ApprovalOutcomeNotices.js';
export type {
    ApprovalOutcomeDecision,
    ApprovalOutcomeKind,
    ApprovalOutcomeNoticeInput,
    ApprovalOutcomeSend,
    ApprovalOutcomeSendResult,
} from './ApprovalOutcomeNotices.js';
