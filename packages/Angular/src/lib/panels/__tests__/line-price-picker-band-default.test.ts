// @vitest-environment jsdom
/**
 * The picker's first row on a price typed against a picked revenue band (golive #509): it names the
 * band's price, works on a saved line, and leaves the select showing the band. Rendered through the real
 * template, because the last of those is about the DOM: the band's option was selected before and after,
 * so its binding does not change and nothing but the handler moves the select off the first row.
 */
import '@angular/compiler';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { PRICE_PICK_DEFAULT, type ApplicablePrice, type mjBizAppsOrdersOrderLineEntity } from '@mj-biz-apps/orders-entities';
import { MJOLinePricePickerComponent } from '../line-price-picker.component';

const LOW = 'b1000000-0000-4000-8000-000000000001';
const HIGH = 'b2000000-0000-4000-8000-000000000002';
const BANDS = [
    { ID: LOW, Name: 'Under $1M rev', UnitPrice: 11000, BandUndecided: true },
    { ID: HIGH, Name: '$1M–$2M rev', UnitPrice: 14000, BandUndecided: true },
] as unknown as ApplicablePrice[];

class Field {
    public Value: unknown;
    constructor(public OldValue: unknown) {
        this.Value = OldValue;
    }
    public get Dirty(): boolean {
        return this.Value !== this.OldValue;
    }
    public RestoreOldValue(old: unknown): void {
        this.OldValue = old;
    }
}

/** A saved line at `unit` against the high band. */
function savedLine(unit: number, overridden: boolean) {
    const fields: Record<string, Field> = {
        UnitPrice: new Field(unit),
        ProductPriceID: new Field(HIGH),
        PriceOverridden: new Field(overridden),
        PriceOverrideReason: new Field(overridden ? 'Contract rate' : null),
    };
    const line = {
        ID: 'L1',
        IsSaved: true,
        get UnitPrice() {
            return fields.UnitPrice.Value;
        },
        get ProductPriceID() {
            return fields.ProductPriceID.Value;
        },
        GetFieldByName: (name: string) => fields[name] ?? null,
    } as unknown as mjBizAppsOrdersOrderLineEntity;
    return { line, fields };
}

beforeAll(() => {
    getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
});

afterEach(() => {
    TestBed.resetTestingModule();
});

function render(line: mjBizAppsOrdersOrderLineEntity) {
    TestBed.configureTestingModule({
        imports: [MJOLinePricePickerComponent],
        providers: [provideZonelessChangeDetection()],
    });
    const fixture = TestBed.createComponent(MJOLinePricePickerComponent);
    fixture.componentRef.setInput('Line', line);
    fixture.componentRef.setInput('OverrideKind', 'any');
    fixture.componentRef.setInput('Applicable', BANDS);
    fixture.componentRef.setInput('EngineDefault', null);
    fixture.detectChanges();
    const select = (fixture.nativeElement as HTMLElement).querySelector('select') as HTMLSelectElement;
    const pick = (value: string) => {
        select.value = value;
        select.dispatchEvent(new Event('change'));
        fixture.componentRef.changeDetectorRef.markForCheck();
        fixture.detectChanges();
    };
    return { select, pick, firstRow: () => select.options[0] };
}

describe('the first row on a price typed against a picked band (golive #509)', () => {
    it('names the band’s price, and picking it restores that price with the band still showing', () => {
        const { line, fields } = savedLine(12000, true);
        const { select, pick, firstRow } = render(line);
        expect(select.value).toBe(HIGH);
        expect(firstRow().textContent).toBe('Band price · $14,000.00');
        expect(firstRow().disabled).toBe(false);

        pick(PRICE_PICK_DEFAULT);

        expect(fields.UnitPrice.Value).toBe(14000);
        expect(fields.ProductPriceID.Value).toBe(HIGH);
        expect(fields.PriceOverridden.Value).toBe(false);
        expect(fields.PriceOverrideReason.Value).toBeNull();
        expect(select.value).toBe(HIGH);
        expect(firstRow().textContent).toBe('Pick a revenue band');
        expect(firstRow().disabled).toBe(true);
    });

    it('follows the line to another band', () => {
        const { line, fields } = savedLine(12000, true);
        const { select, pick, firstRow } = render(line);
        pick(LOW);
        expect(fields.UnitPrice.Value).toBe(12000);
        expect(select.value).toBe(LOW);
        expect(firstRow().textContent).toBe('Band price · $11,000.00');
    });

    it('is only the prompt to pick while the line is at its band’s own price', () => {
        const { firstRow } = render(savedLine(14000, false).line);
        expect(firstRow().textContent).toBe('Pick a revenue band');
        expect(firstRow().disabled).toBe(true);
    });
});
