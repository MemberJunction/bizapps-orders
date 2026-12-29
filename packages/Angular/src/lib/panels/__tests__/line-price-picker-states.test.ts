// @vitest-environment jsdom
/**
 * The price picker over every state a line can be in, rendered through its real template (golive #509).
 *
 * A line's price rule, its amount and its override flag are stored; the buyer's revenue, the user's grant
 * and the prices on offer can all change afterwards. Each combination is rendered, each enabled option is
 * picked and an amount is typed, and the same rules are checked before and after:
 *
 *   SHOWN      the price the line is charged is on screen, and nothing on screen contradicts it
 *   WAY BACK   a line away from the price its rules give can be put back on it from the select
 *   PROMISE    the band prompt says what picking a band then does to the price
 *   GRANT      a user who may not type a price never ends up writing one
 */
import '@angular/compiler';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { beforeAll, describe, expect, it } from 'vitest';
import {
    LineNeedsRevenueBand,
    PRICE_PICK_CUSTOM,
    PRICE_PICK_DEFAULT,
    StatedLineUnitPrice,
    type ApplicablePrice,
    type LineEngineDefault,
    type mjBizAppsOrdersOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { FormatMoney } from '../money-format';
import { MJOLinePricePickerComponent } from '../line-price-picker.component';

const LOW = 'b1000000-0000-4000-8000-000000000001';
const HIGH = 'b2000000-0000-4000-8000-000000000002';
const MEMBER = 'b3000000-0000-4000-8000-000000000003';
const RETIRED = 'b9000000-0000-4000-8000-000000000009';
const PRICE: Record<string, number> = { [LOW]: 11000, [HIGH]: 14000, [MEMBER]: 9000 };

const offer = (ID: string, BandUndecided: boolean) =>
    ({ ID, Name: `Price ${PRICE[ID]}`, UnitPrice: PRICE[ID], BandUndecided }) as unknown as ApplicablePrice;
const engine = (ID: string): LineEngineDefault => ({ UnitPrice: PRICE[ID], ProductPriceID: ID, PriceName: 'Rule' });

interface Rules {
    EngineDefault: LineEngineDefault | null | undefined;
    Applicable: ApplicablePrice[];
    DefaultUnit: number | null;
}
const RULES: Record<string, Rules> = {
    'revenue unknown': { EngineDefault: null, Applicable: [offer(LOW, true), offer(HIGH, true)], DefaultUnit: null },
    'revenue unknown, not priced yet': { EngineDefault: undefined, Applicable: [offer(LOW, true), offer(HIGH, true)], DefaultUnit: null },
    // A pricing pass that failed leaves the host with the default it last knew.
    'revenue unknown, last pass failed': { EngineDefault: null, Applicable: [offer(LOW, true), offer(HIGH, true)], DefaultUnit: 12000 },
    'revenue in the high band': { EngineDefault: engine(HIGH), Applicable: [offer(HIGH, false), offer(MEMBER, false)], DefaultUnit: PRICE[HIGH] },
    'revenue in the low band': { EngineDefault: engine(LOW), Applicable: [offer(LOW, false), offer(MEMBER, false)], DefaultUnit: PRICE[LOW] },
    'revenue in no band': { EngineDefault: null, Applicable: [], DefaultUnit: null },
};

const USERS = {
    'no grant': { OverrideKind: 'none', AllowCustomAmount: true },
    OverrideList: { OverrideKind: 'list', AllowCustomAmount: true },
    OverrideAny: { OverrideKind: 'any', AllowCustomAmount: true },
    'OverrideAny, no amounts here': { OverrideKind: 'any', AllowCustomAmount: false },
} as const;

interface LineState {
    Label: string;
    Saved: boolean;
    Unit: number | null;
    PriceID: string | null;
    Flagged: boolean;
    /** The fields that make it a line confirm does not price, so it is never asked for a band. */
    Kind?: Record<string, unknown>;
}
const LINES: LineState[] = [
    { Label: 'new, not priced', Saved: false, Unit: null, PriceID: null, Flagged: false },
    { Label: 'saved, renewal', Saved: true, Unit: 12000, PriceID: null, Flagged: false, Kind: { RenewsSubscriptionID: 'S1' } },
    { Label: 'saved, renewal, flagged', Saved: true, Unit: 12000, PriceID: null, Flagged: true, Kind: { RenewsSubscriptionID: 'S1' } },
    { Label: 'saved, bundle component', Saved: true, Unit: 12000, PriceID: null, Flagged: false, Kind: { ParentOrderLineID: 'L0' } },
    { Label: 'saved, free', Saved: true, Unit: 0, PriceID: HIGH, Flagged: true },
];
for (const Saved of [true, false]) {
    for (const PriceID of [null, HIGH, MEMBER, RETIRED]) {
        for (const Unit of [12000, 14000]) {
            for (const Flagged of [true, false]) {
                const id = PriceID === null ? 'no rule' : { [HIGH]: 'high band', [MEMBER]: 'member price', [RETIRED]: 'retired band' }[PriceID];
                LINES.push({ Label: `${Saved ? 'saved' : 'new'}, ${Unit} on ${id}${Flagged ? ', flagged' : ''}`, Saved, Unit, PriceID, Flagged });
            }
        }
    }
}

class Field {
    public Value: unknown;
    constructor(
        value: unknown,
        public OldValue: unknown,
    ) {
        this.Value = value;
    }
    public get Dirty(): boolean {
        return this.Value !== this.OldValue;
    }
    public RestoreOldValue(old: unknown): void {
        this.OldValue = old;
    }
}

function lineFor(state: LineState) {
    const field = (value: unknown, blank: unknown = null) => new Field(value, state.Saved ? value : blank);
    const fields: Record<string, Field> = {
        UnitPrice: field(state.Unit),
        ProductPriceID: field(state.PriceID),
        PriceOverridden: field(state.Flagged, false),
        PriceOverrideReason: field(state.Flagged ? 'Contract rate' : null),
    };
    const line = { ID: 'L1', IsSaved: state.Saved, Quantity: 1, ...state.Kind, GetFieldByName: (name: string) => fields[name] ?? null };
    for (const name of Object.keys(fields)) Object.defineProperty(line, name, { get: () => fields[name].Value });
    return { line: line as unknown as mjBizAppsOrdersOrderLineEntity, fields };
}

beforeAll(() => {
    getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    TestBed.configureTestingModule({ imports: [MJOLinePricePickerComponent], providers: [provideZonelessChangeDetection()] });
});

function render(state: LineState, rules: Rules, user: (typeof USERS)[keyof typeof USERS]) {
    const { line, fields } = lineFor(state);
    const fixture = TestBed.createComponent(MJOLinePricePickerComponent);
    const set = (inputs: object) => {
        for (const [name, value] of Object.entries(inputs)) fixture.componentRef.setInput(name, value);
    };
    const pricedBy = (by: Rules) => ({ ...by, PricedUnit: StatedLineUnitPrice(line) ?? by.EngineDefault?.UnitPrice ?? null });
    set({ Line: line, ...user, ...pricedBy(rules) });
    const el = fixture.nativeElement as HTMLElement;
    const settle = () => {
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();
    };
    settle();
    const select = () => el.querySelector('select');
    const box = () => el.querySelector('input');
    return {
        line,
        fields,
        select,
        box,
        prompt: () => el.querySelector('.mjo-lpp__band-prompt')?.textContent?.trim() ?? null,
        note: () => el.querySelector('.mjo-lpp__over-note')?.textContent?.trim() ?? null,
        pick(value: string) {
            select()!.value = value;
            select()!.dispatchEvent(new Event('change'));
            settle();
        },
        type(value: string) {
            box()!.value = value;
            box()!.dispatchEvent(new Event('change'));
            settle();
            box()?.dispatchEvent(new Event('blur')); // The box formats what it holds as focus leaves.
        },
        reprice(by: Rules) {
            set(pricedBy(by));
            settle();
        },
        destroy: () => fixture.destroy(),
    };
}
type Rendered = ReturnType<typeof render>;

/** What is wrong with the picker as it stands, in words; empty when every rule holds. */
function problems(r: Rendered, rules: Rules): string[] {
    const select = r.select();
    if (!select) return [];
    const found: string[] = [];
    const chosen = select.selectedOptions[0];
    const charged = StatedLineUnitPrice(r.line);
    const beside = r.box()?.value ?? r.note() ?? null;
    if (!chosen) found.push('SHOWN: no option is selected');
    if (charged != null) {
        const amount = FormatMoney(charged);
        if (beside != null && !beside.includes(amount)) found.push(`SHOWN: charged ${amount}, beside the select: "${beside}"`);
        if (beside == null && !chosen?.textContent?.includes(amount)) found.push(`SHOWN: charged ${amount}, select says "${chosen?.textContent}"`);
    }
    const undecided = rules.EngineDefault ? null : rules.Applicable.find((p) => p.BandUndecided && p.ID === r.line.ProductPriceID);
    const own = rules.EngineDefault?.UnitPrice ?? undecided?.UnitPrice ?? null;
    const overridden = r.fields.PriceOverridden.Value === true;
    if (own != null && charged != null && overridden && charged !== own) {
        const back = [...select.options].find((o) => !o.disabled && o !== chosen && o.textContent?.includes(FormatMoney(own)));
        if (!back) found.push(`WAY BACK: charged ${charged}, no option to go back to ${own}`);
    }
    if (undecided && charged != null && charged !== undecided.UnitPrice && (select.options[0].disabled || chosen === select.options[0])) {
        found.push(`WAY BACK: charged ${charged} on a band at ${undecided.UnitPrice}, first row cannot restore it`);
    }
    if ((r.prompt() != null) !== LineNeedsRevenueBand(r.line, rules.EngineDefault, rules.Applicable)) found.push('PROMISE: band prompt shown wrongly');
    return found;
}

function check(rulesName: string, userName: keyof typeof USERS): string[] {
    const rules = RULES[rulesName];
    const user = USERS[userName];
    const mayType = user.OverrideKind === 'any' && user.AllowCustomAmount;
    const found: string[] = [];
    for (const state of LINES) {
        const note = (what: string, list: string[]) => found.push(...list.map((p) => `${state.Label}${what}: ${p}`));
        const first = render(state, rules, user);
        note('', problems(first, rules));
        const options = [...(first.select()?.options ?? [])].filter((o) => !o.disabled && !o.selected).map((o) => o.value);
        const canType = !!first.box();
        first.destroy();
        if (canType && !mayType) found.push(`${state.Label}: GRANT: an amount can be typed`);

        for (const option of options) {
            const r = render(state, rules, user);
            const before = { prompt: r.prompt(), charged: StatedLineUnitPrice(r.line) };
            r.pick(option);
            const what = `, picked ${option.slice(0, 11)}`;
            note(what, problems(r, rules));
            const after = StatedLineUnitPrice(r.line);
            if (option !== PRICE_PICK_CUSTOM && option !== PRICE_PICK_DEFAULT && r.select()!.value !== option) note(what, ['SHOWN: the pick is not the option shown']);
            if (before.prompt != null && option !== PRICE_PICK_DEFAULT) {
                const replaces = before.prompt.includes('replaces');
                const kept = after === before.charged;
                if (replaces === kept && before.charged !== PRICE[option]) note(what, [`PROMISE: "${before.prompt}" then ${before.charged} became ${after}`]);
                if (r.prompt() != null) note(what, ['PROMISE: still asks for a band']);
            }
            if (!mayType && after != null && option !== PRICE_PICK_CUSTOM && option !== PRICE_PICK_DEFAULT && after !== PRICE[option]) {
                note(what, [`GRANT: left at ${after}`]);
            }
            r.destroy();
        }
        for (const amount of canType ? [12000, 13500, 14000] : []) {
            const r = render(state, rules, user);
            r.type(String(amount));
            note(`, typed ${amount}`, problems(r, rules));
            if (StatedLineUnitPrice(r.line) !== amount && rules.EngineDefault?.UnitPrice !== amount) note(`, typed ${amount}`, [`SHOWN: line is at ${StatedLineUnitPrice(r.line)}`]);
            r.destroy();
        }
    }
    return found;
}

describe.each(Object.keys(RULES))('the price picker with %s', (rules) => {
    it.each(Object.keys(USERS) as (keyof typeof USERS)[])('is right in every line state for %s', (user) => {
        expect(check(rules, user)).toEqual([]);
    });
});

describe('the price picker while it is open', () => {
    const RULE_NAMES = Object.keys(RULES);
    it.each(Object.keys(USERS) as (keyof typeof USERS)[])('is right after the rules change under it, for %s', (userName) => {
        const user = USERS[userName];
        const found: string[] = [];
        for (const from of RULE_NAMES) {
            for (const to of RULE_NAMES) {
                for (const state of LINES) {
                    for (const act of ['nothing', 'typed', 'custom row'] as const) {
                        const r = render(state, RULES[from], user);
                        const custom = [...(r.select()?.options ?? [])].some((o) => o.value === PRICE_PICK_CUSTOM && !o.disabled);
                        if ((act === 'typed' && !r.box()) || (act === 'custom row' && !custom)) {
                            r.destroy();
                            continue;
                        }
                        if (act === 'typed') r.type('13500');
                        if (act === 'custom row') r.pick(PRICE_PICK_CUSTOM);
                        r.reprice(RULES[to]);
                        found.push(...problems(r, RULES[to]).map((p) => `${state.Label}, ${act}, ${from} -> ${to}: ${p}`));
                        r.destroy();
                    }
                }
            }
        }
        expect(found).toEqual([]);
    });
});

/** The cases this grid was written from, in words (golive #509). */
describe('a price typed against a picked band, once the buyer’s revenue is known', () => {
    const typed: LineState = { Label: '', Saved: true, Unit: 12000, PriceID: HIGH, Flagged: true };

    it.each(['revenue in the high band', 'revenue in the low band'])('reads as a custom amount, not the default: %s', (rules) => {
        const r = render(typed, RULES[rules], USERS.OverrideAny);
        expect(r.select()!.value).toBe(PRICE_PICK_CUSTOM);
        expect(r.box()!.value).toBe('$12,000.00');
        r.pick(PRICE_PICK_DEFAULT);
        expect(r.fields.UnitPrice.Value).toBe(RULES[rules].DefaultUnit);
        expect(r.fields.PriceOverridden.Value).toBe(false);
    });

    it('names the amount for a user who may not type one, and offers the default', () => {
        const r = render(typed, RULES['revenue in the high band'], USERS.OverrideList);
        expect(r.select()!.selectedOptions[0].textContent).toBe('Custom amount · $12,000.00');
        expect(r.box()).toBeNull();
        r.pick(PRICE_PICK_DEFAULT);
        expect(r.fields.UnitPrice.Value).toBe(14000);
    });
});

describe('a band repriced after the line was saved', () => {
    it.each(['no grant', 'OverrideList'] as const)('shows what the line is charged and offers the new price: %s', (user) => {
        const r = render({ Label: '', Saved: true, Unit: 12000, PriceID: HIGH, Flagged: false }, RULES['revenue unknown'], USERS[user]);
        expect(r.note()).toBe('Charged · $12,000.00');
        expect(r.select()!.options[0].textContent).toBe('Band price · $14,000.00');
        r.pick(PRICE_PICK_DEFAULT);
        expect(r.fields.UnitPrice.Value).toBe(14000);
        expect(r.fields.ProductPriceID.Value).toBe(HIGH);
        expect(r.fields.PriceOverridden.Value).toBe(false);
        expect(r.note()).toBeNull();
    });
});

describe('an amount typed while no pass has priced the order', () => {
    it('is applied even when it equals the default an earlier pass left behind', () => {
        const r = render({ Label: '', Saved: true, Unit: 14000, PriceID: null, Flagged: true }, RULES['revenue unknown, last pass failed'], USERS.OverrideAny);
        expect(r.select()!.options[0].textContent).toBe('Pick a revenue band');
        r.type('12000');
        expect(r.fields.UnitPrice.Value).toBe(12000);
    });
});

describe('a listed price that was repriced after someone picked it', () => {
    it('reads as a custom amount, so the new price can still be picked', () => {
        const r = render({ Label: '', Saved: true, Unit: 8000, PriceID: MEMBER, Flagged: true }, RULES['revenue in the high band'], USERS.OverrideList);
        expect(r.select()!.selectedOptions[0].textContent).toBe('Custom amount · $8,000.00');
        r.pick(MEMBER);
        expect(r.fields.UnitPrice.Value).toBe(PRICE[MEMBER]);
        expect(r.select()!.value).toBe(MEMBER);
    });
});

describe('an amount that cannot be applied', () => {
    it('leaves the box showing the price the line is still charged', () => {
        // Typing the default means "back to it", which a saved line can only do once a pass has reported it.
        const unpriced: Rules = { EngineDefault: undefined, Applicable: [], DefaultUnit: 12000 };
        const r = render({ Label: '', Saved: true, Unit: 13500, PriceID: null, Flagged: true }, unpriced, USERS.OverrideAny);
        r.type('12000');
        expect(r.fields.UnitPrice.Value).toBe(13500);
        expect(r.box()!.value).toBe('$13,500.00');
    });
});
