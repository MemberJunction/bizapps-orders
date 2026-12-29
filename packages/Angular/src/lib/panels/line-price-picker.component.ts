/**
 * @fileoverview `mjo-line-price-picker` — the price choice for one order line.
 *
 * One control for every screen that states intent on an `OrderLine`: the order lines editor and
 * the deal line editor in bizapps-sales (golive #270). Two copies would be two answers to "which
 * price is this line on?", and the order side's picker has already needed four fixes (golive #253)
 * that a copy would have had to receive separately.
 *
 * WHAT IT OFFERS. The Default row (the rule the engine chose, named and priced), the product's other
 * applicable named prices, and — only where the host allows it and the user holds
 * `MJ.BizApps.Orders.Price.OverrideAny` — a typed custom amount. Any pick that leaves the default
 * asks for a reason.
 *
 * WHAT IT DOES NOT DO. It prices nothing: the default and the named prices are inputs, from
 * `Orders.PriceOrder` and `ListApplicablePrices`. It writes only the line's own price fields, through
 * the rules in `@mj-biz-apps/orders-entities` (`linePricePick`), and emits {@link PriceChanged} so the
 * host re-prices. The host decides whether the picker is shown at all.
 *
 * @module @mj-biz-apps/orders-ng
 */
import { Component, EventEmitter, Input, OnInit, Output } from '@angular/core';
import { CommonModule } from '@angular/common';
import { UUIDsEqual } from '@memberjunction/global';
import {
    AttachBandToOverriddenLine,
    BandToRestore,
    IsLinePriceOverridden,
    KeepsPriceOnBandPick,
    LineNeedsOverrideReason,
    LineNeedsRevenueBand,
    LinePriceOverrideReason,
    NamedPricesBesideDefault,
    PinLineToAmount,
    PinLineToNamedPrice,
    PRICE_PICK_CUSTOM,
    PRICE_PICK_DEFAULT,
    RestoreLineDefault,
    SetLinePriceOverrideReason,
    StatedLineUnitPrice,
    CanRestoreLineDefault,
    UndecidedBandOnLine,
    moneyEqual,
    type ApplicablePrice,
    type LineEngineDefault,
    type LinePriceChange,
    type PriceOverrideKind,
    type mjBizAppsOrdersOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { FormatMoney, FormatMoneyInput, MJOMoneyPipe, ParseMoneyInput } from './money-format';
import { MJOMoneyInputDirective } from './money-input.directive';

@Component({
    standalone: true,
    selector: 'mjo-line-price-picker',
    imports: [CommonModule, MJOMoneyPipe, MJOMoneyInputDirective],
    template: `
        @if (Line && (OverrideKind !== 'none' || BandChoiceOpen)) {
            <div class="mjo-lpp__row">
                <!--
                    Selection is bound PER OPTION, not as [value] on the select: the select's value is
                    applied before its @if/@for options exist, so a value naming one of them fell
                    through to the first row — Default — while the component still thought the line
                    was on a custom amount. Choosing Default then changed nothing, because it was
                    already the DOM's choice (golive #253).
                -->
                <select class="mjo-lpp__pick" (change)="PickNamedPrice(Line, $event)" aria-label="Named price">
                    <option value="__default__" [selected]="IsPicked(Line, '__default__')" [disabled]="!CanRestoreDefault(Line)">{{ DefaultLabel() }}</option>
                    @if (ShowCustomRow(Line)) {
                        <option value="__custom__" [selected]="IsPicked(Line, '__custom__')" [disabled]="!CustomAmountOffered">{{ CustomRowLabel(Line) }}</option>
                    }
                    @for (price of NamedPricesFor(); track price.ID) {
                        <option [value]="price.ID" [selected]="IsPicked(Line, price.ID)">{{ price.Name }} · {{ price.UnitPrice | mjoMoney }}</option>
                    }
                </select>
                @if (ShowCustomAmount(Line)) {
                    <input
                        class="mjo-lpp__amt"
                        type="text"
                        mjoMoneyInput
                        [value]="UnitInput(Line)"
                        (change)="TypeAmount(Line, $event)"
                        aria-label="Custom unit price">
                } @else if (ChargedNote(Line); as note) {
                    <span class="mjo-lpp__over-note">{{ note }}</span>
                }
            </div>
            @if (NeedsBandForOverride(Line)) {
                <div class="mjo-lpp__band-prompt" role="alert">
                    {{ BandPromptText(Line) }}
                </div>
            }
            <!-- Shown only once the line has left its default: a disabled box on every line read as a field to fill in. -->
            @if (CanExplainOverride(Line)) {
                <label class="mjo-lpp__reason" [class.is-required]="NeedsOverrideReason(Line)">
                    <span>Price override reason <em class="mjo-lpp__req" aria-hidden="true">*</em></span>
                    <textarea
                        rows="2"
                        required
                        aria-required="true"
                        [value]="OverrideReasonText(Line)"
                        (input)="SetOverrideReason(Line, $event)"
                        placeholder="Required. Explain the price change."></textarea>
                </label>
            }
        }
    `,
    styles: [
        `
            :host {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2);
            }
            .mjo-lpp__row {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
            }
            .mjo-lpp__pick,
            .mjo-lpp__amt,
            .mjo-lpp__reason textarea {
                display: block;
                width: 100%;
                box-sizing: border-box;
                border: 1px solid var(--mj-border-strong);
                border-radius: var(--mj-radius-sm);
                background: var(--mj-bg-surface);
                color: inherit;
                font: inherit;
                font-size: var(--mj-text-xs);
                font-variant-numeric: tabular-nums;
            }
            .mjo-lpp__pick {
                height: 28px;
                padding: 0 6px;
                text-align: left;
                flex: 1 1 180px;
                max-width: 240px;
                width: auto;
            }
            .mjo-lpp__amt {
                height: 28px;
                padding: 0 8px;
                text-align: right;
                font-weight: var(--mj-font-semibold);
                width: 148px;
                flex: none;
            }
            .mjo-lpp__over-note {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                font-variant-numeric: tabular-nums;
                white-space: nowrap;
            }
            .mjo-lpp__band-prompt {
                font-size: var(--mj-text-xs);
                color: var(--mj-status-error-text);
            }
            .mjo-lpp__reason span {
                display: block;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                margin-bottom: 4px;
            }
            .mjo-lpp__req {
                font-style: normal;
                color: var(--mj-status-error-text);
                margin-left: 2px;
            }
            .mjo-lpp__reason.is-required textarea {
                border-color: var(--mj-status-error-text);
            }
            .mjo-lpp__reason textarea {
                resize: vertical;
                min-height: 48px;
                padding: 6px 8px;
                text-align: left;
                font-variant-numeric: normal;
            }
        `,
    ],
})
export class MJOLinePricePickerComponent implements OnInit {
    /** The line whose price is chosen. The picker writes its price fields and nothing else. */
    @Input() public Line: mjBizAppsOrdersOrderLineEntity | null = null;

    /** The signed-in user's override grant. `'none'` renders nothing. */
    @Input() public OverrideKind: PriceOverrideKind = 'none';

    /**
     * Whether this screen offers a typed amount at all, whatever the user's grant.
     *
     * A host that passes false keeps any price field out of the user's hands; choosing one of orders' own
     * named rules is not entering a price. A line already on a typed amount still SAYS so there — the
     * row is shown disabled rather than hidden, because a picker reading "Default" over a concession
     * would be the misstatement golive #253 fixed. While a revenue band is to be picked there is no such
     * row, and the amount is named beside the select ({@link ChargedNote}).
     */
    @Input() public AllowCustomAmount = true;

    /** The product's applicable named prices, from `ListApplicablePrices`. */
    @Input() public Applicable: readonly ApplicablePrice[] = [];

    /** The engine's default for this line, from the last pricing pass. Undefined until one reports it. */
    @Input() public EngineDefault: LineEngineDefault | null | undefined = undefined;

    /** The default unit price, which a host may know from an earlier pass before `EngineDefault` arrives. */
    @Input() public DefaultUnit: number | null = null;

    /** The price source the last pass named, used when the engine default carries no rule name. */
    @Input() public PriceSource: string | null = null;

    /** The unit price the last pass priced this line at. */
    @Input() public PricedUnit: number | null = null;

    /** Emitted after the line's price changed, so the host can re-price. Not emitted for a reason edit. */
    @Output() public PriceChanged = new EventEmitter<LinePriceChange>();

    /** True while the Custom amount row is chosen, including before anything has been typed into it. */
    private customAmountOpen = false;

    public ngOnInit(): void {
        // A line already on a typed amount opens on that amount, not on the Default row.
        if (this.Line && !this.BandChoiceOpen && this.CustomAmountOffered && this.IsOverridden(this.Line) && !this.Line.ProductPriceID) {
            this.customAmountOpen = true;
        }
    }

    public get CustomAmountOffered(): boolean {
        return this.AllowCustomAmount && this.OverrideKind === 'any';
    }

    public IsOverridden(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return IsLinePriceOverridden(line, this.EngineDefault, this.Applicable);
    }

    /**
     * The product is priced by revenue band and the buyer's revenue is unknown, so the rep picks the
     * band. Shown to every user: choosing a band the rules could not choose is not an override.
     */
    public get BandChoiceOpen(): boolean {
        return !this.EngineDefault && (this.Applicable ?? []).some((p) => p.BandUndecided);
    }

    /** The undecided revenue band currently carried on `line.ProductPriceID`, even when overridden. */
    public PickedBand(line: mjBizAppsOrdersOrderLineEntity): ApplicablePrice | null {
        return UndecidedBandOnLine(line, this.EngineDefault, this.Applicable ?? []);
    }

    /**
     * True when the line states a price that cannot be confirmed until a band is picked to supply the
     * list price (golive #509). See `LineNeedsRevenueBand` for the lines that are never asked.
     */
    public NeedsBandForOverride(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return LineNeedsRevenueBand(line, this.EngineDefault, this.Applicable ?? []);
    }

    /** Whether picking a band leaves the line's price alone. Only a user who may type a price can save one against a band. */
    private bandPickKeepsPrice(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.CustomAmountOffered && KeepsPriceOnBandPick(line, this.EngineDefault, this.Applicable ?? []);
    }

    /** Guidance shown inside the picker while a stated price is missing its revenue band: what picking one will do. */
    public BandPromptText(line: mjBizAppsOrdersOrderLineEntity): string {
        if (this.bandPickKeepsPrice(line)) return 'Pick a revenue band so this custom price can be confirmed.';
        if (!KeepsPriceOnBandPick(line, this.EngineDefault, this.Applicable ?? [])) {
            return 'Pick a revenue band. This price came from another price rule, so the band’s price replaces it.';
        }
        return this.OverrideKind === 'any'
            ? 'Picking a revenue band here replaces this price with the band’s price; open the order to keep this price.'
            : 'Picking a revenue band replaces this price with the band’s price; to keep it, ask someone who can override prices to pick the band.';
    }

    /**
     * The listed price an overridden line is on: the rule it names, at that rule's own amount. Null when the
     * line names a rule this picker does not list, or is charged something else. A price typed against a
     * picked band is that once the buyer's revenue is known, because the band is then the Default row or no
     * longer offered (golive #509).
     */
    private listedPrice(line: mjBizAppsOrdersOrderLineEntity): ApplicablePrice | null {
        const named = this.NamedPricesFor().find((p) => UUIDsEqual(p.ID, line.ProductPriceID));
        return named && moneyEqual(Number(line.UnitPrice ?? 0), named.UnitPrice) ? named : null;
    }

    /** True when the line is on a typed price rather than a named rule. */
    private isOnTypedAmount(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.IsOverridden(line) && !this.listedPrice(line);
    }

    public SelectedPriceID(line: mjBizAppsOrdersOrderLineEntity): string {
        const band = this.PickedBand(line);
        if (band) return band.ID;
        const named = this.IsOverridden(line) ? this.listedPrice(line) : null;
        if (this.BandChoiceOpen) return named?.ID ?? PRICE_PICK_DEFAULT;
        if (this.customAmountOpen) return PRICE_PICK_CUSTOM;
        if (named) return named.ID;
        return this.IsOverridden(line) ? PRICE_PICK_CUSTOM : PRICE_PICK_DEFAULT;
    }

    /**
     * Whether this option is the one in force — bound per option rather than as `[value]` on the
     * select, because an option knows whether it is selected as soon as it is created.
     */
    public IsPicked(line: mjBizAppsOrdersOrderLineEntity, value: string): boolean {
        return this.SelectedPriceID(line).trim().toLowerCase() === value.trim().toLowerCase();
    }

    /**
     * Offered when the user may type an amount; shown, disabled, when the line is already on one.
     * Hidden while a revenue band must be picked: typing a price with no band cannot be confirmed,
     * and once a band is picked the amount input opens beside it (golive #509).
     */
    public ShowCustomRow(line: mjBizAppsOrdersOrderLineEntity): boolean {
        if (this.BandChoiceOpen) return false;
        return this.CustomAmountOffered || this.isOnTypedAmount(line);
    }

    public CustomRowLabel(line: mjBizAppsOrdersOrderLineEntity): string {
        if (this.CustomAmountOffered) return 'Custom amount';
        return `Custom amount · ${FormatMoney(Number(line.UnitPrice ?? 0))}`;
    }

    public ShowCustomAmount(line: mjBizAppsOrdersOrderLineEntity): boolean {
        if (!this.CustomAmountOffered) return false;
        if (this.BandChoiceOpen) {
            return this.PickedBand(line) != null || this.NeedsBandForOverride(line) || this.isOnTypedAmount(line);
        }
        return this.SelectedPriceID(line) === PRICE_PICK_CUSTOM;
    }

    /**
     * The price the line is charged, where the select shows another or none and there is no amount box: an
     * override the user may not edit, or a saved price its rule has moved away from.
     */
    public ChargedNote(line: mjBizAppsOrdersOrderLineEntity): string | null {
        const charged = StatedLineUnitPrice(line);
        if (charged == null || this.ShowCustomAmount(line)) return null;
        const picked = this.SelectedPriceID(line);
        if (picked === PRICE_PICK_CUSTOM) return null; // The row names the amount.
        // The first row has no price of its own while a band is to be picked, or until a pass reports one.
        if (picked === PRICE_PICK_DEFAULT && !this.BandChoiceOpen && this.EngineDefault === undefined) return null;
        const shown =
            picked !== PRICE_PICK_DEFAULT
                ? this.Applicable.find((p) => UUIDsEqual(p.ID, picked))?.UnitPrice
                : this.BandChoiceOpen
                  ? null
                  : this.DefaultUnit;
        if (shown != null && moneyEqual(charged, shown)) return null;
        return `${this.IsOverridden(line) ? 'Custom' : 'Charged'} · ${FormatMoney(charged)}`;
    }

    /** The custom price box's text: the unit price as every other amount on the form reads. */
    public UnitInput(line: mjBizAppsOrdersOrderLineEntity): string {
        return FormatMoneyInput(this.DisplayUnit(line));
    }

    public DisplayUnit(line: mjBizAppsOrdersOrderLineEntity): number | null {
        if (this.IsOverridden(line)) return Number(line.UnitPrice ?? 0);
        if (this.PickedBand(line)) return Number(line.UnitPrice ?? 0);
        if (this.BandChoiceOpen) {
            const stated = StatedLineUnitPrice(line);
            if (stated != null) return stated;
        }
        return this.PricedUnit;
    }

    /**
     * The `Default` row — which rule is in force, and for how much.
     *
     * Every other option names its rule and carries a currency symbol, so the one entry that is
     * ACTUALLY APPLIED must as well (golive #194). The engine default names its own rule even while
     * the line is pinned; `PriceSource` says 'stated' for a pinned line, and 'stated' is not a rule
     * name — "Default (stated)" would present the user's own entry back to them as a resolution.
     *
     * On a line off the price of the revenue band it names, the row is the way back to the band's price, so
     * it says that and how much (golive #509). While a band is still to be picked there is no default,
     * whatever unit price an earlier pass left behind.
     */
    public DefaultLabel(): string {
        const band = this.Line ? BandToRestore(this.Line, this.EngineDefault, this.Applicable ?? []) : null;
        if (band) return `Band price · ${FormatMoney(band.UnitPrice)}`;
        if (this.BandChoiceOpen) return 'Pick a revenue band';
        const unit = this.DefaultUnit;
        if (unit == null) return 'Default price';
        const rule = this.EngineDefault?.PriceName ?? this.PriceSource;
        const amount = FormatMoney(unit);
        return rule && rule !== 'stated' ? `Default (${rule}) · ${amount}` : `Default · ${amount}`;
    }

    public NamedPricesFor(): ApplicablePrice[] {
        const named = NamedPricesBesideDefault(this.Applicable, this.EngineDefault);
        // Without an override grant only the bands are offered.
        return this.OverrideKind === 'none' ? named.filter((p) => p.BandUndecided) : named;
    }

    public CanRestoreDefault(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return CanRestoreLineDefault(line, this.EngineDefault, this.Applicable);
    }

    /** The explanation is for a line that actually left its default. */
    public CanExplainOverride(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return this.IsOverridden(line);
    }

    public NeedsOverrideReason(line: mjBizAppsOrdersOrderLineEntity): boolean {
        return LineNeedsOverrideReason(line, this.EngineDefault, this.Applicable);
    }

    public OverrideReasonText(line: mjBizAppsOrdersOrderLineEntity): string {
        return LinePriceOverrideReason(line);
    }

    public PickNamedPrice(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (this.OverrideKind === 'none' && !this.BandChoiceOpen) return;
        const target = event.target;
        if (!(target instanceof HTMLSelectElement)) return;
        const id = target.value;
        if (id === PRICE_PICK_DEFAULT) {
            this.applied(RestoreLineDefault(line, this.EngineDefault, this.Applicable) ? 'restored' : null);
            // A restore to a band's price leaves the band's option selected, as it already was, so its
            // binding does not change and the select would stay on this row (golive #253, #509).
            const band = this.PickedBand(line);
            if (band) target.value = band.ID;
            return;
        }
        if (id === PRICE_PICK_CUSTOM) {
            // Choosing the row is not yet an override: nothing has been typed, so the amount box
            // opens on the default and the flag waits for an amount that differs from it.
            if (this.CustomAmountOffered) this.customAmountOpen = true;
            return;
        }
        const hit = this.Applicable.find((p) => UUIDsEqual(p.ID, id));
        if (!hit) return;
        if (this.OverrideKind === 'none' && !hit.BandUndecided) return;
        this.customAmountOpen = false;
        if (hit.BandUndecided && !this.EngineDefault && this.bandPickKeepsPrice(line)) {
            this.applied(AttachBandToOverriddenLine(line, hit));
            return;
        }
        this.applied(PinLineToNamedPrice(line, hit, this.EngineDefault));
    }

    public TypeAmount(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.CustomAmountOffered) return;
        const target = event.target;
        if (!(target instanceof HTMLInputElement)) return;
        const amount = ParseMoneyInput(target.value);
        if (amount === null || amount < 0) {
            // Not a price: put back the one in force, so the box never shows an amount the line does not carry.
            target.value = this.UnitInput(line);
            return;
        }
        if (!this.BandChoiceOpen) this.customAmountOpen = true;
        // While a band is to be picked the rules have no default, so no amount can mean "back to it".
        const defaultUnit = this.BandChoiceOpen ? null : this.DefaultUnit;
        const change = PinLineToAmount(line, amount, defaultUnit, this.EngineDefault, this.Applicable);
        if (!change) target.value = this.UnitInput(line);
        this.applied(change);
    }

    public SetOverrideReason(line: mjBizAppsOrdersOrderLineEntity, event: Event): void {
        if (!this.CanExplainOverride(line)) return;
        const target = event.target;
        if (!(target instanceof HTMLTextAreaElement)) return;
        SetLinePriceOverrideReason(line, target.value);
    }

    /** A restore closes the amount box; a change the line could not be given yet does nothing. */
    private applied(change: LinePriceChange | null): void {
        if (!change) return;
        if (change === 'restored') this.customAmountOpen = false;
        this.PriceChanged.emit(change);
    }
}
