/**
 * @fileoverview What choosing a price on an order line WRITES, and what it means — with no screen.
 *
 * The decisions behind the order line's price picker (golive #194, #253) used to live inside the
 * order lines editor. The deal line editor in bizapps-sales needs the same picker (golive #270), and
 * a second copy of these rules would be a second answer to "is this line overridden?" that could
 * drift from the first. They sit here, on the entity layer, because every one of them is decidable
 * from the line and the engine's default alone — a script could make the same pick with the same
 * objects.
 *
 * Nothing here prices anything. The engine default is whatever `Orders.PriceOrder` last reported,
 * and the named prices are whatever `ListApplicablePrices` returned; this file only compares them
 * against the line and stamps the line's own fields.
 */
import { anyFieldIsDirty } from '../field-dirty.js';
import type { mjBizAppsOrdersOrderLineEntity } from '../generated/entity_subclasses.js';
import type { ApplicablePrice } from './PriceResolver.js';
import { isEnginePrice, moneyEqual } from './priceOverride.js';

/**
 * The picker's option values that are not ProductPrice ids.
 *
 * `Default` used to be the empty string, and that is what golive #253 item 1 was: a `<select>`
 * whose bound value names an option that is not in the DOM yet falls back to its first option, and
 * an option whose value is `""` is indistinguishable from "nothing selected". The DOM then showed
 * Default while the component believed the line was on a custom amount, so choosing Default fired
 * no change event and nothing ran. A real sentinel cannot be mistaken for absence.
 */
export const PRICE_PICK_DEFAULT = '__default__';
export const PRICE_PICK_CUSTOM = '__custom__';

/** The rules' answer for a line regardless of any pinned price, as `Orders.PriceOrder` reports it. */
export interface LineEngineDefault {
    UnitPrice: number;
    ProductPriceID: string | null;
    PriceName: string | null;
}

/** What a pick did: put the line back on the rules, or pin it off them. */
export type LinePriceChange = 'restored' | 'pinned';

const uuidKey = (id: string | null | undefined): string => (id ?? '').trim().toLowerCase();

/**
 * Whether the line's price is a deviation from the rules.
 *
 * The flag settles it when set. Otherwise a dirty price counts only when it differs from the
 * engine default — a saved line put back on its default carries a changed value that is not an
 * override, and saying "overridden" of it is the false statement golive #253 item 2 reported.
 */
export function IsLinePriceOverridden(
    line: mjBizAppsOrdersOrderLineEntity,
    engine: LineEngineDefault | null | undefined,
    applicable?: readonly ApplicablePrice[],
): boolean {
    if (isFlaggedOverridden(line)) return true;
    if (!anyFieldIsDirty(line, ['UnitPrice', 'ProductPriceID'])) return false;
    if (engine) return !isEnginePrice(line, engine);
    return !IsLineOnUndecidedBand(line, engine, applicable ?? []);
}

function isFlaggedOverridden(line: mjBizAppsOrdersOrderLineEntity): boolean {
    const flag = line.GetFieldByName('PriceOverridden');
    return !!flag && (flag.Value === true || flag.Value === 1 || flag.Value === '1');
}

/**
 * The undecided revenue band `line.ProductPriceID` names, or null when the engine chose a price or
 * the line does not name an undecided band. Unlike {@link IsLineOnUndecidedBand}, this still returns
 * the band when `UnitPrice` has been overridden to a different amount (golive #509).
 */
export function UndecidedBandOnLine(
    line: Pick<mjBizAppsOrdersOrderLineEntity, 'ProductPriceID'>,
    engine: LineEngineDefault | null | undefined,
    applicable: readonly ApplicablePrice[],
): ApplicablePrice | null {
    if (engine) return null;
    const id = uuidKey(line.ProductPriceID);
    if (!id) return null;
    return applicable.find((p) => p.BandUndecided === true && uuidKey(p.ID) === id) ?? null;
}

/**
 * The line is on a revenue band the rules could not choose because the buyer's revenue is unknown.
 * Choosing that band is the rep's job, not a deviation from the rules: it needs no override grant
 * and no reason. Once the revenue is known the engine picks the band, and choosing another one is
 * an ordinary override.
 */
export function IsLineOnUndecidedBand(
    line: Pick<mjBizAppsOrdersOrderLineEntity, 'UnitPrice' | 'ProductPriceID'>,
    engine: LineEngineDefault | null | undefined,
    applicable: readonly ApplicablePrice[],
): boolean {
    const band = UndecidedBandOnLine(line, engine, applicable);
    return !!band && moneyEqual(Number(line.UnitPrice ?? 0), band.UnitPrice);
}

const statedPriceLines = new WeakSet<object>();

/**
 * Mark a line's current `UnitPrice` as deliberately stated even when it is `0` (such as a
 * complimentary renewal priced by `Orders.SpawnRenewals`), so pricing keeps it across both the
 * draft save and the confirm save.
 */
export function MarkLinePriceStated(line: mjBizAppsOrdersOrderLineEntity): void {
    statedPriceLines.add(line);
    const field = line.GetFieldByName?.('UnitPrice');
    if (field && !field.Dirty && typeof field.RestoreOldValue === 'function') {
        field.RestoreOldValue(null);
    }
}

export function IsMarkedPriceStated(line: mjBizAppsOrdersOrderLineEntity): boolean {
    return statedPriceLines.has(line);
}

/**
 * True when a saved line's product was replaced in this edit without a hand-typed price change,
 * so the old product's stored unit price must not be carried onto the new product.
 */
export function IsProductReplacedWithoutPriceEdit(line: mjBizAppsOrdersOrderLineEntity): boolean {
    return line.IsSaved === true && anyFieldIsDirty(line, ['ProductID']) && !anyFieldIsDirty(line, ['UnitPrice']);
}

interface OptionChoiceRow {
    ProductOptionID: string | null;
    IsSaved: boolean;
    Dirty: boolean;
}

/**
 * True when a saved line's option picks (Tier, Size) were changed in this edit without a hand-typed
 * price change. The stored price was decided by the old picks, so the line is priced again from the
 * rules, as for a replaced product. This is what re-prices a draft renewal whose tier the rep moved:
 * its stored renewal price was the prior term's, for the prior tier.
 */
export function IsOptionPickChangedWithoutPriceEdit(line: mjBizAppsOrdersOrderLineEntity): boolean {
    if (line.IsSaved !== true || anyFieldIsDirty(line, ['UnitPrice'])) return false;
    const choices = (line as unknown as { Choices?: { IsLoaded: boolean; Items: readonly OptionChoiceRow[]; Removed: readonly OptionChoiceRow[] } }).Choices;
    if (!choices?.IsLoaded) return false;
    const isOption = (c: OptionChoiceRow) => !!c.ProductOptionID;
    return (
        choices.Items.some((c) => isOption(c) && (!c.IsSaved || c.Dirty)) ||
        choices.Removed.some((c) => isOption(c) && c.IsSaved)
    );
}

/** The line must be priced again from the rules: its product or its option picks changed, its price did not. */
export function IsRepricedByEdit(line: mjBizAppsOrdersOrderLineEntity): boolean {
    return IsProductReplacedWithoutPriceEdit(line) || IsOptionPickChangedWithoutPriceEdit(line);
}

/**
 * The unit price a pricing pass must HOLD for this line, or null when the engine is to resolve one.
 *
 * The same test the save walk applies (`OrderPricingService.applyResolvedPrice`): a price being
 * edited, or any positive stored price, is held. A saved line carrying a price therefore shows what
 * it books, whether the price was typed as an override, written through the API, carried in by a
 * conversion, apportioned from a bundle, or resolved from a rule that has since changed. Re-resolving
 * such a line on screen is what golive #275 was: the screen showed today's rules price as the line
 * total while the stored line and its journal entry carried the stored one.
 *
 * The rules' answer for a held line is still reported as the engine default, which is what the
 * picker's Default row offers.
 *
 * Null is not zero. Zero would pin the line as deliberately free.
 */
export function StatedLineUnitPrice(line: mjBizAppsOrdersOrderLineEntity): number | null {
    if (IsRepricedByEdit(line)) return null;
    const unit = Number(line.UnitPrice ?? 0);
    if (!anyFieldIsDirty(line, ['UnitPrice']) && !(unit > 0) && !IsMarkedPriceStated(line)) return null;
    return unit;
}

/**
 * The named rules a picker offers BESIDES the default (golive #253 item 3).
 *
 * The rule the engine already chose is not listed: the Default row is that rule, named and priced,
 * and a second option that means the same thing is what made the picker ambiguous. A product with
 * one applicable rule therefore offers Default alone.
 */
export function NamedPricesBesideDefault(
    applicable: readonly ApplicablePrice[],
    engine: LineEngineDefault | null | undefined,
): ApplicablePrice[] {
    const chosen = uuidKey(engine?.ProductPriceID);
    if (!chosen) return [...applicable];
    return applicable.filter((p) => uuidKey(p.ID) !== chosen);
}

/**
 * Whether "back to the rules" is an answer this line can be given right now.
 *
 * An unsaved line always can: its baseline is "unpriced" and the engine fills it at save. A saved
 * line's baseline is whatever was stored — possibly the override itself — so it can only be put
 * back on the default once the pricing pass has said what that default IS. A line off the price of the
 * revenue band it names has that price to go back to (golive #509), which is known whenever
 * `applicable` still offers the band.
 */
export function CanRestoreLineDefault(
    line: mjBizAppsOrdersOrderLineEntity,
    engine: LineEngineDefault | null | undefined,
    applicable?: readonly ApplicablePrice[],
): boolean {
    return !line.IsSaved || engine != null || BandToRestore(line, engine, applicable ?? []) != null;
}

/**
 * The undecided revenue band whose price "back to default" means for this line, since the rules could
 * not choose one (golive #509); null when the line names no such band or is already at its price. The
 * line is off that price because someone typed another, or because the band was repriced after the line
 * was saved.
 */
export function BandToRestore(
    line: mjBizAppsOrdersOrderLineEntity,
    engine: LineEngineDefault | null | undefined,
    applicable: readonly ApplicablePrice[],
): ApplicablePrice | null {
    const band = UndecidedBandOnLine(line, engine, applicable);
    if (!band || isFlaggedOverridden(line)) return band;
    const stated = StatedLineUnitPrice(line);
    return stated != null && !moneyEqual(stated, band.UnitPrice) ? band : null;
}

/**
 * Back to whatever the rules say. The override, its reason and any stated price all go; the flag
 * is cleared because the price is no longer a deviation, not merely hidden.
 *
 * A line off the price of the revenue band it names goes back to that price and keeps the band
 * (golive #509): the band was the rep's own choice, and the rules have no other answer for the line.
 *
 * Returns false, and leaves the line exactly as it is, for a saved line whose default is not known:
 * clearing the flag on a price that did not change would keep the concession and erase its audit
 * trail.
 */
export function RestoreLineDefault(
    line: mjBizAppsOrdersOrderLineEntity,
    engine: LineEngineDefault | null | undefined,
    applicable?: readonly ApplicablePrice[],
): boolean {
    const band = BandToRestore(line, engine, applicable ?? []);
    if (band) {
        PinLineToNamedPrice(line, band, engine);
        return true;
    }
    if (line.IsSaved) {
        if (!engine) return false;
        // A saved line's baseline is whatever was stored, which may itself be the override; the
        // rules' answer is what Default promises, so that is what is written.
        stamp(line, 'UnitPrice', engine.UnitPrice);
        stamp(line, 'ProductPriceID', engine.ProductPriceID);
        stamp(line, 'PriceOverridden', false);
        stamp(line, 'PriceOverrideReason', null);
        return true;
    }
    // An unsaved line's baseline is "unpriced", which the engine fills at save — the purest form of
    // "whatever the rules say".
    const unit = line.GetFieldByName('UnitPrice');
    const named = line.GetFieldByName('ProductPriceID');
    if (unit) unit.Value = unit.OldValue;
    if (named) named.Value = named.OldValue;
    stamp(line, 'PriceOverridden', false);
    stamp(line, 'PriceOverrideReason', null);
    return true;
}

/**
 * Put the line on a named rule. A rule that IS the engine default restates the rules rather than
 * overriding them (golive #253 item 2), so it restores instead of pinning.
 *
 * Null when the line was left alone — a restore the line could not be given yet.
 */
export function PinLineToNamedPrice(
    line: mjBizAppsOrdersOrderLineEntity,
    price: ApplicablePrice,
    engine: LineEngineDefault | null | undefined,
): LinePriceChange | null {
    if (engine && isEnginePrice({ UnitPrice: price.UnitPrice, ProductPriceID: price.ID }, engine)) {
        return RestoreLineDefault(line, engine) ? 'restored' : null;
    }
    stamp(line, 'ProductPriceID', price.ID);
    stamp(line, 'UnitPrice', price.UnitPrice);
    // A band chosen because the rules could not choose one is the rules' price, not an override.
    const bandPick = !engine && price.BandUndecided === true;
    stamp(line, 'PriceOverridden', !bandPick);
    if (bandPick) stamp(line, 'PriceOverrideReason', null);
    return 'pinned';
}

/**
 * Picking a revenue band for this line must keep the price it carries (golive #509). The band says what
 * list price the line is measured against; it does not change what the customer agreed to pay. So the
 * price stays when it was typed as an override, whether the line names no band, another band, or one
 * retired since, and when it was stated without the flag, as the renewal pass, an import or an API
 * caller writes it.
 *
 * A line at its band's own price has no price of its own, so it moves to the new band's price. So does
 * one that took an unflagged price from a rule no longer offered: that price was the rule's.
 */
export function KeepsPriceOnBandPick(
    line: mjBizAppsOrdersOrderLineEntity,
    engine: LineEngineDefault | null | undefined,
    applicable: readonly ApplicablePrice[],
): boolean {
    if (IsLineOnUndecidedBand(line, engine, applicable)) return false;
    if (isFlaggedOverridden(line)) return true;
    if (StatedLineUnitPrice(line) == null) return false;
    return !line.ProductPriceID || UndecidedBandOnLine(line, engine, applicable) != null;
}

/**
 * Confirm will refuse this line until a revenue band is picked: the buyer's revenue is unknown, and
 * the line states a price with no band to measure it against (golive #509).
 *
 * False for the lines the confirm gate does not price: a bundle component, whose price is its share of
 * the bundle; a reversal, whose price is the origin line's; and a renewal still at the price the
 * renewal pass gave it. A renewal is asked for a band once its price is overridden, or when it carries
 * a discount, since the gate then needs a list price for it. Asking sooner would send a rep to change a
 * price that was already settled.
 */
export function LineNeedsRevenueBand(
    line: mjBizAppsOrdersOrderLineEntity,
    engine: LineEngineDefault | null | undefined,
    applicable: readonly ApplicablePrice[],
): boolean {
    if (engine || !applicable.some((p) => p.BandUndecided === true)) return false;
    if (UndecidedBandOnLine(line, engine, applicable)) return false;
    if (line.ParentOrderLineID || line.ReversesOrderLineID || Number(line.Quantity ?? 0) < 0) return false;
    const overridden = IsLinePriceOverridden(line, engine, applicable);
    if (line.RenewsSubscriptionID && !overridden && !(Number(line.DiscountPct ?? 0) > 0)) return false;
    return overridden || StatedLineUnitPrice(line) != null;
}

/**
 * Put a line that carries its own price (see {@link KeepsPriceOnBandPick}) on an undecided revenue band,
 * replacing any band it was on and keeping the price and any reason given for it. The line is then an
 * override of that band, unless its price is the band's own, which makes it a plain band pick.
 */
export function AttachBandToOverriddenLine(
    line: mjBizAppsOrdersOrderLineEntity,
    band: ApplicablePrice,
): LinePriceChange {
    stamp(line, 'ProductPriceID', band.ID);
    if (moneyEqual(Number(line.UnitPrice ?? 0), band.UnitPrice)) {
        stamp(line, 'UnitPrice', band.UnitPrice);
        stamp(line, 'PriceOverridden', false);
        stamp(line, 'PriceOverrideReason', null);
        return 'restored';
    }
    stamp(line, 'PriceOverridden', true);
    return 'pinned';
}

/**
 * Put the line on a typed unit price. Typing the default back in is a return to the rules, not an
 * override of them (golive #253 item 2) — through {@link RestoreLineDefault}, because on a saved
 * line the baseline is the stored override, and undoing the edit would keep the old price while
 * dropping its flag and reason.
 *
 * When the line already carries an undecided revenue band (`applicable` supplied, golive #509),
 * the band stays on `ProductPriceID` so it continues to supply the list price at confirm time;
 * typing that band's own price back clears the override flag and reason while keeping the band.
 *
 * `defaultUnit` is passed separately from `engine` because a caller may know the default amount
 * from an earlier pass while the current one has not reported the full default yet.
 */
export function PinLineToAmount(
    line: mjBizAppsOrdersOrderLineEntity,
    amount: number,
    defaultUnit: number | null,
    engine: LineEngineDefault | null | undefined,
    applicable?: readonly ApplicablePrice[],
): LinePriceChange | null {
    const band = UndecidedBandOnLine(line, engine, applicable ?? []);
    if (band) {
        stamp(line, 'ProductPriceID', band.ID);
        if (moneyEqual(amount, band.UnitPrice)) {
            stamp(line, 'UnitPrice', band.UnitPrice);
            stamp(line, 'PriceOverridden', false);
            stamp(line, 'PriceOverrideReason', null);
            return 'restored';
        }
        stamp(line, 'UnitPrice', amount);
        stamp(line, 'PriceOverridden', true);
        return 'pinned';
    }
    if (defaultUnit != null && moneyEqual(amount, defaultUnit)) {
        return RestoreLineDefault(line, engine) ? 'restored' : null;
    }
    stamp(line, 'ProductPriceID', null);
    stamp(line, 'UnitPrice', amount);
    stamp(line, 'PriceOverridden', true);
    return 'pinned';
}

export function LinePriceOverrideReason(line: mjBizAppsOrdersOrderLineEntity): string {
    const field = line.GetFieldByName('PriceOverrideReason');
    return field?.Value == null ? '' : String(field.Value);
}

/**
 * True while the line is overridden and nobody has said why (golive #253 item 4). The server
 * refuses the save on the same rule, so a screen that lets the user close the picker anyway only
 * postpones the refusal.
 */
export function LineNeedsOverrideReason(
    line: mjBizAppsOrdersOrderLineEntity,
    engine: LineEngineDefault | null | undefined,
    applicable?: readonly ApplicablePrice[],
): boolean {
    return IsLinePriceOverridden(line, engine, applicable) && LinePriceOverrideReason(line).trim() === '';
}

/** Record why the price left the rules. Whitespace is not a reason, so it is stored as none. */
export function SetLinePriceOverrideReason(line: mjBizAppsOrdersOrderLineEntity, reason: string): void {
    const trimmed = reason.trim();
    stamp(line, 'PriceOverridden', true);
    stamp(line, 'PriceOverrideReason', trimmed === '' ? null : trimmed);
}

/**
 * Write a field without making a no-op look like an edit: a value set back to what was loaded
 * leaves the field clean, so the save sends nothing for it.
 */
function stamp(line: mjBizAppsOrdersOrderLineEntity, fieldName: string, value: unknown): void {
    const field = line.GetFieldByName(fieldName);
    if (!field) return;
    const baseline = field.OldValue;
    field.Value = value;
    if (!field.Dirty) field.RestoreOldValue(baseline);
}
