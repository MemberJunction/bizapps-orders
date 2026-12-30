/**
 * PaymentHeader server subclass — books the PROCESSING FEE when a payment is captured (plan D18).
 *
 * WHAT THIS BOOKS, AND WHY IT IS ONLY THE FEE
 * Capture used to book the whole cash leg here: `Dr Cash / Dr Fee / Cr AR` against the receiving
 * company. That was wrong as soon as an order carried another company's product — it credited the
 * collector's receivable for money the collector was never owed, and left the owner's receivable
 * open forever. Balanced, posted, and invisible (D13; intercompany-balancing.md §1).
 *
 * The cash and receivable sides moved to `PaymentLineEntityServer`, because ALLOCATION is the
 * earliest point at which the owning companies are known at all. A capture says how much cash
 * arrived; only an allocation says whose revenue it settles.
 *
 * The fee stays here because it genuinely is a header fact: the processor takes its cut from the
 * payment as a whole, not from any one order, and pro-rating it across allocations would invent
 * precision the underlying fact does not have.
 *
 * WHEN IT BOOKS
 * On the transition INTO `Captured`, once, and only when there IS a fee with an account to book it
 * to. `JournalEntryID` is NULL→value-once and is checked first, so a re-save never books twice.
 *
 * ── THE ALLOCATION INVARIANT (D68) ─────────────────────────────────────────────────────────────
 * `Amount` MUST equal the sum of the payment's lines. A payment that says 1000 arrived while its
 * allocations total 600 is internally inconsistent, and the missing 400 has no home in the ledger —
 * which is how "unapplied cash" became a concept that needed inventing. Requiring the two to agree
 * removes it: every dollar lands on an order, and allocating MORE than an order is worth simply
 * drives that order's balance negative, which is a customer credit and spendable as tender.
 *
 * The invariant is enforced at the CAPTURE TRANSITION, not on every save. A `Pending` payment is a
 * draft — half-entered, correctable, booking nothing — exactly as a `Draft` order may sit with no
 * lines. Locking on save rather than on status would make an ordinary typo permanent.
 *
 * Lines are held in memory on `Lines` and saved with the header inside ONE transaction (the shape
 * `OrderEntityServer` uses), so there is never a persisted moment where the header and its lines
 * disagree. After capture both are frozen — the header by trigger 51005, the lines by 51010/51011.
 *
 * ATOMICITY
 * The entry is written inside the caller's transaction, exactly as order booking is. A payment that
 * fails to book does not persist as captured.
 *
 * REFUNDS reverse. A payment saved as `Refunded` books the mirror of its capture (D53): same
 * accounts, debit and credit swapped, positive amounts.
 *
 * CONNECTS TO:
 *   FACTORY:    PaymentJournalEntryFactory (./PaymentJournalEntryFactory.ts)
 *   ALLOCATION: PaymentLineEntityServer (./PaymentLineEntityServer.ts) — the cash/AR side
 *   RESOLVER:   GLAccountResolver (./GLAccountResolver.ts)
 *   OP:         'Accounting.CreateJournalEntries' — the same op OrderEntityServer uses
 *   TABLE:      __mj_BizAppsOrders.PaymentHeader
 */
import { WeightOrderLinesForCash } from './InstalmentCashWeights.js';
import {
    BaseEntity,
    BaseEntityResult,
    DatabaseProviderBase,
    EntitySaveOptions,
    IMetadataProvider,
    IRunViewProvider,
    LogError,
    LogStatus,
    RunView,
    UserInfo,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    IsPaymentDateCorrection,
    PaymentDateCorrectionRefusal,
    PaymentHeaderEntity,
    ToISODate,
    mjBizAppsOrdersPaymentLineEntity,
} from '@mj-biz-apps/orders-entities';
import {
    BuildGLAccountResolver,
    BuildIntercompanyLookup,
    BuildLegalEntityLookup,
    EntityIDFor,
    RedatePaymentJournalEntries,
    ResolveAccountingOperation,
    type PaymentEntrySource,
} from './AccountingBridge.js';
import { CalendarDayOrToday } from './calendar-day.js';
import { ResolvePaymentProvider } from './PaymentProviderResolver.js';
import { ShouldHoldForLateSettlement, SplitCapturedAmount } from './PaymentProviderBehavior.js';
import { PaymentJournalEntryFactory, type PaymentFeeDimensionSplit, type PaymentJEDraft } from './PaymentJournalEntryFactory.js';
import { GL_ROLE } from './GLAccountResolver.js';
import { AllocateByCompany, PaymentAllocationFactory } from './PaymentAllocationFactory.js';
import { LoadGiftCardAccountID, LoadGiftCardSale, LoadInstalmentCashFacts, LoadIsAccountCredit, LoadOrderLineShares } from './PaymentAllocationInputs.js';
import {
    PlanLineDeposits,
    ReversalDepositWorking,
    type DepositWorking,
    type InstalmentCashFacts,
} from './PaymentScheduleBehavior.js';
import { MoveGiftCardBalance } from './GiftCardEngine.js';
import { LoadOrdersEngine, OrdersEngine } from '@mj-biz-apps/orders-entities';
import { ORDER_HEADER_ENTITY } from './entity-names.js';
import { ReconcilePaymentGatedGrants } from './PaymentGatedAccess.js';
import { ClearExpectedPaymentDatesWhenPaid } from './ExpectedPaymentDateClearing.js';
import { RequireUUID } from './sql-guards.js';
import { OrderCustomerName, type OrderCustomerFields } from './JournalEntryCustomer.js';

const PAYMENT_HEADER_ENTITY = 'MJ_BizApps_Orders: Payment Headers';
const PAYMENT_LINE_ENTITY = 'MJ_BizApps_Orders: Payment Lines';

/** Statuses whose entry belongs in the ledger. */
const BOOKED_STATUSES = new Set(['Captured', 'Refunded']);

interface CreateJournalEntriesResult {
    Success: boolean;
    Errors?: Array<{ Code?: string; Message?: string }>;
    Results?: Array<{ JournalEntryID?: string }>;
}

@RegisterClass(BaseEntity, PAYMENT_HEADER_ENTITY)
export class PaymentHeaderEntityServer extends PaymentHeaderEntity {

    // `Lines` is a RelatedRecordCollection on the GENERATED class now, emitted from the
    // RelatedRecordCollection metadata on the 'Payment Headers -> Payment Lines' relationship, so it
    // exists on both tiers. It replaces a `_lines` array plus getter/setter that lived only on the
    // server. No Sequence policy is declared: an allocation is identified by which order line it
    // pays, not by position, and PaymentLine has no line-number column to renumber.


    public override Validate(): ValidationResult {
        const result = super.Validate();

        // A fee larger than the payment would put a negative amount into Cash.
        const fee = this.ProcessingFeeAmount ?? 0;
        if (fee < 0 || fee > Math.abs(this.Amount ?? 0)) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'ProcessingFeeAmount',
                    `The processing fee (${fee}) must be between 0 and the payment amount ` +
                        `(${this.Amount}). A larger fee would book negative cash.`,
                    fee,
                    ValidationErrorType.Failure,
                ),
            );
        }

        // Correcting a captured payment's date moves its journal entries (bc-aidp-next-golive#448),
        // which is finance's to do. Save checks this before it opens the correction's transaction
        // (saveDateCorrection), so a save never reaches accounting's own check of the same
        // authorization; this copy reports it to a caller that validates without saving.
        const dateRefusal = PaymentDateCorrectionRefusal(this, this.ContextCurrentUser, this.ProviderToUse as unknown as IMetadataProvider);
        if (dateRefusal) {
            result.Success = false;
            result.Errors.push(new ValidationErrorInfo('PaymentDate', dateRefusal, this.PaymentDate, ValidationErrorType.Failure));
        }

        return result;
    }

    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        if (!this.PaymentNumber) {
            this.PaymentNumber = await this.assignPaymentNumber();
        }

        // A date correction on a captured payment moves its entries in the same transaction.
        if (IsPaymentDateCorrection(this)) {
            return this.saveDateCorrection(options);
        }

        // A rail that settles on somebody else's schedule may not reach Captured here, whoever asked.
        await this.deferCaptureWhenSettlementIsLate();

        const capturing = this.willBookOnThisSave();
        // Only the transition moves a gift card's balance. A re-save that books a late line is still
        // `capturing`, and spending the card again there would charge it twice (#302).
        const entering = this.entersBookedStatus();

        // A Pending payment with no new lines is an ordinary row save — nothing to co-ordinate.
        if (!capturing && !this.Lines.Dirty) {
            return super.Save(options);
        }

        const dbProvider = this.ProviderToUse as unknown as DatabaseProviderBase;
        await dbProvider.BeginTransaction();
        try {
            // SETTLE WITH THE GATEWAY BEFORE THE ROW IS WRITTEN (D19).
            //
            // Two reasons, and the second is the one that bit. If the ledger were written first and the
            // gateway then declined, the rollback would undo our entries — but a gateway that CAPTURED
            // and then failed to answer has taken the customer's money while we recorded nothing.
            //
            // And the gateway is the authority on the AMOUNT and the FEE: a partial capture, or a fee
            // different from the one assumed, is what actually moved. Those land on THIS object, so
            // they have to be set before `super.Save()` persists it. Calling this afterwards computed
            // the right fee and threw it away — the row kept its zero, and the only reason anyone
            // noticed was that PV4 asserted the fee rather than just the status.
            const giftCardID = entering ? await this.giftCardAccountID() : null;
            if (capturing) await this.settleWithProvider(giftCardID);

            // COMPLETE THE ALLOCATIONS BEFORE THE HEADER SAVE, because `Lines` is a companion and MJ
            // validates companions from the PARENT's save — before any line's own Save() runs.
            //
            // `AllocatedAt` is NOT NULL and used to be defaulted during the line-save loop, which ran
            // after the header. Most callers set it (CapturePaymentOperation, PaymentReversalFactory,
            // OrderEntityServer) but the fallback exists precisely for those that do not, and without
            // it here their allocations fail validation on a column no caller is required to author.
            //
            // The foreign key is NOT set here — the collection stamps PaymentHeaderID itself, which is
            // what makes this correct even when the header is new and its key is minted by this save.
            for (const line of this.Lines.Items) {
                if (!line.AllocatedAt) line.AllocatedAt = new Date();
            }

            // THE HEADER + EMBEDS, then the allocations explicitly.
            //
            // Letting the graph write the lines reads better and IS what the journal-entry path
            // does — but it fails here, and the suite says so: `assertAllocationInvariant` and
            // `bookAllocations` both read PaymentLine FROM THE DATABASE by PaymentHeaderID inside
            // this transaction.
            for (const line of this.Lines.Items) {
                line.PaymentHeaderID = this.ID;
            }

            // THE PRE-PAYMENT SCHEDULE, READ BEFORE ANYTHING OF THIS PAYMENT IS WRITTEN (D91). Two
            // writes move `AmountPaid` on the very instalments the split is computed from: saving a
            // line (trg_PaymentLine_RollupTotals), and changing this header's status
            // (trg_PaymentHeader_RollupTotals). The second is the webhook: a Pending payment promoted
            // to Captured arrives with its lines already persisted and none in memory, so the read
            // has to come before the header save and has to include the persisted unbooked lines.
            // Reading after either write would count this payment's own cash as already-settled
            // billing and credit AR for it (#234 review, item 2). Keyed by order.
            const scheduleFactsByOrder = capturing ? await this.loadScheduleFacts() : new Map<string, InstalmentCashFacts[]>();

            if (!(await super.Save({ ...options, SkipRelatedCollections: true }))) {
                throw new Error(
                    `Failed to save payment ${this.PaymentNumber}: ` +
                        `${this.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }
            // Spend the card (or put a refund back on it) now the driver has settled `Amount` and the
            // header exists, so the card's ledger row can name this payment.
            if (giftCardID) await this.moveGiftCardBalance(giftCardID, options);

            // The lines go down BEFORE the invariant is checked, because the check reads what is
            // actually persisted rather than what this object happens to be holding — a line that
            // silently failed to save would otherwise still count toward the total.
            for (const line of this.Lines.Items) {
                const lineSaveOptions = new EntitySaveOptions();
                if (options) Object.assign(lineSaveOptions, options);
                lineSaveOptions.IsParentEntitySave = true;
                if (!(await line.Save(lineSaveOptions))) {
                    throw new Error(
                        `Failed to save a payment allocation for ${this.PaymentNumber}: ` +
                            `${line.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                    );
                }
            }

            if (capturing) {
                // Book journal entries for all unbooked allocations of this payment in one atomic batch.
                const cashDimensionSplits = await this.bookAllocations(scheduleFactsByOrder, options);
                await this.assertAllocationInvariant();
                // Only reach the fee builder when there IS a fee AND this tender books one inline.
                // OFF BY DEFAULT (D82).
                if (Number(this.ProcessingFeeAmount ?? 0) > 0 && (await this.feeBooksInline())) {
                    await this.bookProcessingFee(options, cashDimensionSplits);
                }
                await this.reconcileAccess(options);
            }

            await dbProvider.CommitTransaction();
            return true;
        } catch (err) {
            LogError(`PaymentHeaderEntityServer.Save failed for ${this.PaymentNumber ?? this.ID}: ${err}`);
            try {
                await dbProvider.RollbackTransaction();
            } catch (rollbackErr) {
                LogError(`Rollback failed after payment save error: ${rollbackErr}`);
            }
            // Same reasoning as OrderEntityServer (D50): a bare `false` with LatestResult still
            // holding the successful row save reads as "it just didn't work".
            this.RegisterResultHistoryEntry(this.buildFailureResult(err));
            return false;
        }
    }

    /**
     * Save a captured payment's corrected date and move its journal entries to the same day, in one
     * transaction (bc-aidp-next-golive#448, g448.1 A). The entries are the header's own (cash, fee)
     * and each allocation's; accounting refuses, with its own message, once any of them is batched,
     * and then nothing is written. A correction never comes with other changes to a captured
     * payment: trigger 51005 freezes the rest of its money.
     */
    private async saveDateCorrection(options?: EntitySaveOptions): Promise<boolean> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const dbProvider = this.ProviderToUse as unknown as DatabaseProviderBase;
        const user = this.ContextCurrentUser;
        // A person without the authorization gets a sentence about the payment, not accounting's
        // refusal about journal entries, and nothing is opened or written.
        const refusal = PaymentDateCorrectionRefusal(this, user, provider);
        if (refusal) {
            this.RegisterResultHistoryEntry(this.buildFailureResult(new Error(refusal)));
            return false;
        }
        const day = ToISODate(this.PaymentDate);
        if (!day) {
            this.RegisterResultHistoryEntry(this.buildFailureResult(new Error(`Payment ${this.PaymentNumber} needs a payment date.`)));
            return false;
        }
        await dbProvider.BeginTransaction();
        try {
            const sources: PaymentEntrySource[] = [
                { EntityName: PAYMENT_HEADER_ENTITY, RecordIDs: [this.ID] },
                { EntityName: PAYMENT_LINE_ENTITY, RecordIDs: await this.loadSavedLineIDs() },
            ];
            await RedatePaymentJournalEntries(sources, day, this.PaymentNumber, provider, user);
            if (!(await super.Save(options))) {
                throw new Error(`Failed to save payment ${this.PaymentNumber}: ${this.LatestResult?.CompleteMessage ?? 'unknown error'}`);
            }
            await dbProvider.CommitTransaction();
            return true;
        } catch (err) {
            LogError(`PaymentHeaderEntityServer.saveDateCorrection failed for ${this.PaymentNumber ?? this.ID}: ${err}`);
            try {
                await dbProvider.RollbackTransaction();
            } catch (rollbackErr) {
                LogError(`Rollback failed after payment date correction error: ${rollbackErr}`);
            }
            this.RegisterResultHistoryEntry(this.buildFailureResult(err));
            return false;
        }
    }

    /** The IDs of this payment's saved allocations, whose entries are booked against them. */
    private async loadSavedLineIDs(): Promise<string[]> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ ID: string }>(
            {
                EntityName: PAYMENT_LINE_ENTITY,
                ExtraFilter: `PaymentHeaderID = '${RequireUUID(this.ID, 'PaymentHeaderID')}'`,
                Fields: ['ID'],
                ResultType: 'simple',
                IgnoreMaxRows: true,
            },
            this.ContextCurrentUser,
        );
        if (!res.Success) throw new Error(`Could not read payment ${this.PaymentNumber}'s allocations: ${res.ErrorMessage ?? 'unknown error'}`);
        return (res.Results ?? []).map((r) => r.ID);
    }

    /**
     * Move payment-gated grants on the orders this payment touched (bc-aidp-next-golive#223).
     *
     * Here, inside the booking transaction, because this is the one point every capture and every
     * reversal passes — card, ACH on settlement, check, a refund, a returned debit — and the rollup
     * triggers have already moved each order's `AmountPaid`. A refund passes through here too, but
     * leaves access where it was: the decision adds seller refunds back (`ReversalSource`). A payment that clears a first
     * instalment and a grant that stays suspended must not both be committed.
     */
    private async reconcileAccess(options?: EntitySaveOptions): Promise<void> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const lines = await rv.RunView<{ OrderHeaderID: string | null; OrderHeaderPaymentScheduleID: string | null }>(
            {
                EntityName: PAYMENT_LINE_ENTITY,
                ExtraFilter: `PaymentHeaderID='${RequireUUID(this.ID, 'PaymentHeaderID')}'`,
                Fields: ['OrderHeaderID', 'OrderHeaderPaymentScheduleID'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        const orderIDs = (lines.Results ?? []).map((l) => l.OrderHeaderID).filter((id): id is string => !!id);
        const scheduleIDs = (lines.Results ?? []).map((l) => l.OrderHeaderPaymentScheduleID).filter((id): id is string => !!id);
        await ReconcilePaymentGatedGrants(
            orderIDs,
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
            { SaveOptions: options },
        );
        await ClearExpectedPaymentDatesWhenPaid(
            { OrderHeaderIDs: orderIDs, PaymentScheduleIDs: scheduleIDs },
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
        );
    }

    /**
     * True when this save needs to book journal entries.
     * Evaluates true on a new record being saved as Captured/Refunded, on status transitions into
     * Captured/Refunded, or when there are unbooked lines attached.
     */
    private willBookOnThisSave(): boolean {
        if (!BOOKED_STATUSES.has(this.Status)) return false;
        if (this.entersBookedStatus()) return true;
        return this.Lines.Items.some((l) => !l.BookedAt);
    }

    /** True when this save moves the payment INTO Captured/Refunded: a new row, or a status change. */
    private entersBookedStatus(): boolean {
        if (!BOOKED_STATUSES.has(this.Status)) return false;
        if (!this.IsSaved) return true;
        const previousStatus = this.GetFieldByName('Status')?.OldValue as string | undefined;
        return previousStatus !== this.Status;
    }

    /**
     * The gift card this payment was tendered with, or null. Runs before `super.Save()`, which is
     * what writes an embedded `PaymentDetail`: a detail created or edited on this save is not in the
     * database yet (its ID is already stamped on the header), so it is read from memory. Only an
     * unchanged, saved detail is read from the database.
     */
    private async giftCardAccountID(): Promise<string | null> {
        const detail = this.PaymentDetailID_Object;
        if (detail && (!detail.IsSaved || detail.Dirty)) {
            return detail.StoredValueAccountID || null;
        }
        return LoadGiftCardAccountID(
            this.ProviderToUse as unknown as IRunViewProvider,
            this.ContextCurrentUser as UserInfo,
            this.PaymentDetailID,
        );
    }

    /**
     * A capture spends the gift card it was tendered with (`Redeem`); a refund puts it back (`Refund`).
     * `Amount` is a positive magnitude on both, so the sign comes from the status, as the booking's
     * mirror does (D53). Account credit needs nothing here: it lives on the order's balance (#302).
     */
    private async moveGiftCardBalance(giftCardID: string, options?: EntitySaveOptions): Promise<void> {
        const amount = Math.round(Number(this.Amount ?? 0) * 100) / 100;
        const refund = this.Status === 'Refunded';
        // The order the card was spent on, when the payment settles exactly one; null for a split.
        const orders = new Set(this.Lines.Items.map((l) => l.OrderHeaderID).filter((id): id is string => !!id));
        await MoveGiftCardBalance(
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
            giftCardID,
            refund ? 'Refund' : 'Redeem',
            refund ? amount : -amount,
            this.ID,
            orders.size === 1 ? [...orders][0] : null,
            options,
        );
    }

    /**
     * A payment on an asynchronously-settling rail lands `Pending`, whatever the caller wrote.
     *
     * WHY THIS IS HERE AND NOT ONLY IN `Orders.CapturePayment`. The operation already asks the driver
     * this question and sets the status accordingly, and that was the whole of the rule — which made
     * it a rule the OPERATION follows rather than one the system enforces. Every other way of writing
     * a payment went straight past it: a workflow saving a `PaymentHeader`, a UI form, a migration, a
     * test builder that defaults `Status` to `'Captured'`. Each of those books `Dr Cash` for a bank
     * debit that has not cleared, and the entry is perfectly balanced, so nothing downstream can tell.
     * Finance sees cash four days before the bank does, and the only symptom is a reconciliation that
     * is off by whatever ACH ran that week.
     *
     * This is the last shared point before booking, so it is the honest place for the invariant. The
     * operation's copy stays — it needs the answer BEFORE the save so it can report the status it is
     * about to produce — and the two now agree by construction rather than by both remembering.
     *
     * THE PROMOTION MUST STILL PASS. When the webhook moves a `Pending` payment to `Captured`, that IS
     * the bank answering, and deferring it again would mean a bank debit could never book at all. The
     * signal is the PERSISTED status: a row that was already `Pending` is being promoted; a new row,
     * or one arriving from any other state, is a caller declaring cash that has not moved.
     *
     * SILENT ON PURPOSE, AND ONLY HERE. It changes the status rather than refusing the save, because
     * `Pending` is what the caller should have written and refusing would strand a payment the gateway
     * has already been told about. `Orders.CapturePayment` reports the resulting status back, so a
     * caller going through the front door is told plainly what happened.
     */
    private async deferCaptureWhenSettlementIsLate(): Promise<void> {
        if (this.Status !== 'Captured') return;

        // The webhook promoting a Pending payment — the bank has answered, so this one books.
        const previousStatus = this.GetFieldByName('Status')?.OldValue as string | undefined;
        if (this.IsSaved && previousStatus === 'Pending') return;

        const providerID = this.PaymentProviderID;
        // No gateway means a RECORDED payment — cheque, cash, wire. Nothing settles late.
        if (!providerID) return;

        let settlesLate = false;
        try {
            const driver = await ResolvePaymentProvider(
                providerID,
                this.ProviderToUse as unknown as IMetadataProvider,
                this.ContextCurrentUser as UserInfo,
            );
            settlesLate = driver.SettlesAsynchronously === true;
        } catch {
            // A provider that will not resolve is a configuration fault, and `settleWithProvider` is
            // about to report it far more precisely than a status guess here would. Leaving the
            // status alone keeps every rail that worked before working unchanged.
            return;
        }

        if (
            !ShouldHoldForLateSettlement({
                RequestedStatus: this.Status,
                PersistedStatus: previousStatus,
                IsSaved: this.IsSaved,
                HasProvider: true,
                SettlesAsynchronously: settlesLate,
            })
        ) {
            return;
        }

        LogStatus(
            `Payment ${this.PaymentNumber}: this provider settles asynchronously, so the payment is ` +
                `held at Pending and its allocations persist unbooked. The webhook books the cash leg ` +
                `when the bank confirms.`,
        );
        this.Status = 'Pending';
    }

    /**
     * Persist the in-memory allocation lines against this payment.
     *
     * `PaymentLineEntityServer` books each one's journal entries as it saves, and it reads the
     * payment's status to decide whether to — so by the time these run the header is already
     * `Captured` and the cash leg follows automatically.
     */
    /**
     * Book one journal entry per company owning a line on the orders settled by unbooked allocations.
     *
     * In the payment-header save, all allocations for the payment are gathered and drafted together,
     * submitted to Accounting.CreateJournalEntries in one batch inside the payment transaction, and
     * stamped with BookedAt.
     */
    /**
     * The pre-payment instalment picture for every order this payment's unbooked lines settle.
     *
     * Read before any line is written; see LoadInstalmentCashFacts for why after is too late.
     */
    private async loadScheduleFacts(): Promise<Map<string, InstalmentCashFacts[]>> {
        const provider = this.ProviderToUse as unknown as IRunViewProvider;
        const user = this.ContextCurrentUser as UserInfo;
        const orderIDs = new Set<string>();
        for (const line of this.Lines.Items) {
            if (!line.BookedAt && line.OrderHeaderID) orderIDs.add(String(line.OrderHeaderID).toLowerCase());
        }
        // The webhook's header comes without its lines; the ones it books are already in the table.
        if (this.IsSaved && this.ID) {
            const rv = new RunView(provider);
            const res = await rv.RunView<{ OrderHeaderID: string }>(
                {
                    EntityName: PAYMENT_LINE_ENTITY,
                    ExtraFilter: `PaymentHeaderID='${RequireUUID(this.ID, 'PaymentHeaderID')}' AND BookedAt IS NULL`,
                    Fields: ['OrderHeaderID'],
                    ResultType: 'simple',
                    BypassCache: true,
                },
                user,
            );
            if (!res?.Success) {
                throw new Error(`Could not read payment ${this.PaymentNumber}'s allocations: ${res?.ErrorMessage ?? 'unknown error'}`);
            }
            for (const row of res.Results ?? []) orderIDs.add(String(row.OrderHeaderID).toLowerCase());
        }
        const byOrder = new Map<string, InstalmentCashFacts[]>();
        for (const orderID of orderIDs) {
            byOrder.set(orderID, await LoadInstalmentCashFacts(provider, user, orderID));
        }
        return byOrder;
    }

    /**
     * Where each order's deposit planning starts: the pre-payment schedule, plus — when this payment
     * takes cash back — what that took out of the rows' deposits, read now that every line is down.
     */
    private async depositWorkingFor(
        orderID: string,
        before: InstalmentCashFacts[],
        reversing: boolean,
        namedRowIDs: Iterable<string | null | undefined>,
    ): Promise<DepositWorking> {
        if (!reversing || !before.length) return { Facts: before, Released: new Map() };
        const after = await LoadInstalmentCashFacts(
            this.ProviderToUse as unknown as IRunViewProvider,
            this.ContextCurrentUser as UserInfo,
            orderID,
        );
        // Per row as well as per company, so the line that named a row carries its release (#812).
        return ReversalDepositWorking(before, after, namedRowIDs);
    }

    private async bookAllocations(
        scheduleFactsByOrder: Map<string, InstalmentCashFacts[]>,
        options?: EntitySaveOptions,
    ): Promise<PaymentFeeDimensionSplit[]> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        const unbookedLines: mjBizAppsOrdersPaymentLineEntity[] = [];
        const seenLineIDs = new Set<string>();

        for (const line of this.Lines.Items) {
            if (!line.BookedAt) {
                unbookedLines.push(line);
                if (line.ID) seenLineIDs.add(String(line.ID).toLowerCase());
            }
        }

        if (this.ID) {
            const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
            const res = await rv.RunView<BaseEntity>(
                {
                    EntityName: PAYMENT_LINE_ENTITY,
                    ExtraFilter: `PaymentHeaderID='${this.ID}' AND BookedAt IS NULL`,
                    ResultType: 'entity_object',
                    BypassCache: true,
                },
                this.ContextCurrentUser,
            );
            for (const line of (res?.Results ?? []) as mjBizAppsOrdersPaymentLineEntity[]) {
                if (!seenLineIDs.has(String(line.ID).toLowerCase())) {
                    unbookedLines.push(line);
                    seenLineIDs.add(String(line.ID).toLowerCase());
                }
            }
        }

        if (unbookedLines.length === 0) return [];
        // Reversing lines that name an instalment plan first, so each claims the deposit released from
        // its own row before an unnamed line draws on what is left (#812). Lines that put cash in keep
        // their order (the sort is stable), since the capture split depends on it.
        const namedReversalFirst = (l: mjBizAppsOrdersPaymentLineEntity): number =>
            (this.Status === 'Refunded' || (l.Amount ?? 0) < 0) && l.OrderHeaderPaymentScheduleID ? 0 : 1;
        unbookedLines.sort((a, b) => namedReversalFirst(a) - namedReversalFirst(b));

        // Both builders configure the accounting engine on the way in, so the intercompany pairs
        // and account links are current without a separate Config call here.
        const resolver = await BuildGLAccountResolver(provider, user);
        const factory = new PaymentAllocationFactory(
            resolver,
            await BuildIntercompanyLookup(provider, user),
            EntityIDFor(PAYMENT_LINE_ENTITY),
            await BuildLegalEntityLookup(provider, user),
        );

        const allDrafts: PaymentJEDraft[] = [];
        // Per order: what the lines planned so far have left, so a second allocation on the same
        // payment and order neither credits AR for the same invoice nor returns the same deposit twice.
        const workingByOrder = new Map<string, DepositWorking>();
        const giftCardSale = await LoadGiftCardSale(
            provider as unknown as IRunViewProvider,
            user,
            this.PaymentDetailID,
        );
        // A credit spent on another order moves a receivable and no cash; the allocation posts it so.
        const accountCredit = await LoadIsAccountCredit(provider as unknown as IRunViewProvider, user, this.PaymentDetailID);

        for (const line of unbookedLines) {
            const orderLines = await LoadOrderLineShares(
                provider as unknown as IRunViewProvider,
                user,
                line.OrderHeaderID,
            );
            if (orderLines.length === 0) {
                throw new Error(
                    `Cannot allocate ${line.Amount} to order ${line.OrderHeaderID}: the order has no lines, so ` +
                        `there is no basis for deciding whose revenue the cash settles.`,
                );
            }
            const order = await this.loadOrderLabel(line.OrderHeaderID);

            const orderKey = String(line.OrderHeaderID).toLowerCase();
            const before = scheduleFactsByOrder.get(orderKey);
            if (!before) {
                throw new Error(
                    `Payment ${this.PaymentNumber}: order ${line.OrderHeaderID}'s schedule was not read before ` +
                        `the payment was written, so the deposit split cannot be decided. Nothing was booked.`,
                );
            }
            const isReversal = this.Status === 'Refunded' || (line.Amount ?? 0) < 0;
            const namedRowIDs = unbookedLines
                .filter((l) => String(l.OrderHeaderID).toLowerCase() === orderKey)
                .map((l) => l.OrderHeaderPaymentScheduleID);
            const working =
                workingByOrder.get(orderKey) ?? (await this.depositWorkingFor(orderKey, before, isReversal, namedRowIDs));
            // Cash on an instalment settles the lines that instalment bills, not every line by gross (golive #505).
            const weightedLines = await WeightOrderLinesForCash({
                OrderHeaderID: line.OrderHeaderID,
                OrderLines: orderLines,
                Amount: line.Amount ?? 0,
                NamedRowID: line.OrderHeaderPaymentScheduleID ?? null,
                TargetOrderLineID: line.OrderLineID ?? null,
                IsReversal: isReversal,
                // An earlier line of this payment on the same order has already filled its instalments.
                Before: isReversal ? before : working.Facts,
                After: isReversal && before.length && !line.OrderHeaderPaymentScheduleID
                    ? await LoadInstalmentCashFacts(provider as unknown as IRunViewProvider, user, orderKey)
                    : null,
                Provider: provider,
                User: user,
            });
            const plan = PlanLineDeposits(
                AllocateByCompany(Math.abs(line.Amount ?? 0), weightedLines, line.OrderLineID ?? null),
                isReversal,
                line.OrderHeaderPaymentScheduleID ?? null,
                working,
            );
            workingByOrder.set(orderKey, plan.Working);

            const { Drafts } = await factory.BuildAllocationDrafts({
                PaymentLineID: line.ID,
                PaymentNumber: this.PaymentNumber,
                OrderNumber: order.OrderNumber,
                CustomerName: order.CustomerName,
                Amount: line.Amount ?? 0,
                ReceivingCompanyID: this.ReceivingCompanyID,
                OrderLines: weightedLines,
                TargetOrderLineID: line.OrderLineID ?? null,
                Deposits: plan.Deposits,
                // The allocation entry's `EffectiveDate` comes from this (#209): a day, so the
                // fallback has to be a day too, not the instant the booking happened to run at.
                PaymentDate: await CalendarDayOrToday(this.PaymentDate, provider, user),
                IsReversal: isReversal,
                GiftCardSale: giftCardSale,
                AccountCredit: accountCredit,
            });

            allDrafts.push(...Drafts);
        }

        // No drafts is a real outcome, not an early exit: an account credit applied inside one set of
        // books moves nothing between accounts. Its lines are still stamped booked below, or every
        // later save of this payment would find them unbooked and plan them again.
        const result = allDrafts.length > 0 ? await this.createJournalEntries(allDrafts, provider, user) : { Success: true, Results: [] };
        if ((result.Results?.length ?? 0) !== allDrafts.length) {
            throw new Error(
                `Accounting returned ${result.Results?.length ?? 0} journal entries for allocations that ` +
                    `produced ${allDrafts.length} drafts. The cash leg is incomplete; refusing to commit.`,
            );
        }

        for (const line of unbookedLines) {
            line.BookedAt = new Date();
            const saveOptions = new EntitySaveOptions();
            if (options) Object.assign(saveOptions, options);
            saveOptions.IsParentEntitySave = true;
            if (!(await line.Save(saveOptions))) {
                throw new Error(
                    `Failed to stamp BookedAt on the allocation: ${line.LatestResult?.CompleteMessage ?? 'unknown error'}`,
                );
            }
        }

        // Collect the receiving company's cash-leg dimension weights so the inline processing-fee
        // entry tags its fee and cash-withholding lines with the same pro-rata dimensions (#1184).
        const cashSplits: PaymentFeeDimensionSplit[] = [];
        if (allDrafts.length > 0) {
            const asOf = await CalendarDayOrToday(this.PaymentDate, provider, user);
            let cashAccountID: string | null = null;
            try {
                cashAccountID = await resolver.Resolve(GL_ROLE.Cash, null, null, this.ReceivingCompanyID, asOf);
            } catch {
                cashAccountID = null;
            }
            if (cashAccountID) {
                const target = cashAccountID.toLowerCase();
                for (const draft of allDrafts) {
                    for (const l of draft.Lines) {
                        if (String(l.GLAccountID).toLowerCase() !== target) continue;
                        const weight = Math.abs(l.DebitAmount ?? l.CreditAmount ?? 0);
                        if (weight > 0) {
                            cashSplits.push({ Weight: weight, Dimensions: l.Dimensions });
                        }
                    }
                }
            }
        }
        return cashSplits;
    }


    /** An order's number and customer, for the entry descriptions; the id stands in for a missing number. */
    private async loadOrderLabel(orderHeaderID: string): Promise<{ OrderNumber: string; CustomerName: string | null }> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ OrderNumber: string } & OrderCustomerFields>(
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ID='${orderHeaderID}'`,
                Fields: ['OrderNumber', 'BillToOrganization', 'BillToPerson'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        const row = res?.Results?.[0];
        return { OrderNumber: row?.OrderNumber ?? String(orderHeaderID), CustomerName: row ? OrderCustomerName(row) : null };
    }

    /**
     * `Amount` must equal the sum of the payment's persisted lines (D68).
     *
     * Checked at CAPTURE only. A `Pending` payment is a draft and may be as inconsistent as a
     * half-typed form; capture is the moment it becomes a claim about money that actually moved,
     * and from then on the header and lines are both frozen.
     *
     * Read from the database rather than from `this._lines`: that is the number the ledger and
     * every downstream report will see.
     */
    private async assertAllocationInvariant(): Promise<void> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const res = await rv.RunView<{ Amount: number }>(
            {
                EntityName: PAYMENT_LINE_ENTITY,
                ExtraFilter: `PaymentHeaderID='${this.ID}'`,
                Fields: ['Amount'],
                ResultType: 'simple',
                BypassCache: true,
            },
            this.ContextCurrentUser,
        );
        if (!res?.Success) {
            throw new Error(
                `Could not read the allocations for payment ${this.PaymentNumber}: ${res?.ErrorMessage ?? 'unknown error'}`,
            );
        }

        const rows = res.Results ?? [];
        const allocated = Math.round(rows.reduce((sum, l) => sum + Number(l.Amount ?? 0), 0) * 100) / 100;
        const amount = Math.round(Number(this.Amount ?? 0) * 100) / 100;

        // DIRECTION. `Amount` is stored as a positive magnitude on both a capture and a refund —
        // "how much moved" — while the LINES are signed by which way it moved: positive applies cash
        // to an order, negative takes it back off. So a refund of 250 is Amount 250 with lines
        // totalling -250, and comparing the two naively would fail every refund ever written.
        // `Status === 'Refunded'` is the same discriminator the booking path already uses to decide
        // whether to mirror the entry (D53), so the two stay in step by construction.
        const reversal = this.Status === 'Refunded';
        const expected = reversal ? -amount : amount;
        if (allocated === expected) return;

        const shortfall = Math.round((expected - allocated) * 100) / 100;
        const verb = reversal ? 'refunded' : 'captured';
        throw new Error(
            `Payment ${this.PaymentNumber} cannot be ${verb}: it is for ${amount} but its ` +
                `${rows.length} allocation${rows.length === 1 ? '' : 's'} total ${allocated} ` +
                `(expected ${expected}), leaving ${shortfall} unaccounted for. Every part of a payment must ` +
                `land on an order — allocating MORE than an order is worth is allowed and simply leaves that ` +
                `order with a credit balance, which can be spent on another order later. Adjust the ` +
                `allocations, or record the payment for what actually moved.`,
        );
    }

    /**
     * Ask the gateway to actually take the money, and record what it says happened.
     *
     * NO PROVIDER, NO CALL. `PaymentProviderID` is nullable, and a payment without one is a payment
     * nobody is asking a gateway about — a back-office correction, an account-credit transfer (D68), a
     * historical import. Those capture exactly as they did before this method existed, which is why it
     * returns early rather than refusing: requiring a provider would break every one of them.
     *
     * ALREADY SETTLED IS NOT RE-SETTLED. A payment carrying a `ProviderChargeID` has been through the
     * gateway once. Re-saving it for any reason must not charge the customer again, so the presence of
     * that reference is the idempotency key — the same shape as `JournalEntryID` for booking.
     *
     * THE GATEWAY'S NUMBERS WIN. `Amount` and `ProcessingFeeAmount` are overwritten from the capture
     * result, because what moved is what moved. `SplitCapturedAmount` then checks the three reconcile
     * before the fee leg is built, so a nonsensical fee is refused here rather than producing an entry
     * that will not balance three calls later.
     */
    private async settleWithProvider(giftCardID: string | null): Promise<void> {
        const providerID = this.PaymentProviderID;
        if (!providerID) return;

        const alreadySettled = this.ProviderChargeID;
        if (alreadySettled) return;

        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;
        // A RAIL THAT ALREADY MOVED THE MONEY HAS NOTHING TO CAPTURE. Bill.com payments are polled
        // after they clear and RECORDED here with the provider kept for attribution; asking that
        // driver for an intent would refuse every one of them (golive #148).
        const driver = await ResolvePaymentProvider(providerID, provider, user);
        if (!driver.CollectsAtCapture) return;

        // THE GATEWAY'S INTENT STRING LIVES ON `PaymentIntent`, NOT HERE. `PaymentHeader.PaymentIntentID`
        // is a foreign key to our row; `PaymentIntent.ProviderIntentID` is what Stripe calls it. Reading
        // a `ProviderIntentID` off the header would compile — every column access here is a cast, since
        // the generated base does not declare them — and be `undefined` at run time, refusing every
        // provider-backed capture with a message about a missing intent.
        const intent = await this.loadProviderIntent();
        if (!intent) {
            throw new Error(
                `Payment ${this.PaymentNumber} names a payment provider but no provider intent, so there ` +
                    `is nothing for the gateway to capture. Open an intent first, or clear ` +
                    `PaymentProviderID for a payment that is being recorded rather than collected.`,
            );
        }

        const capture = await driver.Capture({
            ProviderIntentID: intent,
            Amount: this.Amount ?? 0,
            CurrencyCode: await this.functionalCurrency(),
            // The card being spent, so the stored-value driver checks ITS balance. Other drivers ignore it.
            StoredValueAccountID: giftCardID,
        });

        if (!capture.Success) {
            // A REFUSAL, not a fault — the card was declined, the intent was in the wrong state. It
            // still fails the save, because a payment that did not capture must not be Captured; but it
            // fails with the gateway's own words, which is what the person retrying needs.
            throw new Error(
                `The gateway refused to capture payment ${this.PaymentNumber}: ` +
                    `${capture.Reason ?? 'no reason given'}`,
            );
        }

        // UNDEFINED means the driver could not determine a fee, which is NOT the same as no fee (see
        // BasePaymentProvider). Keeping whatever was already on the row is the honest response: we do
        // not know, so we do not overwrite what somebody may have entered.
        const gross = capture.Amount ?? this.Amount ?? 0;
        if (capture.FeeAmount != null) {
            const split = SplitCapturedAmount(gross, capture.FeeAmount);
            this.Amount = split.Gross;
            this.ProcessingFeeAmount = split.Fee;
            this.NetAmount = split.Net;
        } else {
            this.Amount = Math.round(gross * 100) / 100;
        }

        if (capture.ProviderChargeID) {
            this.ProviderChargeID = capture.ProviderChargeID;
        }
    }

    /** The gateway's own intent string, from the `PaymentIntent` row this payment points at. */
    private async loadProviderIntent(): Promise<string | null> {
        const intentID = this.PaymentIntentID;
        if (!intentID) return null;
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView<{ ID: string; ProviderIntentID: string }>(
            {
                EntityName: 'MJ_BizApps_Orders: Payment Intents',
                ExtraFilter: `ID = '${intentID}'`,
                ResultType: 'simple',
            },
            this.ContextCurrentUser,
        );
        return result?.Results?.[0]?.ProviderIntentID ?? null;
    }

    /**
     * The currency to transact in.
     *
     * THERE IS NO CURRENCY COLUMN ON A PAYMENT, deliberately (MOD-4): these tables are single-currency,
     * and the currency is a property of the COMPANY collecting the money. Reading it from the receiving
     * company's accounting profile keeps that true rather than quietly introducing a second opinion.
     *
     * Defaults to USD only when the profile cannot be read, because a gateway call needs *some* code and
     * refusing the capture over a missing profile row would be a worse failure than the wrong exponent —
     * which, for USD against any other two-decimal currency, is not even wrong.
     */
    private async functionalCurrency(): Promise<string> {
        const rv = new RunView(this.ProviderToUse as unknown as IRunViewProvider);
        const result = await rv.RunView<{ ID: string; FunctionalCurrencyCode: string | null }>(
            {
                EntityName: 'MJ_BizApps_Accounting: Accounting Company Profiles',
                ExtraFilter: `ID = '${this.ReceivingCompanyID}'`,
                ResultType: 'simple',
            },
            this.ContextCurrentUser,
        );
        return result?.Results?.[0]?.FunctionalCurrencyCode ?? 'USD';
    }

    /**
     * Whether this payment's TENDER books its processor fee as its own ledger leg (D82).
     *
     * READ FROM `PaymentType.BookProcessingFeeInline`, which defaults to 0 for every tender. The fee
     * is still read from the gateway and still stored on this row; this decides only whether it
     * becomes a journal entry. See the migration for why off is the correct default rather than the
     * timid one — a per-payment fee leg cannot reconcile to a statement, because the processor
     * batches into payouts and deducts costs that never attach to any payment.
     *
     * A MISSING TENDER ANSWERS FALSE, LOUDLY. Booking a fee we could not justify is worse than
     * omitting one the month-end accrual will pick up anyway, and refusing the whole capture over it
     * would hold up real money for a reporting detail. This is the same posture `bookProcessingFee`
     * already takes when no Processing Fee account is linked: say so plainly, book the payment, move on.
     *
     * READ FROM THE ENGINE CACHE, NOT A PER-CALL QUERY. This used to be a `RunView` naming the single
     * column, which reads as a careful minimal query and is really a hidden dependency on CodeGen
     * having run: `Fields` names a column that must exist in the base view and be registered as an
     * `EntityField`, and when it is not, `RunView` does not throw — it returns unsuccessfully, this
     * method takes its defensive branch, and the switch is silently stuck off. Payment types are a
     * lookup of eleven rows read on every capture; they belong in {@link OrdersEngine}, where a
     * missing field fails the load once at startup instead of every call site guessing a default.
     */
    private async feeBooksInline(): Promise<boolean> {
        await LoadOrdersEngine(
            this.ProviderToUse as unknown as IMetadataProvider,
            this.ContextCurrentUser as UserInfo,
        );

        const tender = OrdersEngine.Instance.PaymentTypeByID(this.PaymentTypeID);
        if (!tender) {
            LogError(
                `Payment ${this.PaymentNumber}: payment type ${this.PaymentTypeID} is not in the orders ` +
                    `lookup cache, so whether this tender books its fee inline is unknown. No fee entry ` +
                    `will be booked; the processor cost is accrued at month end.`,
            );
            return false;
        }

        return tender.BookProcessingFeeInline === true;
    }

    private async bookProcessingFee(
        options?: EntitySaveOptions,
        dimensionSplits?: PaymentFeeDimensionSplit[],
    ): Promise<void> {
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo;

        const factory = new PaymentJournalEntryFactory(
            await BuildGLAccountResolver(provider, user),
            EntityIDFor(PAYMENT_HEADER_ENTITY),
        );

        const { Draft, UnbookedFeeAmount } = await factory.BuildCaptureDraft({
            PaymentID: this.ID,
            PaymentNumber: this.PaymentNumber,
            CompanyID: this.ReceivingCompanyID,
            Amount: this.Amount ?? 0,
            ProcessingFeeAmount: this.ProcessingFeeAmount ?? 0,
            // As in `bookAllocations`: the fee entry's `EffectiveDate` is this day (#209).
            PaymentDate: await CalendarDayOrToday(this.PaymentDate, provider, user),
            IsReversal: this.Status === 'Refunded',
            DimensionSplits: dimensionSplits,
        });

        if (UnbookedFeeAmount) {
            // Not fatal — the allocation entries still book the gross to Cash. But the bank
            // position is then overstated by this much, so it must not pass silently.
            LogError(
                `Payment ${this.PaymentNumber}: processing fee of ${UnbookedFeeAmount} was NOT booked ` +
                    `because no 'Processing Fee' GL account is linked for company ` +
                    `${this.ReceivingCompanyID}. Cash will read gross by that amount.`,
            );
        }

        // No fee, or no account for it: there is nothing for the HEADER to book. The cash and
        // receivable sides belong to the allocation (PaymentLineEntityServer), which is the
        // earliest point the owning companies are known.
        if (!Draft) return;

        const result = await this.createJournalEntries([Draft], provider, user);
        const journalEntryID = result.Results?.[0]?.JournalEntryID;
        if (!journalEntryID) {
            throw new Error(`Accounting returned no journal entry for payment ${this.PaymentNumber}.`);
        }

        // NULL→value-once; the DB trigger enforces the same rule independently.
        this.JournalEntryID = journalEntryID;
        if (!(await super.Save(options))) {
            throw new Error(
                `Failed to stamp JournalEntryID on payment ${this.PaymentNumber}: ` +
                    `${this.LatestResult?.CompleteMessage ?? 'unknown error'}`,
            );
        }
    }

    private async createJournalEntries(
        drafts: unknown[],
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<CreateJournalEntriesResult> {
        const op = ResolveAccountingOperation<{ Drafts: unknown[] }, CreateJournalEntriesResult>(
            'Accounting.CreateJournalEntries',
            'book the cash leg of a payment',
        );

        const result = await op.Execute({ Drafts: drafts }, { provider, user });
        if (!result.Success) {
            throw new Error(
                `Accounting.CreateJournalEntries did not execute: ${result.ErrorMessage ?? result.ResultCode ?? 'unknown error'}`,
            );
        }
        const payload = result.Output;
        if (!payload) {
            throw new Error('Accounting.CreateJournalEntries returned no payload.');
        }
        if (!payload.Success) {
            const detail = (payload.Errors ?? [])
                .map((e) => `${e.Code ?? 'ERROR'}: ${e.Message ?? ''}`)
                .join('; ');
            throw new Error(`Journal entry booking failed for payment ${this.PaymentNumber}. ${detail}`);
        }
        return payload;
    }

    private async assignPaymentNumber(): Promise<string> {
        return `PAY-${String(await this.nextSequence('PaymentSequence')).padStart(6, '0')}`;
    }

    private async nextSequence(table: 'OrderSequence' | 'PaymentSequence' | 'SubscriptionSequence'): Promise<number> {
        const provider = this.ProviderToUse as unknown as { ExecuteSQL: (sql: string, params?: unknown[]) => Promise<unknown> };
        const rows = (await provider.ExecuteSQL(
            `DECLARE @seq TABLE (Seq INT);
             UPDATE __mj_BizAppsOrders.${table} WITH (UPDLOCK, HOLDLOCK)
             SET NextSequenceNumber = NextSequenceNumber + 1
             OUTPUT deleted.NextSequenceNumber INTO @seq(Seq)
             WHERE ID = 1;
             SELECT Seq FROM @seq;`,
        )) as Array<{ Seq?: number }> | { Results?: Array<{ Seq?: number }> } | undefined;
        const list = Array.isArray(rows) ? rows : (rows?.Results ?? []);
        const val = list[0]?.Seq;
        if (typeof val !== 'number' || val <= 0) {
            throw new Error(`Failed to assign sequence number from ${table}: unexpected return ${JSON.stringify(rows)}`);
        }
        return val;
    }

    private buildFailureResult(err: unknown): BaseEntityResult {
        // Same shape as OrderEntityServer's (D50): a bare `false` leaves LatestResult holding the
        // row's SUCCESSFUL save, so the caller sees no reason for the refusal.
        const result = new BaseEntityResult();
        result.Success = false;
        result.Type = this.IsSaved ? 'update' : 'create';
        result.Message = err instanceof Error ? err.message : String(err);
        result.Error = err;
        result.OriginalValues = this.Fields.map((f) => ({ FieldName: f.Name, Value: f.OldValue }));
        result.NewValues = this.Fields.map((f) => ({ FieldName: f.Name, Value: f.Value }));
        result.StartedAt = new Date();
        result.EndedAt = new Date();
        return result;
    }
}

/** Tree-shaking anchor — booking lives in Save, which is only reachable via the registration. */
export function LoadPaymentHeaderEntityServer(): void {
    // intentionally empty
}
