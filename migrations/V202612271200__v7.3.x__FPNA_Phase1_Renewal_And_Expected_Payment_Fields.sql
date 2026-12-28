-- =============================================================================
-- V202612271200 — Subscription cancel-at-period-end, renewal payment schedule
--                 retention, and expected payment date fields on orders and
--                 installments (golive #547, #554, #565)
-- =============================================================================
-- Adds three additive sets of fields used by Orders and FP&A cash forecasting:
--
--   1. Subscription cancel-at-period-end (#547):
--      - Subscription.CancelAtPeriodEnd (BIT NOT NULL DEFAULT 0)
--      - Subscription.CancelNoticeDate (DATE NULL)
--      - Subscription.CancelNoticeReason (NVARCHAR(500) NULL)
--      Lets finance record a customer's cancellation notice while keeping the
--      contract's auto-renew terms intact. Automated renewal spawning skips
--      subscriptions marked CancelAtPeriodEnd = 1.
--
--   2. Subscription payment schedule retention (#554):
--      - Subscription.RetainPaymentScheduleOnRenewal (BIT NOT NULL DEFAULT 0)
--      - OrderCompanyPolicy.DefaultRetainPaymentScheduleOnRenewal (BIT NOT NULL DEFAULT 0)
--      Marks subscriptions whose future renewals should retain their prior
--      order's multi-installment payment schedule shape.
--
--   3. Expected payment dates from remittances / scheduled payments (#565):
--      - OrderHeader.ExpectedPaymentDate, ExpectedPaymentSource, ExpectedPaymentNote
--      - OrderHeaderPaymentSchedule.ExpectedPaymentDate, ExpectedPaymentSource, ExpectedPaymentNote
--      Allows AR staff to record an expected payment date from a customer
--      remittance notice or scheduled payment without changing invoice due dates.
--      Cleared automatically when the order or installment balance reaches zero.
--      (Who changed it and when is already tracked by MemberJunction's RecordChange audit log.)
--
-- RUN CODEGEN AFTER THIS (pnpm run mj:migrate -> pnpm run mj:codegen ->
-- scripts/append-codegen.sh) so the entity fields, views, CRUD procs, and
-- generated TypeScript subclasses include these columns.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Subscription: CancelAtPeriodEnd, CancelNoticeDate, CancelNoticeReason,
--    RetainPaymentScheduleOnRenewal
-- -----------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[Subscription]
    ADD [CancelAtPeriodEnd] BIT NOT NULL CONSTRAINT [DF_Subscription_CancelAtPeriodEnd] DEFAULT 0,
        [CancelNoticeDate] DATE NULL,
        [CancelNoticeReason] NVARCHAR(500) NULL,
        [RetainPaymentScheduleOnRenewal] BIT NOT NULL CONSTRAINT [DF_Subscription_RetainPaymentScheduleOnRenewal] DEFAULT 0;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'True when the customer has given notice that this subscription will cancel at the end of its current term. Keeps the subscription active through its paid term while preventing automated renewal spawning and excluding future renewals from cash forecasts.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Subscription',
    @level2type = N'COLUMN', @level2name = N'CancelAtPeriodEnd';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Date the customer gave notice to cancel at period end.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Subscription',
    @level2type = N'COLUMN', @level2name = N'CancelNoticeDate';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional reason recorded when a subscription is marked Cancel at Period End.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Subscription',
    @level2type = N'COLUMN', @level2name = N'CancelNoticeReason';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'True when renewals of this subscription should retain the prior order''s multi-installment payment schedule proportions and timing.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'Subscription',
    @level2type = N'COLUMN', @level2name = N'RetainPaymentScheduleOnRenewal';
GO

-- -----------------------------------------------------------------------------
-- 2. OrderCompanyPolicy: DefaultRetainPaymentScheduleOnRenewal
-- -----------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[OrderCompanyPolicy]
    ADD [DefaultRetainPaymentScheduleOnRenewal] BIT NOT NULL CONSTRAINT [DF_OrderCompanyPolicy_DefaultRetainPaymentScheduleOnRenewal] DEFAULT 0;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Default value applied to Subscription.RetainPaymentScheduleOnRenewal for new subscriptions created under this company.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderCompanyPolicy',
    @level2type = N'COLUMN', @level2name = N'DefaultRetainPaymentScheduleOnRenewal';
GO

-- -----------------------------------------------------------------------------
-- 3. OrderHeader: ExpectedPaymentDate fields (#565)
-- -----------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[OrderHeader]
    ADD [ExpectedPaymentDate] DATE NULL,
        [ExpectedPaymentSource] NVARCHAR(30) NULL
            CONSTRAINT [CK_OrderHeader_ExpectedPaymentSource]
            CHECK ([ExpectedPaymentSource] IS NULL OR [ExpectedPaymentSource] IN (N'Remittance', N'ScheduledPayment', N'Other')),
        [ExpectedPaymentNote] NVARCHAR(500) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Expected cash receipt date recorded from a customer remittance notice or scheduled payment. Used by cash forecasting in place of standard days-to-pay without altering the invoice due date. Cleared automatically when the order balance reaches zero.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeader',
    @level2type = N'COLUMN', @level2name = N'ExpectedPaymentDate';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Source of ExpectedPaymentDate: Remittance, ScheduledPayment, or Other.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeader',
    @level2type = N'COLUMN', @level2name = N'ExpectedPaymentSource';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeader',
    @level2type = N'COLUMN', @level2name = N'ExpectedPaymentNote';
GO

-- -----------------------------------------------------------------------------
-- 4. OrderHeaderPaymentSchedule: ExpectedPaymentDate fields (#565)
-- -----------------------------------------------------------------------------
ALTER TABLE [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule]
    ADD [ExpectedPaymentDate] DATE NULL,
        [ExpectedPaymentSource] NVARCHAR(30) NULL
            CONSTRAINT [CK_OrderHeaderPaymentSchedule_ExpectedPaymentSource]
            CHECK ([ExpectedPaymentSource] IS NULL OR [ExpectedPaymentSource] IN (N'Remittance', N'ScheduledPayment', N'Other')),
        [ExpectedPaymentNote] NVARCHAR(500) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Expected cash receipt date recorded for this installment from a customer remittance notice or scheduled payment. Used by cash forecasting without altering DueDate. Cleared automatically when the installment balance reaches zero.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeaderPaymentSchedule',
    @level2type = N'COLUMN', @level2name = N'ExpectedPaymentDate';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Source of ExpectedPaymentDate for this installment: Remittance, ScheduledPayment, or Other.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeaderPaymentSchedule',
    @level2type = N'COLUMN', @level2name = N'ExpectedPaymentSource';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Optional note explaining the remittance notice or payment confirmation behind ExpectedPaymentDate.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeaderPaymentSchedule',
    @level2type = N'COLUMN', @level2name = N'ExpectedPaymentNote';
GO
