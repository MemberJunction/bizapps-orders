import '@angular/compiler';
import '../public-api';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { FREE_ORDER_REASON_REQUIRED, type OrderHeaderEntity } from '@mj-biz-apps/orders-entities';
import { BizAppsOrderHeaderFormComponent } from '../lib/custom/OrderHeader/order-header-form.component';
import { MJOPricingScheduler } from '../lib/services/pricing-scheduler.service';

const here = import.meta.dirname;

interface FakeOrder {
    IsSaved: boolean;
    Status: string;
    MoneyLocked: boolean;
    IsFreeOrder: boolean;
    FreeOrderReason: string | null;
    Lines: { Items: Array<{ ID: string; Quantity: number; UnitPrice: number; DiscountPct?: number | null; ExtendedAmount: number | null; IsRollupParent: boolean; ReversesOrderLineID: string | null; ProductPriceID: string | null; GetFieldByName: () => { Dirty: boolean } }> };
}

function makeForm(order: Partial<FakeOrder>, opts: { editMode?: boolean; canCreateFreeOrder?: boolean } = {}): BizAppsOrderHeaderFormComponent {
    const instance = Object.create(BizAppsOrderHeaderFormComponent.prototype) as BizAppsOrderHeaderFormComponent;
    const rec: FakeOrder = {
        IsSaved: false,
        Status: 'Draft',
        MoneyLocked: false,
        IsFreeOrder: false,
        FreeOrderReason: null,
        Lines: { Items: [] },
        ...order,
    };
    Object.assign(instance, {
        record: rec,
        EditMode: opts.editMode ?? true,
        CanCreateFreeOrder: opts.canCreateFreeOrder ?? false,
        Pricing: { Result: null, Loading: false, Error: null },
        StatusError: null,
        cdr: { detectChanges: () => undefined },
    });
    return instance;
}

describe('BizAppsOrderHeaderFormComponent — Free order UI controls', () => {
    it('hides the Free order controls when user lacks permission on a normal order', () => {
        const form = makeForm({ IsFreeOrder: false }, { editMode: true, canCreateFreeOrder: false });
        expect(form.ShowFreeOrderSection).toBe(false);
        expect(form.CanEditFreeOrder).toBe(false);
    });

    it('shows Free order controls read-only when user lacks permission on an existing free order', () => {
        const form = makeForm({ IsFreeOrder: true, FreeOrderReason: 'CEO welcome box' }, { editMode: true, canCreateFreeOrder: false });
        expect(form.ShowFreeOrderSection).toBe(true);
        expect(form.CanEditFreeOrder).toBe(false);
        // Guard against unauthorized mutation
        form.OnFreeOrderToggle(false);
        form.OnFreeOrderReasonChange('Changed');
        expect(form.record.IsFreeOrder).toBe(true);
        expect(form.record.FreeOrderReason).toBe('CEO welcome box');
    });

    it('shows and enables Free order checkbox and reason when user has permission in compose mode', () => {
        const form = makeForm({ IsFreeOrder: false }, { editMode: true, canCreateFreeOrder: true });
        expect(form.ShowFreeOrderSection).toBe(true);
        expect(form.CanEditFreeOrder).toBe(true);

        form.OnFreeOrderToggle(true);
        expect(form.record.IsFreeOrder).toBe(true);
        expect(form.FreeOrderReasonMissing).toBe(true);
        expect(form.FreeOrderReasonHint).toBe(FREE_ORDER_REASON_REQUIRED);

        form.OnFreeOrderReasonChange('CEO welcome box');
        expect(form.record.FreeOrderReason).toBe('CEO welcome box');
        expect(form.FreeOrderReasonMissing).toBe(false);
        expect(form.FreeOrderReasonHint).toContain('$0.00');

        // Unchecking clears the reason
        form.OnFreeOrderToggle(false);
        expect(form.record.IsFreeOrder).toBe(false);
        expect(form.record.FreeOrderReason).toBeNull();
    });

    it('disables Free order controls once the order is booked (MoneyLocked)', () => {
        const form = makeForm(
            { IsSaved: true, Status: 'Confirmed', MoneyLocked: true, IsFreeOrder: true, FreeOrderReason: 'CEO welcome box' },
            { editMode: true, canCreateFreeOrder: true },
        );
        expect(form.ShowFreeOrderSection).toBe(true);
        expect(form.CanEditFreeOrder).toBe(false);
    });

    it('keeps only the subtle Free order badge in the top header and places the toggle + reason inside the Details tab', () => {
        const html = readFileSync(
            join(here, '../lib/custom/OrderHeader/order-header-form.component.html'),
            'utf8',
        );
        expect(html).toContain('data-testid="free-order-checkbox"');
        expect(html).toContain('data-testid="free-order-reason-input"');
        expect(html).toContain('data-testid="free-order-badge"');
        expect(html).toContain('@if (ShowFreeOrderSection)');
        expect(html).toContain('[disabled]="!CanEditFreeOrder"');

        const badgeIdx = html.indexOf('data-testid="free-order-badge"');
        const partiesIdx = html.indexOf('class="mjo-oh-parties"');
        const detailsTabIdx = html.indexOf("@if (ActiveTab === 'details')");
        const chargesTabIdx = html.indexOf("@if (ActiveTab === 'charges'");
        const sectionIdx = html.indexOf('data-testid="free-order-section"');

        // Compact badge stays in the top Order Header title strip (only when IsFreeOrder === true)
        expect(badgeIdx).toBeGreaterThan(-1);
        expect(badgeIdx).toBeLessThan(partiesIdx);

        // Bulky toggle + reason section is NOT in the top header strip; it lives inside the Details tab
        expect(sectionIdx).toBeGreaterThan(detailsTabIdx);
        expect(sectionIdx).toBeLessThan(chargesTabIdx);
    });
});

describe('MJOPricingScheduler — Free order pricing summary', () => {
    it('preserves catalog UnitPrice & ListSubtotal while reporting 100% giveaway discount and $0 net/gross', () => {
        const scheduler = new MJOPricingScheduler();
        const order = {
            IsFreeOrder: true,
            Lines: {
                Items: [
                    {
                        ID: 'line-1',
                        Quantity: 2,
                        UnitPrice: 150,
                        ProductPriceID: 'price-1',
                        IsSaved: false,
                        GetFieldByName: () => ({ Dirty: false }),
                    },
                ],
            },
        } as unknown as OrderHeaderEntity;

        const summary = (
            scheduler as unknown as {
                summarize: (
                    o: OrderHeaderEntity,
                    out: {
                        Lines: Array<{ UnitPrice: number; DiscountAmount: number; LineTotalNet: number }>;
                        Totals: { Net: number; Discount: number; Gross: number };
                    },
                ) => ReturnType<MJOPricingScheduler['summarize'] & never>;
            }
        ).summarize(order, {
            Lines: [{ UnitPrice: 150, DiscountAmount: 300, LineTotalNet: 0 }],
            Totals: { Net: 0, Discount: 300, Gross: 0 },
        }) as unknown as {
            Lines: Array<{ UnitPrice: number; ExtendedAmount: number; DiscountAmount: number; NetAmount: number }>;
            Totals: { ListSubtotal: number; DiscountTotal: number; NetTotal: number; GrossTotal: number };
            HasUnpricedLines: boolean;
        };

        expect(summary.Lines[0].UnitPrice).toBe(150);
        expect(summary.Lines[0].ExtendedAmount).toBe(300);
        expect(summary.Lines[0].DiscountAmount).toBe(300);
        expect(summary.Lines[0].NetAmount).toBe(0);
        expect(summary.Totals).toEqual({
            ListSubtotal: 300,
            DiscountTotal: 300,
            NetTotal: 0,
            GrossTotal: 0,
        });
        expect(summary.HasUnpricedLines).toBe(false);
    });

    it('F-19: unchecking IsFreeOrder clears FreeOrderReason and resets giveaway DiscountPct from 1 to 0 on editable lines', () => {
        const line = {
            ID: 'l-1',
            Quantity: 2,
            UnitPrice: 100,
            DiscountPct: 1,
            ExtendedAmount: 0,
            IsRollupParent: false,
            ReversesOrderLineID: null,
            ProductPriceID: 'pp-1',
            GetFieldByName: () => ({ Dirty: false }),
        };
        const form = makeForm(
            { IsFreeOrder: true, FreeOrderReason: 'Sample', Lines: { Items: [line] } },
            { editMode: true, canCreateFreeOrder: true },
        );
        form.OnFreeOrderToggle(false);
        expect(form.record.IsFreeOrder).toBe(false);
        expect(form.record.FreeOrderReason).toBeNull();
        expect(line.DiscountPct).toBe(0);
    });
});
