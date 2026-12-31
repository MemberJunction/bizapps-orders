import { ChangeDetectorRef, Component, ElementRef, EventEmitter, DoCheck, Input, OnDestroy, Output, ViewChild, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import {
    BaseEntity,
    CompositeKey,
    Metadata,
    RunView,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';
import { MJDatepickerComponent, MJEmptyStateComponent } from '@memberjunction/ng-ui-components';
import {
    BaseFormComponent,
    BaseFormsModule,
    type EntityFormConfig,
    type FormNavigationEvent,
} from '@memberjunction/ng-base-forms';
import { PartyFieldComponent } from '@mj-biz-apps/common-ng';
import {
    OrderHeaderEntity,
    OrderLineEntity,
    OrdersCheckCoverageOverlapOperation,
    ClampLineQuantity,
    CoverageOverlapReasonMissing,
    ExtraSeatLinesNeeded,
    CanRestoreLineDefault,
    DefaultTermEnd,
    DefaultTermStart,
    KeptStatedEnd,
    IsLinePriceOverridden,
    KeepsPriceOnBandPick,
    LineNeedsOverrideReason,
    LineNeedsRevenueBand,
    LinePriceOverrideReason,
    ListApplicablePrices,
    ProductHasRevenueBands,
    LoadOrdersEngine,
    OrdersEngine,
    ParseAddressSnapshot,
    RestoreLineDefault,
    UserCanRunAlongside,
    loadApplicabilityContext,
    priceOverrideCatalogInstalled,
    userPriceOverrideKind,
    type ApplicablePrice,
    type CheckCoverageOverlapOutput,
    type PriceOverrideKind,
    type mjBizAppsOrdersOrderAdjustmentEntity,
    type mjBizAppsOrdersOrderLineEntity,
    IsRevenueBandMessage,
} from '@mj-biz-apps/orders-entities';
import { MJOConsequenceChipComponent, MJOPriceSourceBadgeComponent } from '../../panels/chips.component';
import { MJOLinePricePickerComponent } from '../../panels/line-price-picker.component';
import { FormatDate, FormatMoney, FormatMoneyInput, MJOMoneyPipe, ParseMoneyInput } from '../../panels/money-format';
import { MJOMoneyInputDirective } from '../../panels/money-input.directive';
import { MJO_ENTITIES } from '../../data/entity-names';
import {
    BookedTermStart,
    ContinuationStartFrom,
    GetCatalogOptions,
    GetDimensionOptions,
    GetLineDimensionsForOrder,
    GetCompanyDimensionValueIDs,
    GetDiscountAuthority,
    GetExistingHolding,
    GetSubscriptionContinuation,
    KeepSellingCompanyProducts,
    RankCatalogMatches,
    type MJODimensionOption,
    type MJODiscountAuthority,
    type MJOExistingHolding,
    type MJOProductOption,
} from '../../data/orders-queries';
import { MJOOrderLineDetailsPanelComponent } from './order-line-details-panel.component';
import { MJOPartyAddressPickerComponent } from './party-address-picker.component';
import { FormatSoldAddress } from './order-header-prefs';
import { BuildStampedTags, type MJOStampedTag } from './line-stamped-tags';
import { ScrollPickerCursorIntoView } from './picker-scroll';
import { MJOPricingScheduler, type MJOEngineDefault, type MJOLinePrice, type MJOPricingState } from '../../services/pricing-scheduler.service';

import {
    ExtensionCollapsedHint,
    ExtensionToggleLabel,
    DescribeSeatSplit,
} from './line-extension-fields';
import { CachedExtensionEntityInfo, CachedExtensionFormConfig } from './line-extension-cache';
import {
    AsDateValue,
    DescendantLines,
    ExtendChoiceTextFor,
    DescribeInstalmentsBeforeMovedTerm,
    ExtendOutcomeFor,
    FindInstalmentsBeforeMovedTerms,
    HoldingSubscriberFor,
    ORDER_LINE_DESCRIPTION_MAX_LENGTH,
    ORDER_LINE_INVOICE_TEXT_MAX_LENGTH,
    SetLineDescription,
    SetLineInvoiceText,
    TodayAsDateValue,
    ToISODate,
    type ExtendChoiceText,
    type MovedTermLine,
    type mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
} from '@mj-biz-apps/orders-entities';

/**
 * Just enough of an RxJS subscription to release one.
 *
 * Structural rather than imported: `rxjs` is Angular's own peer and this package does not declare
 * it, and pnpm resolves only what a package declares. One method is all this file uses.
 */
type MJOReleasable = { unsubscribe(): void };

/** How a discount was expressed. The two are one concession — see `ManualDiscountAmount`. */
export type MJODiscountMode = 'percent' | 'amount';

/** A discount being composed on a line, before it is complete enough to stage. */
export interface MJODiscountDraft {
    Mode: MJODiscountMode;
    Value: number | null;
    Reason: string;
}

/**
 * The draft a line has when nobody has typed anything.
 *
 * SHARED AND NEVER WRITTEN TO. The template reads a draft for every line on every change-detection
 * pass, and a getter that created one on demand would mutate component state from inside change
 * detection. Editing goes through `mutableDiscountDraft`, which is the only thing that stores one.
 */
const EMPTY_DISCOUNT_DRAFT: Readonly<MJODiscountDraft> = Object.freeze({
    Mode: 'percent' as MJODiscountMode,
    Value: null,
    Reason: '',
});

/** Cents, the way the pricing engine rounds them, so the screen never disagrees by a penny. */
function round(value: number): number {
    return Math.round((Number(value) + Number.EPSILON) * 100) / 100;
}

/**
 * How many catalog rows the picker offers at once.
 *
 * The list is capped for the READER, not for the search — the search runs over the whole active
 * catalog. Bounded because the drop-down scrolls inside 240px and a list nobody scrolls to the end
 * of is a list that stopped helping; the ranking is what puts the right row inside this window.
 */
const PICKER_RESULT_LIMIT = 12;

/** One line's answer from `Orders.CheckCoverageOverlap`. */
type CoverageOverlapLine = CheckCoverageOverlapOutput['Lines'][number];

/**
 * Inline catalog picker + line cards for an order header.
 *
 * Lines are `Order.Lines.Create()` children. When the product type declares an
 * `OrderLineExtensionEntity`, the extension is managed by `line.Extension` as a
 * `BaseEntity` companion and persists atomically on the server inside the order's
 * transaction. Newly added lines start expanded; existing lines stay collapsed
 * behind a disclosure.
 */
@Component({
    standalone: true,
    selector: 'mjo-order-lines-editor',
    imports: [
        CommonModule,
        FormsModule,
        BaseFormsModule,
        MJDatepickerComponent,
        PartyFieldComponent,
        MJOPartyAddressPickerComponent,
        MJOConsequenceChipComponent,
        MJOPriceSourceBadgeComponent,
        MJOLinePricePickerComponent,
        MJOMoneyPipe,
        MJOMoneyInputDirective,
        MJOOrderLineDetailsPanelComponent,
        MJEmptyStateComponent,
    ],
    templateUrl: './order-lines-editor.component.html',
    styleUrls: ['./order-lines-editor.component.css'],
})
export class MJOOrderLinesEditorComponent implements OnDestroy, DoCheck {
    private readonly pricing = inject(MJOPricingScheduler);
    private readonly cdr = inject(ChangeDetectorRef);

    private _order: OrderHeaderEntity | null = null;
    private readonly expandedLineIds = new Set<string>();
    /** What the last per-seat split did, shown above the lines until the order is rebound. */
    public SeatSplitNotice: string | null = null;

    @Input() public Provider: IMetadataProvider | null = null;
    @Input() public EditMode = true;
    /**
     * The order's payment schedule, as the order form read it. The extend-or-new choice warns when
     * adding the line as the next term would leave instalments due before that term starts
     * (golive #467). Null or empty: nothing to warn about.
     */
    @Input() public Instalments: mjBizAppsOrdersOrderHeaderPaymentScheduleEntity[] | null = null;

    @Input()
    public set Order(value: OrderHeaderEntity | null) {
        this.unbindOrder();
        this._order = value;
        if (value) void this.onOrderBound();
    }
    public get Order(): OrderHeaderEntity | null {
        return this._order;
    }

    @Output() public PricingChanged = new EventEmitter<MJOPricingState>();
    @Output() public Navigate = new EventEmitter<FormNavigationEvent>();

    public Catalog: MJOProductOption[] = [];
    /** Bumped whenever `Catalog` is replaced, so `PickerResults` knows its cache is stale. */
    private catalogVersion = 0;
    private pickerCache: { Key: string; Results: MJOProductOption[] } | null = null;
    public Pricing: MJOPricingState = { Result: null, Loading: false, Error: null };
    public ProductQuery = '';
    /**
     * "Only selling company products". Checked on open, so a user sees their own company's catalog
     * first; unchecking it offers every company's products for a multi-company deal.
     */
    public SellingCompanyOnly = true;
    /** Search matches the checkbox hides, so the list can say they exist. */
    public PickerHiddenByCompany = 0;
    public PickerCursor = 0;
    public PickerOpen = false;
    /** True when the catalog list would overflow the viewport below the search box. */
    public PickerOpensUp = false;
    public CatalogError: string | null = null;
    @ViewChild('pickerHost') private pickerHost?: ElementRef<HTMLElement>;
    /** 'none' hides the picker; 'list' is named prices only; 'any' also types an amount. */
    public OverrideKind: PriceOverrideKind = 'none';
    /** The user holds the run-alongside grant (bizapps-orders#511); confirm checks it again. */
    public CanRunAlongside = false;
    private readonly applicableByLine = new Map<string, ApplicablePrice[]>();
    private readonly overrideEditorLineIds = new Set<string>();
    private readonly shipToEditorLineIds = new Set<string>();
    private readonly defaultUnitByLine = new Map<string, number | null>();
    /** The authority the signed-in user discounts under; null once looked up and none was found. */
    public DiscountAuthority: MJODiscountAuthority | null = null;
    public DiscountAuthorityLoaded = false;
    private readonly discountDrafts = new Map<string, MJODiscountDraft>();
    private readonly stagedDiscounts = new Map<string, mjBizAppsOrdersOrderAdjustmentEntity>();
    /** One in-flight sync per line — see {@link syncStagedDiscount}. */
    private readonly discountSyncQueue = new Map<string, Promise<void>>();
    private orderEvents: MJOReleasable | null = null;

    public get Lines(): mjBizAppsOrdersOrderLineEntity[] {
        return [...(this._order?.Lines.Items ?? [])];
    }

    /**
     * The rows the picker shows, ranked by `RankCatalogMatches`.
     *
     * MEMOISED, and that is not premature. This is a getter the template reads, so Angular calls it
     * on every change-detection pass — and it now ranks the ENTIRE active catalog rather than the
     * first 500 rows, because the 500-row cap is what made products past it unfindable. Re-sorting
     * every product on every keystroke's worth of change detection is the cost of removing the cap;
     * the cache key is the only thing that can change the answer, so nothing goes stale.
     */
    public get PickerResults(): MJOProductOption[] {
        const query = this.ProductQuery.trim().toLowerCase();
        const companyID = String(this._order?.CompanyID ?? '');
        const key = `${this.catalogVersion}|${companyID}|${this.SellingCompanyOnly}|${query}`;
        if (this.pickerCache?.Key !== key) {
            const sellable = this.Catalog.filter((p) => !p.NotSellableNew);
            const offered = this.SellingCompanyOnly ? KeepSellingCompanyProducts(sellable, companyID) : sellable;
            const ranked = RankCatalogMatches(offered, query, companyID || null);
            // Counted only for a typed search: with nothing typed, "N other products" says nothing
            // about what the user is looking for.
            this.PickerHiddenByCompany =
                query && offered.length < sellable.length
                    ? RankCatalogMatches(sellable, query, null).length - ranked.length
                    : 0;
            this.pickerCache = {
                Key: key,
                Results: ranked.slice(0, PICKER_RESULT_LIMIT),
            };
        }
        return this.pickerCache.Results;
    }

    public OpenPicker(): void {
        this.PickerOpen = true;
        this.PickerCursor = 0;
        this.updatePickerFlip();
    }

    public OnProductQueryChange(): void {
        // Back to the top on every edit. The list is RANKED now, so row 0 is the best match for what
        // was just typed — leaving the cursor where it was points it at whatever happens to occupy
        // that position in a different result set, which is what Enter would then add.
        this.PickerCursor = 0;
        if (this.PickerOpen) this.updatePickerFlip();
    }

    /** True when the order has a selling company the checkbox can narrow to. */
    public get HasSellingCompany(): boolean {
        return !!this._order?.CompanyID;
    }

    public OnSellingCompanyOnlyChange(): void {
        this.PickerCursor = 0;
        if (this.PickerOpen) this.updatePickerFlip();
    }

    public ClosePickerSoon(): void {
        setTimeout(() => {
            this.PickerOpen = false;
            this.PickerOpensUp = false;
            this.cdr.detectChanges();
        }, 140);
    }

    public OnPickerKey(event: KeyboardEvent): void {
        const results = this.PickerResults;
        switch (event.key) {
            case 'ArrowDown':
                this.PickerCursor = Math.min(this.PickerCursor + 1, Math.max(results.length - 1, 0));
                event.preventDefault();
                this.revealPickerCursor();
                break;
            case 'ArrowUp':
                this.PickerCursor = Math.max(this.PickerCursor - 1, 0);
                event.preventDefault();
                this.revealPickerCursor();
                break;
            case 'Enter':
                if (results[this.PickerCursor]) {
                    void this.AddProduct(results[this.PickerCursor]);
                    event.preventDefault();
                }
                break;
            case 'Escape':
                this.PickerOpen = false;
                break;
            default:
                break;
        }
    }

    /** Render the moved `.is-cursor` class now, then scroll that row into the list's view (#796). */
    private revealPickerCursor(): void {
        this.cdr.detectChanges();
        ScrollPickerCursorIntoView(this.pickerHost?.nativeElement);
    }

    public async AddProduct(product: MJOProductOption): Promise<void> {
        if (!this.EditMode || !this._order) return;
        if (product.OrderLineExtensionEntity) {
            await this.addExtendedLine(product);
        } else {
            await this.addPlainLine(product);
        }
        this.ProductQuery = '';
        this.PickerCursor = 0;
        this.PickerOpen = false;
        this.schedulePricing();
        void this.refreshAllApplicable();
        this.cdr.detectChanges();
    }

    public Bump(line: mjBizAppsOrdersOrderLineEntity, delta: number): void {
        if (!this.EditMode) return;
        line.Quantity = this.clampQuantity(line, Number(line.Quantity ?? 0) + delta);
        this.onQuantityChanged(line);
    }

    public SetQuantity(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.EditMode) return;
        const target = event.target;
        if (!(target instanceof HTMLInputElement)) return;
        line.Quantity = this.clampQuantity(line, Number.parseFloat(target.value));
        this.onQuantityChanged(line);
    }

    public QuantityAtMax(line: mjBizAppsOrdersOrderLineEntity): boolean {
        const max = this.ProductFor(line)?.MaxQuantityPerLine;
        return max != null && max > 0 && Number(line.Quantity ?? 0) >= max;
    }

    public QuantityCappedToOne(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.ProductFor(line)?.MaxQuantityPerLine === 1;
    }

    /* ── Term start (D-TERMSTART) ───────────────────────────────────────────
     *
     * Only a subscription line has a term, so only a subscription line shows the field. The rest
     * of the card is about the sale; this is about the coverage the sale buys, and the two dates
     * genuinely differ — an order booked 8/27 can sell a membership running 8/1–7/31.
     *
     * The stored value is `OrderLine.ServicePeriodStart`, which the server treats as an INPUT to
     * the term rather than the settled window (see `decideSubscriptions`). NULL means "follow the
     * order date", which is why clearing writes null rather than writing today.
     */

    public IsSubscriptionLine(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return !!this.ProductFor(line)?.SubscriptionTypeID;
    }

    /**
     * A bundle line whose bundle contains a subscription product (u623.1). Its term start reaches
     * those components when the bundle expands (`InheritedFields`), so the field is offered here too.
     * Nothing else about a term is: the end, the renewal start and the extend-or-new question belong
     * to the component lines.
     */
    public IsSubscriptionBundleLine(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return !this.IsSubscriptionLine(line) && !!this.ProductFor(line)?.ContainsSubscription;
    }

    /** The term start field shows on a subscription line and on a bundle line that carries one. */
    public ShowsTermStart(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.IsSubscriptionLine(line) || this.IsSubscriptionBundleLine(line);
    }

    /**
     * What the date input shows: the stated start, or the order date as a DEFAULT when nothing is
     * stated. Rendering an empty field instead would misreport the outcome — an untouched line
     * still gets a term, and it starts on the order date.
     */
    public TermStartValue(line: mjBizAppsOrdersOrderLineEntity): string {
        return this.dateInputValue(line.ServicePeriodStart ?? this._order?.OrderDate ?? null);
    }

    public TermStartDate(line: mjBizAppsOrdersOrderLineEntity): Date | null {
        return this.parseDateInput(this.TermStartValue(line));
    }

    /** True while the field is only showing the default, which is what the hint explains. */
    public TermStartFollowsOrderDate(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return !line.ServicePeriodStart;
    }

    /* ── Renewal lines: the start is dictated, so it is shown rather than asked ──
     *
     * A line naming `RenewsSubscriptionID` whose target is LIVE will extend that coverage, and an
     * extension has to begin the day after the current term ends — coverage may neither overlap
     * nor gap. Offering an editable field there invites an input that will be ignored, so the field
     * goes read-only and shows the date the rules will actually use.
     *
     * The gate is deliberately narrower than "the line names a subscription": on the server,
     * `ComputeAction` only forces `ExtendExisting` for an `Active`/`Trialing` target, and an
     * extension with no prior term end falls through to the ordinary start rules. A lapsed target
     * REACTIVATES, which honors a stated start — so on those lines the field stays editable,
     * because there the input is not ignored. `ContinuationStartFrom` holds that rule.
     *
     * An ordinary subscription line stays editable even though it may turn out to be an implicit
     * extension at confirm. The client cannot detect that case — the server dedupes by subscriber
     * and product — which is what the `StartOverrideIgnored` notice exists for.
     */

    /** Continuation dates by subscription id. A present key with `null` means "nothing dictated". */
    private readonly continuationStarts = new Map<string, Date | null>();
    private readonly loadingContinuations = new Set<string>();

    /**
     * The date a renewal line's term will begin, or null when nothing dictates it.
     *
     * Sync because the template asks per line on every change detection, so the lookup is fired
     * once per subscription and cached — the same shape `ExtensionFor` uses. A cached `null` is a
     * real answer and is NOT retried; only an unseen id starts a read.
     */
    public ContinuationStartFor(line: mjBizAppsOrdersOrderLineEntity): Date | null {
        // A renewal's dictated start is a direct subscription line's; a bundle line's start reaches its
        // components, and the renewal target is one of them.
        if (!this.IsSubscriptionLine(line)) return null;
        // Draft lines only, like `ExistingHoldingFor`. Once booked, the subscription's latest term is the
        // one this line created, so the day after it ends is the NEXT renewal's start. A booked
        // renewal shows the period confirm wrote on it, still read-only.
        if (this._order?.MoneyLocked) {
            return line.RenewsSubscriptionID ? BookedTermStart(line.ServicePeriodStart) : null;
        }
        const subscriptionID = line.RenewsSubscriptionID;
        // A line that chose to extend what the customer already holds is a continuation too.
        if (!subscriptionID) {
            const holding = this.ExistingHoldingFor(line);
            return line.SubscriptionAction === 'ExtendExisting' ? ContinuationStartFrom(holding) : null;
        }

        if (this.continuationStarts.has(subscriptionID)) {
            return this.continuationStarts.get(subscriptionID) ?? null;
        }
        void this.loadContinuation(subscriptionID);
        return null;
    }

    /**
     * True once the term start is known to be the rules' to decide, which is when the field stops
     * being an input.
     *
     * False while the lookup is still in flight, so the field renders editable for that moment
     * rather than read-only-and-blank. An edit landing in that window is harmless: it writes the
     * same column, and the server would ignore it exactly as it ignores any other stated start on
     * a live extension.
     */
    public TermStartIsDictated(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.ContinuationStartFor(line) !== null;
    }

    /** What the read-only field shows on a renewal line. */
    public ContinuationStartValue(line: mjBizAppsOrdersOrderLineEntity): string {
        return this.dateInputValue(this.ContinuationStartFor(line));
    }

    private async loadContinuation(subscriptionID: string): Promise<void> {
        if (this.loadingContinuations.has(subscriptionID)) return;
        this.loadingContinuations.add(subscriptionID);
        try {
            let start: Date | null = null;
            try {
                start = ContinuationStartFrom(await GetSubscriptionContinuation(subscriptionID));
            } finally {
                // Cached even when the read failed. Leaving the key absent would restart the read
                // on the next change detection, and a failing read would then loop for as long as
                // the card is on screen. A failure means the field stays editable — the server
                // still applies the rule, so the outcome is right either way.
                this.continuationStarts.set(subscriptionID, start);
            }
            this.cdr.detectChanges();
        } finally {
            this.loadingContinuations.delete(subscriptionID);
        }
    }

    /* ── Coverage overlap with another band of the family (golive #276) ──
     *
     * Confirm refuses a band whose term would overlap coverage the holder already has for another
     * band, unless the subscription type allows it or the line acknowledges it. The editor asks the
     * server the same question after each save, through the operation that runs confirm's own
     * check, so the notice cannot disagree with the refusal. Only saved lines are checked; a new
     * line is checked on the next save.
     */

    /** Server answers by line id (lower-cased — ids come back from the server in either case). */
    private readonly coverageByLine = new Map<string, CoverageOverlapLine>();
    /** Set when the check itself failed, so a missing notice is not read as "no overlap". */
    public CoverageCheckError: string | null = null;

    public CoverageOverlapFor(line: mjBizAppsOrdersOrderLineEntity): CoverageOverlapLine | null {
        return this.coverageByLine.get((line.ID ?? '').toLowerCase()) ?? null;
    }

    /** True when ticking the acknowledgment changes what confirm does — `ExtendExisting` only. */
    public CanAcknowledgeOverlap(line: mjBizAppsOrdersOrderLineEntity): boolean {
        const found = this.CoverageOverlapFor(line);
        return found?.Outcome === 'NeedsAck' || found?.Outcome === 'Acknowledged';
    }

    /**
     * True while confirm would refuse this line. Read from the checkbox and reason as they stand,
     * not the server's last answer, so ticking it and giving a reason clears the warning before the
     * next save. A tick also needs the run-alongside grant (bizapps-orders#511).
     */
    public OverlapBlocksConfirm(line: mjBizAppsOrdersOrderLineEntity): boolean {
        const found = this.CoverageOverlapFor(line);
        if (!found) return false;
        if (found.Outcome === 'Refused') return true;
        if (!this.CanAcknowledgeOverlap(line)) return false;
        return !line.AcknowledgesCoverageOverlap || !this.CanRunAlongside || this.OverlapReasonMissing(line);
    }

    /** The line is ticked to run alongside and gives no reason, which confirm refuses. */
    public OverlapReasonMissing(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return CoverageOverlapReasonMissing(line);
    }

    public SetOverlapAcknowledged(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.EditMode) return;
        const target = event.target;
        if (!(target instanceof HTMLInputElement)) return;
        if (target.checked && !this.CanRunAlongside) {
            target.checked = false;
            return;
        }
        line.AcknowledgesCoverageOverlap = target.checked;
        // A reason left on an unticked line would read as an overlap someone approved.
        if (!target.checked) line.CoverageOverlapReason = null;
    }

    public SetOverlapReason(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.EditMode) return;
        const target = event.target;
        if (!(target instanceof HTMLTextAreaElement)) return;
        line.CoverageOverlapReason = target.value;
    }

    /** `OrderLine.Description` is 500 characters; the input stops there so nothing is cut on save. */
    public readonly DescriptionMaxLength = ORDER_LINE_DESCRIPTION_MAX_LENGTH;

    /**
     * The line's own wording, which the invoice and the invoicing rail print after the product
     * name. Written on every keystroke, so the order shows as unsaved while the user is still
     * in the field; the box itself is left alone until they leave it, or a typed space would
     * be taken back out from under the cursor.
     */
    public TypeDescription(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.EditMode) return;
        const target = event.target;
        if (!(target instanceof HTMLTextAreaElement)) return;
        SetLineDescription(line, target.value);
    }

    /** On leaving the field: store the text and show it as stored (one line, trimmed). */
    public SetDescription(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.EditMode) return;
        const target = event.target;
        if (!(target instanceof HTMLTextAreaElement)) return;
        SetLineDescription(line, target.value);
        target.value = line.Description ?? '';
    }

    /** `OrderLine.InvoiceText` is 500 characters; the input stops there so nothing is cut on save. */
    public readonly InvoiceTextMaxLength = ORDER_LINE_INVOICE_TEXT_MAX_LENGTH;

    /** What the invoice prints for the line in place of the standard wording. Written as the user types, as the description is. */
    /**
     * True when the order is billed in more than one installment: each installment then carries its
     * own invoice text on the payment schedule, and the box on the line is locked.
     */
    public get InvoiceTextSetBySchedule(): boolean {
        return (this.Instalments ?? []).filter((r) => r.Status !== 'Canceled').length > 1;
    }

    /** A line's pricing error as the card says it: a missing revenue band names where to pick one. */
    public LineErrorText(error: string): string {
        return IsRevenueBandMessage(error) ? 'Needs a revenue band. Click the pencil beside the price and pick one.' : error;
    }

    public TypeInvoiceText(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.EditMode || this.InvoiceTextSetBySchedule) return;
        const target = event.target;
        if (!(target instanceof HTMLTextAreaElement)) return;
        SetLineInvoiceText(line, target.value);
    }

    /** On leaving the field: store the text and show it as stored (one line, trimmed). */
    public SetInvoiceText(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.EditMode || this.InvoiceTextSetBySchedule) return;
        const target = event.target;
        if (!(target instanceof HTMLTextAreaElement)) return;
        SetLineInvoiceText(line, target.value);
        target.value = line.InvoiceText ?? '';
    }

    private async refreshCoverage(): Promise<void> {
        const order = this._order;
        if (!order?.IsSaved || order.Status !== 'Draft') {
            this.coverageByLine.clear();
            this.CoverageCheckError = null;
            return;
        }
        const result = await new OrdersCheckCoverageOverlapOperation().Execute({ OrderHeaderID: order.ID });
        // The order may have been swapped while the call was in flight.
        if (this._order !== order) return;
        this.coverageByLine.clear();
        if (!result.Success || !result.Output) {
            this.CoverageCheckError =
                result.ErrorMessage?.trim() ||
                'Whether these subscriptions overlap coverage the customer already has could not be checked. Confirm still checks.';
        } else {
            this.CoverageCheckError = null;
            for (const row of result.Output.Lines) this.coverageByLine.set(row.OrderLineID.toLowerCase(), row);
        }
        this.cdr.detectChanges();
    }

    /* ── The customer already holds this product (golive #299) ──
     *
     * At confirm, a subscription line whose subscriber already holds a live subscription to the
     * product follows the type's ConcurrencyMode, and under ExtendExisting it becomes the next term
     * and starts the day after current coverage ends, whatever start the line states. So when such a
     * subscription exists, the card asks which is meant and stores the answer on the line
     * (`SubscriptionAction`), which the server applies: add a term to the existing subscription, or
     * start a separate one on this line's dates.
     *
     * Renewal lines are left out: they name the subscription they continue.
     */

    /** Holdings by `product|org|person`. A present key with `null` means "holds none". */
    private readonly holdings = new Map<string, MJOExistingHolding | null>();
    private readonly loadingHoldings = new Set<string>();
    /** Last product seen per line id, so a product change clears a stale `SubscriptionAction`. */
    private holdingProductByLine = new Map<string, string>();

    private syncLineHoldingProduct(line: mjBizAppsOrdersOrderLineEntity): void {
        if (!line.ID || this._order?.MoneyLocked) return;
        const map = (this.holdingProductByLine ??= new Map<string, string>());
        const current = line.ProductID ?? '';
        const previous = map.get(line.ID);
        if (previous !== undefined && !UUIDsEqual(previous, current)) {
            line.SubscriptionAction = null;
        }
        if (current) map.set(line.ID, current);
        else map.delete(line.ID);
    }

    /** Who this line is for, resolved the way the server does: the line's ship-to, then the order's. */
    private holdingKey(line: mjBizAppsOrdersOrderLineEntity): { key: string; org: string | null; person: string | null } | null {
        if (!line.ProductID) return null;
        const who = HoldingSubscriberFor(line, this._order ?? null);
        if (!who) return null;
        const org = who.OrganizationID;
        const person = who.PersonID;
        return { key: `${line.ProductID}|${org ?? ''}|${person ?? ''}`.toLowerCase(), org, person };
    }

    /**
     * The live subscription this line's subscriber already holds for its product, or null.
     *
     * Sync for the template, cached per subscriber and product like `ContinuationStartFor`: an
     * unseen key starts one read, and a cached `null` is a real answer that is not retried.
     */
    public ExistingHoldingFor(line: mjBizAppsOrdersOrderLineEntity): MJOExistingHolding | null {
        this.syncLineHoldingProduct(line);
        // Draft lines only. Once booked, the subscriber "holds" the subscription this very line created.
        if (this._order?.MoneyLocked || line.RenewsSubscriptionID || !this.IsSubscriptionLine(line)) return null;
        const who = this.holdingKey(line);
        if (!who) return null;
        if (this.holdings.has(who.key)) return this.holdings.get(who.key) ?? null;
        void this.loadHolding(who.key, line.ProductID, who.org, who.person);
        return null;
    }

    private async loadHolding(key: string, productID: string, org: string | null, person: string | null): Promise<void> {
        if (this.loadingHoldings.has(key)) return;
        this.loadingHoldings.add(key);
        try {
            let holding: MJOExistingHolding | null = null;
            try {
                holding = await GetExistingHolding(productID, org, person);
            } finally {
                // Cached even on failure, so a failing read does not restart on every change
                // detection. The server still applies its rule, and the confirm reports a moved start.
                this.holdings.set(key, holding);
            }
            this.cdr.detectChanges();
        } finally {
            this.loadingHoldings.delete(key);
        }
    }

    /** Where the existing coverage ends, for the prompt. */
    public HoldingCoverageEnd(holding: MJOExistingHolding): string {
        return this.dateInputValue(holding.LatestTermEnd);
    }

    /** The start an extension would get: the day after the existing coverage ends. */
    public HoldingContinuationStart(holding: MJOExistingHolding): string {
        return this.dateInputValue(ContinuationStartFrom(holding));
    }

    /**
     * The "extend" choice's label and hint, saying what confirm will do with it: a next term for an
     * active holding, or the type's reactivation rule for a paused one (golive #339). Judged on the
     * order date, as the server's reactivation window is.
     */
    public HoldingExtendText(holding: MJOExistingHolding): ExtendChoiceText {
        return ExtendChoiceTextFor(holding, AsDateValue(this._order?.OrderDate) ?? TodayAsDateValue());
    }

    /**
     * The extend choice's text for one line: {@link HoldingExtendText}, with the dates a renewal would
     * give this line (golive #338, #480), and a warning when those are not the dates the line states.
     * Only the next-term outcome takes the holding's dates; a reactivation or a new subscription runs
     * on the line's own dates.
     */
    public HoldingExtendLineText(line: mjBizAppsOrdersOrderLineEntity, holding: MJOExistingHolding): ExtendChoiceText {
        const text = this.HoldingExtendText(holding);
        const purchaseDay = AsDateValue(this._order?.OrderDate) ?? TodayAsDateValue();
        if (ExtendOutcomeFor(holding, purchaseDay).Kind !== 'NextTerm') return text;
        const start = this.HoldingContinuationStart(holding);
        const end = this.HoldingContinuationEnd(line, holding);
        if (!start || !end) return text;
        const own = this.ownTermDates(line);
        // "As entered" is only true of a start somebody typed; a start the order date supplies was not.
        const moved = !!line.ServicePeriodStart && !!own.Start && !!own.End && (own.Start !== start || own.End !== end);
        return {
            Choice: `Renew ${holding.SubscriptionNumber} (${this.Day(start)} to ${this.Day(end)})`,
            Hint: moved
                ? `${text.Hint} It will run ${this.Day(start)} to ${this.Day(end)}, not ${this.Day(own.Start)} to ${this.Day(own.End)} as entered, ` +
                  `because a new term starts the day after the current one ends.`
                : text.Hint,
        };
    }

    /**
     * What the renew choice would leave behind in the payment schedule (golive #467): the
     * instalments due before the new term starts, which confirm refuses. Null when the line is not
     * set to extend, states no start, would not move, or the schedule is fine.
     *
     * Runs `FindInstalmentsBeforeMovedTerms`, the test confirm runs, over the same inputs confirm
     * uses: every moved line on the order, not just this one, since a later-starting moved line
     * lowers what the rest of the order can account for; and the order's gross summed from the
     * lines in hand, not the header's stored `TotalGross`, which is a rollup from the last save. One
     * input still differs: when two lines extend the same subscription, confirm starts the second a
     * term after the first, while this screen starts both at the subscription's current end.
     */
    public HoldingScheduleWarning(line: mjBizAppsOrdersOrderLineEntity, holding: MJOExistingHolding): string | null {
        if (!this.Instalments?.length || !this.movedTermLineFor(line, holding)) return null;
        const lines = this._order?.Lines?.Items ?? [];
        const moved: MovedTermLine[] = [];
        let mine: MovedTermLine | null = null;
        for (const other of lines) {
            const otherHolding = other === line ? holding : this.ExistingHoldingFor(other);
            const entry = otherHolding ? this.movedTermLineFor(other, otherHolding) : null;
            if (!entry) continue;
            moved.push(entry);
            if (other === line) mine = entry;
        }
        if (!mine) return null;
        const orderGross = lines.reduce((sum, l) => sum + Number(l.LineTotalGross ?? 0), 0);
        const found = FindInstalmentsBeforeMovedTerms(
            this.Instalments.map((r) => ({
                InstallmentNumber: r.InstallmentNumber ?? null,
                DueDate: r.DueDate,
                Amount: Number(r.Amount ?? 0),
                Status: r.Status,
            })),
            moved,
            orderGross,
        ).find((f) => f.Line === mine);
        return found ? `${DescribeInstalmentsBeforeMovedTerm(found)} Confirm will refuse until they move into the new term.` : null;
    }

    /**
     * The line as `FindInstalmentsBeforeMovedTerms` reads it, when the renew choice moves its
     * stated start: set to extend, a start stated, and the subscription's continuation later than
     * that start. Null otherwise.
     */
    private movedTermLineFor(line: mjBizAppsOrdersOrderLineEntity, holding: MJOExistingHolding): MovedTermLine | null {
        if (line.SubscriptionAction !== 'ExtendExisting' || !line.ServicePeriodStart) return null;
        const purchaseDay = AsDateValue(this._order?.OrderDate) ?? TodayAsDateValue();
        if (ExtendOutcomeFor(holding, purchaseDay).Kind !== 'NextTerm') return null;
        const statedStart = ToISODate(line.ServicePeriodStart);
        const settledStart = ToISODate(ContinuationStartFrom(holding));
        if (!statedStart || !settledStart || settledStart <= statedStart) return null;
        return {
            LineNumber: line.LineNumber ?? null,
            Product: line.Product ?? null,
            LineTotalGross: Number(line.LineTotalGross ?? 0),
            StatedStart: statedStart,
            StatedEnd: ToISODate(line.ServicePeriodEnd),
            SettledStart: settledStart,
            SettledEnd: this.HoldingContinuationEnd(line, holding) || null,
        };
    }

    /**
     * The "new subscription" choice's label, with the dates that subscription would run: the line's
     * own (golive #480), so the two choices can be compared.
     */
    public HoldingNewSubscriptionText(line: mjBizAppsOrdersOrderLineEntity): string {
        const own = this.ownTermDates(line);
        return own.Start && own.End
            ? `Create new subscription (${this.Day(own.Start)} to ${this.Day(own.End)})`
            : `Create new subscription (keeps this line's dates)`;
    }

    /**
     * The dates the line has when no existing coverage moves them: its stated or derived start, and
     * its stated end or one type term from that start. What a separate subscription would run on.
     */
    private ownTermDates(line: mjBizAppsOrdersOrderLineEntity): { Start: string; End: string } {
        const start = this.intendedTermStart(line);
        const rules = this.termRules(line);
        const end = line.ServicePeriodEnd ? new Date(line.ServicePeriodEnd) : start && rules ? DefaultTermEnd(rules, start, false) : null;
        return { Start: this.dateInputValue(start), End: this.dateInputValue(end) };
    }

    /** Store the line's answer. Editable while the order's money is; a booked line's answer is history. */
    public SetSubscriptionAction(line: mjBizAppsOrdersOrderLineEntity, action: 'ExtendExisting' | 'CreateNew'): void {
        if (!this.EditMode || this._order?.MoneyLocked) return;
        line.SubscriptionAction = action;
    }

    public SetTermStart(line: mjBizAppsOrdersOrderLineEntity, value: Date | Event | string | null): void {
        if (!this.EditMode) return;
        const str = value instanceof Date
            ? this.dateInputValue(value)
            : typeof value === 'string'
                ? value
                : value && typeof value === 'object' && 'target' in value && value.target && typeof (value.target as HTMLInputElement).value === 'string'
                    ? (value.target as HTMLInputElement).value
                    : '';

        // An emptied field is a RESET, not a date of zero — the same rule the button applies, so
        // clearing by keyboard and clearing by button agree.
        if (!str) {
            this.ResetTermStart(line);
            return;
        }

        const start = this.parseDateInput(str);
        if (!start) return;
        line.ServicePeriodStart = start;

        // NOT priced again: the term start moves no money on the client. A CalendarAnchored type
        // can prorate a partial first period, but that is settled inside the confirm transaction
        // and was never part of the client's price preview.
    }

    /** Hand the line back to the order date — the term start stops being stated at all. */
    public ResetTermStart(line: mjBizAppsOrdersOrderLineEntity): void {
        if (!this.EditMode) return;
        line.ServicePeriodStart = null;
    }

    /* ── Term end (golive #338) ──────────────────────────────────────────────
     *
     * Confirm honors a stated end: the coverage runs to it, as one term or as one term per type term
     * length. NULL means "the type's term", which confirm computes, so the line shows that end. The
     * stored value is `OrderLine.ServicePeriodEnd`, read at confirm as `RequestedEndDate`.
     *
     * Shown, not edited. A typed end changes the coverage without changing the price, and no gate
     * or approval looks at duration yet, so the editor offers no way to set one.
     */

    /** The line's subscription type, as confirm resolves it. Undefined before the catalog loads. */
    private termRules(line: mjBizAppsOrdersOrderLineEntity) {
        return OrdersEngine.Instance.SubscriptionTypeForProduct(line.ProductID);
    }

    /** Where the line meant coverage to begin: its stated start, or the start the type derives. */
    private intendedTermStart(line: mjBizAppsOrdersOrderLineEntity): Date | null {
        if (line.ServicePeriodStart) return new Date(line.ServicePeriodStart);
        const orderDate = this._order?.OrderDate ? new Date(this._order.OrderDate) : null;
        const rules = this.termRules(line);
        if (!orderDate) return null;
        return rules ? DefaultTermStart(rules, this.utcDay(orderDate)) : this.utcDay(orderDate);
    }

    /**
     * The end confirm computes when the line states none: one type term from the start, or a
     * calendar-anchored first term's end. A continuation is a whole term from the day after current
     * coverage ends. Null before the catalog loads.
     */
    public ComputedTermEnd(line: mjBizAppsOrdersOrderLineEntity): Date | null {
        const rules = this.termRules(line);
        if (!rules) return null;
        const continuation = this.ContinuationStartFor(line);
        if (continuation) return DefaultTermEnd(rules, continuation, true);
        const start = this.intendedTermStart(line);
        return start ? DefaultTermEnd(rules, start, false) : null;
    }

    /** What the line shows: the stated end, or the computed one as a default. */
    public TermEndValue(line: mjBizAppsOrdersOrderLineEntity): string {
        return this.dateInputValue(line.ServicePeriodEnd ?? this.ComputedTermEnd(line));
    }

    /** True while the field is only showing the type's end. */
    public TermEndFollowsType(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return !line.ServicePeriodEnd;
    }

    /** The effective start date against which a custom term end is measured (golive #508). */
    public EffectiveTermStartForEnd(line: mjBizAppsOrdersOrderLineEntity): Date | null {
        return this.ContinuationStartFor(line) ?? this.intendedTermStart(line);
    }

    /** Minimum allowed `yyyy-MM-dd` for the custom term end date input. */
    public TermEndMinValue(line: mjBizAppsOrdersOrderLineEntity): string {
        return this.dateInputValue(this.EffectiveTermStartForEnd(line));
    }

    /** Toggle the "Custom term end" override on or off for a draft subscription line (golive #508). */
    public ToggleCustomTermEnd(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.CanEditServicePeriod()) return;
        const checked = (event.target as HTMLInputElement).checked;
        if (!checked) {
            line.ServicePeriodEnd = null;
            this.cdr.detectChanges();
            return;
        }
        // When continuing an existing subscription, stamp ServicePeriodStart to the continuation
        // date so confirm measures the custom length from continuation, not from order date (#508).
        const continuation = this.ContinuationStartFor(line);
        if (continuation && !line.ServicePeriodStart) {
            line.ServicePeriodStart = continuation;
        }
        const defaultEnd = this.ComputedTermEnd(line) ?? this.EffectiveTermStartForEnd(line);
        if (defaultEnd) line.ServicePeriodEnd = defaultEnd;
        this.cdr.detectChanges();
    }

    /** Handle typing/picking a custom term end date on a draft subscription line (golive #508). */
    public OnTermEndChange(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.CanEditServicePeriod()) return;
        const target = event.target as HTMLInputElement;
        const parsed = target.value ? this.parseDateInput(target.value) : null;
        if (target.value && !parsed) return;
        const continuation = this.ContinuationStartFor(line);
        if (parsed && continuation && !line.ServicePeriodStart) {
            line.ServicePeriodStart = continuation;
        }
        line.ServicePeriodEnd = parsed;
        this.cdr.detectChanges();
    }

    /**
     * Plain-language recognition & renewal impact summary when a draft subscription line has a
     * custom term end that differs from the subscription type's standard term (golive #508).
     */
    public CustomTermImpact(line: mjBizAppsOrdersOrderLineEntity): { Message: string; Caution: boolean } | null {
        if (!line.ServicePeriodEnd) return null;
        const start = this.EffectiveTermStartForEnd(line);
        const end = new Date(line.ServicePeriodEnd);
        const rules = this.termRules(line);
        if (!start || Number.isNaN(end.getTime()) || end.getTime() < start.getTime() || !rules) return null;

        const computed = this.ComputedTermEnd(line);
        if (computed && this.dateInputValue(computed) === this.dateInputValue(end)) return null;

        const days = Math.round((end.getTime() - start.getTime()) / 86400000) + 1;
        const customMonths = Math.max(0.1, Math.round((days / 30.4375) * 10) / 10);
        const standardMonths = Math.max(1, Number(rules.DefaultTermMonths ?? 12));
        const net = Number(this.PricedLine(line)?.NetAmount ?? line.LineTotalNet ?? (Number(line.UnitPrice ?? 0) * Number(line.Quantity ?? 1)));
        const nextRenewal = new Date(Date.UTC(end.getUTCFullYear(), end.getUTCMonth(), end.getUTCDate() + 1));
        const nextStr = this.Day(this.dateInputValue(nextRenewal));
        const fmt = (n: number) => `$${n.toLocaleString('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })}`;

        const parts: string[] = [
            `Custom term: ~${customMonths} mo instead of ${standardMonths} mo.`,
        ];
        if (net > 0) {
            const perMonthCustom = net / customMonths;
            const perMonthStd = net / standardMonths;
            parts.push(
                `${fmt(net)} recognized over ${this.Day(this.dateInputValue(start))}–${this.Day(this.dateInputValue(end))} (~${fmt(perMonthCustom)}/mo vs ${fmt(perMonthStd)}/mo at ${standardMonths} mo).`,
            );
        }
        parts.push(`Next renewal starts ${nextStr}.`);
        const caution = days < 28 || customMonths > standardMonths * 3;
        if (caution) {
            parts.push('Check the year — this length is unusually short or long.');
        }
        return { Message: parts.join(' '), Caution: caution };
    }

    /** The stated end is before the start it is measured from, which the line's validation refuses. */
    public TermEndBeforeStart(line: mjBizAppsOrdersOrderLineEntity): boolean {
        if (!line.ServicePeriodEnd) return false;
        const start = this.EffectiveTermStartForEnd(line);
        return !!start && new Date(line.ServicePeriodEnd).getTime() < start.getTime();
    }

    /**
     * Where a stated period ends when existing coverage moves its start: confirm keeps the stated
     * length from the continuation date. Empty when nothing moves the start or nothing is stated.
     */
    public KeptTermEndValue(line: mjBizAppsOrdersOrderLineEntity): string {
        const continuation = this.ContinuationStartFor(line);
        const start = this.intendedTermStart(line);
        if (!continuation || !start || !line.ServicePeriodEnd) return '';
        return this.dateInputValue(KeptStatedEnd(start, new Date(line.ServicePeriodEnd), continuation));
    }

    /**
     * The end a "Renew" choice would give this line: its stated length kept from the
     * continuation date, or one type term from it.
     */
    public HoldingContinuationEnd(line: mjBizAppsOrdersOrderLineEntity, holding: MJOExistingHolding): string {
        const continuation = ContinuationStartFrom(holding);
        const rules = this.termRules(line);
        if (!continuation) return '';
        const start = this.intendedTermStart(line);
        const kept = line.ServicePeriodEnd && start ? KeptStatedEnd(start, new Date(line.ServicePeriodEnd), continuation) : null;
        if (kept) return this.dateInputValue(kept);
        return rules ? this.dateInputValue(DefaultTermEnd(rules, continuation, true)) : '';
    }

    private utcDay(d: Date): Date {
        return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
    }

    /* ── Service period: deferred lines that nothing else dates ──
     *
     * A recognition type with `RequiresServicePeriod` earns against a window — evenly across it, or
     * all on its last day. Event lines take the window from the event and subscription lines from
     * the term, both at confirm. Any other such line has no source for it, so it is asked for here,
     * and Confirm stays disabled until both dates are set.
     */

    /** True when this line's service period has to be typed in. */
    public NeedsStatedServicePeriod(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return OrdersEngine.Instance.ServicePeriodSource(line.ProductID) === 'Line';
    }

    /**
     * A percentage-of-completion line: its dates are optional and only say when the work is expected
     * to run, since recognition follows attested progress (bc-aidp-next-golive#455). Shown when they
     * can be typed, or when a booked line carries them.
     */
    public ShowsExpectedServicePeriod(line: mjBizAppsOrdersOrderLineEntity): boolean {
        if (this.NeedsStatedServicePeriod(line) || !OrdersEngine.Instance.IsProgressMeasured(line.ProductID)) return false;
        return this.CanEditServicePeriod() || !!line.ServicePeriodStart || !!line.ServicePeriodEnd;
    }

    /** The order is booked, so its lines' dates are the settled ones. */
    public get IsMoneyLocked(): boolean {
        return !!this._order?.MoneyLocked;
    }

    /** Editable until the order is booked; a booked line's window is part of what was booked. */
    public CanEditServicePeriod(): boolean {
        return this.EditMode && !this._order?.MoneyLocked;
    }

    public ServicePeriodValue(line: mjBizAppsOrdersOrderLineEntity, end: 'Start' | 'End'): string {
        return this.dateInputValue(end === 'Start' ? line.ServicePeriodStart : line.ServicePeriodEnd);
    }

    public ServicePeriodDate(line: mjBizAppsOrdersOrderLineEntity, end: 'Start' | 'End'): Date | null {
        return this.parseDateInput(this.ServicePeriodValue(line, end));
    }

    /** Shown on the line as it is typed; the line's own validation refuses it at save. */
    public ServicePeriodBackwards(line: mjBizAppsOrdersOrderLineEntity): boolean {
        const start = line.ServicePeriodStart;
        const end = line.ServicePeriodEnd;
        return !!start && !!end && new Date(end).getTime() < new Date(start).getTime();
    }

    public ServicePeriodMissing(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return !line.ServicePeriodStart || !line.ServicePeriodEnd;
    }

    /** An emptied field clears that end of the window. */
    public SetServicePeriod(line: mjBizAppsOrdersOrderLineEntity, end: 'Start' | 'End', value: Date | Event | string | null): void {
        if (!this.CanEditServicePeriod()) return;
        const str = value instanceof Date
            ? this.dateInputValue(value)
            : typeof value === 'string'
                ? value
                : value && typeof value === 'object' && 'target' in value && value.target && typeof (value.target as HTMLInputElement).value === 'string'
                    ? (value.target as HTMLInputElement).value
                    : '';
        const parsed = str ? this.parseDateInput(str) : null;
        if (str && !parsed) return;
        if (end === 'Start') line.ServicePeriodStart = parsed;
        else line.ServicePeriodEnd = parsed;
        this.cdr.detectChanges();
    }

    /**
     * Parsed as UTC midnight from the input's own `yyyy-MM-dd`. `new Date('2026-08-01')` is already
     * UTC, but building from parts states it rather than relying on that, and keeps the browser's
     * zone from moving a date the user typed as a calendar day.
     */
    private parseDateInput(value: string): Date | null {
        const [year, month, day] = value.split('-').map(Number);
        if (!year || !month || !day) return null;
        return new Date(Date.UTC(year, month - 1, day));
    }

    /** `<input type="date">` speaks `yyyy-MM-dd` and nothing else. */
    /** A day as this form prints it: `12/02/2026`. Empty for no day, so a template can fall back to a dash. */
    public Day(iso: string | null | undefined): string {
        return iso ? FormatDate(iso, { Numeric: true }) : '';
    }

    /**
     * What the invoice prints for this line when it has no invoice text, shown greyed in the empty box:
     * the product name, with the service period when the line has one. The period is written as the
     * invoice writes it, which is not this form's date format.
     */
    public InvoiceTextDefault(line: mjBizAppsOrdersOrderLineEntity): string {
        const name = this.ProductFor(line)?.Name ?? 'the product name';
        const own = this.IsSubscriptionLine(line) ? this.ownTermDates(line) : { Start: this.ServicePeriodValue(line, 'Start'), End: this.ServicePeriodValue(line, 'End') };
        const period = own.Start && own.End ? ` (${FormatDate(own.Start)} – ${FormatDate(own.End)})` : '';
        return `Default: ${name}${period}`;
    }

    private dateInputValue(value: Date | null): string {
        if (!value) return '';
        const date = value instanceof Date ? value : new Date(value);
        return Number.isNaN(date.getTime()) ? '' : date.toISOString().slice(0, 10);
    }

    public Remove(line: mjBizAppsOrdersOrderLineEntity): void {
        if (!this.EditMode) return;
        const order = this._order;
        if (!order) return;
        // A bundle goes with its components (#793), so their panels close with it.
        for (const removed of [line, ...DescendantLines(line, order.Lines.Items)]) {
            this.expandedLineIds.delete(removed.ID);
            this.overrideEditorLineIds.delete(removed.ID);
            this.shipToEditorLineIds.delete(removed.ID);
        }
        order.RemoveLine(line);
        this.schedulePricing();
    }

    /* ── Per-line Ship To ────────────────────────────────────────────────────
     *
     * Every line ships to the order's recipient by default (`ShipTo*` NULL on the line).
     * When a line has a distinct recipient or destination address, tax, price applicability,
     * subscription ownership and fulfillment resolve the line's ShipTo ahead of the header's.
     */

    public IsShipToOpen(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.shipToEditorLineIds.has(line.ID);
    }

    public ToggleShipTo(line: mjBizAppsOrdersOrderLineEntity): void {
        if (this.IsMoneyLocked || !this.EditMode) return;
        if (this.shipToEditorLineIds.has(line.ID)) this.shipToEditorLineIds.delete(line.ID);
        else this.shipToEditorLineIds.add(line.ID);
    }

    public HasLineShipTo(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return !!(line.ShipToOrganizationID || line.ShipToPersonID || line.ShipToAddressID || line.ShipToAddressSnapshot);
    }

    public LineShipToSummary(line: mjBizAppsOrdersOrderLineEntity): string {
        if (!this.HasLineShipTo(line)) return 'Same as order';
        const parts: string[] = [];
        if (line.ShipToOrganizationID && line.ShipToOrganization) parts.push(line.ShipToOrganization);
        if (line.ShipToPersonID && line.ShipToPerson) parts.push(line.ShipToPerson);
        const sold = FormatSoldAddress(() => ParseAddressSnapshot(line.ShipToAddressSnapshot));
        const addr = sold || (line.ShipToAddressID ? line.ShipToAddress : '') || '';
        if (addr) parts.push(addr);
        return parts.length ? parts.join(' · ') : 'Custom recipient';
    }

    public OnLineShipToChanged(line: mjBizAppsOrdersOrderLineEntity): void {
        void this.refreshApplicable(line);
        this.schedulePricing();
        this.cdr.detectChanges();
    }

    public ClearLineShipTo(line: mjBizAppsOrdersOrderLineEntity): void {
        if (this.IsMoneyLocked || !this.EditMode) return;
        line.ShipToOrganizationID = null;
        line.ShipToPersonID = null;
        line.ShipToAddressID = null;
        this.shipToEditorLineIds.delete(line.ID);
        this.OnLineShipToChanged(line);
    }

    public ProductFor(line: mjBizAppsOrdersOrderLineEntity): MJOProductOption | undefined {
        return this.Catalog.find((p) => UUIDsEqual(p.ID, line.ProductID));
    }

    /**
     * True when this product belongs to a different company than the order's selling company.
     *
     * Selling another company's product is INTENDED — BCC sells SoundPost products — so this marks
     * a row, it never hides one. It is the same test for a picker row and for a line already added,
     * which is the point of it being one function: the label a user chose by must still be there
     * after they chose it.
     */
    public IsForeignCompany(product: MJOProductOption): boolean {
        if (!product.CompanyName) return false;
        const sellingID = this._order?.CompanyID;
        if (product.CompanyID && sellingID) return !UUIDsEqual(product.CompanyID, sellingID);
        const sellingName = this._order?.Company;
        if (!sellingName) return true;
        return product.CompanyName.trim().toLowerCase() !== String(sellingName).trim().toLowerCase();
    }

    /** True when the line books to a different company than the order's selling company. */
    public ShowsForeignRevenue(line: mjBizAppsOrdersOrderLineEntity): boolean {
        const product = this.ProductFor(line);
        return product ? this.IsForeignCompany(product) : false;
    }

    public PricedLine(line: mjBizAppsOrdersOrderLineEntity): MJOLinePrice | undefined {
        return this.Pricing?.Result?.Lines.find((priced) => UUIDsEqual(priced.ClientKey, line.ID));
    }

    public get CanOverride(): boolean {
        return this.EditMode && this.OverrideKind !== 'none';
    }

    public ApplicableFor(line: mjBizAppsOrdersOrderLineEntity): ApplicablePrice[] {
        return this.applicableByLine?.get(line.ID) ?? [];
    }

    /**
     * The line's product is priced by revenue band and the buyer's revenue is unknown, so the rep
     * picks the band. Open to every user who can edit the order: it is choosing the rules' price,
     * not overriding it.
     */
    public CanPickBand(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.EditMode && this.ApplicableFor(line).some((p) => p.BandUndecided);
    }

    /**
     * Shown on the line card when a revenue-band product whose buyer has no revenue carries a
     * stated price without a band (golive #509). Pricing skips stated lines, so `PricedLine.Error`
     * is empty; without this prompt the missing band is only caught at confirm. Lines confirm does
     * not price are never prompted (`LineNeedsRevenueBand`). The prompt says what picking a band does to
     * the price: one that came from another price rule is replaced (`KeepsPriceOnBandPick`), and only a
     * user with `OverrideAny` can keep any other.
     */
    public BandPrompt(line: mjBizAppsOrdersOrderLineEntity): string | null {
        if (this.PricedLine(line)?.Error) return null;
        if (!this.EditMode || !LineNeedsRevenueBand(line, this.EngineDefault(line), this.ApplicableFor(line))) return null;
        if (!KeepsPriceOnBandPick(line, this.EngineDefault(line), this.ApplicableFor(line))) {
            return 'Needs a revenue band before it can be confirmed. This price came from another price rule, so the band’s price replaces it.';
        }
        return this.OverrideKind === 'any'
            ? 'Needs a revenue band: pick the customer’s band on this line so its price can be confirmed.'
            : 'Needs a revenue band before it can be confirmed. Picking one replaces this price with the band’s price; ' +
                  'to keep the price, ask someone who can override prices to pick the band.';
    }

    public DisplayUnit(line: mjBizAppsOrdersOrderLineEntity): number | null {
        if (this.IsOverridden(line)) return Number(line.UnitPrice ?? 0);
        return this.PricedLine(line)?.UnitPrice ?? null;
    }

    /**
     * True while the line is overridden and nobody has said why (golive #253 item 4). Done stays
     * disabled until this is false; the server refuses the save on the same rule, so closing the
     * editor another way does not get around it.
     */
    public NeedsOverrideReason(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return LineNeedsOverrideReason(line, this.EngineDefault(line), this.ApplicableFor(line));
    }

    /**
     * What the rules say this line costs, whether or not it is currently pinned.
     *
     * The pricing pass reports the engine default alongside the priced amount, so a pinned line
     * still knows what it would have been. The per-line cache remains as the fallback for a
     * result that predates that field.
     */
    public DefaultUnit(line: mjBizAppsOrdersOrderLineEntity): number | null {
        const priced = this.PricedLine(line);
        if (priced?.Default !== undefined) return priced.Default?.UnitPrice ?? null;
        if (this.defaultUnitByLine.has(line.ID)) return this.defaultUnitByLine.get(line.ID) ?? null;
        return this.IsOverridden(line) ? null : (priced?.UnitPrice ?? null);
    }

    /** The engine default in full — rule id and name as well as the amount — when the pass reported it. */
    public EngineDefault(line: mjBizAppsOrdersOrderLineEntity): MJOEngineDefault | null {
        return this.PricedLine(line)?.Default ?? null;
    }

    /** A pick in the price picker changed the line's price, so the order is priced again. */
    public OnLinePriceChanged(): void {
        this.schedulePricing();
        this.cdr.detectChanges();
    }

    public IsOverrideEditorOpen(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.overrideEditorLineIds.has(line.ID);
    }

    public ToggleOverrideEditor(line: mjBizAppsOrdersOrderLineEntity): void {
        // Either authority opens the panel. Gating it on price-override rights alone is what kept
        // the discount control out of reach of a user who may discount but may not re-price.
        if (!this.CanOverride && !this.CanDiscount && !this.CanPickBand(line)) return;
        if (this.overrideEditorLineIds.has(line.ID)) {
            this.overrideEditorLineIds.delete(line.ID);
            return;
        }
        this.overrideEditorLineIds.add(line.ID);
        void this.refreshApplicable(line);
    }

    public DoneOverrideEditor(line: mjBizAppsOrdersOrderLineEntity): void {
        this.overrideEditorLineIds.delete(line.ID);
    }

    /** The "Use Default Price" button: back to the rules, and the editor closes. */
    public ResetOverride(line: mjBizAppsOrdersOrderLineEntity): void {
        if (!this.CanRestoreDefault(line)) return;
        this.restoreDefault(line);
        this.overrideEditorLineIds.delete(line.ID);
    }

    /**
     * Whether "back to the rules" is an answer this line can be given right now — see
     * `CanRestoreLineDefault`. Until it is, the reset button is offered disabled rather than acting
     * on a guess.
     */
    public CanRestoreDefault(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return CanRestoreLineDefault(line, this.EngineDefault(line), this.ApplicableFor(line));
    }

    /**
     * Back to whatever the rules say. A saved line whose default is not known is left exactly as it
     * is, flag included; a price typed against a picked revenue band goes back to that band's price.
     * See `RestoreLineDefault`.
     */
    private restoreDefault(line: mjBizAppsOrdersOrderLineEntity): void {
        if (!RestoreLineDefault(line, this.EngineDefault(line), this.ApplicableFor(line))) return;
        this.schedulePricing();
        this.cdr.detectChanges();
    }

    /** Whether the line's price is a deviation from the rules — see `IsLinePriceOverridden`. */
    public IsOverridden(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return IsLinePriceOverridden(line, this.EngineDefault(line), this.ApplicableFor(line));
    }

    public OverrideReasonText(line: mjBizAppsOrdersOrderLineEntity): string {
        return LinePriceOverrideReason(line);
    }

    // ── LINE DISCOUNTS ────────────────────────────────────────────────────────
    //
    // A DISCOUNT IS NOT A PRICE OVERRIDE, and the two sit next to each other here because that is
    // exactly the distinction that was missing (golive #252). An override says the price was
    // different. A discount says the list price held and value was given away — it is the only one
    // of the two that is reportable as discounting, and the only one that reaches the Sales
    // Discounts leg the journal entry has always been built to produce.
    //
    // NOTHING HERE WRITES `DiscountAmount`. The control stages an unsaved row on `Order.Adjustments`
    // and lets the order's save drain it through `AuthorizeManualDiscount`, which is what makes the
    // concession gated by the user's `SalesAuthority` and leaves an adjustment row naming who
    // granted it and why. Writing the field straight from here would produce the same number on the
    // line with none of that — a discount nobody authorized and nobody can trace.

    /** The base a percentage is taken from, and the ceiling an amount is checked against. */
    public DiscountBase(line: mjBizAppsOrdersOrderLineEntity): number {
        const unit = this.DisplayUnit(line) ?? Number(line.UnitPrice ?? 0);
        const gross = round(Number(line.Quantity ?? 0) * unit);
        const pct = Number(line.DiscountPct ?? 0);
        // What the line ALREADY carries is off the table — the same remainder the engine judges a
        // second concession against, so the screen and the server agree about what is left.
        return Math.max(0, round(gross * (1 - pct) - Number(line.DiscountAmount ?? 0)));
    }

    /** Whether this user may discount at all — an authority is required, and absence is not it. */
    public get CanDiscount(): boolean {
        return this.EditMode && this.DiscountAuthority !== null;
    }

    /**
     * Why the discount control is not on offer, in the words the person needs to act on.
     *
     * Silence would be the wrong answer: a rep who cannot find a discount box has no way to learn
     * that the reason is a missing authority row rather than a missing feature, which is how this
     * defect was reported in the first place.
     *
     * It shows beside the price editor, so it says what happens to a price typed there too. Nothing
     * refuses that price at save: the confirm gate (`FindUnapprovedConcessions`) holds the order
     * until a concession covering it is approved. Promising a refusal at save that never comes
     * leaves the rep sure a saved order is clean when it cannot yet be confirmed.
     */
    public get DiscountUnavailableReason(): string | null {
        if (!this.EditMode || this.CanDiscount) return null;
        if (!this.DiscountAuthorityLoaded) return 'Checking what you may discount…';
        return (
            'Discounting needs an active Sales Authority, and none is granted to you. ' +
            'A price below list still saves, but the order cannot be confirmed until a concession ' +
            'covering it is approved.'
        );
    }

    /** The cap this user discounts under, for the label above the control. */
    public get DiscountCapLabel(): string {
        const cap = this.DiscountAuthority?.MaxDiscountPct;
        if (cap == null) return 'no cap set';
        return `up to ${round(cap * 100)}%`;
    }

    /** A booked line's money is frozen, so it is shown rather than offered. */
    public CanDiscountLine(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.CanDiscount && !line.JournalEntryID;
    }

    public DiscountDraft(line: mjBizAppsOrdersOrderLineEntity): Readonly<MJODiscountDraft> {
        return this.discountDrafts.get(line.ID) ?? EMPTY_DISCOUNT_DRAFT;
    }

    /** What the line already carries, from the pricing pass — staged requests included. */
    public AppliedDiscount(line: mjBizAppsOrdersOrderLineEntity): number {
        return Number(this.PricedLine(line)?.DiscountAmount ?? line.DiscountAmount ?? 0);
    }

    public HasDiscount(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.AppliedDiscount(line) > 0;
    }

    /** True while a request for this line is staged and waiting for the order to be saved. */
    public HasStagedDiscount(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.stagedDiscounts.has(line.ID);
    }

    /** True when the line already carries a saved discount on disk and no staged request is replacing it. */
    public HasSavedDiscount(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return !this.HasStagedDiscount(line) && (Number(line.DiscountAmount ?? 0) > 0 || Number(line.DiscountPct ?? 0) > 0);
    }

    /** The draft as money, whichever way it was expressed. Null when nothing usable was typed. */
    public DraftDiscountAmount(line: mjBizAppsOrdersOrderLineEntity): number | null {
        const draft = this.discountDrafts.get(line.ID);
        if (!draft || draft.Value == null || !Number.isFinite(draft.Value)) return null;
        if (draft.Mode === 'amount') return round(draft.Value);
        return round(this.DiscountBase(line) * (draft.Value / 100));
    }

    /**
     * What is wrong with the draft, or null when it is ready to stage.
     *
     * Every rule here is also enforced by `AuthorizeManualDiscount`, which is the one that decides.
     * Checking them on screen too is not duplication for its own sake: an invalid request staged
     * against the pricing pass takes the whole line strip down with a refusal, so the number the
     * user is composing would blank the prices they are composing it against.
     *
     * A discount above the user's cap is not an error: it is staged and saved held for approval
     * (golive #328) — see {@link DiscountApprovalNote}.
     */
    public DiscountError(line: mjBizAppsOrdersOrderLineEntity): string | null {
        const amount = this.DraftDiscountAmount(line);
        if (amount == null) return null;
        if (amount <= 0) return 'A discount has to be more than nothing.';
        const base = this.DiscountBase(line);
        if (amount > base + 0.005) {
            return `That is more than the ${FormatMoney(base)} left to discount on this line.`;
        }
        return null;
    }

    /**
     * Why the draft needs approval, or null when the user's Sales Authority covers it.
     *
     * The server decides (`AuthorizeManualDiscount`, which also weighs the authority's value limit).
     * This says up front what a percentage above the cap means: the order saves with the discount,
     * and the confirm waits for an approved concession on the line (golive #328).
     */
    public DiscountApprovalNote(line: mjBizAppsOrdersOrderLineEntity): string | null {
        const amount = this.DraftDiscountAmount(line);
        if (amount == null || this.DiscountError(line) !== null) return null;
        const base = this.DiscountBase(line);
        const cap = this.DiscountAuthority?.MaxDiscountPct;
        if (cap == null || !(base > 0) || amount / base <= cap + 1e-9) return null;
        return (
            `${round((amount / base) * 100)}% is above the ${round(cap * 100)}% on your Sales Authority, so it ` +
            `needs approval. The order saves with it; record a concession for this line, and the order ` +
            `confirms once it is approved.`
        );
    }

    /**
     * The hint beside a price typed as zero: a giveaway keeps the price and takes a 100% discount, so
     * the value given away is on record and goes through approval (golive #328). A zero price on an
     * order a person entered is refused at confirm. Bundle components and return lines are priced by
     * what they belong to, so they get no hint.
     */
    public GiveawayHint(line: mjBizAppsOrdersOrderLineEntity): string | null {
        if (!this.EditMode || line.UnitPrice == null || Number(line.UnitPrice) !== 0) return null;
        if (line.ParentOrderLineID || line.ReversesOrderLineID) return null;
        return 'To give this away, keep the price and set a 100% discount.';
    }

    /** True once an amount is valid but no reason has been given — the last thing still missing. */
    public NeedsDiscountReason(line: mjBizAppsOrdersOrderLineEntity): boolean {
        const amount = this.DraftDiscountAmount(line);
        return amount != null && amount > 0 && this.DiscountError(line) === null && !this.DiscountDraft(line).Reason.trim();
    }

    public SetDiscountMode(line: mjBizAppsOrdersOrderLineEntity, mode: MJODiscountMode): void {
        if (!this.CanDiscountLine(line)) return;
        const draft = this.mutableDiscountDraft(line);
        if (draft.Mode === mode) return;
        draft.Mode = mode;
        // The number meant one thing as a rate and would mean another as money. Cleared rather than
        // converted, because a silently converted figure is one the user never typed.
        draft.Value = null;
        this.syncStagedDiscount(line);
    }

    /** What is being typed in a line's discount box, by line ID, until focus leaves it. */
    private readonly discountTyping = new Map<string, string>();

    /** Focus left the discount box: it goes back to showing the stored value, formatted. */
    public EndDiscountTyping(line: mjBizAppsOrdersOrderLineEntity): void {
        this.discountTyping.delete(line.ID);
    }

    /**
     * The discount box's text: a dollar amount reads as money, a percent as the bare number. While the
     * box has focus it holds exactly what was typed, so formatting never moves the caret mid-entry.
     */
    public DiscountInput(line: mjBizAppsOrdersOrderLineEntity): string {
        const typing = this.discountTyping.get(line.ID);
        if (typing !== undefined) return typing;
        const draft = this.DiscountDraft(line);
        if (draft.Value === null || draft.Value === undefined) return '';
        return draft.Mode === 'amount' ? FormatMoneyInput(draft.Value) : String(draft.Value);
    }

    public SetDiscountValue(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.CanDiscountLine(line)) return;
        const target = event.target;
        if (!(target instanceof HTMLInputElement)) return;
        const draft = this.mutableDiscountDraft(line);
        this.discountTyping.set(line.ID, target.value);
        // A percent is read as a plain number; only a dollar amount takes the money box's "$1,234.50".
        const percent = Number.parseFloat(target.value);
        draft.Value = draft.Mode === 'amount' ? ParseMoneyInput(target.value) : Number.isFinite(percent) ? percent : null;
        this.syncStagedDiscount(line);
    }

    public SetDiscountReason(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.CanDiscountLine(line)) return;
        const target = event.target;
        if (!(target instanceof HTMLTextAreaElement)) return;
        this.mutableDiscountDraft(line).Reason = target.value;
        this.syncStagedDiscount(line);
    }

    /** Drop the discount on this line — a staged request or a discount saved on an unbooked draft line. */
    public ClearDiscount(line: mjBizAppsOrdersOrderLineEntity): void {
        if (!this.CanDiscountLine(line)) return;
        const hadSaved = !this.HasStagedDiscount(line) && (Number(line.DiscountAmount ?? 0) > 0 || Number(line.DiscountPct ?? 0) > 0);
        this.discountDrafts.delete(line.ID);
        if (hadSaved) {
            line.DiscountAmount = 0;
            line.DiscountPct = 0;
            this.schedulePricing();
            this.cdr.detectChanges();
            return;
        }
        this.syncStagedDiscount(line);
    }

    private mutableDiscountDraft(line: mjBizAppsOrdersOrderLineEntity): MJODiscountDraft {
        const existing = this.discountDrafts.get(line.ID);
        if (existing) return existing;
        const created: MJODiscountDraft = { ...EMPTY_DISCOUNT_DRAFT };
        this.discountDrafts.set(line.ID, created);
        return created;
    }

    /**
     * Queue a sync for this line, so two keystrokes cannot both stage a row.
     *
     * {@link applyStagedDiscount} awaits `Adjustments.Create()`, and every input event calls it. Two
     * events arriving inside that await — realistic on the first one, which instantiates the
     * adjustment entity class — would both find no staged row and both create one, and the server
     * would then apply the concession twice. Serialising per line is the fix that does not depend on
     * how long the create happens to take.
     *
     * A rejection is swallowed rather than propagated: it must not poison the chain for the next
     * keystroke, and there is nothing here that can fail except the create itself.
     */
    private syncStagedDiscount(line: mjBizAppsOrdersOrderLineEntity): void {
        const previous = this.discountSyncQueue.get(line.ID) ?? Promise.resolve();
        const next = previous.then(
            () => this.applyStagedDiscount(line),
            () => this.applyStagedDiscount(line),
        );
        this.discountSyncQueue.set(line.ID, next.catch(() => undefined));
    }

    /**
     * Put the draft on the order, or take it off — one staged row per line, never a second.
     *
     * The row is only staged once it is COMPLETE. A request with no reason or an impossible amount
     * is refused by the engine, and the pricing pass runs on every keystroke, so staging a
     * half-typed one would replace the line prices with a refusal message while the user is still
     * typing the thing that would make it valid.
     *
     * Reached only through {@link syncStagedDiscount}, which is what guarantees one at a time.
     */
    private async applyStagedDiscount(line: mjBizAppsOrdersOrderLineEntity): Promise<void> {
        const order = this._order;
        if (!order) return;

        const draft = this.discountDrafts.get(line.ID);
        const amount = this.DraftDiscountAmount(line);
        const reason = draft?.Reason.trim() ?? '';
        const usable = amount != null && amount > 0 && reason !== '' && this.DiscountError(line) === null;
        const staged = this.stagedDiscounts.get(line.ID);

        if (!usable) {
            if (staged) {
                order.Adjustments.Remove(staged);
                this.stagedDiscounts.delete(line.ID);
                this.schedulePricing();
            }
            this.cdr.detectChanges();
            return;
        }

        const row = staged ?? (await order.Adjustments.Create());
        // The line's own key, not its position: `NewRecord()` already generated the id this line
        // will be inserted under, so a line composed moments ago names itself exactly as a saved
        // one does and the engine resolves both the same way.
        row.OrderLineID = line.ID;
        row.Amount = amount;
        row.Reason = reason;
        this.stagedDiscounts.set(line.ID, row);
        this.schedulePricing();
        this.cdr.detectChanges();
    }

    /**
     * Forget the staged rows once the order has been saved.
     *
     * The server CONSUMES them — `drainStagedPricingRequests` reads each one into a discount request
     * and removes it — but it does that to its own copy. The browser's collection still holds them,
     * and a second save would hand the same concessions over again and discount the line twice.
     *
     * ONLY THIS COMPONENT'S BOOKKEEPING IS CLEARED, deliberately: the graph response rehydrates
     * `Order.Adjustments` from the server's own drained copy, so removing the rows here as well
     * would be fighting the reload for the same result. Do not "fix" this by calling
     * `Adjustments.Remove` — the rows this map points at are already gone by the time it runs.
     */
    private onOrderSaved(): void {
        void this.refreshCoverage();
        void this.loadStampedTags();
        if (!this.stagedDiscounts.size) return;
        this.stagedDiscounts.clear();
        this.discountDrafts.clear();
        this.discountSyncQueue.clear();
        this.schedulePricing();
        this.cdr.detectChanges();
    }

    private async loadDiscountAuthority(): Promise<void> {
        try {
            this.DiscountAuthority = await GetDiscountAuthority(this.metadata.CurrentUser as UserInfo | undefined);
        } catch {
            // An unreadable authority table is not permission to discount, and not a reason to stop
            // the editor loading either. The control stays off and says why.
            this.DiscountAuthority = null;
        }
        this.DiscountAuthorityLoaded = true;
    }

    public OpenProduct(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        event.preventDefault();
        event.stopPropagation();
        if (!line.ProductID) return;
        this.Navigate.emit({
            Kind: 'record',
            EntityName: MJO_ENTITIES.Product,
            PrimaryKey: CompositeKey.FromID(line.ProductID),
        });
    }

    public OnExtensionNavigate(event: FormNavigationEvent): void {
        this.Navigate.emit(event);
    }

    public OnExtensionFormCreated(form: BaseFormComponent): void {
        form.showEmptyFields = true;
        this.cdr.detectChanges();
    }

    private readonly hydratingLineIds = new Set<string>();

    public ExtensionFor(line: mjBizAppsOrdersOrderLineEntity): BaseEntity | null {
        if (line.EntityInfo?.Name !== MJO_ENTITIES.OrderLine) {
            return line;
        }
        if (line.ISAChild) {
            return line.ISAChild;
        }
        if (line instanceof OrderLineEntity) {
            if (line.Extension?.Entity) {
                return line.Extension.Entity;
            }
            if (line.IsSaved && !this.hydratingLineIds.has(line.ID)) {
                if (this.ProductFor(line)?.OrderLineExtensionEntity) {
                    void this.hydrateSingleLine(line);
                }
            }
            return null;
        }
        return (line as unknown as OrderLineEntity).Extension?.Entity ?? null;
    }

    public ExtensionFormConfigFor(line: mjBizAppsOrdersOrderLineEntity): EntityFormConfig {
        return CachedExtensionFormConfig(this.extensionEntityName(line));
    }

    public IsExtensionOpen(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.expandedLineIds.has(line.ID);
    }

    public ToggleExtension(line: mjBizAppsOrdersOrderLineEntity): void {
        if (this.expandedLineIds.has(line.ID)) this.expandedLineIds.delete(line.ID);
        else this.expandedLineIds.add(line.ID);
    }

    public ExtensionLabel(line: mjBizAppsOrdersOrderLineEntity): string {
        return ExtensionToggleLabel(this.extensionEntityName(line));
    }

    public ExtensionHint(line: mjBizAppsOrdersOrderLineEntity): string {
        return ExtensionCollapsedHint(this.extensionEntityName(line));
    }

    /* ── Line details (golive #236) ──────────────────────────────────────────
     *
     * GL dimensions are per-line and there can be five of them, so they live behind a panel rather
     * than on the card. The card is already carrying product, quantity, price, the override editor,
     * consequence chips, term start and the extension disclosure; five more pickers on every row
     * would charge every reader for something most of them never open.
     */

    /** The line whose details panel is open, or null. One at a time — the panel is modal. */
    public DetailsLine: mjBizAppsOrdersOrderLineEntity | null = null;

    /** Every dimension a line may be tagged with, read once per bound order. */
    public DimensionCatalog: MJODimensionOption[] = [];

    /**
     * The tags each saved line books, keyed by line id, as of the last load or save. The server
     * writes them on save, so they are re-read after every save rather than edited here.
     */
    private stampedTagsByLine = new Map<string, MJOStampedTag[]>();

    /** The dimension values the order's company books under, for narrowing the panel's value list. */
    public CompanyDimensionValueIDs: ReadonlySet<string> | null = null;
    /**
     * The company `CompanyDimensionValueIDs` was read for, or undefined before the first read. The
     * order's company can change on an open draft, and the list must follow it (#878).
     */
    private companyValuesReadFor: string | undefined = undefined;

    /**
     * Re-read the company's dimension values when the bound order's company changed since they were
     * read (#878). The catalog itself is read once per order; only this list depends on the company.
     */
    public ngDoCheck(): void {
        if (this.companyValuesReadFor === undefined || !this._order) return;
        const companyID = String(this._order.CompanyID ?? '');
        if (companyID.toLowerCase() === this.companyValuesReadFor) return;
        void this.loadCompanyDimensionValues().then(() => this.cdr.detectChanges());
    }

    /** The stamped tags for the open line, or null for a line the server has not stamped yet. */
    public StampedTagsFor(line: mjBizAppsOrdersOrderLineEntity | null): MJOStampedTag[] | null {
        if (!line?.IsSaved) return null;
        return this.stampedTagsByLine.get(line.ID.toLowerCase()) ?? [];
    }

    public OpenDetails(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        event.preventDefault();
        event.stopPropagation();
        this.DetailsLine = line;
    }

    public CloseDetails(): void {
        this.DetailsLine = null;
        // The panel edited `line.Dimensions` in memory, so the summary on the card is already stale
        // by the time it closes.
        this.cdr.detectChanges();
    }

    /**
     * What the card's details button reports without opening anything.
     *
     * Read straight off the line — `DimensionID` / `DimensionValueID` are columns, so they arrive
     * with the line itself and there is nothing to load first. An unknown id still reports as
     * tagged rather than as untagged: a tag pointing at a dimension this order's date has aged out
     * is a thing to go and look at, and "No dimension" would hide it.
     */
    public DimensionSummary(line: mjBizAppsOrdersOrderLineEntity): string {
        if (!this.DimensionCatalog.length) return 'Details';
        if (!line.DimensionID) {
            // A line with no hand-set tag can still book stamped defaults; "No dimension" would
            // say the opposite of what the ledger will get.
            const stamped = this.StampedTagsFor(line)?.length ?? 0;
            if (stamped === 0) return 'No dimension';
            return stamped === 1 ? '1 default tag' : `${stamped} default tags`;
        }
        const dimension = this.DimensionCatalog.find((d) => UUIDsEqual(d.ID, line.DimensionID ?? ''));
        const value = dimension?.Values.find((v) => UUIDsEqual(v.ID, line.DimensionValueID ?? ''));
        if (!dimension) return 'Tagged';
        return value ? `${dimension.Code} · ${value.Code}` : dimension.Code;
    }

    /**
     * Read the dimension catalog for the order's own date.
     *
     * The order date, not today's: `DimensionValue` is effective-dated, and a back-dated order has
     * to offer the values that were live when it was placed. Failure leaves the catalog empty, and
     * the panel says so rather than rendering an empty picker list that reads as "no dimensions
     * exist".
     */
    private async loadDimensionCatalog(): Promise<void> {
        // A calendar day (#209): `DimensionValue` is effective-dated against `date` columns, and
        // `new Date()` is an instant the viewer's evening reads back as tomorrow.
        const asOf = AsDateValue(this._order?.OrderDate) ?? TodayAsDateValue();
        this.DimensionCatalog = await GetDimensionOptions(asOf);
        await this.loadCompanyDimensionValues();
    }

    /**
     * Read which values the order's company uses. A failure or an order with no company leaves it
     * null, which the panel reads as "offer every value" rather than an empty list.
     */
    private async loadCompanyDimensionValues(): Promise<void> {
        const companyID = String(this._order?.CompanyID ?? '');
        // Recorded before the read, so a change detection pass during it does not start another.
        this.companyValuesReadFor = companyID.toLowerCase();
        if (!companyID) {
            this.CompanyDimensionValueIDs = null;
            return;
        }
        try {
            const ids = await GetCompanyDimensionValueIDs(companyID);
            // A newer read for another company owns the list now.
            if (this.companyValuesReadFor !== companyID.toLowerCase()) return;
            this.CompanyDimensionValueIDs = ids;
        } catch (err) {
            console.warn("[order-lines-editor] could not read the company's dimension values", err);
            this.CompanyDimensionValueIDs = null;
        }
    }

    /**
     * Read the tags the server stamped on this order's saved lines.
     *
     * Each line's hand-set axis is read off the line NOW, while it matches what was saved: the stored
     * rows already include that tag, and this is the only point at which it can be told apart from
     * a derived one. A failed read leaves the map empty, which the panel shows as "no tags yet"
     * rather than failing the editor.
     */
    private async loadStampedTags(): Promise<void> {
        const lines = (this._order?.Lines.Items ?? []).filter((l) => l.IsSaved);
        const next = new Map<string, MJOStampedTag[]>();
        try {
            const rows = await GetLineDimensionsForOrder(lines.map((l) => l.ID));
            for (const line of lines) {
                const mine = rows.filter((r) => UUIDsEqual(r.OrderLineID, line.ID));
                next.set(line.ID.toLowerCase(), BuildStampedTags(mine, line.DimensionID, this.DimensionCatalog));
            }
        } catch (err) {
            console.warn('[order-lines-editor] could not read the lines\' stamped tags', err);
        }
        this.stampedTagsByLine = next;
        this.cdr.detectChanges();
    }

    public ngOnDestroy(): void {
        this.unbindOrder();
        this.pricing.CancelPending();
    }

    private get metadata(): IMetadataProvider {
        return this.Provider ?? Metadata.Provider;
    }

    private async onOrderBound(): Promise<void> {
        if (this.Catalog.length === 0) await this.loadCatalog();
        if (this.DimensionCatalog.length === 0) await this.loadDimensionCatalog();
        if (this._order && !this._order.Lines.IsLoaded && this._order.IsSaved) {
            await this._order.Lines.Load();
        }
        await this.hydrateExtensions();
        await this.loadStampedTags();
        await this.resolveOverrideKind();
        this.CanRunAlongside = UserCanRunAlongside(this.metadata.CurrentUser as UserInfo | null, this.metadata);
        if (!this.DiscountAuthorityLoaded) await this.loadDiscountAuthority();
        // The staged rows are consumed by the SERVER's copy of the order, so the browser has to be
        // told the save happened or it would hand the same concessions over again on the next one.
        this.orderEvents =
            this._order?.RegisterEventHandler((event) => {
                if (event.type === 'save') this.onOrderSaved();
            }) ?? null;
        this.schedulePricing();
        void this.refreshAllApplicable();
        void this.refreshCoverage();
        this.cdr.detectChanges();
    }

    private unbindOrder(): void {
        this.orderEvents?.unsubscribe();
        this.orderEvents = null;
        // Drafts and staged rows belong to the order that is going away. The rows themselves live on
        // that order's own collection, so dropping the bookkeeping here is enough.
        this.discountDrafts.clear();
        this.stagedDiscounts.clear();
        this.discountSyncQueue.clear();
        this.DetailsLine = null;
        // Dropped rather than kept across orders, unlike the product catalog: dimension values are
        // effective-dated and this list was filtered against the PREVIOUS order's date, so reusing
        // it would offer one order the values that were live for another.
        this.DimensionCatalog = [];
        this.stampedTagsByLine = new Map();
        this.CompanyDimensionValueIDs = null;
        this.companyValuesReadFor = undefined;
        this.expandedLineIds.clear();
        this.SeatSplitNotice = null;
        this.hydratingLineIds.clear();
        // Dropped on rebind rather than kept: coverage moves when any renewal confirms anywhere, so
        // a cached continuation date is only trustworthy for as long as one order is open.
        this.continuationStarts.clear();
        this.holdings.clear();
        this.loadingHoldings.clear();
        this.holdingProductByLine?.clear();
        this.coverageByLine.clear();
        this.CoverageCheckError = null;
        this.applicableByLine.clear();
        this.overrideEditorLineIds.clear();
        this.shipToEditorLineIds.clear();
        this.defaultUnitByLine.clear();
        this.OverrideKind = 'none';
    }

    private async addPlainLine(product: MJOProductOption): Promise<void> {
        if (!this._order) return;
        const line = await this._order.Lines.Create();
        line.ProductID = product.ID;
        line.Quantity = ClampLineQuantity(1, product.MaxQuantityPerLine);
    }

    private async addExtendedLine(product: MJOProductOption): Promise<void> {
        if (!this._order || !product.OrderLineExtensionEntity) return;
        const line = (await this._order.Lines.Create()) as OrderLineEntity;
        line.ProductID = product.ID;
        line.Quantity = ClampLineQuantity(1, product.MaxQuantityPerLine);
        const child = await line.EnsureISAChild();
        CachedExtensionEntityInfo(this.metadata, child?.EntityInfo?.Name ?? product.OrderLineExtensionEntity);
        this.expandedLineIds.add(line.ID);
    }

    private async hydrateSingleLine(line: OrderLineEntity): Promise<void> {
        if (this.hydratingLineIds.has(line.ID)) return;
        this.hydratingLineIds.add(line.ID);
        try {
            const child = await line.EnsureISAChild();
            if (child?.EntityInfo?.Name) {
                CachedExtensionEntityInfo(this.metadata, child.EntityInfo.Name);
            }
            this.cdr.detectChanges();
        } finally {
            this.hydratingLineIds.delete(line.ID);
        }
    }

    private async hydrateExtensions(): Promise<void> {
        if (!this._order) return;
        if (this.Catalog.length === 0) await this.loadCatalog();
        for (const line of this.Lines) {
            if (this.ProductFor(line)?.OrderLineExtensionEntity && line.IsSaved) {
                if (line instanceof OrderLineEntity) {
                    await this.hydrateSingleLine(line);
                } else if ((line as unknown as OrderLineEntity).Extension) {
                    await this.hydrateSingleLine(line as unknown as OrderLineEntity);
                }
            }
        }
    }

    /**
     * A line of an event that requires attendee information books only as one quantity-1 line per
     * seat, so a quantity above 1 on such a line becomes that many lines, each opening on its own
     * attendee block. Any other line just reprices.
     */
    private onQuantityChanged(line: mjBizAppsOrdersOrderLineEntity): void {
        if (ExtraSeatLinesNeeded(line) > 0) {
            void this.splitIntoSeats(line);
            return;
        }
        void this.refreshApplicable(line);
        this.schedulePricing();
    }

    private async splitIntoSeats(line: mjBizAppsOrdersOrderLineEntity): Promise<void> {
        if (!this._order) return;
        const seats = Number(line.Quantity);
        const keptDiscount = this.HasStagedDiscount(line) || this.discountDrafts.has(line.ID);
        const added = await this._order.SplitLineIntoSeats(line);
        if (added.length === 0) return;
        this.expandedLineIds.add(line.ID);
        for (const seat of added) this.expandedLineIds.add(seat.ID);
        this.SeatSplitNotice = DescribeSeatSplit(this.ProductFor(line)?.Name ?? 'This event', seats, keptDiscount);
        this.schedulePricing();
        void this.refreshAllApplicable();
        this.cdr.detectChanges();
    }

    private clampQuantity(line: mjBizAppsOrdersOrderLineEntity, quantity: number): number {
        return ClampLineQuantity(quantity, this.ProductFor(line)?.MaxQuantityPerLine);
    }

    private extensionEntityName(line: mjBizAppsOrdersOrderLineEntity): string {
        return (
            this.ExtensionFor(line)?.EntityInfo.Name ??
            this.ProductFor(line)?.OrderLineExtensionEntity ??
            ''
        );
    }

    private async loadCatalog(): Promise<void> {
        try {
            // Keeps products not sold new: lines already on the order still need their name, subscription
            // flag and quantity cap from here (`ProductFor`). `PickerResults` leaves them out.
            this.Catalog = await GetCatalogOptions(this.metadata.CurrentUser, true);
            this.CatalogError = null;
        } catch (error) {
            this.Catalog = [];
            this.CatalogError = error instanceof Error ? error.message : String(error);
        }
        this.catalogVersion++;
    }

    private updatePickerFlip(): void {
        // Measure after the list is in the DOM so max-height (240px) is the right budget.
        requestAnimationFrame(() => {
            const host = this.pickerHost?.nativeElement;
            if (!host || !this.PickerOpen) {
                this.PickerOpensUp = false;
                return;
            }
            const rect = host.getBoundingClientRect();
            const spaceBelow = window.innerHeight - rect.bottom;
            const spaceAbove = rect.top;
            const listHeight = 240;
            this.PickerOpensUp = spaceBelow < listHeight && spaceAbove > spaceBelow;
            this.cdr.detectChanges();
        });
    }

    private schedulePricing(): void {
        if (!this._order) return;
        this.pricing.SchedulePricing(this._order, (state) => {
            this.Pricing = state;
            this.PricingChanged.emit(state);
            for (const line of this.Lines) {
                if (!this.IsOverridden(line)) {
                    this.defaultUnitByLine.set(line.ID, this.PricedLine(line)?.UnitPrice ?? null);
                }
            }
            this.cdr.detectChanges();
        });
    }

    private async resolveOverrideKind(): Promise<void> {
        const user = this.metadata.CurrentUser as UserInfo | null;
        this.OverrideKind = userPriceOverrideKind(user, this.metadata);
        if (this.OverrideKind !== 'none') return;
        if (!priceOverrideCatalogInstalled(this.metadata)) return;
        this.OverrideKind = await this.overrideKindFromLiveRoles(user);
    }

    private async overrideKindFromLiveRoles(user: UserInfo | null): Promise<PriceOverrideKind> {
        const roleIDs = (user?.UserRoles ?? []).map((r) => r.RoleID).filter(Boolean);
        if (!roleIDs.length) return 'none';
        const quoted = roleIDs.map((id) => `'${String(id).replace(/'/g, "''")}'`).join(',');
        const rv = new RunView();
        const res = await rv.RunView<{ Authorization: string; Type: string }>({
            EntityName: 'MJ: Authorization Roles',
            // [Authorization] must be bracketed: it is a RESERVED T-SQL keyword, so an unbracketed
            // reference makes SQL Server reject the whole statement with "Incorrect syntax near
            // the keyword 'Authorization'" — the select list brackets it, this filter did not.
            ExtraFilter: `[RoleID] IN (${quoted}) AND [Type] LIKE 'Allow%' AND [Authorization] LIKE 'MJ.BizApps.Orders.Price.Override%'`,
            ResultType: 'simple',
        });
        const names = (res.Success ? res.Results : [])
            .map((row) => String(row.Authorization ?? ''))
            .filter(Boolean);
        if (names.some((n) => n === 'MJ.BizApps.Orders.Price.OverrideAny' || n === 'MJ.BizApps.Orders.Price.Override')) {
            return 'any';
        }
        if (names.includes('MJ.BizApps.Orders.Price.OverrideList')) return 'list';
        return 'none';
    }

    private async refreshAllApplicable(): Promise<void> {
        if (!this.EditMode) return;
        await Promise.all(this.Lines.map((line) => this.refreshApplicable(line)));
        this.cdr.detectChanges();
    }

    private async refreshApplicable(line: mjBizAppsOrdersOrderLineEntity): Promise<void> {
        if (!this._order || !line.ProductID) return;
        const user = this.metadata.CurrentUser as UserInfo | null;
        if (!user) return;
        try {
            await LoadOrdersEngine(this.metadata, user);
            // Without an override grant the only reason to list prices is a revenue band to pick.
            if (!this.CanOverride && !(this.EditMode && ProductHasRevenueBands(line.ProductID))) return;
            const product = OrdersEngine.Instance.ProductByID(line.ProductID);
            const companyID = product?.CompanyID ?? this._order.CompanyID;
            if (!companyID) return;
            const ctx = {
                ProductID: line.ProductID,
                ProductCategoryID: product?.ProductCategoryID ?? null,
                CompanyID: companyID,
                Quantity: Number(line.Quantity ?? 0),
                // A calendar day, as above (#209) — price applicability is bounded by
                // `EffectiveFrom`/`EffectiveTo`, both `date` columns.
                AsOf: AsDateValue(this._order.OrderDate) ?? TodayAsDateValue(),
                OrganizationID: this._order.BillToOrganizationID ?? null,
                PersonID: this._order.BillToPersonID ?? null,
                ApplicabilityContext: await loadApplicabilityContext(
                    {
                        OrderHeaderID: this._order.ID ?? null,
                        ProductID: line.ProductID,
                        BillToPersonID: this._order.BillToPersonID ?? null,
                        BillToOrganizationID: this._order.BillToOrganizationID ?? null,
                        ShipToPersonID: line.ShipToPersonID ?? this._order.ShipToPersonID ?? null,
                        ShipToOrganizationID: line.ShipToOrganizationID ?? this._order.ShipToOrganizationID ?? null,
                        BillToAddressID: this._order.BillToAddressID ?? null,
                        ShipToAddressID: line.ShipToAddressID ?? this._order.ShipToAddressID ?? null,
                    },
                    this.metadata,
                    user,
                ),
            };
            this.applicableByLine.set(line.ID, await ListApplicablePrices(ctx, this.metadata, user));
        } catch {
            this.applicableByLine.set(line.ID, []);
        }
    }
}
