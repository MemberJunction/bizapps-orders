// @vitest-environment jsdom
import '@angular/compiler';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

/** The OrdersEngine catalog the picker reads product names from (rule 1). */
const engine = vi.hoisted(() => ({
    load: vi.fn<(provider: object, user: object | null | undefined) => Promise<void>>(async () => undefined),
    products: [] as Array<{ ID: string; Name: string }>,
    productsThrow: false,
}));
vi.mock('@mj-biz-apps/orders-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/orders-entities')>();
    return {
        ...actual,
        LoadOrdersEngine: engine.load,
        OrdersEngine: {
            Instance: {
                get Products() {
                    if (engine.productsThrow) throw new Error('PermissionConstrainedError: Products');
                    return engine.products;
                },
            },
        },
    };
});

// Vitest runs from the repo root (root config; the package's `test` script passes `--root ../..`).
const REPO_ROOT = process.cwd();
const COMPONENT_SOURCE = path.join(REPO_ROOT, 'packages/Angular/src/lib/page-widgets/orders-checkout-page-widget-config.component.ts');
const WIDGET_TYPE_RECORD = path.join(REPO_ROOT, 'metadata/page-widget-types/.mj-orders-checkout-widget.json');
import { Metadata, RunView, UserInfo, type IMetadataProvider, type RunViewParams, type RunViewResult } from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import { BaseAngularComponent } from '@memberjunction/ng-base-types';
import { MJO_ENTITIES } from '../../data/entity-names';
import {
    AssessCheckoutWidgetUsability,
    BuildCheckoutPickerViews,
    CHECKOUT_PAGE_RESERVED_SLUGS,
    IsValidCheckoutPageSlug,
    BuildCheckoutWidgetOptions,
    DescribeCheckoutWidgetProducts,
    FilterCheckoutWidgetOptions,
    LoadOrdersCheckoutPageWidgetConfig,
    NormalizeOrdersCheckoutPageWidgetProps,
    ORDERS_CHECKOUT_PAGE_WIDGET_CONFIG_CLASS,
    OrdersCheckoutPageWidgetConfigComponent,
    ParseCheckoutWidgetProductSummary,
    type CheckoutDistributionPickerRow,
    type CheckoutWidgetPickerRow,
    type OrdersCheckoutPageWidgetProps,
} from '../orders-checkout-page-widget-config.component';

const PRODUCT_A = '11111111-1111-4111-8111-111111111111';
const PRODUCT_B = '22222222-2222-4222-8222-222222222222';
const PRODUCT_C = '33333333-3333-4333-8333-333333333333';

const WIDGETS: CheckoutWidgetPickerRow[] = [
    { ID: 'W-1', Name: 'Summit Registration', Status: 'Active', Configuration: JSON.stringify({ productName: 'Summit 2027 Pass', productId: PRODUCT_C }) },
    { ID: 'W-2', Name: 'Annual Membership', Status: 'Active', Configuration: JSON.stringify({ productId: PRODUCT_A, allowedProductIds: [PRODUCT_B, 'not-a-uuid'] }) },
    { ID: 'W-3', Name: 'Draft Widget', Status: 'Draft', Configuration: null },
    { ID: 'W-4', Name: 'Broken Config', Status: 'Active', Configuration: '{not json' },
    { ID: 'W-5', Name: 'Productless', Status: 'Active', Configuration: JSON.stringify({ title: 'Nothing to sell' }) },
];
const DISTRIBUTIONS: CheckoutDistributionPickerRow[] = [
    { ID: 'D-1', CheckoutWidgetID: 'W-1', Slug: 'summit-2027', Status: 'Active' },
    { ID: 'D-2', CheckoutWidgetID: 'w-2', Slug: 'membership', Status: 'Active' },
    { ID: 'D-3', CheckoutWidgetID: 'W-3', Slug: 'draft-only', Status: 'Active' },
    { ID: 'D-4', CheckoutWidgetID: 'W-1', Slug: 'summit-old', Status: 'Revoked' },
    { ID: 'D-5', CheckoutWidgetID: 'W-4', Slug: 'broken', Status: 'Active' },
    { ID: 'D-6', CheckoutWidgetID: 'W-5', Slug: 'productless', Status: 'Active' },
    { ID: 'D-7', CheckoutWidgetID: 'W-1', Slug: 'renew', Status: 'Active' },
];
const PRODUCTS: Array<{ ID: string; Name: string }> = [
    { ID: PRODUCT_A.toUpperCase(), Name: 'Individual Membership' },
    { ID: PRODUCT_B, Name: 'Student Membership' },
    { ID: '44444444-4444-4444-8444-444444444444', Name: 'Unrelated Product' },
];

function ok<T>(rows: T[]): RunViewResult<T> {
    return { Success: true, Results: rows, RowCount: rows.length, TotalRowCount: rows.length, ExecutionTime: 1, ErrorMessage: '', UserViewRunID: '' };
}

function mockProvider(): IMetadataProvider {
    const provider = Object.create(Metadata.Provider ?? Object.prototype) as IMetadataProvider;
    Object.defineProperty(provider, 'CurrentUser', {
        value: new UserInfo(undefined, { ID: '00000000-0000-4000-8000-000000000201', Name: 'Web Studio Author' }),
        configurable: true,
    });
    return provider;
}

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in this worker
    }
});

describe('Orders checkout page widget config — registration', () => {
    it('registers under BaseAngularComponent as the ConfigDriverClass the Page Widget Type names', () => {
        LoadOrdersCheckoutPageWidgetConfig();
        expect(ORDERS_CHECKOUT_PAGE_WIDGET_CONFIG_CLASS).toBe('MJOrdersCheckoutPageWidgetConfig');
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseAngularComponent, 'MJOrdersCheckoutPageWidgetConfig');
        expect(reg?.SubClass).toBe(OrdersCheckoutPageWidgetConfigComponent);
        const parsedMetadata = JSON.parse(readFileSync(WIDGET_TYPE_RECORD, 'utf8'));
        const metadataRecord = Array.isArray(parsedMetadata) ? parsedMetadata[0] : parsedMetadata;
        expect(metadataRecord.fields.ConfigDriverClass).toBe(ORDERS_CHECKOUT_PAGE_WIDGET_CONFIG_CLASS);
    });

    it('names the checkout entities it reads', () => {
        expect(MJO_ENTITIES.CheckoutWidget).toBe('MJ_BizApps_Orders: Checkout Widgets');
        expect(MJO_ENTITIES.CheckoutWidgetDistribution).toBe('MJ_BizApps_Orders: Checkout Widget Distributions');
    });
});

describe('Orders checkout page widget config — pure helpers', () => {
    it('reads product fields from widget Configuration, tolerating malformed JSON and dropping invalid ids', () => {
        expect(ParseCheckoutWidgetProductSummary(WIDGETS[1].Configuration)).toEqual({
            ProductName: null,
            Title: null,
            ProductSku: null,
            ProductIDs: [PRODUCT_A, PRODUCT_B],
            AllowAnyProduct: false,
        });
        expect(ParseCheckoutWidgetProductSummary('{not json').ProductIDs).toEqual([]);
        expect(ParseCheckoutWidgetProductSummary('[1,2]').ProductName).toBeNull();
        expect(ParseCheckoutWidgetProductSummary(JSON.stringify({ productSku: 'SKU-9', allowAnyProduct: true }))).toMatchObject({ ProductSku: 'SKU-9', AllowAnyProduct: true });
    });

    it('describes what a widget sells, preferring an explicit name, then resolved product names', () => {
        const names = new Map([[PRODUCT_A, 'Individual Membership'], [PRODUCT_B, 'Student Membership']]);
        expect(DescribeCheckoutWidgetProducts(ParseCheckoutWidgetProductSummary(WIDGETS[0].Configuration), names)).toBe('Summit 2027 Pass');
        expect(DescribeCheckoutWidgetProducts(ParseCheckoutWidgetProductSummary(WIDGETS[1].Configuration), names)).toBe('Individual Membership, Student Membership');
        expect(DescribeCheckoutWidgetProducts(ParseCheckoutWidgetProductSummary(WIDGETS[1].Configuration), new Map())).toBe('2 products');
        expect(DescribeCheckoutWidgetProducts(ParseCheckoutWidgetProductSummary(JSON.stringify({ productSku: 'SKU-9' })), names)).toBe('SKU SKU-9');
        expect(DescribeCheckoutWidgetProducts(ParseCheckoutWidgetProductSummary(JSON.stringify({ allowAnyProduct: true })), names)).toBe('Any product (open catalog)');
        expect(DescribeCheckoutWidgetProducts(ParseCheckoutWidgetProductSummary(null), names)).toBe('No product configured');
    });

    it('offers only Active widgets through Active distributions with an embeddable slug, one option per slug, sorted by name', () => {
        const options = BuildCheckoutWidgetOptions(WIDGETS, DISTRIBUTIONS, new Map());
        expect(options.map((o) => [o.WidgetName, o.Slug, o.Status, o.Usable])).toEqual([
            ['Annual Membership', 'membership', 'Active', true],
            ['Broken Config', 'broken', 'Active', false],
            ['Productless', 'productless', 'Active', false],
            ['Summit Registration', 'summit-2027', 'Active', true],
        ]);
    });

    it('flags malformed and productless widgets with a reason, and accepts any product reference', () => {
        expect(AssessCheckoutWidgetUsability('{not json')).toMatchObject({ Usable: false, Malformed: true });
        expect(AssessCheckoutWidgetUsability(null)).toMatchObject({ Usable: false, Malformed: true });
        expect(AssessCheckoutWidgetUsability('[1,2]')).toMatchObject({ Usable: false, Malformed: true });
        const productless = AssessCheckoutWidgetUsability(JSON.stringify({ productName: 'Named only', allowedProductIds: [] }));
        expect(productless).toMatchObject({ Usable: false, Malformed: false });
        expect(productless.Issue).toContain('No product configured');
        for (const cfg of [{ productId: PRODUCT_A }, { productSku: 'SKU-1' }, { allowedProductIds: [PRODUCT_B] }, { allowAnyProduct: true }]) {
            expect(AssessCheckoutWidgetUsability(JSON.stringify(cfg))).toEqual({ Usable: true, Malformed: false, Issue: null });
        }
    });

    // Shared vectors: the same table is asserted by checkout-edge-policy.test.ts and
    // checkout-page-island.test.ts, so the edge, the island and this picker agree.
    it.each([
        ['summer_26', true],
        ['v2.0', true],
        ['summit-27', true],
        ['renew', false],
        ['page-island.js', false],
        ['account', false],
        ['access-status', false],
        ['element', false],
        ['-lead', false],
        ['a'.repeat(128), true],
        ['a'.repeat(129), false],
    ])('shared slug vector %s -> %s', (slug, valid) => {
        expect(IsValidCheckoutPageSlug(slug)).toBe(valid);
    });

    it('reserves the same path segments as the checkout edge', () => {
        expect([...CHECKOUT_PAGE_RESERVED_SLUGS].sort()).toEqual(
            ['access-status', 'account', 'complete', 'draft', 'element', 'initialize', 'page-island.js', 'payment-intent', 'renew'].sort()
        );
    });

    it('filters by widget name, slug, or product summary, case-insensitively', () => {
        const names = new Map([[PRODUCT_A, 'Individual Membership'], [PRODUCT_B, 'Student Membership']]);
        const options = BuildCheckoutWidgetOptions(WIDGETS, DISTRIBUTIONS, names);
        expect(FilterCheckoutWidgetOptions(options, 'SUMMIT').map((o) => o.Slug)).toEqual(['summit-2027']);
        expect(FilterCheckoutWidgetOptions(options, 'membership').map((o) => o.Slug)).toEqual(['membership']);
        expect(FilterCheckoutWidgetOptions(options, 'student').map((o) => o.Slug)).toEqual(['membership']);
        expect(FilterCheckoutWidgetOptions(options, '  ')).toHaveLength(4);
        expect(FilterCheckoutWidgetOptions(options, 'nothing-like-this')).toEqual([]);
    });

    it('normalizes props into a fresh object with defaults', () => {
        const input: OrdersCheckoutPageWidgetProps = { WidgetSlug: ' summit-2027 ' };
        const out = NormalizeOrdersCheckoutPageWidgetProps(input);
        expect(out).toEqual({ WidgetSlug: 'summit-2027', Headline: '', Subheadline: '', ButtonLabel: '', CompactMode: false, CheckoutRootPath: '/checkout' });
        expect(out).not.toBe(input);
        expect(NormalizeOrdersCheckoutPageWidgetProps(null).CheckoutRootPath).toBe('/checkout');
    });

    it('batches two simple, narrow, Active-only reads', () => {
        const views = BuildCheckoutPickerViews();
        expect(views.map((v) => v.EntityName)).toEqual([MJO_ENTITIES.CheckoutWidget, MJO_ENTITIES.CheckoutWidgetDistribution]);
        for (const v of views) {
            expect(v.ResultType).toBe('simple');
            expect(v.ExtraFilter).toBe("Status = 'Active'");
            expect(v.Fields?.length).toBeGreaterThan(0);
        }
    });
});

describe('OrdersCheckoutPageWidgetConfigComponent', () => {
    const originalProvider = Metadata.Provider;

    beforeEach(() => {
        vi.restoreAllMocks();
        engine.load.mockReset();
        engine.load.mockResolvedValue(undefined);
        engine.products = PRODUCTS;
        engine.productsThrow = false;
    });

    afterEach(() => {
        TestBed.resetTestingModule();
        Metadata.Provider = originalProvider;
    });

    async function render(props: OrdersCheckoutPageWidgetProps | null, readonly = false) {
        TestBed.configureTestingModule({
            imports: [OrdersCheckoutPageWidgetConfigComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(OrdersCheckoutPageWidgetConfigComponent);
        const component = fixture.componentInstance;
        component.Provider = mockProvider();
        component.Props = props;
        component.Readonly = readonly;
        fixture.detectChanges();
        await vi.waitFor(() => expect(component.IsLoading).toBe(false));
        fixture.detectChanges();
        await fixture.whenStable();
        return { fixture, component, el: fixture.nativeElement as HTMLElement };
    }

    it('loads widgets + distributions in one batched RunViews through the given Provider, and names products from the OrdersEngine catalog', async () => {
        const runViews = vi.spyOn(RunView.prototype, 'RunViews').mockImplementation(async (params: RunViewParams[]) => {
            expect(params.map((p) => p.EntityName)).toEqual([MJO_ENTITIES.CheckoutWidget, MJO_ENTITIES.CheckoutWidgetDistribution]);
            expect(params.every((p) => p.ResultType === 'simple')).toBe(true);
            return [ok(WIDGETS), ok(DISTRIBUTIONS)] as RunViewResult[];
        });
        const runView = vi.spyOn(RunView.prototype, 'RunView');
        const fromProvider = vi.spyOn(RunView, 'FromMetadataProvider');

        const { component, el } = await render({ WidgetSlug: 'membership' });

        expect(runViews).toHaveBeenCalledTimes(1);
        expect(runView).not.toHaveBeenCalled();
        expect(engine.load).toHaveBeenCalledTimes(1);
        expect(engine.load).toHaveBeenCalledWith(component.Provider, component.Provider?.CurrentUser);
        expect(fromProvider).toHaveBeenCalledWith(component.Provider);
        const cards = [...el.querySelectorAll<HTMLButtonElement>('.mjo-cpw__card')];
        expect(cards.map((c) => c.querySelector('.mjo-cpw__card-name')?.textContent?.trim())).toEqual([
            'Annual Membership',
            'Broken Config',
            'Productless',
            'Summit Registration',
        ]);
        expect(cards[0].textContent).toContain('membership');
        expect(cards[0].textContent).toContain('Individual Membership, Student Membership');
        expect(cards[0].querySelector('.mjo-cpw__badge')?.textContent?.trim()).toBe('Active');
        expect(cards[0].getAttribute('aria-selected')).toBe('true');
        expect(cards[3].textContent).toContain('Summit 2027 Pass');
        expect(cards[0].textContent).not.toContain('Unrelated Product');
    });

    it('skips the catalog entirely when every widget names its product', async () => {
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([ok(WIDGETS.slice(0, 1)), ok(DISTRIBUTIONS.slice(0, 1))] as RunViewResult[]);
        const { el } = await render(null);
        expect(engine.load).not.toHaveBeenCalled();
        expect(el.querySelectorAll('.mjo-cpw__card')).toHaveLength(1);
    });

    it.each([
        ['LoadOrdersEngine rejects', () => engine.load.mockRejectedValue(new Error('No read permission on Products'))],
        ['Products is permission-constrained', () => { engine.productsThrow = true; }],
        ['the catalog has no matching products', () => { engine.products = [{ ID: '44444444-4444-4444-8444-444444444444', Name: 'Unrelated Product' }]; }],
    ])('still lists every checkout, unnamed, when %s', async (_label, arrange) => {
        arrange();
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([ok(WIDGETS), ok(DISTRIBUTIONS)] as RunViewResult[]);
        const runView = vi.spyOn(RunView.prototype, 'RunView');
        const { component, el } = await render(null);
        expect(component.ErrorMessage).toBeNull();
        expect(runView).not.toHaveBeenCalled();
        const cards = [...el.querySelectorAll<HTMLButtonElement>('.mjo-cpw__card')];
        expect(cards).toHaveLength(4);
        expect(cards[0].textContent).toContain('2 products');
    });

    it('surfaces malformed and productless widgets with a warning, and refuses to select them', async () => {
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([ok(WIDGETS), ok(DISTRIBUTIONS)] as RunViewResult[]);
        const { fixture, component, el } = await render(null);
        const emitted: OrdersCheckoutPageWidgetProps[] = [];
        component.PropsChange.subscribe((p: OrdersCheckoutPageWidgetProps) => emitted.push(p));
        const cards = [...el.querySelectorAll<HTMLButtonElement>('.mjo-cpw__card')];
        const byName = (name: string): HTMLButtonElement => {
            const card = cards.find((c) => c.querySelector('.mjo-cpw__card-name')?.textContent?.trim() === name);
            if (!card) throw new Error(`missing card ${name}`);
            return card;
        };
        for (const [name, reason] of [['Broken Config', 'not valid JSON'], ['Productless', 'No product configured']] as const) {
            const card = byName(name);
            expect(card.disabled).toBe(true);
            expect(card.getAttribute('aria-disabled')).toBe('true');
            expect(card.classList.contains('mjo-cpw__card--unusable')).toBe(true);
            expect(card.querySelector('.mjo-cpw__badge--warning')?.textContent?.trim()).toBe('Not embeddable');
            expect(card.querySelector('.mjo-cpw__card-issue')?.textContent).toContain(reason);
            card.click();
            fixture.detectChanges();
        }
        const broken = component.Options.find((o) => o.Slug === 'broken');
        if (!broken) throw new Error('missing broken option');
        component.SelectOption(broken);
        expect(emitted).toEqual([]);

        const usable = byName('Annual Membership');
        expect(usable.disabled).toBe(false);
        expect(usable.querySelector('.mjo-cpw__badge--warning')).toBeNull();
        expect(usable.querySelector('.mjo-cpw__card-issue')).toBeNull();
        usable.click();
        expect(emitted.map((p) => p.WidgetSlug)).toEqual(['membership']);
    });

    it('filters the cards as the author types', async () => {
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([ok(WIDGETS), ok(DISTRIBUTIONS)] as RunViewResult[]);
        const { fixture, el } = await render(null);
        const search = el.querySelector<HTMLInputElement>('#mjo-cpw-search');
        expect(search).not.toBeNull();
        if (!search) return;
        search.value = 'summit';
        search.dispatchEvent(new Event('input'));
        fixture.detectChanges();
        expect([...el.querySelectorAll('.mjo-cpw__card-name')].map((n) => n.textContent?.trim())).toEqual(['Summit Registration']);
        search.value = 'zzz';
        search.dispatchEvent(new Event('input'));
        fixture.detectChanges();
        expect(el.querySelector('.mjo-cpw__state')?.textContent).toContain('No checkout matches');
    });

    it('emits a fresh props object on selection and on every field edit', async () => {
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([ok(WIDGETS), ok(DISTRIBUTIONS)] as RunViewResult[]);
        const initial: OrdersCheckoutPageWidgetProps = { Headline: 'Join', CheckoutRootPath: '/checkout' };
        const { fixture, component, el } = await render(initial);
        const emitted: OrdersCheckoutPageWidgetProps[] = [];
        component.PropsChange.subscribe((p: OrdersCheckoutPageWidgetProps) => emitted.push(p));

        const summit = [...el.querySelectorAll<HTMLButtonElement>('.mjo-cpw__card')].find((c) => c.textContent?.includes('summit-2027'));
        summit?.click();
        fixture.detectChanges();
        expect(emitted[0]).toEqual({ WidgetSlug: 'summit-2027', Headline: 'Join', Subheadline: '', ButtonLabel: '', CompactMode: false, CheckoutRootPath: '/checkout' });

        const set = (selector: string, value: string): void => {
            const input = el.querySelector<HTMLInputElement | HTMLTextAreaElement>(selector);
            if (!input) throw new Error(`missing ${selector}`);
            input.value = value;
            input.dispatchEvent(new Event('input'));
            fixture.detectChanges();
        };
        set('#mjo-cpw-headline', 'Register today');
        set('#mjo-cpw-subheadline', 'Seats are limited');
        set('#mjo-cpw-button', 'Reserve');
        set('#mjo-cpw-root', '/shop/checkout');
        set('#mjo-cpw-slug', ' manual-slug ');
        const compact = el.querySelector<HTMLInputElement>('.mjo-cpw__toggle input');
        if (!compact) throw new Error('missing compact toggle');
        compact.checked = true;
        compact.dispatchEvent(new Event('change'));
        fixture.detectChanges();

        expect(emitted.at(-1)).toEqual({
            WidgetSlug: 'manual-slug',
            Headline: 'Register today',
            Subheadline: 'Seats are limited',
            ButtonLabel: 'Reserve',
            CompactMode: true,
            CheckoutRootPath: '/shop/checkout',
        });
        expect(emitted).toHaveLength(7);
        expect(new Set(emitted).size).toBe(emitted.length);
        expect(emitted.at(-1)).not.toBe(component.CurrentProps);
        expect(initial).toEqual({ Headline: 'Join', CheckoutRootPath: '/checkout' });
    });

    it('flags an unsafe slug or root path', async () => {
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([ok([]), ok([])] as RunViewResult[]);
        const { el } = await render({ WidgetSlug: '../x', CheckoutRootPath: '//evil.example' });
        const alerts = [...el.querySelectorAll('.mjo-cpw__hint--error')].map((n) => n.textContent?.trim());
        expect(alerts).toEqual(['Use letters, digits, dots, underscores and hyphens, and not a reserved path such as renew.', 'Use a root-relative path such as /checkout.']);
        expect(el.querySelector('.mjo-cpw__state')?.textContent).toContain('No published checkout widgets yet');
    });

    it('emits nothing while Readonly', async () => {
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([ok(WIDGETS), ok(DISTRIBUTIONS)] as RunViewResult[]);
        const { component } = await render({ WidgetSlug: 'summit-2027' }, true);
        const emit = vi.fn();
        component.PropsChange.subscribe(emit);
        component.SelectOption({ WidgetID: 'W-2', WidgetName: 'Annual Membership', DistributionID: 'D-2', Slug: 'membership', Status: 'Active', ProductSummary: '', Usable: true, Issue: null });
        component.UpdateProp('Headline', 'x');
        component.UpdateCompact(true);
        expect(emit).not.toHaveBeenCalled();
    });

    it('shows an error state when the batched read fails, and recovers on Refresh', async () => {
        const runViews = vi.spyOn(RunView.prototype, 'RunViews')
            .mockResolvedValueOnce([{ ...ok([]), Success: false, ErrorMessage: 'Permission denied' }, ok([])] as RunViewResult[])
            .mockResolvedValueOnce([ok(WIDGETS.slice(0, 1)), ok(DISTRIBUTIONS.slice(0, 1))] as RunViewResult[]);
        const { fixture, component, el } = await render(null);
        expect(el.querySelector('[role="alert"]')?.textContent).toContain('Permission denied');
        const refresh = [...el.querySelectorAll<HTMLButtonElement>('button')].find((b) => b.textContent?.includes('Refresh'));
        refresh?.click();
        await vi.waitFor(() => expect(component.IsLoading).toBe(false));
        fixture.detectChanges();
        expect(runViews).toHaveBeenCalledTimes(2);
        expect(el.querySelectorAll('.mjo-cpw__card')).toHaveLength(1);
    });
});

describe('Orders checkout page widget config — hygiene', () => {
    const source = readFileSync(COMPONENT_SOURCE, 'utf8');
    const code = source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/^\s*\/\/.*$/gm, '');

    it('uses only --mj-* design tokens, no color literals', () => {
        const styles = code.slice(code.indexOf('styles: ['), code.indexOf('],', code.indexOf('styles: [')));
        expect(styles).toContain('var(--mj-');
        expect(styles).not.toMatch(/#[0-9a-fA-F]{3,8}\b|\brgba?\s*\(|\bhsla?\s*\(/);
        expect(styles).not.toMatch(/:\s*(white|black|red|green|blue|gray|grey)\b/);
    });

    it('has no any, no unknown, no .Get()/.Set(), no browser storage, and fa-solid icons only', () => {
        expect(code).not.toMatch(new RegExp([':\\s*an', 'y\\b|\\bas\\s+an', 'y\\b|<an', 'y>'].join('')));
        expect(code).not.toMatch(new RegExp(['\\bunk', 'nown\\b'].join('')));
        expect(code).not.toMatch(new RegExp(['\\.\\s*(Ge', 't|Se', 't)\\s*\\('].join('')));
        expect(code).not.toMatch(new RegExp(['local', 'Storage|session', 'Storage'].join('')));
        const icons = code.match(/\bfa-(solid|regular|light|thin|duotone|brands)\b/g) ?? [];
        expect(icons.length).toBeGreaterThan(0);
        expect(new Set(icons)).toEqual(new Set(['fa-solid']));
    });

    it('is a standalone OnPush component using the mjButton directive', () => {
        expect(code).toContain("selector: 'mjo-checkout-page-widget-config'");
        expect(code).toContain('standalone: true');
        expect(code).toContain('ChangeDetectionStrategy.OnPush');
        expect(code).toContain('imports: [CommonModule, MJButtonDirective]');
        expect(code).toContain('mjButton');
    });
});
