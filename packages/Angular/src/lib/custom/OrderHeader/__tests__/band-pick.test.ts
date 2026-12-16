// See default-price-label.test.ts: the compiler import covers JIT fallback; nothing bootstraps Angular.
import '@angular/compiler';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import {
    PRICE_PICK_DEFAULT,
    type ApplicablePrice,
    type LinePriceChange,
    type mjBizAppsOrdersOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { MJOOrderLinesEditorComponent } from '../order-lines-editor.component';
import { MJOLinePricePickerComponent } from '../../../panels/line-price-picker.component';

/**
 * A revenue-band product whose buyer has no revenue on record: the rules cannot choose the band, so
 * the picker offers the bands to anyone editing the order, override grant or not — and lets a user
 * with OverrideAny combine a picked band with a negotiated custom price (golive #509).
 */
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

function lineOf(stored: Stored, isSaved = false) {
    const fields: Record<string, Field> = {
        UnitPrice: new Field(stored.UnitPrice),
        ProductPriceID: new Field(stored.ProductPriceID),
        PriceOverridden: new Field(stored.PriceOverridden),
        PriceOverrideReason: new Field(stored.PriceOverrideReason),
    };
    const line = {
        ID: 'L1',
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

function picker(over: Partial<MJOLinePricePickerComponent> = {}) {
    const p = Object.create(MJOLinePricePickerComponent.prototype) as MJOLinePricePickerComponent;
    const changes: LinePriceChange[] = [];
    Object.assign(
        p as object,
        {
            DefaultUnit: null,
            PriceSource: null,
            PricedUnit: null,
            EngineDefault: null,
            OverrideKind: 'none',
            AllowCustomAmount: true,
            Applicable: [],
            customAmountOpen: false,
            PriceChanged: { emit: (c: LinePriceChange) => changes.push(c) },
        },
        over,
    );
    return Object.assign(p, { _changes: changes });
}

function price(ID: string, Name: string, UnitPrice: number, band: Partial<ApplicablePrice> = {}): ApplicablePrice {
    return { ID, Name, UnitPrice, ExtendedAmount: UnitPrice, PriceListID: null, InheritedFrom: 'product', InheritedFromCategoryID: null, ...band };
}

const B1 = 'b1000000-0000-4000-8000-000000000001';
const B2 = 'b2000000-0000-4000-8000-000000000002';
const bands = [
    price(B1, 'Under $1M rev', 11000, { IsRevenueBand: true, BandUndecided: true }),
    price(B2, '$1M–$2M rev', 14000, { IsRevenueBand: true, BandUndecided: true }),
];
const member = price('m0000000-0000-4000-8000-000000000001', 'Member', 9000);

class Input {
    constructor(public value: string) {}
}
class Select {
    constructor(public value: string) {}
}

const globals = globalThis as unknown as Record<string, unknown>;
let savedInput: unknown;
let savedSelect: unknown;
beforeEach(() => {
    savedInput = globals.HTMLInputElement;
    savedSelect = globals.HTMLSelectElement;
    globals.HTMLInputElement = Input;
    globals.HTMLSelectElement = Select;
});
afterEach(() => {
    globals.HTMLInputElement = savedInput;
    globals.HTMLSelectElement = savedSelect;
});

describe('MJOLinePricePickerComponent — revenue band to pick', () => {
    it('opens for a user with no override grant, offering only the bands', () => {
        const p = picker({ Applicable: [...bands, member] });
        expect(p.BandChoiceOpen).toBe(true);
        expect(p.NamedPricesFor().map((x) => x.ID)).toEqual([B1, B2]);
        expect(p.DefaultLabel()).toBe('Pick a revenue band');
    });

    it('still offers every named price to a user who may override', () => {
        const p = picker({ Applicable: [...bands, member], OverrideKind: 'list' });
        expect(p.NamedPricesFor().map((x) => x.ID)).toEqual([B1, B2, member.ID]);
    });

    it('stays closed once the engine has chosen the band', () => {
        const p = picker({
            Applicable: [price(B2, '$1M–$2M rev', 14000, { IsRevenueBand: true, BandUndecided: false })],
            EngineDefault: { UnitPrice: 14000, ProductPriceID: B2, PriceName: '$1M–$2M rev' },
        });
        expect(p.BandChoiceOpen).toBe(false);
    });
});

describe('MJOLinePricePickerComponent — combining a picked band and a negotiated price (golive #509)', () => {
    const UNPRICED: Stored = { UnitPrice: null, ProductPriceID: null, PriceOverridden: false, PriceOverrideReason: null };

    it('hides the standalone Custom amount dropdown row while a band must be chosen', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'any' });
        const { line } = lineOf(UNPRICED);
        expect(p.ShowCustomRow(line)).toBe(false);
        expect(p.ShowCustomAmount(line)).toBe(false);
    });

    it('keeps the picked band selected and opens the unit price input beside it for OverrideAny users', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'any' });
        const { line, fields } = lineOf(UNPRICED);
        p.PickNamedPrice(line, { target: new Select(B2) } as unknown as Event);

        expect(fields.ProductPriceID.Value).toBe(B2);
        expect(fields.UnitPrice.Value).toBe(14000);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(p.SelectedPriceID(line)).toBe(B2);
        expect(p.ShowCustomAmount(line)).toBe(true);
        expect(p.DisplayUnit(line)).toBe(14000);

        // Typing a negotiated price keeps the band on ProductPriceID and marks the line overridden.
        p.TypeAmount(line, { target: new Input('12000') } as unknown as Event);
        expect(fields.ProductPriceID.Value).toBe(B2);
        expect(fields.UnitPrice.Value).toBe(12000);
        expect(fields.PriceOverridden.Value).toBe(true);
        expect(p.SelectedPriceID(line)).toBe(B2);
        expect(p.CanExplainOverride(line)).toBe(true);
        expect(p.NeedsOverrideReason(line)).toBe(true);
        expect(p._changes).toEqual(['pinned', 'pinned']);
    });

    it('typing the band’s own price back restores the non-overridden band pick', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'any' });
        const { line, fields } = lineOf(
            { UnitPrice: 12000, ProductPriceID: B2, PriceOverridden: true, PriceOverrideReason: 'Negotiated' },
            true,
        );
        p.TypeAmount(line, { target: new Input('14000') } as unknown as Event);
        expect(fields.ProductPriceID.Value).toBe(B2);
        expect(fields.UnitPrice.Value).toBe(14000);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(fields.PriceOverrideReason.Value).toBeNull();
        expect(p.SelectedPriceID(line)).toBe(B2);
        expect(p._changes).toEqual(['restored']);
    });

    it('does not open the amount input for users without OverrideAny or screens disallowing custom amounts', () => {
        const picked = lineOf({ UnitPrice: 14000, ProductPriceID: B2, PriceOverridden: false, PriceOverrideReason: null }, true).line;
        expect(picker({ Applicable: bands, OverrideKind: 'none' }).ShowCustomAmount(picked)).toBe(false);
        expect(picker({ Applicable: bands, OverrideKind: 'list' }).ShowCustomAmount(picked)).toBe(false);
        expect(picker({ Applicable: bands, OverrideKind: 'any', AllowCustomAmount: false }).ShowCustomAmount(picked)).toBe(false);
    });

    it('prompts for a band on a saved typed-price line with no band and preserves the override when a band is picked', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'any' });
        const { line, fields } = lineOf(
            { UnitPrice: 12000, ProductPriceID: null, PriceOverridden: true, PriceOverrideReason: 'Contract rate' },
            true,
        );
        expect(p.NeedsBandForOverride(line)).toBe(true);
        expect(p.SelectedPriceID(line)).toBe(PRICE_PICK_DEFAULT);
        expect(p.ShowCustomAmount(line)).toBe(true);

        p.PickNamedPrice(line, { target: new Select(B2) } as unknown as Event);
        expect(fields.ProductPriceID.Value).toBe(B2);
        expect(fields.UnitPrice.Value).toBe(12000);
        expect(fields.PriceOverridden.Value).toBe(true);
        expect(fields.PriceOverrideReason.Value).toBe('Contract rate');
        expect(p.NeedsBandForOverride(line)).toBe(false);
        expect(p.SelectedPriceID(line)).toBe(B2);
    });

    it('keeps a price stated without the override flag when a band is picked, and asks for the reason', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'any' });
        // As an import, an API caller or the renewal pass writes it.
        const { line, fields } = lineOf({ UnitPrice: 12000, ProductPriceID: null, PriceOverridden: false, PriceOverrideReason: null }, true);
        expect(p.NeedsBandForOverride(line)).toBe(true);
        p.PickNamedPrice(line, { target: new Select(B2) } as unknown as Event);
        expect(fields.ProductPriceID.Value).toBe(B2);
        expect(fields.UnitPrice.Value).toBe(12000);
        expect(fields.PriceOverridden.Value).toBe(true);
        expect(p.NeedsOverrideReason(line)).toBe(true);
    });

    it.each([
        ['another band', B2],
        ['a band retired since', 'dead0000-0000-4000-8000-000000000000'],
    ])('keeps the negotiated price and reason when the line moves from %s to a new one', (_from, from) => {
        const p = picker({ Applicable: bands, OverrideKind: 'any' });
        const { line, fields } = lineOf({ UnitPrice: 12000, ProductPriceID: from, PriceOverridden: true, PriceOverrideReason: 'Contract rate' }, true);
        p.PickNamedPrice(line, { target: new Select(B1) } as unknown as Event);
        expect(fields.ProductPriceID.Value).toBe(B1);
        expect(fields.UnitPrice.Value).toBe(12000);
        expect(fields.PriceOverridden.Value).toBe(true);
        expect(fields.PriceOverrideReason.Value).toBe('Contract rate');
        expect(p.SelectedPriceID(line)).toBe(B1);
    });

    it('moves a line at its band’s own price to the new band’s price', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'any' });
        const { line, fields } = lineOf({ UnitPrice: 14000, ProductPriceID: B2, PriceOverridden: false, PriceOverrideReason: null }, true);
        p.PickNamedPrice(line, { target: new Select(B1) } as unknown as Event);
        expect(fields.UnitPrice.Value).toBe(11000);
        expect(fields.PriceOverridden.Value).toBe(false);
    });

    it('a user without OverrideAny who switches bands gets the new band’s price, the only one they can save', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'list' });
        const { line, fields } = lineOf({ UnitPrice: 12000, ProductPriceID: B2, PriceOverridden: true, PriceOverrideReason: 'Contract rate' }, true);
        p.PickNamedPrice(line, { target: new Select(B1) } as unknown as Event);
        expect(fields.UnitPrice.Value).toBe(11000);
        expect(fields.PriceOverridden.Value).toBe(false);
    });

    it('replaces a trapped line with the band price when a user without OverrideAny picks a band', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'none' });
        const { line, fields } = lineOf(
            { UnitPrice: 12000, ProductPriceID: null, PriceOverridden: true, PriceOverrideReason: 'Contract rate' },
            true,
        );
        p.PickNamedPrice(line, { target: new Select(B2) } as unknown as Event);
        expect(fields.ProductPriceID.Value).toBe(B2);
        expect(fields.UnitPrice.Value).toBe(14000);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(fields.PriceOverrideReason.Value).toBeNull();
    });

    it('falls back to Pick a revenue band and keeps the amount box open for a retired-band override or unflagged stated price', () => {
        const p = picker({ Applicable: bands, OverrideKind: 'any' });
        const retiredOverride = lineOf(
            { UnitPrice: 12000, ProductPriceID: 'retired-band-id', PriceOverridden: true, PriceOverrideReason: 'Contract rate' },
            true,
        ).line;
        expect(p.SelectedPriceID(retiredOverride)).toBe(PRICE_PICK_DEFAULT);
        expect(p.NeedsBandForOverride(retiredOverride)).toBe(true);
        expect(p.ShowCustomAmount(retiredOverride)).toBe(true);
        expect(p.DisplayUnit(retiredOverride)).toBe(12000);

        const unflaggedStated = lineOf(
            { UnitPrice: 12000, ProductPriceID: null, PriceOverridden: false, PriceOverrideReason: null },
            true,
        ).line;
        expect(p.SelectedPriceID(unflaggedStated)).toBe(PRICE_PICK_DEFAULT);
        expect(p.NeedsBandForOverride(unflaggedStated)).toBe(true);
        expect(p.ShowCustomAmount(unflaggedStated)).toBe(true);
        expect(p.DisplayUnit(unflaggedStated)).toBe(12000);
    });

    it('matches the inline band prompt to whether picking a band will keep or replace the price', () => {
        const typed = lineOf({ UnitPrice: 12000, ProductPriceID: null, PriceOverridden: true, PriceOverrideReason: 'Contract rate' }, true).line;
        const says = (line: mjBizAppsOrdersOrderLineEntity, over: Partial<MJOLinePricePickerComponent>) =>
            picker({ Applicable: bands, ...over }).BandPromptText(line);
        expect(says(typed, { OverrideKind: 'any' })).toMatch(/so this custom price can be confirmed/);
        expect(says(typed, { OverrideKind: 'list' })).toMatch(/replaces this price.*ask someone who can override/);
        expect(says(typed, { OverrideKind: 'any', AllowCustomAmount: false })).toMatch(/replaces this price.*open the order/);

        // Nobody typed this one: it was a retired band's price, so nobody's pick keeps it.
        const rulePrice = lineOf({ UnitPrice: 13000, ProductPriceID: 'retired', PriceOverridden: false, PriceOverrideReason: null }, true).line;
        for (const OverrideKind of ['none', 'list', 'any'] as const) {
            expect(says(rulePrice, { OverrideKind })).toMatch(/came from another price rule, so the band’s price replaces it/);
        }
    });
});

describe('MJOOrderLinesEditorComponent — band prompt and reset on overridden band line (golive #509)', () => {
    function editor(applicable: ApplicablePrice[], OverrideKind: 'none' | 'list' | 'any' = 'any') {
        const c = Object.create(MJOOrderLinesEditorComponent.prototype) as MJOOrderLinesEditorComponent;
        const pricingCalls = { count: 0 };
        Object.assign(c as object, {
            EditMode: true,
            OverrideKind,
            overrideEditorLineIds: new Set(['L1']),
            applicableByLine: new Map([['L1', applicable]]),
            cdr: { detectChanges: () => undefined },
            PricedLine: () => ({ UnitPrice: 12000, PriceSource: 'stated', Default: null }),
            schedulePricing: () => {
                pricingCalls.count += 1;
            },
        });
        return { c, pricingCalls };
    }

    it('prompts on the line card when a stated price has no band, and clears once a band is carried', () => {
        const { c } = editor(bands);
        const trapped = lineOf(
            { UnitPrice: 12000, ProductPriceID: null, PriceOverridden: true, PriceOverrideReason: 'Contract rate' },
            true,
        ).line;
        expect(c.BandPrompt(trapped)).toMatch(/Needs a revenue band/);

        const withBand = lineOf(
            { UnitPrice: 12000, ProductPriceID: B2, PriceOverridden: true, PriceOverrideReason: 'Contract rate' },
            true,
        ).line;
        expect(c.BandPrompt(withBand)).toBeNull();
    });

    it('does not prompt on lines confirm does not price: an unedited renewal or a bundle component', () => {
        const { c } = editor(bands);
        const stated: Stored = { UnitPrice: 12000, ProductPriceID: null, PriceOverridden: false, PriceOverrideReason: null };
        expect(c.BandPrompt(Object.assign(lineOf(stated, true).line, { RenewsSubscriptionID: 'S1' }))).toBeNull();
        expect(c.BandPrompt(Object.assign(lineOf(stated, true).line, { ParentOrderLineID: 'P1' }))).toBeNull();
        expect(c.BandPrompt(lineOf(stated, true).line)).toMatch(/Needs a revenue band/);
    });

    it('tells a user who cannot keep the price that picking a band replaces it', () => {
        const typed: Stored = { UnitPrice: 12000, ProductPriceID: null, PriceOverridden: true, PriceOverrideReason: 'Contract rate' };
        expect(editor(bands, 'list').c.BandPrompt(lineOf(typed, true).line)).toMatch(/replaces this price/);
        expect(editor(bands, 'any').c.BandPrompt(lineOf(typed, true).line)).not.toMatch(/replaces this price/);
    });

    it.each(['none', 'list', 'any'] as const)('tells every user that a price from another rule is replaced: %s', (kind) => {
        const rulePrice: Stored = { UnitPrice: 13000, ProductPriceID: 'retired', PriceOverridden: false, PriceOverrideReason: null };
        expect(editor(bands, kind).c.BandPrompt(lineOf(rulePrice, true).line)).toMatch(/came from another price rule, so the band’s price replaces it/);
    });

    it('Use default price moves a line to the new price of a band repriced since it was saved', () => {
        const { c } = editor(bands, 'none');
        const { line, fields } = lineOf({ UnitPrice: 13000, ProductPriceID: B2, PriceOverridden: false, PriceOverrideReason: null }, true);
        expect(c.CanRestoreDefault(line)).toBe(true);
        c.ResetOverride(line);
        expect(fields.UnitPrice.Value).toBe(14000);
        expect(fields.PriceOverridden.Value).toBe(false);
    });

    it('Use default price on a saved band-overridden line restores that band’s list price', () => {
        const { c, pricingCalls } = editor(bands);
        const { line, fields } = lineOf(
            { UnitPrice: 12000, ProductPriceID: B2, PriceOverridden: true, PriceOverrideReason: 'Contract rate' },
            true,
        );
        expect(c.CanRestoreDefault(line)).toBe(true);
        c.ResetOverride(line);
        expect(fields.ProductPriceID.Value).toBe(B2);
        expect(fields.UnitPrice.Value).toBe(14000);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(fields.PriceOverrideReason.Value).toBeNull();
        expect(pricingCalls.count).toBe(1);
    });
});
