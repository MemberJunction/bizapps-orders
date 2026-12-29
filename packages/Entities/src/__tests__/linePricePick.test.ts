import { describe, expect, it } from 'vitest';
import type { mjBizAppsOrdersOrderLineEntity } from '../generated/entity_subclasses.js';
import type { ApplicablePrice } from '../pricing/PriceResolver.js';
import {
    AttachBandToOverriddenLine,
    CanRestoreLineDefault,
    IsLinePriceOverridden,
    BandToRestore,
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
    UndecidedBandOnLine,
} from '../pricing/linePricePick.js';

/**
 * The rules behind every order-line price picker (golive #194, #253, #270), without a screen.
 *
 * Real field semantics are modelled (Value / OldValue / Dirty / RestoreOldValue) because what a pick
 * writes, and whether a no-op leaves the field clean, is the point of most of these.
 */

const BASE = 'a1b2c3d4-0000-4000-8000-000000000001';
const MEMBER = 'a1b2c3d4-0000-4000-8000-000000000002';
const engine = { UnitPrice: 1200, ProductPriceID: BASE, PriceName: 'Base list price' };

class Field {
    private current: unknown;
    constructor(public OldValue: unknown) {
        this.current = OldValue;
    }
    get Value(): unknown {
        return this.current;
    }
    set Value(v: unknown) {
        this.current = v;
    }
    get Dirty(): boolean {
        return this.current !== this.OldValue;
    }
    RestoreOldValue(baseline: unknown): void {
        this.OldValue = baseline;
    }
}

interface Stored {
    UnitPrice: number | null;
    ProductPriceID: string | null;
    PriceOverridden: boolean;
    PriceOverrideReason: string | null;
}

const UNPRICED: Stored = { UnitPrice: null, ProductPriceID: null, PriceOverridden: false, PriceOverrideReason: null };
/** $1,100 against a $1,200 default, flagged, with a reason. */
const CONCESSION: Stored = { UnitPrice: 1100, ProductPriceID: null, PriceOverridden: true, PriceOverrideReason: 'Board rate' };

function lineOf(stored: Stored, isSaved: boolean) {
    const fields: Record<string, Field> = {
        UnitPrice: new Field(stored.UnitPrice),
        ProductPriceID: new Field(stored.ProductPriceID),
        PriceOverridden: new Field(stored.PriceOverridden),
        PriceOverrideReason: new Field(stored.PriceOverrideReason),
    };
    const line = {
        IsSaved: isSaved,
        GetFieldByName: (name: string) => fields[name],
        get UnitPrice() {
            return fields.UnitPrice.Value;
        },
        get ProductPriceID() {
            return fields.ProductPriceID.Value;
        },
    };
    return { line: line as unknown as mjBizAppsOrdersOrderLineEntity, fields };
}

function price(ID: string, Name: string, UnitPrice: number): ApplicablePrice {
    return { ID, Name, UnitPrice, ExtendedAmount: UnitPrice, PriceListID: null, InheritedFrom: 'product', InheritedFromCategoryID: null };
}

describe('the picker sentinels', () => {
    // golive #253 item 1: an empty-string value is what a select falls back to.
    it('are real values, distinct from each other', () => {
        expect(PRICE_PICK_DEFAULT).not.toBe('');
        expect(PRICE_PICK_DEFAULT).not.toBe(PRICE_PICK_CUSTOM);
    });
});

describe('IsLinePriceOverridden', () => {
    it('trusts the stored flag', () => {
        expect(IsLinePriceOverridden(lineOf(CONCESSION, true).line, engine)).toBe(true);
    });

    it('is off for a clean line', () => {
        expect(IsLinePriceOverridden(lineOf(UNPRICED, false).line, engine)).toBe(false);
    });

    it('is off for a dirty price that equals the engine default', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        fields.UnitPrice.Value = 1200;
        fields.ProductPriceID.Value = BASE;
        expect(IsLinePriceOverridden(line, engine)).toBe(false);
    });

    it('is on for the same amount from a different rule — the audit trail changed', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        fields.UnitPrice.Value = 1200;
        fields.ProductPriceID.Value = MEMBER;
        expect(IsLinePriceOverridden(line, engine)).toBe(true);
    });

    it('treats a dirty price as an override when no default is known to compare against', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        fields.UnitPrice.Value = 1100;
        expect(IsLinePriceOverridden(line, null)).toBe(true);
    });
});

describe('StatedLineUnitPrice', () => {
    // golive #275: a saved price reopened with nothing dirty must still hold, as the save walk holds it.
    it('holds a saved override that has not been edited since', () => {
        const { line, fields } = lineOf(CONCESSION, true);
        expect(fields.UnitPrice.Dirty).toBe(false);
        expect(StatedLineUnitPrice(line)).toBe(1100);
    });

    it('holds a price being edited', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        fields.UnitPrice.Value = 1100;
        expect(StatedLineUnitPrice(line)).toBe(1100);
    });

    it('holds a saved, unflagged line at its stored price, as the save walk does', () => {
        expect(StatedLineUnitPrice(lineOf({ ...UNPRICED, UnitPrice: 1000 }, true).line)).toBe(1000);
    });

    it('lets the engine resolve a saved line stored at zero and not being edited', () => {
        expect(StatedLineUnitPrice(lineOf({ ...UNPRICED, UnitPrice: 0 }, true).line)).toBeNull();
    });

    it('lets the engine resolve an unsaved line nobody priced, rather than pinning it at zero', () => {
        expect(StatedLineUnitPrice(lineOf(UNPRICED, false).line)).toBeNull();
    });

    it('holds a saved line put back on its default until the save lands', () => {
        const { line } = lineOf(CONCESSION, true);
        RestoreLineDefault(line, engine);
        expect(StatedLineUnitPrice(line)).toBe(1200);
    });
});

describe('NamedPricesBesideDefault', () => {
    const applicable = [price(BASE, 'Base list price', 1200), price(MEMBER, 'Member', 950)];

    // golive #253 item 3: Default IS the base rule; listing it again is the ambiguity.
    it('omits the rule the engine already chose', () => {
        expect(NamedPricesBesideDefault(applicable, engine).map((p) => p.ID)).toEqual([MEMBER]);
    });

    it('matches the chosen rule whatever the id casing', () => {
        const upper = { ...engine, ProductPriceID: BASE.toUpperCase() };
        expect(NamedPricesBesideDefault(applicable, upper).map((p) => p.ID)).toEqual([MEMBER]);
    });

    it('offers every rule when the engine default is not known', () => {
        expect(NamedPricesBesideDefault(applicable, undefined).map((p) => p.ID)).toEqual([BASE, MEMBER]);
    });
});

describe('restoring the default', () => {
    it('is always possible on an unsaved line, and puts it back to unpriced', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        PinLineToAmount(line, 900, 1200, null);
        expect(CanRestoreLineDefault(line, null)).toBe(true);
        expect(RestoreLineDefault(line, null)).toBe(true);
        expect(fields.UnitPrice.Value).toBeNull();
        expect(fields.UnitPrice.Dirty).toBe(false);
        expect(fields.PriceOverridden.Value).toBe(false);
    });

    // golive #253, the review's hole: undoing a saved override keeps the concession and drops its flag.
    it('stamps the engine default on a saved overridden line and clears the flag and reason', () => {
        const { line, fields } = lineOf(CONCESSION, true);
        expect(RestoreLineDefault(line, engine)).toBe(true);
        expect(fields.UnitPrice.Value).toBe(1200);
        expect(fields.ProductPriceID.Value).toBe(BASE);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(fields.PriceOverrideReason.Value).toBeNull();
    });

    it('leaves a saved line alone while its default is unknown', () => {
        const { line, fields } = lineOf(CONCESSION, true);
        expect(CanRestoreLineDefault(line, undefined)).toBe(false);
        expect(RestoreLineDefault(line, undefined)).toBe(false);
        expect(fields.UnitPrice.Value).toBe(1100);
        expect(fields.PriceOverridden.Value).toBe(true);
        expect(fields.PriceOverrideReason.Value).toBe('Board rate');
    });
});

describe('PinLineToNamedPrice', () => {
    it('pins a rule other than the default and flags the line', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        expect(PinLineToNamedPrice(line, price(MEMBER, 'Member', 950), engine)).toBe('pinned');
        expect(fields.UnitPrice.Value).toBe(950);
        expect(fields.ProductPriceID.Value).toBe(MEMBER);
        expect(fields.PriceOverridden.Value).toBe(true);
        expect(LineNeedsOverrideReason(line, engine)).toBe(true);
    });

    // golive #253 item 2: a named rule that IS the default restates the rules.
    it('restores rather than pins when the rule is the default', () => {
        const { line, fields } = lineOf(CONCESSION, true);
        expect(PinLineToNamedPrice(line, price(BASE, 'Base list price', 1200), engine)).toBe('restored');
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(fields.PriceOverrideReason.Value).toBeNull();
    });
});

describe('PinLineToAmount', () => {
    it('pins a typed amount with no rule named', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        expect(PinLineToAmount(line, 6000, 1200, engine)).toBe('pinned');
        expect(fields.UnitPrice.Value).toBe(6000);
        expect(fields.ProductPriceID.Value).toBeNull();
        expect(fields.PriceOverridden.Value).toBe(true);
    });

    it('typing the default back in on a saved line lands on the engine default, flag off', () => {
        const { line, fields } = lineOf(CONCESSION, true);
        expect(PinLineToAmount(line, 1200, 1200, engine)).toBe('restored');
        expect(fields.UnitPrice.Value).toBe(1200);
        expect(fields.ProductPriceID.Value).toBe(BASE);
        expect(fields.PriceOverridden.Value).toBe(false);
    });

    it('changes nothing when the default amount is typed on a saved line whose rule is unknown', () => {
        const { line, fields } = lineOf(CONCESSION, true);
        expect(PinLineToAmount(line, 1200, 1200, undefined)).toBeNull();
        expect(fields.UnitPrice.Value).toBe(1100);
        expect(fields.PriceOverridden.Value).toBe(true);
    });

    it('keeps the reason when a different amount replaces an override', () => {
        const { line, fields } = lineOf(CONCESSION, true);
        PinLineToAmount(line, 1150, 1200, engine);
        expect(fields.UnitPrice.Value).toBe(1150);
        expect(fields.PriceOverrideReason.Value).toBe('Board rate');
    });
});

describe('the override reason', () => {
    it('is stored trimmed, and whitespace is stored as none', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        PinLineToAmount(line, 900, 1200, engine);
        SetLinePriceOverrideReason(line, '  Board-approved rate ');
        expect(LinePriceOverrideReason(line)).toBe('Board-approved rate');
        expect(LineNeedsOverrideReason(line, engine)).toBe(false);
        SetLinePriceOverrideReason(line, '   ');
        expect(fields.PriceOverrideReason.Value).toBeNull();
        expect(LineNeedsOverrideReason(line, engine)).toBe(true);
    });

    it('is not asked of a line on its default price', () => {
        expect(LineNeedsOverrideReason(lineOf(UNPRICED, false).line, engine)).toBe(false);
    });
});

describe('revenue band picked because the revenue is unknown', () => {
    const BAND = 'a1b2c3d4-0000-4000-8000-000000000003';
    const undecided: ApplicablePrice = { ...price(BAND, '$2M–$5M rev', 27000), IsRevenueBand: true, BandUndecided: true };

    it('is the rules’ price, not an override: no flag and no reason needed', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        expect(PinLineToNamedPrice(line, undecided, null)).toBe('pinned');
        expect(fields.ProductPriceID.Value).toBe(BAND);
        expect(fields.UnitPrice.Value).toBe(27000);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(IsLinePriceOverridden(line, null, [undecided])).toBe(false);
        expect(LineNeedsOverrideReason(line, null, [undecided])).toBe(false);
    });

    it('becomes an override again once the band price is changed by hand', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        PinLineToNamedPrice(line, undecided, null);
        fields.UnitPrice.Value = 20000;
        expect(IsLinePriceOverridden(line, null, [undecided])).toBe(true);
    });

    it('is an ordinary override when the engine did choose a band', () => {
        const decided: ApplicablePrice = { ...undecided, BandUndecided: false };
        const { line, fields } = lineOf(UNPRICED, false);
        PinLineToNamedPrice(line, decided, engine);
        expect(fields.PriceOverridden.Value).toBe(true);
    });

    // golive #509: typing a negotiated price on an undecided band keeps the band on ProductPriceID.
    it('keeps ProductPriceID on the band when PinLineToAmount writes a negotiated price (golive #509)', () => {
        const { line, fields } = lineOf(UNPRICED, false);
        PinLineToNamedPrice(line, undecided, null);
        expect(PinLineToAmount(line, 20000, null, null, [undecided])).toBe('pinned');
        expect(fields.ProductPriceID.Value).toBe(BAND);
        expect(fields.UnitPrice.Value).toBe(20000);
        expect(fields.PriceOverridden.Value).toBe(true);
        expect(UndecidedBandOnLine(line, null, [undecided])?.ID).toBe(BAND);
        expect(IsLinePriceOverridden(line, null, [undecided])).toBe(true);
        expect(LineNeedsOverrideReason(line, null, [undecided])).toBe(true);
    });

    it('clears the override and keeps the band when the band’s own price is typed back (golive #509)', () => {
        const stored: Stored = { UnitPrice: 20000, ProductPriceID: BAND, PriceOverridden: true, PriceOverrideReason: 'Negotiated' };
        const { line, fields } = lineOf(stored, true);
        expect(PinLineToAmount(line, 27000, null, null, [undecided])).toBe('restored');
        expect(fields.ProductPriceID.Value).toBe(BAND);
        expect(fields.UnitPrice.Value).toBe(27000);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(fields.PriceOverrideReason.Value).toBeNull();
        expect(IsLinePriceOverridden(line, null, [undecided])).toBe(false);
    });

    it('AttachBandToOverriddenLine attaches a band to a trapped typed-price line without losing the override', () => {
        const trapped: Stored = { UnitPrice: 20000, ProductPriceID: null, PriceOverridden: true, PriceOverrideReason: 'Contract rate' };
        const { line, fields } = lineOf(trapped, true);
        expect(AttachBandToOverriddenLine(line, undecided)).toBe('pinned');
        expect(fields.ProductPriceID.Value).toBe(BAND);
        expect(fields.UnitPrice.Value).toBe(20000);
        expect(fields.PriceOverridden.Value).toBe(true);
        expect(fields.PriceOverrideReason.Value).toBe('Contract rate');
    });

    it('AttachBandToOverriddenLine clears the override when the trapped price happens to match the band', () => {
        const trapped: Stored = { UnitPrice: 27000, ProductPriceID: null, PriceOverridden: true, PriceOverrideReason: 'Contract rate' };
        const { line, fields } = lineOf(trapped, true);
        expect(AttachBandToOverriddenLine(line, undecided)).toBe('restored');
        expect(fields.ProductPriceID.Value).toBe(BAND);
        expect(fields.UnitPrice.Value).toBe(27000);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(fields.PriceOverrideReason.Value).toBeNull();
    });

    describe('which lines need a band before confirm (golive #509)', () => {
        const STATED: Stored = { UnitPrice: 20000, ProductPriceID: null, PriceOverridden: false, PriceOverrideReason: null };
        const TYPED: Stored = { ...STATED, PriceOverridden: true, PriceOverrideReason: 'Contract rate' };
        const on = (stored: Stored, facts: Record<string, unknown> = {}) => Object.assign(lineOf(stored, true).line, facts);
        const needs = (line: ReturnType<typeof on>) => LineNeedsRevenueBand(line, null, [undecided]);

        it('a stated price with no band, flagged as an override or not', () => {
            expect(needs(on(TYPED))).toBe(true);
            expect(needs(on(STATED))).toBe(true);
        });

        it('not once the line names a band, the engine has a price, or no band is on offer', () => {
            expect(needs(on({ ...TYPED, ProductPriceID: BAND }))).toBe(false);
            expect(LineNeedsRevenueBand(on(TYPED), engine, [undecided])).toBe(false);
            expect(LineNeedsRevenueBand(on(TYPED), null, [])).toBe(false);
        });

        it('not a line that states no price', () => {
            expect(needs(lineOf(UNPRICED, false).line)).toBe(false);
        });

        it('not a bundle component or a reversal, which confirm does not price', () => {
            expect(needs(on(STATED, { ParentOrderLineID: 'P1' }))).toBe(false);
            expect(needs(on(STATED, { ReversesOrderLineID: 'R1' }))).toBe(false);
            expect(needs(on(STATED, { Quantity: -1 }))).toBe(false);
        });

        it('a renewal only once its price is overridden or it carries a discount', () => {
            expect(needs(on(STATED, { RenewsSubscriptionID: 'S1', DiscountPct: 0 }))).toBe(false);
            expect(needs(on(STATED, { RenewsSubscriptionID: 'S1', DiscountPct: 0.1 }))).toBe(true);
            expect(needs(on(TYPED, { RenewsSubscriptionID: 'S1' }))).toBe(true);
        });
    });

    describe('picking a band on a line that already has a price (golive #509)', () => {
        const OTHER = 'a1b2c3d4-0000-4000-8000-0000000000ff';
        const other: ApplicablePrice = { ...undecided, ID: OTHER, Name: 'Other band', UnitPrice: 31000 };
        const offered = [undecided, other];
        const keeps = (stored: Stored, isSaved = true) => KeepsPriceOnBandPick(lineOf(stored, isSaved).line, null, offered);
        const TYPED: Stored = { UnitPrice: 20000, ProductPriceID: BAND, PriceOverridden: true, PriceOverrideReason: 'Contract rate' };

        it('keeps a typed price whatever band the line named: none, another, or one no longer offered', () => {
            expect(keeps({ ...TYPED, ProductPriceID: null })).toBe(true);
            expect(keeps(TYPED)).toBe(true);
            expect(keeps({ ...TYPED, ProductPriceID: 'a1b2c3d4-0000-4000-8000-00000000dead' })).toBe(true);
        });

        it('keeps a price stated without the flag, with no band or off the price of the band it names', () => {
            expect(keeps({ ...TYPED, ProductPriceID: null, PriceOverridden: false })).toBe(true);
            expect(keeps({ ...TYPED, PriceOverridden: false })).toBe(true);
        });

        it('does not keep a price that was only ever the rules’: the band’s own, a retired rule’s, or none', () => {
            expect(keeps({ ...TYPED, UnitPrice: 27000, PriceOverridden: false, PriceOverrideReason: null })).toBe(false);
            expect(keeps({ ...TYPED, ProductPriceID: MEMBER, PriceOverridden: false, PriceOverrideReason: null })).toBe(false);
            expect(keeps(UNPRICED, false)).toBe(false);
        });

        it('moving to another band keeps the price and its reason, measured against the new band', () => {
            const { line, fields } = lineOf(TYPED, true);
            expect(AttachBandToOverriddenLine(line, other)).toBe('pinned');
            expect(fields.ProductPriceID.Value).toBe(OTHER);
            expect(fields.UnitPrice.Value).toBe(20000);
            expect(fields.PriceOverridden.Value).toBe(true);
            expect(fields.PriceOverrideReason.Value).toBe('Contract rate');
        });
    });

    describe('back to default on a price typed against a band (golive #509)', () => {
        const TYPED: Stored = { UnitPrice: 20000, ProductPriceID: BAND, PriceOverridden: true, PriceOverrideReason: 'Contract rate' };

        it.each([true, false])('restores the band’s price and keeps the band (saved: %s)', (isSaved) => {
            const { line, fields } = lineOf(TYPED, isSaved);
            expect(CanRestoreLineDefault(line, null, [undecided])).toBe(true);
            expect(RestoreLineDefault(line, null, [undecided])).toBe(true);
            expect(fields.ProductPriceID.Value).toBe(BAND);
            expect(fields.UnitPrice.Value).toBe(27000);
            expect(fields.PriceOverridden.Value).toBe(false);
            expect(fields.PriceOverrideReason.Value).toBeNull();
        });

        it('takes a line saved before its band was repriced to the new price, though nobody overrode it', () => {
            const { line, fields } = lineOf({ ...TYPED, PriceOverridden: false, PriceOverrideReason: null }, true);
            expect(BandToRestore(line, null, [undecided])).toBe(undecided);
            expect(RestoreLineDefault(line, null, [undecided])).toBe(true);
            expect(fields.UnitPrice.Value).toBe(27000);
            expect(fields.PriceOverridden.Value).toBe(false);
        });

        it('goes to the engine’s price once the buyer’s revenue is known', () => {
            const { line, fields } = lineOf(TYPED, true);
            expect(RestoreLineDefault(line, engine, [undecided])).toBe(true);
            expect(fields.ProductPriceID.Value).toBe(BASE);
            expect(fields.UnitPrice.Value).toBe(1200);
        });

        it('leaves a saved line alone when its band is no longer offered, or it is already at the band’s price', () => {
            const retired = lineOf(TYPED, true);
            expect(CanRestoreLineDefault(retired.line, null, [])).toBe(false);
            expect(RestoreLineDefault(retired.line, null, [])).toBe(false);
            expect(retired.fields.UnitPrice.Value).toBe(20000);
            expect(retired.fields.PriceOverridden.Value).toBe(true);

            const atBand = lineOf({ UnitPrice: 27000, ProductPriceID: BAND, PriceOverridden: false, PriceOverrideReason: null }, true);
            expect(CanRestoreLineDefault(atBand.line, null, [undecided])).toBe(false);
        });

        it('still clears an unsaved plain band pick back to unpriced', () => {
            const { line, fields } = lineOf(UNPRICED, false);
            PinLineToNamedPrice(line, undecided, null);
            expect(RestoreLineDefault(line, null, [undecided])).toBe(true);
            expect(fields.ProductPriceID.Value).toBeNull();
            expect(fields.UnitPrice.Value).toBeNull();
        });
    });
});
