-- =============================================================================
-- V202611301710 — Which order lines an instalment bills (golive #505)
-- =============================================================================
-- An instalment invoice splits its amount across every line of the order pro
-- rata, and on an order with lines from several companies it first splits the
-- instalment between those companies by their share of the order. A contract
-- that ties payments to products cannot be entered: "half of each licence fee
-- with the first quarter's service fee, the other half on a later date, the
-- service fee quarterly after that" bills every product on every instalment,
-- and puts part of each service invoice in the licence company's books.
--
-- What this file does:
--   1. InstalmentLineAllocation: for an instalment whose lines the contract
--      names, one row per order line holding the gross amount it bills of that
--      line. An instalment with no rows bills what is left of the lines pro
--      rata, as before.
--   2. trg_InstalmentLineAllocation_Frozen: once the instalment is invoiced its
--      allocation is history (InstalmentLineBilling records what it billed),
--      so rows of an invoiced, paid or written-off instalment cannot be added,
--      changed or deleted.
--   3. OrderHeaderPaymentSchedule.InvoiceText: what an instalment's invoice
--      prints in place of the standard wording. Description is restated as the
--      internal note it is used as.
--   4. OrderLine.InvoiceText: the same for the row a line prints on the invoice
--      of an order billed as a whole.
--
-- The rows of an instalment go with it: the schedule foreign key cascades, so
-- replacing or deleting a scheduled instalment needs no second delete. The
-- order-line foreign key does not cascade; the server deletes a removed line's
-- allocations with the line's other dependents.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. InstalmentLineAllocation
-- -----------------------------------------------------------------------------
CREATE TABLE [${flyway:defaultSchema}].[InstalmentLineAllocation] (
    [ID] UNIQUEIDENTIFIER NOT NULL DEFAULT NEWSEQUENTIALID(),
    [OrderHeaderPaymentScheduleID] UNIQUEIDENTIFIER NOT NULL,
    [OrderLineID] UNIQUEIDENTIFIER NOT NULL,
    [Amount] DECIMAL(18,2) NOT NULL,
    [Percent] DECIMAL(9,4) NULL,
    CONSTRAINT [PK_InstalmentLineAllocation] PRIMARY KEY ([ID]),
    CONSTRAINT [FK_InstalmentLineAllocation_OrderHeaderPaymentSchedule] FOREIGN KEY ([OrderHeaderPaymentScheduleID])
        REFERENCES [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule]([ID]) ON DELETE CASCADE,
    CONSTRAINT [FK_InstalmentLineAllocation_OrderLine] FOREIGN KEY ([OrderLineID])
        REFERENCES [${flyway:defaultSchema}].[OrderLine]([ID]),
    CONSTRAINT [UQ_InstalmentLineAllocation_Schedule_Line] UNIQUE ([OrderHeaderPaymentScheduleID], [OrderLineID]),
    CONSTRAINT [CK_InstalmentLineAllocation_Amount] CHECK ([Amount] > 0),
    CONSTRAINT [CK_InstalmentLineAllocation_Percent] CHECK ([Percent] IS NULL OR ([Percent] > 0 AND [Percent] <= 100))
);
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'Which order lines an instalment bills, when the contract ties the payment to specific products. One row per instalment and line. An instalment with rows bills exactly those amounts, and they must add up to the instalment; an instalment with none bills what is left of the order''s lines pro rata. Written with the schedule through Orders.ReplacePaymentSchedule. Once the instalment is invoiced the rows are history: InstalmentLineBilling records what it billed.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'The instalment.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation',
    @level2type = N'COLUMN', @level2name = N'OrderHeaderPaymentScheduleID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'The line of the same order that the instalment bills.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation',
    @level2type = N'COLUMN', @level2name = N'OrderLineID';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'How much of the line the instalment bills, tax and charges included. This is what is invoiced.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation',
    @level2type = N'COLUMN', @level2name = N'Amount';
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'The percent of the line the user entered, when the allocation was entered as a percent. Shown beside the amount and never used to bill.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'InstalmentLineAllocation',
    @level2type = N'COLUMN', @level2name = N'Percent';
GO


-- -----------------------------------------------------------------------------
-- 2. trg_InstalmentLineAllocation_Frozen
-- -----------------------------------------------------------------------------
-- Refuses with THROW alone (V202610091200 explains why a ROLLBACK in a trigger
-- breaks every save made through MemberJunction). CodeGen's __mj_UpdatedAt
-- trigger does not exist yet when this runs; the guard names it so its nested
-- UPDATE is skipped once it does, as trg_InstalmentLineBilling_Immutable does.
CREATE TRIGGER [${flyway:defaultSchema}].[trg_InstalmentLineAllocation_Frozen]
ON [${flyway:defaultSchema}].[InstalmentLineAllocation]
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF TRIGGER_NESTLEVEL(OBJECT_ID('[${flyway:defaultSchema}].[trgUpdateInstalmentLineAllocation]')) > 0 RETURN;

    SET NOCOUNT ON;
    IF NOT EXISTS (SELECT 1 FROM inserted) AND NOT EXISTS (SELECT 1 FROM deleted) RETURN;

    IF EXISTS (
        SELECT 1
        FROM (SELECT [OrderHeaderPaymentScheduleID] FROM inserted
              UNION ALL
              SELECT [OrderHeaderPaymentScheduleID] FROM deleted) AS touched
        JOIN [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule] AS s
          ON s.[ID] = touched.[OrderHeaderPaymentScheduleID]
        WHERE s.[Status] IN (N'Invoiced', N'Paid', N'WrittenOff')
    )
        THROW 51034, 'This instalment has been invoiced, so the lines it is allocated to cannot be changed. What it billed each line is recorded with the invoice.', 1;
END;
GO


-- -----------------------------------------------------------------------------
-- 3. OrderHeaderPaymentSchedule.InvoiceText
-- -----------------------------------------------------------------------------
-- What the instalment's invoice prints in place of the standard "Installment 2
-- of 4" wording. Description stays an internal note and is never printed.
ALTER TABLE [${flyway:defaultSchema}].[OrderHeaderPaymentSchedule]
    ADD [InvoiceText] NVARCHAR(500) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'What the invoice for this instalment prints in place of the standard "Installment 2 of 4" wording, exactly as written: the label in the totals of our document and the whole text of the line sent to the external invoicing rail. Empty means the standard wording. Not used when the order has a single instalment, which is invoiced line by line. Cannot change once the instalment is invoiced.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeaderPaymentSchedule',
    @level2type = N'COLUMN', @level2name = N'InvoiceText';
GO

-- Description was described as the text printed on the invoice, and never was:
-- nothing printed it. It is shown inside the app only, so its description says so.
EXEC sp_updateextendedproperty
    @name = N'MS_Description',
    @value = N'What this instalment is for (e.g. "Year 2 of 3"), shown on the order and the billing worklist. An internal note: the invoice does not print it. InvoiceText is what the invoice prints.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderHeaderPaymentSchedule',
    @level2type = N'COLUMN', @level2name = N'Description';
GO


-- -----------------------------------------------------------------------------
-- 4. OrderLine.InvoiceText
-- -----------------------------------------------------------------------------
-- The same idea for an order billed as a whole, where the invoice prints one
-- row per line. Description stays what it was: text printed after the product
-- name.
ALTER TABLE [${flyway:defaultSchema}].[OrderLine]
    ADD [InvoiceText] NVARCHAR(500) NULL;
GO

EXEC sp_addextendedproperty
    @name = N'MS_Description',
    @value = N'What the invoice prints for this line, exactly as written, in place of the product name, SKU, description and service period: on our document and as the text of the line sent to the external invoicing rail. Empty means the standard wording. The components of a bundle still print beneath their parent. Credit memos print the product name.',
    @level0type = N'SCHEMA', @level0name = N'${flyway:defaultSchema}',
    @level1type = N'TABLE',  @level1name = N'OrderLine',
    @level2type = N'COLUMN', @level2name = N'InvoiceText';
GO


-- =============================================================================
-- CODEGEN OUTPUT — GENERATED CODE BELOW THIS LINE. DO NOT EDIT BY HAND.
-- =============================================================================
