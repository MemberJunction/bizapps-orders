import { Component, inject, ChangeDetectorRef } from '@angular/core';
import { CompositeKey, Metadata, RunView } from '@memberjunction/core';
import type { RunViewParams } from '@memberjunction/core';
import { UserInfoEngine } from '@memberjunction/core-entities';
import { RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { BaseFormComponent, type FormNavigationEvent } from '@memberjunction/ng-base-forms';
import { NavigationService } from '@memberjunction/ng-shared';
import type { ExportDialogConfig } from '@memberjunction/ng-export-service';
import { MJConfirmService, type TabConfig } from '@memberjunction/ng-ui-components';
import {
    AsDateValue,
    CanOfferConfirm,
    DescribeClearedEmployers,
    DescribeDisplacedTermStart,
    IsEditable,
    LoadOrdersEngine,
    LoadConcessionEscalations,
    LoadSalesRulesForConcessions,
    OrderHeaderEntity,
    OrdersConfirmReadinessOperation,
    OrdersEngine,
    OrdersPollExternalPaymentsOperation,
    OrdersWriteOffReceivableOperation,
    ParseLineConcessionBlocker,
    RequireUUID,
    ToISODate,
    type DateCell,
    type PendingConcessionRuleFacts,
    type SelfApprovalEscalationResult,
    type mjBizAppsOrdersOrderConcessionEntity,
    type mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
    type mjBizAppsOrdersPaymentTypeEntity,
    type PartyOrganizationClear,
    IsRevenueBandMessage,
} from '@mj-biz-apps/orders-entities';
import { MJO_ACCOUNTING_ENTITIES, MJO_COMMON_ENTITIES, MJO_ENTITIES } from '../../data/entity-names';
import { FormatExternalPaymentPollError } from '../../data/external-payment-poll-error';
import {
    BuildOrderJournalEntryRows,
    BuildOrderJournalLineExport,
    BuildOrderJournalRollup,
    BuildOrderJournalRollupExport,
    ExcludedEntriesLabel,
    GetOrderJournalOrigins,
    GetPaymentTypes,
    LoadOrderJournalData,
    LoadRevRecJournalEntries,
    SubscriptionViewParams,
    type OrderJournalCard,
    type OrderJournalData,
    type OrderJournalDateBasis,
    type OrderJournalEntryRow,
} from '../../data/orders-queries';
import { FormatDate, FormatMoney, HasCents } from '../../panels/money-format';
import { mjBizAppsOrdersOrderHeaderFormComponent } from '../../generated/Entities/mjBizAppsOrdersOrderHeader/mjbizappsordersorderheader.form.component';
import type { MJOPricingState } from '../../services/pricing-scheduler.service';
import type { mjBizAppsAccountingJournalEntryEntity } from '@mj-biz-apps/accounting-entities';
import { DispatchFormNavigation } from '../form-navigation-helper';
import { LoadConcessionEscalationTargets } from './concession-escalation-setting';
import type { ConcessionDialogTarget } from './concession-request-dialog.component';
import { InstalmentARLabel, NoScheduleARNote, ScheduleMismatchMessage, SortJournalEntryRows, type JournalSortKey } from './order-payment-schedule';
import { OrderLoadFailureMessage } from './order-load';
import {
    ExpandedPartyFromPref,
    FormatPartyAddress,
    FormatSoldAddress,
    NextExpandedParty,
    OrderHeaderExpandedFromPref,
    type OrderFormParty,
} from './order-header-prefs';

/** Tabs that exist while the order is still being composed. */
export type OrderFormNewTab = 'payment' | 'details';

/** Extra tabs that only have data after the order exists. */
export type OrderFormSavedTab = 'charges' | 'accounting' | 'subs';

export type OrderFormContextTab = OrderFormNewTab | OrderFormSavedTab;

export type { OrderFormParty };

/**
 * Everything that holds Confirm, in the order the banner lists it: the browser's own verdict
 * (bill-to, a line, service periods, a payment reference), then each concession problem the
 * server's confirm gate reported (golive #340). Empty when Confirm can go ahead.
 */
export function ConfirmBlockerList(browserReason: string | null, concessionProblems: readonly string[]): string[] {
    return [...(browserReason ? [browserReason] : []), ...concessionProblems];
}

/** Where on the order form a revenue band is picked, added to a message that says a line needs one. */
export const PICK_BAND_HINT = 'Click the pencil beside the price and pick one.';

/** Accounting tab shows one view at a time — a mode switch, not a second tab strip. */
export type OrderAccountingView = 'summary' | 'detail' | 'waterfall';

const CONTEXT_TAB_SETTING = 'mj.orders.orderForm.contextTab';
const EXPANDED_PARTY_SETTING = 'mj.orders.orderForm.expandedParty';
const ACCOUNTING_VIEW_SETTING = 'mj.orders.orderForm.accountingView';
const HEADER_EXPANDED_SETTING = 'mj.orders.orderForm.headerExpanded';

export const ORDER_FORM_NEW_TABS: TabConfig[] = [
    { key: 'payment', label: 'Payment', icon: 'fa-solid fa-money-check-dollar' },
    { key: 'details', label: 'Details', icon: 'fa-solid fa-sliders' },
];

export const ORDER_FORM_SAVED_TABS: TabConfig[] = [
    { key: 'charges', label: 'Charges', icon: 'fa-solid fa-receipt' },
    { key: 'accounting', label: 'Accounting', icon: 'fa-solid fa-book' },
    { key: 'subs', label: 'Subscriptions', icon: 'fa-solid fa-rotate' },
];

/** Header tabs for a new vs saved order. Charges / journals / subs are confirm-side. */
export function OrderFormTabs(saved: boolean): TabConfig[] {
    return saved ? [...ORDER_FORM_NEW_TABS, ...ORDER_FORM_SAVED_TABS] : [...ORDER_FORM_NEW_TABS];
}

const messageOf = (err: unknown): string => (err instanceof Error ? err.message : String(err));

/**
 * Custom Order Header form — one surface for composing and editing an order.
 *
 * Lines are children of the header (`Lines.Create`) and save with it. There is
 * no "save first" step. Bill-to / ship-to are header bubbles. Extra fields live
 * on Details. Charges / accounting / subscriptions appear after save.
 */
@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Order Headers', 2)
@Component({
    standalone: false,
    selector: 'bizapps-order-header-form',
    templateUrl: './order-header-form.component.html',
    styleUrls: ['./order-header-form.component.css'],
})
export class BizAppsOrderHeaderFormComponent extends mjBizAppsOrdersOrderHeaderFormComponent {
    public declare record: OrderHeaderEntity;

    public ActiveTab: OrderFormContextTab | null = null;
    public ExpandedParty: OrderFormParty | null = 'ship';
    public HeaderExpanded = true;
    public Pricing: MJOPricingState = { Result: null, Loading: false, Error: null };

    /** Related lists in the header tabs cap at 300px and scroll internally when larger. */
    public readonly RelatedGridHeight = 300;
    public readonly JournalEntryEntity = MJO_ACCOUNTING_ENTITIES.JournalEntry;

    public AccountingView: OrderAccountingView = 'summary';

    /** Display-only rollup of every journal this order caused. Never a stored JE. */
    public RollupLoading = false;
    public RollupError: string | null = null;
    public RollupCards: OrderJournalCard[] = [];
    public RollupJournalCount = 0;
    /** Every included entry, unnetted — the By line view. */
    public JournalRows: OrderJournalEntryRow[] = [];
    /** "3 entries scheduled after 2026-09-10", or null when nothing is being hidden. */
    public RollupExcludedLabel: string | null = null;
    /** One line per payment fee entry this order shares in full with other orders. */
    public RollupSharedNotes: string[] = [];

    /**
     * The two controls above both views, blank/effective by default.
     *
     * Blank As-of is the LIFETIME view — every entry, past and future — which is what makes the
     * deferred-revenue release visible instead of folded into today's picture (#183 item 1).
     */
    public AccountingAsOf: string | null = null;
    public AccountingBasis: OrderJournalDateBasis = 'effective';

    /** The Export dialog on Rolled up and By line. Built when opened, from what the view shows. */
    public AccountingExportVisible = false;
    public AccountingExportConfig: ExportDialogConfig | null = null;

    public Confirming = false;
    public WritingOff = false;
    public CheckingExternalPayments = false;
    public ExternalPaymentNotice: string | null = null;
    public StatusError: string | null = null;
    /** Set when the order's lines or the catalog could not be read. Shown on the form; holds Confirm. */
    public LoadError: string | null = null;
    public LoadRetrying = false;
    /**
     * One sentence per subscription line whose stated start the confirm replaced (golive #299).
     * Read from the confirm's own record, so it shows right after Confirm and on every later visit.
     */
    public DisplacedStartNotices: string[] = [];
    public PaymentTypes: mjBizAppsOrdersPaymentTypeEntity[] = [];

    /**
     * The order's payment schedule, on the Payment tab: one row per instalment with the date its AR
     * is raised. Null until loaded; a failed read shows its message instead of the table.
     */
    public Instalments: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity[] | null = null;
    public InstalmentsError: string | null = null;
    /** True while the payment schedule editor is open, which shows the installments itself. */
    public ScheduleEditing = false;

    /**
     * What the server's confirm gate would refuse this saved, unbooked order for, one sentence each
     * (`Orders.ConfirmReadiness`, golive #340): concessions awaiting approval, and lines priced or
     * discounted below catalog with no approved concession. Read from the saved order, so it is
     * refreshed on load, after every save (lines save with the header) and after a refresh.
     */
    public ConcessionProblems: string[] = [];
    /**
     * What the confirm gate let through on the order as a whole and does not hold Confirm for, one
     * sentence each: lines priced above their engine price making up for one below (golive #499).
     */
    public ConcessionNotes: string[] = [];
    /** Set when the readiness check itself failed. Confirm stays offered: the server still checks. */
    public ConcessionCheckError: string | null = null;
    private readinessSeq = 0;
    private concessionsSeq = 0;
    private recordEvents: { unsubscribe(): void } | null = null;

    /** Concessions recorded on this order, shown directly on the order form (golive #511). */
    public OrderConcessions: mjBizAppsOrdersOrderConcessionEntity[] = [];
    public ConcessionSalesRules: Map<string, PendingConcessionRuleFacts> = new Map();
    public ConcessionProductNames: Map<string, string> = new Map();
    /** Why the concessions, or who decides them, could not be read; null when they were. */
    public ConcessionListError: string | null = null;
    /** Who decides a self-requested Pending concession instead of the role's holders, by lowercased concession ID. */
    public ConcessionEscalations: Map<string, SelfApprovalEscalationResult> = new Map();
    public CurrentUserID: string | null = null;
    public CurrentUserRoleIDs: Set<string> = new Set();
    /** Non-null while the Request Concession modal is open for a line. */
    public ConcessionDialogTarget: ConcessionDialogTarget | null = null;

    public get ContextTabs(): TabConfig[] {
        return OrderFormTabs(!!this.record?.IsSaved);
    }

    /**
     * Money composition (lines, tender) and the sale's identity (selling company,
     * order type, order date, bill-to) are editable only while the order is still
     * a draft/quote. After Confirm the ledger owns them (golive #262); the form Edit
     * toggle may still open notes, ship-to and the other party details.
     */
    public get ComposeMode(): boolean {
        return this.EditMode && !this.record?.MoneyLocked;
    }

    protected navigationService = inject(NavigationService, { optional: true });
    private readonly confirmService = inject(MJConfirmService);

    override OnFormNavigate(event: FormNavigationEvent): void {
        this.Navigate.emit(event);
        DispatchFormNavigation(event, this.navigationService);
    }

    override async ngOnInit(): Promise<void> {
        await super.ngOnInit();
        // Full-page order is a compose surface. Related hang-ons (Event Order
        // Lines, line-level FKs, etc.) stay off the form — dialogs already
        // hide them via DIALOG_FORM_CONFIG.
        this.Config = { ...(this.Config ?? {}), ShowRelatedEntities: false };
        this.initSections([
            { sectionKey: 'mJBizAppsOrdersOrderLines', sectionName: 'Lines', isExpanded: true },
            { sectionKey: 'mJBizAppsOrdersOrderConcessions', sectionName: 'Concessions', isExpanded: true },
        ]);
        this.restorePrefs();
        this.clampPrefsToVisibleTabs();
        if (!this.record?.IsSaved) {
            // Compose the order, don't reopen last session's payment pane over the catalog.
            this.ActiveTab = null;
            this.ExpandedParty = 'ship';
            this.HeaderExpanded = true;
        }
        // Registered before anything is read: a read that fails must not take Confirm, Void and
        // Reopen off the toolbar with it (golive #505 follow-up).
        this.registerStatusToolbarItems();
        await this.loadOrderData();
        await this.loadPaymentTypes();
        await this.refreshAccountingIfNeeded();
        await this.loadDisplacedStartNotices();
        await this.loadInstalments();
        this.watchRecordForReadiness();
        void this.RefreshConfirmReadiness();
        void this.loadOrderConcessions();

        this.cdr.detectChanges();
    }

    /**
     * The order's lines and the catalog `ConfirmEligibility` reads. Either read failing is shown on
     * the form (`LoadError`) and holds Confirm; nothing here throws, so the rest of the form loads.
     */
    private async loadOrderData(): Promise<void> {
        const order = this.record;
        this.LoadError = null;
        try {
            if (order?.IsSaved && !order.Lines.IsLoaded) {
                await order.Lines.Load();
                if (!order.Lines.IsLoaded) throw new Error('The lines were not returned.');
            }
            // `ConfirmEligibility` reads the catalog to tell which lines need a service period.
            await LoadOrdersEngine(Metadata.Provider, new Metadata().CurrentUser);
        } catch (error) {
            if (this.record === order) this.LoadError = OrderLoadFailureMessage(error);
        }
        this.updateLineBadge();
    }

    /** "Try again" on the load error: re-reads what failed, then what depends on it. */
    public async RetryLoad(): Promise<void> {
        if (this.LoadRetrying) return;
        this.LoadRetrying = true;
        this.cdr.detectChanges();
        try {
            await this.loadOrderData();
            if (!this.LoadError) {
                await this.loadInstalments();
                await this.refreshAccountingIfNeeded();
                void this.RefreshConfirmReadiness();
                void this.loadOrderConcessions();
            }
        } finally {
            this.LoadRetrying = false;
            this.cdr.detectChanges();
        }
    }

    private registerStatusToolbarItems(): void {
        this.RegisterToolbarItem({
            Key: 'confirm-order',
            Text: 'Confirm order',
            Icon: 'fa-solid fa-check-double',
            Variant: 'primary',
            Mode: 'both',
            Order: 5,
            Visible: (record) => {
                const ord = record as OrderHeaderEntity;
                return !ord?.IsBookedOrder && ord?.Status !== 'Voided' && !!ord?.IsSaved;
            },
            Disabled: (record) => {
                if (this.Confirming) return 'Booking order…';
                const ord = record as OrderHeaderEntity;
                if (this.LoadError) return this.LoadError;
                if (this.NeedsPaymentReference) return 'A check or ACH reference is required before confirming.';
                const verdict = ord?.ConfirmEligibility?.();
                if (verdict && !verdict.Allowed) return verdict.Reason ?? 'Cannot confirm this order.';
                const concessions = this.ConcessionBlockers;
                if (concessions.length > 0) return concessions.join(' ');
                if (this.ScheduleMismatch) return `${this.ScheduleMismatch} Edit the schedule on the Payment tab.`;
                return false;
            },
            IsLoading: () => this.Confirming,
            OnClick: async () => this.RunConfirm(),
        });

        this.RegisterToolbarItem({
            Key: 'void-order',
            Text: 'Void',
            Icon: 'fa-solid fa-ban',
            Variant: 'secondary',
            Mode: 'both',
            Order: 6,
            Visible: (record) => {
                const ord = record as OrderHeaderEntity;
                return !ord?.IsBookedOrder && ord?.Status !== 'Voided' && !!ord?.IsSaved;
            },
            OnClick: async () => {
                await this.RunStatusChange('Voided', 'The order could not be voided.');
            },
        });

        this.RegisterToolbarItem({
            Key: 'reopen-draft',
            Text: 'Reopen as draft',
            Icon: 'fa-solid fa-arrow-rotate-left',
            Variant: 'primary',
            Mode: 'both',
            Order: 5,
            Visible: (record) => {
                const ord = record as OrderHeaderEntity;
                return ord?.Status === 'Voided' && !!ord?.IsSaved;
            },
            OnClick: async () => {
                await this.RunStatusChange('Draft', 'The order could not be reopened as a draft.');
            },
        });

        this.RegisterToolbarItem({
            Key: 'write-off-receivable',
            Text: 'Write off',
            Icon: 'fa-solid fa-file-circle-xmark',
            Variant: 'secondary',
            Mode: 'both',
            Order: 8,
            Visible: (record) => {
                const ord = record as OrderHeaderEntity;
                return ord?.Status === 'Confirmed' && !!ord?.IsSaved && Number(ord?.Balance ?? 0) > 0;
            },
            Disabled: () => {
                if (this.WritingOff) return 'Writing off receivable…';
                if (this.EditMode || this.record?.Dirty) return 'Save or discard your edits first';
                return false;
            },
            IsLoading: () => this.WritingOff,
            OnClick: async () => {
                await this.RunWriteOff();
            },
        });
    }

    public SelectTab(key: string): void {
        if (!this.isVisibleTab(key)) return;
        this.ActiveTab = this.ActiveTab === key ? null : key;
        UserInfoEngine.Instance.SetSettingDebounced(CONTEXT_TAB_SETTING, this.ActiveTab ?? '');
        void this.refreshAccountingIfNeeded();
    }

    public SelectParty(party: OrderFormParty): void {
        this.ExpandedParty = NextExpandedParty(this.ExpandedParty, party);
        UserInfoEngine.Instance.SetSettingDebounced(EXPANDED_PARTY_SETTING, this.ExpandedParty ?? '');
    }

    public ToggleHeader(): void {
        this.HeaderExpanded = !this.HeaderExpanded;
        if (this.record?.IsSaved) {
            UserInfoEngine.Instance.SetSettingDebounced(
                HEADER_EXPANDED_SETTING,
                this.HeaderExpanded ? '1' : '0',
            );
        }
    }

    public JumpToBill(): void {
        this.ExpandedParty = 'bill';
    }

    public JumpToPayment(): void {
        this.ActiveTab = 'payment';
        UserInfoEngine.Instance.SetSettingDebounced(CONTEXT_TAB_SETTING, 'payment');
    }

    public get PaymentRequiresReference(): boolean {
        const id = this.record?.InitialPaymentTypeID;
        if (!id) return false;
        return this.PaymentTypes.some((type) => UUIDsEqual(type.ID, id) && type.RequiresReference);
    }

    public get PaymentReference(): string {
        return this.record?.InitialPaymentReference ?? '';
    }

    public SetPaymentReference(value: string): void {
        if (!this.record) return;
        this.record.InitialPaymentReference = value;
        this.StatusError = null;
    }

    public get ShowConfirm(): boolean {
        return (
            !!this.record &&
            !this.LoadError &&
            this.record.ConfirmEligibility().Allowed &&
            !this.NeedsPaymentReference &&
            this.ConcessionBlockers.length === 0 &&
            !this.ScheduleMismatch
        );
    }

    public get NeedsPaymentReference(): boolean {
        return this.PaymentRequiresReference && !this.record?.InitialPaymentReference;
    }

    public get ConfirmBlockedReason(): string | null {
        if (!this.record || this.record.IsBookedOrder) return null;
        if (this.NeedsPaymentReference) return 'A check or ACH reference is required.';
        const verdict = this.record.ConfirmEligibility();
        return verdict.Allowed ? null : (verdict.Reason ?? 'Cannot confirm this order.');
    }

    /**
     * Subscription lines whose stated end gives them a length other than their type's term, one
     * sentence each. Confirm keeps their stated length; they do not block it (golive #338).
     */
    public get TermLengthNotes(): string[] {
        return this.record?.StatedTermLengthNotes() ?? [];
    }

    /** Everything shown under "When this is confirmed": term lengths, then the concession gate's notes. */
    public get ConfirmNotes(): string[] {
        const concessionNotes = this.record?.IsSaved && CanOfferConfirm(this.record.Status).Allowed ? this.ConcessionNotes : [];
        return [...this.TermLengthNotes, ...concessionNotes];
    }

    /** The concession problems that hold Confirm, or none once the order is booked or voided. */
    public get ConcessionBlockers(): string[] {
        if (!this.record?.IsSaved || !CanOfferConfirm(this.record.Status).Allowed) return [];
        return this.ConcessionProblems;
    }

    /** Whether the "Before this can be confirmed" banner shows: anything in {@link ConfirmBlockerList}, or a schedule that does not tie. */
    public get ConfirmBlocked(): boolean {
        return ConfirmBlockerList(this.ConfirmBlockedReason, this.ConcessionBlockers).length > 0 || !!this.ScheduleMismatch;
    }

    /** Why the payment schedule holds the confirm, or null. Only an order that can still be confirmed is judged. */
    public get ScheduleMismatch(): string | null {
        if (!this.record?.IsSaved || !CanOfferConfirm(this.record.Status).Allowed) return null;
        return ScheduleMismatchMessage(this.record.TotalGross, this.Instalments);
    }

    /**
     * Ask the server what its confirm gate would refuse this order for. Only a saved order that can
     * still be confirmed is asked; a later answer replaces an earlier one, and an answer for an
     * order that has since been swapped out is dropped.
     */
    public async RefreshConfirmReadiness(): Promise<void> {
        const order = this.record;
        const seq = ++this.readinessSeq;
        if (!order?.IsSaved || !CanOfferConfirm(order.Status).Allowed) {
            this.ConcessionProblems = [];
            this.ConcessionNotes = [];
            this.ConcessionCheckError = null;
            return;
        }
        let problems: string[] = [];
        let notes: string[] = [];
        let error: string | null = null;
        try {
            const result = await new OrdersConfirmReadinessOperation().Execute({ OrderHeaderID: order.ID });
            if (result.Success && result.Output) {
                problems = result.Output.ConcessionProblems ?? [];
                notes = result.Output.ConcessionNotes ?? [];
            }
            else error = result.ErrorMessage?.trim() || null;
        } catch (e) {
            error = e instanceof Error ? e.message : String(e);
        }
        if (seq !== this.readinessSeq || this.record !== order) return;
        // A line with no revenue band is something to fix before confirming, not a check that failed:
        // it goes in the same list as the other blockers, which also holds the Confirm button.
        if (error && IsRevenueBandMessage(error)) {
            problems = [`${error} ${PICK_BAND_HINT}`];
            error = null;
        }
        this.ConcessionProblems = problems;
        this.ConcessionNotes = notes;
        this.ConcessionCheckError = error
            ? `${/[.!?]$/.test(error) ? error : `${error}.`} Until this is resolved, the order cannot be checked for discounts that need approval.`
            : null;
        this.cdr?.detectChanges();
    }

    /**
     * Resolve a line-level concession blocker to its saved line for the "Request concession" button (golive #511).
     * Null while the line's request is already Pending: the server would keep that one and drop the new reason.
     */
    public ConcessionTargetFor(problem: string): ConcessionDialogTarget | null {
        const order = this.record;
        if (!order?.IsSaved || !CanOfferConfirm(order.Status).Allowed) return null;
        const parsed = ParseLineConcessionBlocker(problem);
        if (!parsed) return null;
        const line = (order.Lines?.Items ?? []).find(
            (l) => l.IsSaved && !!l.ID && Number(l.LineNumber ?? 0) === parsed.LineNumber,
        );
        if (!line) return null;
        const pending = this.OrderConcessions.some(
            (c) => c.Status === 'Pending' && (c.DeliveryForm === 'Price' || c.DeliveryForm === 'Scope') && UUIDsEqual(c.OrderLineID, line.ID),
        );
        if (pending) return null;
        const productName = line.ProductID
            ? (this.ConcessionProductNames.get(line.ProductID.trim().toLowerCase()) ??
                  OrdersEngine.Instance.ProductByID(line.ProductID)?.Name ??
                  null)
            : null;
        return {
            OrderHeaderID: order.ID,
            OrderNumber: order.OrderNumber ?? null,
            Line: line,
            ProductName: productName,
            DeliveryForm: parsed.DeliveryForm,
        };
    }

    /**
     * The order or one of its lines holds edits that are not saved. The server records a concession from the saved line, so one
     * requested now would be for a different amount than the screen shows.
     */
    public get ConcessionRequestNeedsSave(): boolean {
        return !!this.record?.Dirty;
    }

    /** The order is still a draft or a quote, as the server's line-edit rules read it. */
    public get OrderIsEditable(): boolean {
        return !!this.record?.Status && IsEditable(this.record.Status);
    }

    public OpenConcessionDialog(target: ConcessionDialogTarget): void {
        if (this.ConcessionRequestNeedsSave) return;
        this.ConcessionDialogTarget = target;
        this.cdr?.detectChanges();
    }

    public CloseConcessionDialog(): void {
        this.ConcessionDialogTarget = null;
        this.cdr?.detectChanges();
    }

    public async OnConcessionSaved(): Promise<void> {
        this.ConcessionDialogTarget = null;
        await this.loadOrderConcessions();
        await this.RefreshConfirmReadiness();
        this.cdr?.detectChanges();
    }

    public async OnConcessionChanged(): Promise<void> {
        await this.loadOrderConcessions();
        await this.RefreshConfirmReadiness();
        this.cdr?.detectChanges();
    }

    public OpenConcessionRecord(id: string): void {
        this.OnFormNavigate({
            Kind: 'record',
            EntityName: 'MJ_BizApps_Orders: Order Concessions',
            PrimaryKey: CompositeKey.FromID(id),
        });
    }

    /** Non-null while a save or refresh runs: it reads the concessions once when it is done, not at each event. */
    private concessionsReload: { Asked: boolean } | null = null;

    private async withOneConcessionsReload(work: () => Promise<boolean>): Promise<boolean> {
        const reload = { Asked: false };
        this.concessionsReload = reload;
        let done = false;
        try {
            done = await work();
            return done;
        } finally {
            this.concessionsReload = null;
            if (done || reload.Asked) void this.loadOrderConcessions();
        }
    }

    private async loadOrderConcessions(): Promise<void> {
        const order = this.record;
        const seq = ++this.concessionsSeq;
        if (!order?.IsSaved) {
            this.OrderConcessions = [];
            this.ConcessionSalesRules = new Map();
            this.ConcessionEscalations = new Map();
            this.ConcessionListError = null;
            return;
        }
        try {
            const md = new Metadata();
            const user = md.CurrentUser;
            const [concessionsRes, targets] = await Promise.all([
                new RunView().RunView<mjBizAppsOrdersOrderConcessionEntity>({
                    EntityName: 'MJ_BizApps_Orders: Order Concessions',
                    ExtraFilter: `OrderHeaderID = '${RequireUUID(order.ID, 'OrderHeaderID')}'`,
                    OrderBy: '__mj_CreatedAt DESC',
                    ResultType: 'entity_object',
                    BypassCache: true,
                }),
                // Unreadable settings leave the role's holders the buttons; the server still decides who may.
                LoadConcessionEscalationTargets().catch((): string[] => []),
            ]);
            if (seq !== this.concessionsSeq || this.record !== order) return;

            if (!concessionsRes?.Success) throw new Error(concessionsRes?.ErrorMessage || 'no answer');
            const rows = concessionsRes.Results ?? [];
            const ruleIDs = rows.map((r) => r.SalesRuleID).filter((id): id is string => !!id);
            let listError: string | null = null;
            const rules =
                user && ruleIDs.length > 0
                    ? await LoadSalesRulesForConcessions(ruleIDs, Metadata.Provider, user).catch((err: unknown) => {
                          listError = `Who approves these concessions could not be read, so Approve and Decline are not shown: ${messageOf(err)}`;
                          return new Map<string, PendingConcessionRuleFacts>();
                      })
                    : new Map<string, PendingConcessionRuleFacts>();
            const escalations = user
                ? await LoadConcessionEscalations(rows, rules, targets, Metadata.Provider, user)
                : new Map<string, SelfApprovalEscalationResult>();
            if (seq !== this.concessionsSeq || this.record !== order) return;

            const productNames = new Map<string, string>();
            for (const line of order.Lines?.Items ?? []) {
                if (!line.ProductID) continue;
                const prod = OrdersEngine.Instance.ProductByID(line.ProductID);
                if (prod?.Name) productNames.set(line.ProductID.trim().toLowerCase(), prod.Name);
            }

            this.OrderConcessions = rows;
            this.ConcessionSalesRules = rules;
            this.ConcessionProductNames = productNames;
            this.ConcessionListError = listError;
            this.ConcessionEscalations = escalations;
            this.CurrentUserID = user?.ID ?? null;
            this.CurrentUserRoleIDs = new Set(
                (user?.UserRoles ?? []).map((ur) => String(ur.RoleID ?? '').trim().toLowerCase()).filter(Boolean),
            );
            this.cdr?.detectChanges();
        } catch (err) {
            if (seq !== this.concessionsSeq || this.record !== order) return;
            // The form still works, but an empty list would read as "no concessions on this order".
            this.OrderConcessions = [];
            this.ConcessionListError = `This order's concessions could not be read: ${messageOf(err)}`;
            this.cdr?.detectChanges();
        }
    }

    /** Re-ask after every save (lines save with the header) and every reload of the record. */
    private watchRecordForReadiness(): void {
        this.recordEvents?.unsubscribe();
        this.recordEvents =
            this.record?.RegisterEventHandler((event) => {
                if (event.type === 'save' || event.type === 'load_complete') {
                    void this.RefreshConfirmReadiness();
                    if (this.concessionsReload) this.concessionsReload.Asked = true;
                    else void this.loadOrderConcessions();
                }
            }) ?? null;
    }

    override ngOnDestroy(): void {
        this.recordEvents?.unsubscribe();
        this.recordEvents = null;
        super.ngOnDestroy();
    }

    /** True when this booked order has an external invoice document number and an open balance waiting on payment. */
    public get ShowCheckExternalPayments(): boolean {
        return (
            !!this.record?.IsSaved &&
            !!this.record?.IsBookedOrder &&
            Number(this.record?.Balance ?? 0) > 0 &&
            !!this.record?.ExternalDocumentNumber?.trim()
        );
    }

    /** Run the external payment poll from the order's Payment tab and refresh the order if money arrived. */
    public async CheckExternalPaymentsNow(): Promise<void> {
        if (!this.record?.IsSaved || this.CheckingExternalPayments) return;
        // The poll is not scoped to this order, so it asks first, as the invoicing queue does.
        if (!(await this.confirmService.Confirm({
                title: 'Check the rail for payments now?',
                message: 'This reads every payment the rail reported since the last poll, for all orders on it, not only this one, and records each cleared one as cash against its order.',
                detail: 'The scheduled poll would do this on its own at its next run.',
                type: 'warning',
                confirmText: 'Check and record',
                cancelText: 'Not yet',
            }))) return;
        this.CheckingExternalPayments = true;
        this.ExternalPaymentNotice = null;
        this.StatusError = null;
        this.cdr?.detectChanges();
        try {
            const result = await new OrdersPollExternalPaymentsOperation().Execute({ Preview: false });
            const out = result.Output;
            if (!result.Success || !out) {
                const notice = FormatExternalPaymentPollError(result.ErrorMessage, 'order');
                if (notice.Tone === 'warning') {
                    this.ExternalPaymentNotice = notice.Text;
                } else {
                    this.StatusError = notice.Text;
                }
                return;
            }
            this.ExternalPaymentNotice = out.Message ?? `${out.Captured} payment(s) recorded.`;
            if (out.Captured > 0) {
                await this.RefreshRecord();
            }
        } catch (error) {
            const notice = FormatExternalPaymentPollError(error, 'order');
            if (notice.Tone === 'warning') {
                this.ExternalPaymentNotice = notice.Text;
            } else {
                this.StatusError = notice.Text;
            }
        } finally {
            this.CheckingExternalPayments = false;
            this.cdr?.detectChanges();
        }
    }

    /** Write off the open uncollectible receivable on a confirmed order (bc-aidp-next-golive#496). */
    public async RunWriteOff(): Promise<void> {
        if (!this.record?.IsSaved || this.WritingOff || this.record.Status !== 'Confirmed') return;
        const balance = Number(this.record.Balance ?? 0);
        if (!(balance > 0)) return;

        this.WritingOff = true;
        this.StatusError = null;
        this.cdr?.detectChanges();
        try {
            const defaultReason = 'Uncollectible receivable write-off';
            const preview = await new OrdersWriteOffReceivableOperation().Execute({
                OrderHeaderID: this.record.ID,
                Reason: defaultReason,
                Preview: true,
            });
            const previewOut = preview.Output;
            if (!preview.Success || !previewOut?.Success) {
                this.StatusError = previewOut?.Message || preview.ErrorMessage?.trim() || 'Could not preview write-off.';
                return;
            }

            const amountLabel = (previewOut.WrittenOffAmount ?? balance).toLocaleString('en-US', {
                style: 'currency',
                currency: 'USD',
            });
            const confirmed = await this.confirmService.Confirm({
                title: `Write off ${amountLabel} on ${this.record.OrderNumber ?? 'this order'}?`,
                message: `This posts a balancing journal entry (Dr Bad Debt Expense / Cr Accounts Receivable) for ${amountLabel}, marks open installments WrittenOff, and clears the remaining balance.`,
                detail: 'This action posts to the ledger and removes the order from the overdue worklist.',
                type: 'warning',
                confirmText: 'Write off receivable',
                cancelText: 'Cancel',
            });
            if (!confirmed) return;

            const exec = await new OrdersWriteOffReceivableOperation().Execute({
                OrderHeaderID: this.record.ID,
                Reason: defaultReason,
                Preview: false,
            });
            const out = exec.Output;
            if (!exec.Success || !out?.Success) {
                this.StatusError = out?.Message || exec.ErrorMessage?.trim() || 'Write-off failed.';
                return;
            }
            await this.RefreshRecord();
            await this.loadInstalments();
        } catch (error) {
            this.StatusError = error instanceof Error ? error.message : String(error);
        } finally {
            this.WritingOff = false;
            this.cdr?.detectChanges();
        }
    }

    /** Void or reopen. A refusal leaves the previous status in place and shows the reason. */
    public async RunStatusChange(status: OrderHeaderEntity['Status'], fallbackMessage: string): Promise<void> {
        if (!this.record) return;
        this.StatusError = null;
        try {
            await this.record.SaveStatus(status, fallbackMessage);
        } catch (error) {
            this.StatusError = error instanceof Error ? error.message : String(error);
        } finally {
            this.cdr.detectChanges();
        }
    }

    public async RunConfirm(): Promise<void> {
        if (!this.record || this.Confirming || !this.ShowConfirm) return;
        this.Confirming = true;
        this.StatusError = null;
        try {
            if (this.record.Dirty) {
                const saveResult = await this.record.Save();
                if (!saveResult) {
                    throw new Error(
                        this.record.LatestResult?.CompleteMessage?.trim() || 'Failed to save order changes before confirming.',
                    );
                }
            }
            const outcome = await this.record.Confirm();
            this.DisplacedStartNotices = outcome.DisplacedTermStarts.map(DescribeDisplacedTermStart);
            // Confirm invoices any instalment already due, so the AR column changes with it.
            await this.loadInstalments();
            this.updateLineBadge();
            if (this.EditMode) {
                this.EditMode = false;
            }
        } catch (error) {
            this.StatusError = error instanceof Error ? error.message : String(error);
        } finally {
            this.Confirming = false;
            this.updateLineBadge();
            this.cdr.detectChanges();
        }
    }

    public SetAccountingView(view: OrderAccountingView): void {
        if (this.AccountingView === view) return;
        this.AccountingView = view;
        UserInfoEngine.Instance.SetSettingDebounced(ACCOUNTING_VIEW_SETTING, view);
        if (view !== 'waterfall' && !this.journalData) void this.refreshAccountingIfNeeded();
    }

    public CardIsBalanced(card: OrderJournalCard): boolean {
        return Math.abs(card.TotalDebit - card.TotalCredit) < 0.005;
    }

    public SourceLineLabel(count: number): string {
        return count === 1 ? '1 source line' : `${count} source lines`;
    }

    public get HeaderTitle(): string {
        return this.record?.OrderNumber || 'New order';
    }

    public get HeaderSubtitle(): string {
        const bits = [
            this.partyName('BillTo'),
            this.record?.Company,
        ].filter((value): value is string => !!value);
        if (bits.length) return bits.join(' · ');
        return this.record?.IsSaved ? '' : 'Who is buying, and what';
    }

    public get HeaderDateLabel(): string {
        const date = this.record?.OrderDate;
        if (!date) return '';
        const label = FormatDate(date, { Numeric: true });
        return label === '—' ? '' : label;
    }

    public get HeaderCollapsedMeta(): string {
        return [this.HeaderSubtitle, this.HeaderDateLabel].filter((bit) => bit.length > 0).join(' · ');
    }

    public get ShowStatusChip(): boolean {
        return !!this.record?.IsSaved;
    }

    public get StatusChipClass(): string {
        switch (this.record?.Status) {
            case 'Confirmed':
                return 'mjo-oh-chip mjo-oh-chip--ok';
            case 'Voided':
                return 'mjo-oh-chip mjo-oh-chip--void';
            default:
                return 'mjo-oh-chip';
        }
    }

    public get BillToName(): string {
        return this.partyName('BillTo') || 'Choose who pays';
    }

    public get BillToDetail(): string {
        const address = FormatSoldAddress(() => this.record?.BillToAddressAsSold ?? null)
            || this.FormatEmbeddedAddress(this.record?.BillToAddressID_Object)
            || this.record?.BillToAddress;
        const person = this.record?.BillToPersonID ? this.record.BillToPerson : null;
        const bits = [person, this.record?.PaymentTermsType, address]
            .filter((value): value is string => !!value);
        return bits.length ? bits.join(' · ') : 'Person or organization';
    }

    public get ShipToName(): string {
        if (!this.record) return 'Same as bill to';
        return this.partyName('ShipTo') || 'Same as bill to';
    }

    /**
     * The organization's name, else the person's, for one side of the order — counting only a
     * name whose ID is still set. The name fields are read-only view columns that keep the name
     * of a party the user has just cleared until the record reloads.
     */
    private partyName(side: 'BillTo' | 'ShipTo'): string | null {
        const r = this.record;
        if (!r) return null;
        const organization = side === 'BillTo'
            ? (r.BillToOrganizationID ? r.BillToOrganization : null)
            : (r.ShipToOrganizationID ? r.ShipToOrganization : null);
        const person = side === 'BillTo'
            ? (r.BillToPersonID ? r.BillToPerson : null)
            : (r.ShipToPersonID ? r.ShipToPerson : null);
        return organization || person || null;
    }

    public get ShipToDetail(): string {
        return FormatSoldAddress(() => this.record?.ShipToAddressAsSold ?? null)
            || this.FormatEmbeddedAddress(this.record?.ShipToAddressID_Object)
            || this.record?.ShipToAddress
            || 'Header default — override when it ships elsewhere';
    }

    private FormatEmbeddedAddress(address: { Line1?: string | null; City?: string | null; StateProvince?: string | null; PostalCode?: string | null } | null | undefined): string {
        return address ? FormatPartyAddress(address) : '';
    }

    public get ShipToIsSame(): boolean {
        if (!this.record) return true;
        return !this.record.ShipToOrganizationID && !this.record.ShipToPersonID && !this.record.ShipToAddressID;
    }

    public get BillToFieldName(): string {
        return this.record?.BillToOrganizationID ? 'BillToOrganizationID' : 'BillToPersonID';
    }

    public get ShipToFieldName(): string {
        if (this.record?.ShipToOrganizationID) return 'ShipToOrganizationID';
        if (this.record?.ShipToPersonID) return 'ShipToPersonID';
        return this.BillToFieldName;
    }

    /**
     * Organizations cleared with the person they employed, which the user can put back (#356).
     * Nothing records that a default stamped them, so the form says what it did.
     */
    public ClearedEmployerNotice: { Message: string; Cleared: PartyOrganizationClear[] } | null = null;

    public async OnPartyPersonChange(side: 'BillTo' | 'ShipTo', change: { OldValue: unknown; NewValue: unknown }): Promise<void> {
        if (!this.record || !this.EditMode) return;
        const record = this.record;
        // Read before the clear: the name columns still describe the previous party until reload.
        const names: Record<PartyOrganizationClear['Field'], string | null> = {
            BillToOrganizationID: record.BillToOrganization,
            ShipToOrganizationID: record.ShipToOrganization,
        };
        // The defaults the previous person brought with them go first, so a replacement person
        // brings their own instead of inheriting the old copies.
        const cleared = await record.ClearPersonParty(side, (change.OldValue as string | null) || null);
        if (change.NewValue) await record.ApplyPersonPartyDefaults(side);
        // A replacement at the same employer brought the same organization back: nothing to undo.
        const lost = cleared.filter((c) => !UUIDsEqual(record.Get(c.Field) as string | null, c.OrganizationID));
        this.ClearedEmployerNotice = lost.length ? { Message: DescribeClearedEmployers(lost, names), Cleared: lost } : null;
        this.cdr.detectChanges();
    }

    public UndoClearedEmployers(): void {
        if (!this.record || !this.ClearedEmployerNotice) return;
        this.record.RestorePartyOrganizations(this.ClearedEmployerNotice.Cleared);
        this.ClearedEmployerNotice = null;
        this.cdr.detectChanges();
    }

    public DismissClearedEmployers(): void {
        this.ClearedEmployerNotice = null;
    }

    public get hasBillTo(): boolean {
        return !!(this.record?.BillToOrganizationID || this.record?.BillToPersonID);
    }

    public get NeedsBillTo(): boolean {
        return !this.hasBillTo;
    }

    public get NeedsLine(): boolean {
        return (this.record?.Lines.Items.length ?? 0) === 0;
    }

    public LineBadge: number | undefined = undefined;

    public updateLineBadge(): void {
        const count = this.record?.Lines.Items.length ?? 0;
        this.LineBadge = count > 0 ? count : undefined;
    }

    public get TotalLabel(): string {
        return this.record?.IsSaved ? 'Total' : 'Subtotal';
    }

    /** An amount in the accounting tables. Zero prints as $0.00, quieter, so a column is never read as missing. */
    public RollupAmount(value: number): string {
        return FormatMoney(value || 0);
    }

    /**
     * An entry's description for the one-line column, without the order number every entry on this
     * tab starts with: "Order ORD-1 line 3 — recognize X" reads "Line 3 — recognize X".
     */
    public JournalDescription(description: string | null | undefined): string {
        const text = (description ?? '').trim();
        const number = this.record?.OrderNumber;
        const prefix = number ? `Order ${number} ` : '';
        if (!prefix || !text.startsWith(prefix)) return text;
        const rest = text.slice(prefix.length).trim();
        return rest ? rest.charAt(0).toUpperCase() + rest.slice(1) : text;
    }

    /** An entry's batch in one cell: its number and status, or that it has none yet. */
    public JournalBatch(row: { BatchNumber: string; BatchStatus: string }): string {
        if (!row.BatchNumber) return row.BatchStatus || 'Not batched';
        return row.BatchStatus ? `${row.BatchNumber} · ${row.BatchStatus}` : row.BatchNumber;
    }

    public RollupNetIsZero(debit: number, credit: number): boolean {
        return Math.round(Number(debit ?? 0) * 100) === Math.round(Number(credit ?? 0) * 100);
    }

    /** The Entries view's sort: which column, and which way. Null leaves the entries as loaded, by effective date. */
    public JournalSort: { Key: JournalSortKey; Descending: boolean } | null = null;

    /** A heading was clicked: sort by it ascending, then descending on a second click, then back to the loaded order. */
    public SortJournalRows(key: JournalSortKey): void {
        if (this.JournalSort?.Key !== key) this.JournalSort = { Key: key, Descending: false };
        else if (!this.JournalSort.Descending) this.JournalSort = { Key: key, Descending: true };
        else this.JournalSort = null;
    }

    public JournalSortedBy(key: JournalSortKey): boolean {
        return this.JournalSort?.Key === key;
    }

    /** `aria-sort` for a heading, which also picks its arrow. */
    public JournalSortState(key: JournalSortKey): 'ascending' | 'descending' | 'none' {
        if (this.JournalSort?.Key !== key) return 'none';
        return this.JournalSort.Descending ? 'descending' : 'ascending';
    }

    /** The entries in the chosen order. Ties keep the loaded order, so a sort is stable and repeatable. */
    public get SortedJournalRows(): OrderJournalEntryRow[] {
        const sort = this.JournalSort;
        if (!sort) return this.JournalRows;
        return SortJournalEntryRows(this.JournalRows, sort.Key, sort.Descending, (row) => this.JournalBatch(row), (row) => this.JournalDescription(row.Description));
    }

    /** The entries whose lines are showing in the Entries view, by journal entry ID. */
    private readonly openJournalRows = new Set<string>();

    public IsJournalRowOpen(id: string): boolean {
        return this.openJournalRows.has(id);
    }

    public ToggleJournalRow(id: string): void {
        if (this.openJournalRows.has(id)) this.openJournalRows.delete(id);
        else this.openJournalRows.add(id);
    }

    /** Debit less credit, to the cent: a net credit reads in parentheses, as a ledger writes it, and an even account reads $0.00. */
    public RollupNet(debit: number, credit: number): string {
        return FormatMoney((Math.round(Number(debit ?? 0) * 100) - Math.round(Number(credit ?? 0) * 100)) / 100, { Sign: 'parentheses' });
    }

    /**
     * One of the three hero amounts, as text.
     *
     * A DASH HERE MEANS "NOT COMPUTED YET" AND NOTHING ELSE. `FormatMoney` renders null as an
     * em-dash for loading states; a real zero prints `$0.00`. So an unpaid $895 order that showed
     * `—` for Balance was not saying "nothing due", it was saying "I don't know" — and a collections
     * screen that cannot tell those apart is worse than one that guesses (bc-aidp-next-golive#186).
     *
     * Both figures therefore fall back rather than give up. `AmountPaid` is NOT NULL in the schema,
     * so nothing but an absent record can make it unknown. `Balance` is the rollup the database
     * owns, and until a line is persisted there is no row to own it — before then the answer is
     * arithmetic the pricing preview already has: everything billed, less anything paid.
     */
    public Money(kind: 'total' | 'paid' | 'balance'): string {
        const opts = this.heroMoneyOptions();
        if (kind === 'paid') {
            if (!this.record) return '—';
            return FormatMoney(this.AmountPaidAmount, opts);
        }
        if (kind === 'balance') {
            if (!this.record) return '—';
            const balance = this.balanceAmount();
            if (balance == null) return this.Pricing.Loading ? '…' : '—';
            return FormatMoney(balance, opts);
        }
        const total = this.heroTotalAmount();
        if (total == null) return this.Pricing.Loading ? '…' : '—';
        return FormatMoney(total, opts);
    }

    /** Never null on a record that exists — `AmountPaid` is NOT NULL, and an unsaved order is at zero. */
    private get AmountPaidAmount(): number {
        return this.record?.AmountPaid ?? 0;
    }

    /**
     * What is owed. The persisted rollup when the row has one, otherwise derived from the same
     * total the header is already showing — so the trio stays internally consistent on a draft
     * that has not been saved yet. Null only while pricing has produced no total at all.
     */
    private balanceAmount(): number | null {
        if (this.record?.Balance != null) return this.record.Balance;
        const total = this.heroTotalAmount();
        return total == null ? null : total - this.AmountPaidAmount;
    }

    /** Hide `.00` only when every visible hero amount is a whole dollar. */
    private heroMoneyOptions(): { Round: boolean } {
        return { Round: !this.heroMoneyAmounts().some(HasCents) };
    }

    private heroMoneyAmounts(): Array<number | null | undefined> {
        const amounts: Array<number | null | undefined> = [this.heroTotalAmount()];
        // The two derived figures are visible on an unsaved order now, so they get a vote on
        // whether the trio hides its cents — otherwise a $45.50 balance renders as `$46`.
        if (this.record) {
            amounts.push(this.AmountPaidAmount, this.balanceAmount());
        }
        return amounts;
    }

    private heroTotalAmount(): number | null {
        const preview = this.Pricing.Result?.Totals;
        // Gross on an unsaved order too: tax and charges are what the order will book (#838).
        if (preview) return preview.GrossTotal;
        if (!this.record?.IsSaved) return null;
        return this.record.TotalGross;
    }

    public OnPricingChanged(state: MJOPricingState): void {
        this.Pricing = state;
        this.updateLineBadge();
        this.cdr.detectChanges();
    }

    public OpenBillTo(event: Event): void {
        event.preventDefault();
        event.stopPropagation();
        if (this.record?.BillToOrganizationID) {
            this.openRecord(MJO_COMMON_ENTITIES.Organization, this.record.BillToOrganizationID);
            return;
        }
        if (this.record?.BillToPersonID) {
            this.openRecord(MJO_COMMON_ENTITIES.Person, this.record.BillToPersonID);
        }
    }

    public OpenShipTo(event: Event): void {
        event.preventDefault();
        event.stopPropagation();
        if (this.record?.ShipToOrganizationID) {
            this.openRecord(MJO_COMMON_ENTITIES.Organization, this.record.ShipToOrganizationID);
            return;
        }
        if (this.record?.ShipToPersonID) {
            this.openRecord(MJO_COMMON_ENTITIES.Person, this.record.ShipToPersonID);
            return;
        }
        this.OpenBillTo(event);
    }

    public OpenProduct(id: string): void {
        this.openRecord(MJO_ENTITIES.Product, id);
    }

    /** The initial payment's received day (`YYYY-MM-DD`), or '' when it takes the order's date. */
    public get InitialPaymentReceivedDay(): string {
        return ToISODate(this.record?.InitialPaymentReceivedDate) ?? '';
    }

    public SetInitialPaymentReceivedDay(value: string): void {
        if (!this.record) return;
        this.record.InitialPaymentReceivedDate = AsDateValue(value);
    }

    public get InitialPaymentReceivedHint(): string {
        return this.InitialPaymentReceivedDay
            ? 'The payment is dated this day.'
            : "Leave blank to date the payment on the order's date.";
    }

    public get PaymentParams(): RunViewParams | null {
        if (!this.record?.IsSaved || !this.record.ID) return null;
        return {
            EntityName: MJO_ENTITIES.PaymentHeader,
            ExtraFilter: `ID IN (SELECT PaymentHeaderID FROM [__mj_BizAppsOrders].[vwPaymentLines] WHERE OrderHeaderID = '${this.record.ID}')`,
            ResultType: 'entity_object',
        };
    }

    public get ChargeParams(): RunViewParams | null {
        if (!this.record?.IsSaved) return null;
        return this.BuildRelationshipViewParamsByEntityName(MJO_ENTITIES.OrderCharge, 'OrderHeaderID');
    }

    public get SubscriptionParams(): RunViewParams | null {
        return SubscriptionViewParams(this.lineIDs, this.subscriptionIDs);
    }

    private get lineIDs(): string[] {
        if (!this.record?.Lines?.IsLoaded) return [];
        return this.record.Lines.Items.map((line) => line.ID).filter((id): id is string => !!id);
    }

    /** Subscriptions referenced by any line on this order (created, extended, or renewed, golive #522). */
    private get subscriptionIDs(): string[] {
        if (!this.record?.Lines?.IsLoaded) return [];
        const ids: string[] = [];
        for (const line of this.record.Lines.Items) {
            if (line.SubscriptionID) ids.push(line.SubscriptionID);
            if (line.RenewsSubscriptionID) ids.push(line.RenewsSubscriptionID);
        }
        return ids;
    }

    private restorePrefs(): void {
        const tab = UserInfoEngine.Instance.GetSetting(CONTEXT_TAB_SETTING);
        if (tab && this.isVisibleTab(tab)) this.ActiveTab = tab;
        if (this.record?.IsSaved) {
            this.ExpandedParty = ExpandedPartyFromPref(UserInfoEngine.Instance.GetSetting(EXPANDED_PARTY_SETTING));
        } else {
            this.ExpandedParty = 'ship';
        }
        const view = UserInfoEngine.Instance.GetSetting(ACCOUNTING_VIEW_SETTING);
        if (view === 'summary' || view === 'detail') this.AccountingView = view;
        this.HeaderExpanded = OrderHeaderExpandedFromPref(
            !!this.record?.IsSaved,
            UserInfoEngine.Instance.GetSetting(HEADER_EXPANDED_SETTING),
        );
    }

    private clampPrefsToVisibleTabs(): void {
        if (this.ActiveTab && !this.isVisibleTab(this.ActiveTab)) this.ActiveTab = null;
    }

    private isVisibleTab(key: string): key is OrderFormContextTab {
        return this.ContextTabs.some((tab) => tab.key === key);
    }

    public RevRecJournalEntries: mjBizAppsAccountingJournalEntryEntity[] = [];

    /** The one fetched snapshot every accounting view is derived from. Null until the tab is opened. */
    private journalData: OrderJournalData | null = null;

    /**
     * After the whole order has saved, lines included, read the schedule again. The record's own
     * `save` event fires when the header is written, which can be before its lines are, so a read
     * made then showed the schedule editor the old line totals until the page was reloaded.
     */
    override async SaveRecord(StopEditModeAfterSave: boolean): Promise<boolean> {
        const saved = await this.withOneConcessionsReload(() => super.SaveRecord(StopEditModeAfterSave));
        if (saved) {
            await this.loadInstalments();
            void this.RefreshConfirmReadiness();
            this.cdr?.detectChanges();
        }
        return saved;
    }

    /**
     * The schedule is read once at open, so the form's Refresh reads it again too: rows added or
     * changed elsewhere (another screen, Data Explorer, Sales) appear without reopening the order.
     */
    override async RefreshRecord(): Promise<boolean> {
        const refreshed = await this.withOneConcessionsReload(() => super.RefreshRecord());
        if (refreshed) {
            await this.loadInstalments();
            this.cdr.detectChanges();
        }
        return refreshed;
    }

    /** The schedule editor saved: show the new installments, and let the confirm checks see them. */
    public async OnScheduleSaved(): Promise<void> {
        await this.loadInstalments();
        void this.RefreshConfirmReadiness();
        this.cdr.detectChanges();
    }

    private instalmentsSeq = 0;

    /** Read the order's schedule. A later call's answer replaces an earlier one's, whichever returns first. */
    private async loadInstalments(): Promise<void> {
        const order = this.record;
        if (!order?.IsSaved) return;
        const seq = ++this.instalmentsSeq;
        let rows: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity[] | null = null;
        let failure: string | null = null;
        try {
            rows = await order.LoadPaymentSchedule();
        } catch (error) {
            failure = error instanceof Error ? error.message : 'Could not read this order’s payment schedule.';
        }
        if (seq !== this.instalmentsSeq || this.record !== order) return;
        this.Instalments = rows;
        this.InstalmentsError = failure;
    }

    public get NoScheduleNote(): string {
        return NoScheduleARNote(!!this.record?.IsBookedOrder);
    }

    public InstalmentAR(row: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity): string {
        return InstalmentARLabel(row);
    }

    public InstalmentDue(row: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity): string {
        return FormatDate(row.DueDate, { Numeric: true });
    }

    public InstalmentAmount(row: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity): string {
        return FormatMoney(row.Amount);
    }

    public OpenInstalment(row: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity): void {
        this.openRecord(MJO_ENTITIES.OrderHeaderPaymentSchedule, String(row.ID));
    }

    /** The AR link: opens the journal entry the instalment's invoice posted, not the row. */
    public OpenInstalmentEntry(event: Event, row: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity): void {
        event.stopPropagation();
        if (row.JournalEntryID) this.OnJournalRowSelected(row.JournalEntryID);
    }

    /** Booked orders only. A failed read shows no notice rather than blocking the form. */
    private async loadDisplacedStartNotices(): Promise<void> {
        if (!this.record?.IsBookedOrder) return;
        try {
            const moved = await this.record.LoadDisplacedTermStarts();
            this.DisplacedStartNotices = moved.map(DescribeDisplacedTermStart);
        } catch (error) {
            console.warn('Could not read changed service dates for this order', error);
        }
    }

    private async loadPaymentTypes(): Promise<void> {
        try {
            this.PaymentTypes = await GetPaymentTypes(this.ProviderToUse?.CurrentUser);
        } catch {
            this.PaymentTypes = [];
        }
    }

    /**
     * Load every journal behind this order, once, and derive all three views from it.
     *
     * ONE fetch feeds Rolled up, By line and the waterfall. That is not just economy: the As-of date
     * and the basis toggle are applied to the SAME snapshot by pure functions, so the two views
     * cannot end up disagreeing about what is included (#183 item 9).
     */
    private async refreshAccountingIfNeeded(): Promise<void> {
        if (this.ActiveTab !== 'accounting' || !this.record?.IsSaved) return;
        this.RollupLoading = true;
        this.RollupError = null;
        this.cdr.detectChanges();
        try {
            const user = this.ProviderToUse?.CurrentUser;
            const origins = await GetOrderJournalOrigins(String(this.record.ID ?? ''), this.lineIDs, user);
            this.journalData = await LoadOrderJournalData(origins, user);
            this.RevRecJournalEntries = await LoadRevRecJournalEntries(origins.LineAndTermIDs, user);
        } catch (error) {
            this.journalData = null;
            this.RevRecJournalEntries = [];
            this.RollupError = error instanceof Error ? error.message : 'Could not load this order’s journals.';
        } finally {
            this.applyAccountingView();
            this.RollupLoading = false;
            this.cdr.detectChanges();
        }
    }

    /** Re-derive both views from the loaded snapshot. No I/O — moving the As-of date must not refetch. */
    private applyAccountingView(): void {
        const data = this.journalData;
        if (!data) {
            this.RollupCards = [];
            this.RollupJournalCount = 0;
            this.RollupExcludedLabel = null;
            this.RollupSharedNotes = [];
            this.JournalRows = [];
            return;
        }
        const options = { AsOf: this.AccountingAsOf, Basis: this.AccountingBasis };
        const rollup = BuildOrderJournalRollup(data, options);
        this.RollupCards = rollup.Cards;
        this.RollupJournalCount = rollup.JournalCount;
        this.RollupExcludedLabel = ExcludedEntriesLabel(rollup, this.AccountingAsOf);
        this.RollupSharedNotes = rollup.SharedPaymentNotes;
        this.JournalRows = BuildOrderJournalEntryRows(data, options);
    }

    /** Whether the current view has anything to export. */
    public get CanExportAccounting(): boolean {
        if (this.RollupLoading || this.RollupError) return false;
        if (this.AccountingView === 'summary') return this.RollupCards.length > 0;
        if (this.AccountingView === 'detail') return this.JournalRows.length > 0;
        return false;
    }

    /**
     * Open MJ's export dialog on the current view, under the same As-of date and basis as the screen.
     * By line exports one row per journal line (account and dimensions live on lines, not entries).
     */
    public OpenAccountingExport(): void {
        const data = this.journalData;
        if (!data || !this.CanExportAccounting) return;
        const options = { AsOf: this.AccountingAsOf, Basis: this.AccountingBasis };
        const byLine = this.AccountingView === 'detail';
        const result = byLine
            ? BuildOrderJournalLineExport(data, options)
            : BuildOrderJournalRollupExport(BuildOrderJournalRollup(data, options));
        const order = this.record?.OrderNumber || 'order';
        const asOf = this.AccountingAsOf ? `-as-of-${this.AccountingAsOf}` : '';
        this.AccountingExportConfig = {
            data: result.Rows,
            columns: result.Columns,
            defaultFileName: `${order}-journal-${byLine ? 'by-line' : 'rolled-up'}${asOf}`,
            availableFormats: ['excel', 'csv'],
            defaultFormat: 'excel',
            dialogTitle: byLine ? 'Export journal lines' : 'Export rolled-up journal',
        };
        this.AccountingExportVisible = true;
    }

    public CloseAccountingExport(): void {
        this.AccountingExportVisible = false;
    }

    /** The As-of box. Blank means lifetime, which is the default and the point of item 1. */
    public OnAccountingAsOfChanged(value: string): void {
        this.AccountingAsOf = value || null;
        this.applyAccountingView();
    }

    public SetAccountingBasis(basis: OrderJournalDateBasis): void {
        if (this.AccountingBasis === basis) return;
        this.AccountingBasis = basis;
        this.applyAccountingView();
    }

    public SharedOrdersLabel(count: number): string {
        return `Shared with ${count} other ${count === 1 ? 'order' : 'orders'}`;
    }

    public JournalDate(value: DateCell): string {
        return FormatDate(value, { Numeric: true });
    }

    public OnJournalRowSelected(id: string): void {
        this.OnFormNavigate({
            Kind: 'record',
            EntityName: MJO_ACCOUNTING_ENTITIES.JournalEntry,
            PrimaryKey: CompositeKey.FromID(id),
        });
    }

    public OnJournalEntrySelected(je: mjBizAppsAccountingJournalEntryEntity): void {
        this.OnJournalRowSelected(String(je.ID ?? ''));
    }

    private openRecord(entityName: string, id: string): void {
        this.Navigate.emit({
            Kind: 'record',
            EntityName: entityName,
            PrimaryKey: CompositeKey.FromID(id),
        });
    }
}

/** Tree-shaking prevention anchor. */
export function LoadOrderHeaderFormComponent(): void {
    void BizAppsOrderHeaderFormComponent;
}
