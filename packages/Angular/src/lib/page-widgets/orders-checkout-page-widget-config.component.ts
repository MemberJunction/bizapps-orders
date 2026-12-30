/**
 * @fileoverview The MJ Pages / Web Studio Page Composer config picker for the `mj-orders-checkout`
 * Page Widget Type (`metadata/page-widget-types/.mj-orders-checkout-widget.json`, whose
 * `ConfigDriverClass` is {@link ORDERS_CHECKOUT_PAGE_WIDGET_CONFIG_CLASS}).
 *
 * The composer instantiates the driver through the ClassFactory under `BaseAngularComponent`, binds
 * the block's current props to `Props`, and persists whatever `PropsChange` emits. The picker lists
 * the published checkouts — an Active Checkout Widget reached through an Active distribution, since
 * the slug a page embeds is the distribution's — and edits the block's presentation props.
 *
 * Reads go straight to the entities through `RunView` (docs/ui-architecture.md: no data-access
 * service layer): one batched `RunViews` for widgets + distributions, then product names from the
 * `OrdersEngine` catalog (`LoadOrdersEngine`, rule 1) — never a per-mount Products query. When the
 * catalog cannot be loaded for this user the picker still lists every checkout, just without names.
 *
 * A widget the edge could not sell from — malformed `Configuration` JSON, or no product reference —
 * is still listed, with the reason, but cannot be selected.
 *
 * @module @mj-biz-apps/orders-ng
 */
import {
    ChangeDetectionStrategy,
    ChangeDetectorRef,
    Component,
    EventEmitter,
    Input,
    OnInit,
    Output,
    inject,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { LogError, Metadata, RunView, type IMetadataProvider, type RunViewParams } from '@memberjunction/core';
import { IsValidUUID, RegisterClass } from '@memberjunction/global';
import { BaseAngularComponent } from '@memberjunction/ng-base-types';
import { MJButtonDirective } from '@memberjunction/ng-ui-components';
import {
    LoadOrdersEngine,
    OrdersEngine,
    type mjBizAppsOrdersCheckoutWidgetDistributionEntity,
    type mjBizAppsOrdersCheckoutWidgetEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../data/entity-names';

/** ClassFactory key under `BaseAngularComponent`; the Page Widget Type's `ConfigDriverClass`. */
export const ORDERS_CHECKOUT_PAGE_WIDGET_CONFIG_CLASS = 'MJOrdersCheckoutPageWidgetConfig';

/** Where `OrdersCheckoutEdge` is mounted unless the block says otherwise. */
export const DEFAULT_CHECKOUT_ROOT_PATH = '/checkout';

/**
 * The checkout edge's slug rule (`packages/Server/src/checkout-edge-policy.ts`, `CHECKOUT_SLUG_PATTERN`),
 * which the island also emits verbatim. Copied, since the browser package cannot import the server's:
 * the shared test vectors in all three suites keep the copies identical.
 */
const SLUG_PATTERN = /^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$/;
/** Path segments mounted on the checkout root (the edge's `CHECKOUT_RESERVED_SLUGS`); never a distribution slug. */
export const CHECKOUT_PAGE_RESERVED_SLUGS: ReadonlySet<string> = new Set([
    'initialize',
    'draft',
    'payment-intent',
    'complete',
    'account',
    'access-status',
    'element',
    'renew',
    'page-island.js',
]);
/** Same root-path rule the island enforces. */
const ROOT_PATH_PATTERN = /^\/(?!\/)[A-Za-z0-9/_-]*$/;

/** The block props the Page Widget Type declares (`PropsSchemaJSON`). */
export interface OrdersCheckoutPageWidgetProps {
    WidgetSlug?: string;
    Headline?: string;
    Subheadline?: string;
    ButtonLabel?: string;
    CompactMode?: boolean;
    CheckoutRootPath?: string;
}

/** Narrow `ResultType: 'simple'` projection of a Checkout Widget. */
export interface CheckoutWidgetPickerRow {
    ID: mjBizAppsOrdersCheckoutWidgetEntity['ID'];
    Name: mjBizAppsOrdersCheckoutWidgetEntity['Name'];
    Status: mjBizAppsOrdersCheckoutWidgetEntity['Status'];
    Configuration: mjBizAppsOrdersCheckoutWidgetEntity['Configuration'];
}

/** Narrow `ResultType: 'simple'` projection of a Checkout Widget Distribution. */
export interface CheckoutDistributionPickerRow {
    ID: mjBizAppsOrdersCheckoutWidgetDistributionEntity['ID'];
    CheckoutWidgetID: mjBizAppsOrdersCheckoutWidgetDistributionEntity['CheckoutWidgetID'];
    Slug: mjBizAppsOrdersCheckoutWidgetDistributionEntity['Slug'];
    Status: mjBizAppsOrdersCheckoutWidgetDistributionEntity['Status'];
}

/** What a widget's `Configuration` JSON says it sells. */
export interface CheckoutWidgetProductSummary {
    ProductName: string | null;
    Title: string | null;
    ProductSku: string | null;
    ProductIDs: string[];
    AllowAnyProduct: boolean;
}

/** Whether a widget's `Configuration` can back an embedded checkout, and why not. */
export interface CheckoutWidgetUsability {
    Usable: boolean;
    /** The `Configuration` is not a JSON object. */
    Malformed: boolean;
    /** Author-facing reason when not usable. */
    Issue: string | null;
}

/** One selectable published checkout: a widget reached through one active distribution slug. */
export interface CheckoutWidgetPickerOption {
    WidgetID: string;
    WidgetName: string;
    DistributionID: string;
    Slug: string;
    Status: CheckoutDistributionPickerRow['Status'];
    ProductSummary: string;
    /** False when the widget cannot sell anything as configured; listed, but not selectable. */
    Usable: boolean;
    /** Why it is not usable, for the warning on its card. */
    Issue: string | null;
}

/** A parsed JSON value — what `JSON.parse` can return, without `any`. */
type JsonValue = string | number | boolean | null | JsonValue[] | { [key: string]: JsonValue };

function jsonText(value: JsonValue | undefined): string | null {
    return typeof value === 'string' && value.trim() ? value.trim() : null;
}

/** Reads the product fields of a widget's `Configuration` JSON; malformed JSON reads as empty. */
export function ParseCheckoutWidgetProductSummary(configuration: string | null | undefined): CheckoutWidgetProductSummary {
    const empty: CheckoutWidgetProductSummary = { ProductName: null, Title: null, ProductSku: null, ProductIDs: [], AllowAnyProduct: false };
    if (!configuration || !configuration.trim()) {
        return empty;
    }
    let parsed: JsonValue;
    try {
        parsed = JSON.parse(configuration);
    } catch {
        return empty;
    }
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
        return empty;
    }
    const ids: string[] = [];
    const productId = jsonText(parsed['productId']);
    if (productId && IsValidUUID(productId)) {
        ids.push(productId);
    }
    const allowed = parsed['allowedProductIds'];
    if (Array.isArray(allowed)) {
        for (const id of allowed) {
            const value = jsonText(id);
            if (value && IsValidUUID(value) && !ids.some((x) => x.toLowerCase() === value.toLowerCase())) {
                ids.push(value);
            }
        }
    }
    return {
        ProductName: jsonText(parsed['productName']),
        Title: jsonText(parsed['title']),
        ProductSku: jsonText(parsed['productSku']),
        ProductIDs: ids,
        AllowAnyProduct: parsed['allowAnyProduct'] === true,
    };
}

function parseConfigurationObject(configuration: string | null | undefined): { [key: string]: JsonValue } | null {
    if (!configuration || !configuration.trim()) {
        return null;
    }
    try {
        const parsed: JsonValue = JSON.parse(configuration);
        return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? parsed : null;
    } catch {
        return null;
    }
}

/**
 * Usable when the `Configuration` is a JSON object naming a product: `productId`, `productSku`, a
 * non-empty `allowedProductIds`, or `allowAnyProduct: true`.
 */
export function AssessCheckoutWidgetUsability(configuration: string | null | undefined): CheckoutWidgetUsability {
    const parsed = parseConfigurationObject(configuration);
    if (!parsed) {
        return { Usable: false, Malformed: true, Issue: 'Configuration is not valid JSON — fix the widget before embedding it.' };
    }
    const allowed = parsed['allowedProductIds'];
    const hasAllowed = Array.isArray(allowed) && allowed.some((id) => jsonText(id) !== null);
    const hasProduct = jsonText(parsed['productId']) !== null || jsonText(parsed['productSku']) !== null || hasAllowed || parsed['allowAnyProduct'] === true;
    if (!hasProduct) {
        return { Usable: false, Malformed: false, Issue: 'No product configured — choose a product on the widget before embedding it.' };
    }
    return { Usable: true, Malformed: false, Issue: null };
}

/** One line naming what a widget sells. */
export function DescribeCheckoutWidgetProducts(summary: CheckoutWidgetProductSummary, productNames: ReadonlyMap<string, string>): string {
    if (summary.ProductName) {
        return summary.ProductName;
    }
    const named = summary.ProductIDs
        .map((id) => productNames.get(id.toLowerCase()))
        .filter((name): name is string => typeof name === 'string' && name.length > 0);
    if (named.length > 0) {
        return named.length <= 3 ? named.join(', ') : `${named.slice(0, 3).join(', ')} +${named.length - 3} more`;
    }
    if (summary.Title) {
        return summary.Title;
    }
    if (summary.ProductSku) {
        return `SKU ${summary.ProductSku}`;
    }
    if (summary.AllowAnyProduct) {
        return 'Any product (open catalog)';
    }
    if (summary.ProductIDs.length > 0) {
        return summary.ProductIDs.length === 1 ? '1 product' : `${summary.ProductIDs.length} products`;
    }
    return 'No product configured';
}

/** Joins Active widgets to their Active distributions, one option per distribution slug, sorted by name. */
export function BuildCheckoutWidgetOptions(
    widgets: readonly CheckoutWidgetPickerRow[],
    distributions: readonly CheckoutDistributionPickerRow[],
    productNames: ReadonlyMap<string, string>,
): CheckoutWidgetPickerOption[] {
    const byId = new Map<string, CheckoutWidgetPickerRow>();
    for (const widget of widgets) {
        if (widget.Status === 'Active') {
            byId.set(widget.ID.toLowerCase(), widget);
        }
    }
    const options: CheckoutWidgetPickerOption[] = [];
    for (const dist of distributions) {
        const widget = byId.get(dist.CheckoutWidgetID.toLowerCase());
        if (!widget || dist.Status !== 'Active' || !IsValidCheckoutPageSlug(dist.Slug)) {
            continue;
        }
        const usability = AssessCheckoutWidgetUsability(widget.Configuration);
        options.push({
            WidgetID: widget.ID,
            WidgetName: widget.Name,
            DistributionID: dist.ID,
            Slug: dist.Slug,
            Status: dist.Status,
            ProductSummary: DescribeCheckoutWidgetProducts(ParseCheckoutWidgetProductSummary(widget.Configuration), productNames),
            Usable: usability.Usable,
            Issue: usability.Issue,
        });
    }
    return options.sort((a, b) => a.WidgetName.localeCompare(b.WidgetName) || a.Slug.localeCompare(b.Slug));
}

/** Case-insensitive match on widget name, distribution slug or product summary. */
export function FilterCheckoutWidgetOptions(options: readonly CheckoutWidgetPickerOption[], term: string): CheckoutWidgetPickerOption[] {
    const needle = term.trim().toLowerCase();
    if (!needle) {
        return [...options];
    }
    return options.filter(
        (o) => o.WidgetName.toLowerCase().includes(needle) || o.Slug.toLowerCase().includes(needle) || o.ProductSummary.toLowerCase().includes(needle),
    );
}

/** A fresh props object with defaults applied; never the caller's instance. */
export function NormalizeOrdersCheckoutPageWidgetProps(props: OrdersCheckoutPageWidgetProps | null | undefined): OrdersCheckoutPageWidgetProps {
    const root = typeof props?.CheckoutRootPath === 'string' ? props.CheckoutRootPath.trim() : '';
    return {
        WidgetSlug: typeof props?.WidgetSlug === 'string' ? props.WidgetSlug.trim() : '',
        Headline: typeof props?.Headline === 'string' ? props.Headline : '',
        Subheadline: typeof props?.Subheadline === 'string' ? props.Subheadline : '',
        ButtonLabel: typeof props?.ButtonLabel === 'string' ? props.ButtonLabel : '',
        CompactMode: props?.CompactMode === true,
        CheckoutRootPath: root || DEFAULT_CHECKOUT_ROOT_PATH,
    };
}

/** True when the slug would be accepted by the edge and the island: the shape, and not a reserved path segment. */
export function IsValidCheckoutPageSlug(slug: string | null | undefined): boolean {
    if (typeof slug !== 'string') {
        return false;
    }
    const value = slug.trim();
    return SLUG_PATTERN.test(value) && !CHECKOUT_PAGE_RESERVED_SLUGS.has(value.toLowerCase());
}

/** True when the root path would be accepted by the island. */
export function IsValidCheckoutRootPath(path: string | null | undefined): boolean {
    return typeof path === 'string' && ROOT_PATH_PATTERN.test(path.trim());
}

const WIDGET_FIELDS: ReadonlyArray<keyof CheckoutWidgetPickerRow> = ['ID', 'Name', 'Status', 'Configuration'];
const DISTRIBUTION_FIELDS: ReadonlyArray<keyof CheckoutDistributionPickerRow> = ['ID', 'CheckoutWidgetID', 'Slug', 'Status'];

/** The two batched reads: Active widgets and Active distributions. */
export function BuildCheckoutPickerViews(): RunViewParams[] {
    return [
        {
            EntityName: MJO_ENTITIES.CheckoutWidget,
            ExtraFilter: "Status = 'Active'",
            Fields: [...WIDGET_FIELDS],
            ResultType: 'simple',
        },
        {
            EntityName: MJO_ENTITIES.CheckoutWidgetDistribution,
            ExtraFilter: "Status = 'Active'",
            Fields: [...DISTRIBUTION_FIELDS],
            ResultType: 'simple',
        },
    ];
}

@RegisterClass(BaseAngularComponent, ORDERS_CHECKOUT_PAGE_WIDGET_CONFIG_CLASS)
@Component({
    selector: 'mjo-checkout-page-widget-config',
    standalone: true,
    imports: [CommonModule, MJButtonDirective],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <div class="mjo-cpw">
            <div class="mjo-cpw__header">
                <div class="mjo-cpw__title">
                    <i class="fa-solid fa-cart-shopping" aria-hidden="true"></i>
                    <span>Orders Checkout</span>
                </div>
                <button type="button" mjButton variant="outline" size="sm" (click)="Refresh()" [disabled]="IsLoading">
                    <i class="fa-solid fa-rotate" aria-hidden="true"></i>
                    Refresh
                </button>
            </div>

            <label class="mjo-cpw__label" for="mjo-cpw-search">Published checkout</label>
            <div class="mjo-cpw__search">
                <i class="fa-solid fa-magnifying-glass" aria-hidden="true"></i>
                <input
                    id="mjo-cpw-search"
                    type="search"
                    placeholder="Search by widget, slug or product"
                    [value]="SearchTerm"
                    (input)="OnSearch(InputValue($event))"
                />
            </div>

            @if (IsLoading) {
                <p class="mjo-cpw__state" role="status">
                    <i class="fa-solid fa-spinner fa-spin" aria-hidden="true"></i>
                    Loading published checkouts…
                </p>
            } @else if (ErrorMessage) {
                <p class="mjo-cpw__state mjo-cpw__state--error" role="alert">
                    <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                    {{ ErrorMessage }}
                </p>
            } @else if (FilteredOptions.length === 0) {
                <p class="mjo-cpw__state" role="status">
                    <i class="fa-solid fa-circle-info" aria-hidden="true"></i>
                    {{ Options.length === 0 ? 'No published checkout widgets yet. Publish a widget with an active distribution, or enter a slug below.' : 'No checkout matches that search.' }}
                </p>
            } @else {
                <div class="mjo-cpw__list" role="listbox" aria-label="Published checkouts">
                    @for (option of FilteredOptions; track option.DistributionID) {
                        <button
                            type="button"
                            class="mjo-cpw__card"
                            role="option"
                            [class.mjo-cpw__card--selected]="option.Slug === CurrentProps.WidgetSlug"
                            [class.mjo-cpw__card--unusable]="!option.Usable"
                            [attr.aria-selected]="option.Slug === CurrentProps.WidgetSlug"
                            [attr.aria-disabled]="!option.Usable || Readonly"
                            [disabled]="Readonly || !option.Usable"
                            (click)="SelectOption(option)"
                        >
                            <span class="mjo-cpw__card-name">{{ option.WidgetName }}</span>
                            <span class="mjo-cpw__badges">
                                <span class="mjo-cpw__badge">{{ option.Status }}</span>
                                @if (!option.Usable) {
                                    <span class="mjo-cpw__badge mjo-cpw__badge--warning">Not embeddable</span>
                                }
                            </span>
                            <span class="mjo-cpw__card-slug"><i class="fa-solid fa-link" aria-hidden="true"></i> {{ option.Slug }}</span>
                            <span class="mjo-cpw__card-product"><i class="fa-solid fa-tag" aria-hidden="true"></i> {{ option.ProductSummary }}</span>
                            @if (option.Issue) {
                                <span class="mjo-cpw__card-issue" role="note"><i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i> {{ option.Issue }}</span>
                            }
                        </button>
                    }
                </div>
            }

            <div class="mjo-cpw__fields">
                <label class="mjo-cpw__label" for="mjo-cpw-slug">Checkout widget slug</label>
                <input
                    id="mjo-cpw-slug"
                    type="text"
                    maxlength="128"
                    [value]="CurrentProps.WidgetSlug"
                    [readonly]="Readonly"
                    (input)="UpdateProp('WidgetSlug', InputValue($event))"
                />
                @if (CurrentProps.WidgetSlug && !SlugIsValid) {
                    <p class="mjo-cpw__hint mjo-cpw__hint--error" role="alert">Use letters, digits, dots, underscores and hyphens, and not a reserved path such as renew.</p>
                }

                <label class="mjo-cpw__label" for="mjo-cpw-headline">Headline</label>
                <input id="mjo-cpw-headline" type="text" maxlength="200" [value]="CurrentProps.Headline" [readonly]="Readonly" (input)="UpdateProp('Headline', InputValue($event))" />

                <label class="mjo-cpw__label" for="mjo-cpw-subheadline">Subheadline</label>
                <textarea id="mjo-cpw-subheadline" rows="2" maxlength="600" [value]="CurrentProps.Subheadline" [readonly]="Readonly" (input)="UpdateProp('Subheadline', InputValue($event))"></textarea>

                <label class="mjo-cpw__label" for="mjo-cpw-button">Button label</label>
                <input id="mjo-cpw-button" type="text" maxlength="80" [value]="CurrentProps.ButtonLabel" [readonly]="Readonly" (input)="UpdateProp('ButtonLabel', InputValue($event))" />

                <label class="mjo-cpw__toggle">
                    <input type="checkbox" [checked]="CurrentProps.CompactMode" [disabled]="Readonly" (change)="UpdateCompact(InputChecked($event))" />
                    Compact mode
                </label>

                <label class="mjo-cpw__label" for="mjo-cpw-root">Checkout root path</label>
                <input id="mjo-cpw-root" type="text" maxlength="128" [value]="CurrentProps.CheckoutRootPath" [readonly]="Readonly" (input)="UpdateProp('CheckoutRootPath', InputValue($event))" />
                @if (!RootPathIsValid) {
                    <p class="mjo-cpw__hint mjo-cpw__hint--error" role="alert">Use a root-relative path such as /checkout.</p>
                }
            </div>
        </div>
    `,
    styles: [
        `
            :host { display: block; }
            .mjo-cpw { display: grid; gap: var(--mj-space-2); color: var(--mj-text-primary); }
            .mjo-cpw__header { display: flex; align-items: center; justify-content: space-between; gap: var(--mj-space-2); }
            .mjo-cpw__title { display: flex; align-items: center; gap: var(--mj-space-2); font-weight: var(--mj-font-semibold); }
            .mjo-cpw__title i { color: var(--mj-brand-primary); }
            .mjo-cpw__label { font-size: var(--mj-text-sm); font-weight: var(--mj-font-semibold); color: var(--mj-text-secondary); }
            .mjo-cpw__search { display: flex; align-items: center; gap: var(--mj-space-2); border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-sm); padding: var(--mj-space-1) var(--mj-space-2); background: var(--mj-bg-surface); }
            .mjo-cpw__search i { color: var(--mj-text-muted); }
            .mjo-cpw__search input { flex: 1; border: 0; background: transparent; color: var(--mj-text-primary); font: inherit; }
            .mjo-cpw__state { margin: 0; display: flex; gap: var(--mj-space-2); align-items: center; font-size: var(--mj-text-sm); color: var(--mj-text-secondary); }
            .mjo-cpw__state--error { color: var(--mj-status-error-text); }
            .mjo-cpw__list { display: grid; gap: var(--mj-space-2); max-height: 20rem; overflow-y: auto; }
            .mjo-cpw__card { display: grid; grid-template-columns: 1fr auto; gap: var(--mj-space-1); text-align: left; padding: var(--mj-space-2) var(--mj-space-3); border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-md); background: var(--mj-bg-surface-card); color: var(--mj-text-primary); font: inherit; cursor: pointer; }
            .mjo-cpw__card:hover:not([disabled]) { background: var(--mj-bg-surface-hover); }
            .mjo-cpw__card:focus-visible { border-color: var(--mj-border-focus); }
            .mjo-cpw__card--selected { border-color: var(--mj-brand-primary); background: var(--mj-bg-surface-sunken); }
            .mjo-cpw__card[disabled] { cursor: default; }
            .mjo-cpw__card-name { font-weight: var(--mj-font-semibold); }
            .mjo-cpw__card-slug, .mjo-cpw__card-product { grid-column: 1 / -1; font-size: var(--mj-text-xs); color: var(--mj-text-secondary); }
            .mjo-cpw__card--unusable { border-style: dashed; }
            .mjo-cpw__card--unusable .mjo-cpw__card-name { color: var(--mj-text-secondary); }
            .mjo-cpw__card-issue { grid-column: 1 / -1; display: flex; gap: var(--mj-space-1); align-items: baseline; font-size: var(--mj-text-xs); color: var(--mj-status-warning-text); }
            .mjo-cpw__badges { display: flex; gap: var(--mj-space-1); align-self: start; justify-content: flex-end; flex-wrap: wrap; }
            .mjo-cpw__badge--warning { background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); border-color: var(--mj-status-warning-border); }
            .mjo-cpw__badge { align-self: start; font-size: var(--mj-text-xs); padding: 0 var(--mj-space-2); border-radius: var(--mj-radius-full); background: var(--mj-status-success-bg); color: var(--mj-status-success-text); border: 1px solid var(--mj-status-success-border); }
            .mjo-cpw__fields { display: grid; gap: var(--mj-space-1); padding-top: var(--mj-space-2); border-top: 1px solid var(--mj-border-subtle); }
            .mjo-cpw__fields input[type='text'], .mjo-cpw__fields textarea { width: 100%; box-sizing: border-box; padding: var(--mj-space-1) var(--mj-space-2); border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-sm); background: var(--mj-bg-surface); color: var(--mj-text-primary); font: inherit; }
            .mjo-cpw__toggle { display: flex; align-items: center; gap: var(--mj-space-2); font-size: var(--mj-text-sm); margin-top: var(--mj-space-1); }
            .mjo-cpw__hint { margin: 0; font-size: var(--mj-text-xs); color: var(--mj-text-muted); }
            .mjo-cpw__hint--error { color: var(--mj-status-error-text); }
        `,
    ],
})
export class OrdersCheckoutPageWidgetConfigComponent extends BaseAngularComponent implements OnInit {
    private readonly cdr = inject(ChangeDetectorRef);

    /** The block's current props, from the Page Composer. */
    @Input()
    public set Props(value: OrdersCheckoutPageWidgetProps | null | undefined) {
        this.CurrentProps = NormalizeOrdersCheckoutPageWidgetProps(value);
    }
    public get Props(): OrdersCheckoutPageWidgetProps {
        return this.CurrentProps;
    }

    /** When true, nothing can be selected or edited. */
    @Input() public Readonly = false;

    /** A fresh props object on every edit; the composer persists it. */
    @Output() public PropsChange = new EventEmitter<OrdersCheckoutPageWidgetProps>();

    public CurrentProps: OrdersCheckoutPageWidgetProps = NormalizeOrdersCheckoutPageWidgetProps(null);
    public Options: CheckoutWidgetPickerOption[] = [];
    public FilteredOptions: CheckoutWidgetPickerOption[] = [];
    public SearchTerm = '';
    public IsLoading = false;
    public ErrorMessage: string | null = null;

    private loadSequence = 0;

    public get SlugIsValid(): boolean {
        return IsValidCheckoutPageSlug(this.CurrentProps.WidgetSlug);
    }

    public get RootPathIsValid(): boolean {
        return IsValidCheckoutRootPath(this.CurrentProps.CheckoutRootPath);
    }

    public ngOnInit(): void {
        void this.Refresh();
    }

    /** Reloads the published checkouts. A newer load supersedes one still in flight. */
    public async Refresh(): Promise<void> {
        const sequence = ++this.loadSequence;
        this.IsLoading = true;
        this.ErrorMessage = null;
        this.cdr.markForCheck();
        try {
            const options = await this.loadOptions();
            if (sequence !== this.loadSequence) {
                return;
            }
            this.Options = options;
            this.FilteredOptions = FilterCheckoutWidgetOptions(options, this.SearchTerm);
        } catch (err) {
            if (sequence !== this.loadSequence) {
                return;
            }
            this.Options = [];
            this.FilteredOptions = [];
            this.ErrorMessage = err instanceof Error && err.message ? err.message : 'Could not load published checkouts.';
        } finally {
            if (sequence === this.loadSequence) {
                this.IsLoading = false;
                this.cdr.markForCheck();
            }
        }
    }

    public OnSearch(term: string): void {
        this.SearchTerm = term;
        this.FilteredOptions = FilterCheckoutWidgetOptions(this.Options, term);
        this.cdr.markForCheck();
    }

    public SelectOption(option: CheckoutWidgetPickerOption): void {
        if (this.Readonly || !option.Usable) {
            return;
        }
        this.emit({ ...this.CurrentProps, WidgetSlug: option.Slug });
    }

    public UpdateProp(key: 'WidgetSlug' | 'Headline' | 'Subheadline' | 'ButtonLabel' | 'CheckoutRootPath', value: string): void {
        if (this.Readonly) {
            return;
        }
        this.emit({ ...this.CurrentProps, [key]: key === 'WidgetSlug' ? value.trim() : value });
    }

    public UpdateCompact(value: boolean): void {
        if (this.Readonly) {
            return;
        }
        this.emit({ ...this.CurrentProps, CompactMode: value });
    }

    public InputValue(event: Event): string {
        const target = event.target;
        return target instanceof HTMLInputElement || target instanceof HTMLTextAreaElement ? target.value : '';
    }

    public InputChecked(event: Event): boolean {
        const target = event.target;
        return target instanceof HTMLInputElement ? target.checked : false;
    }

    private emit(next: OrdersCheckoutPageWidgetProps): void {
        this.CurrentProps = { ...next };
        this.PropsChange.emit({ ...next });
        this.cdr.markForCheck();
    }

    private get providerForReads(): IMetadataProvider {
        return this.Provider ?? Metadata.Provider;
    }

    private async loadOptions(): Promise<CheckoutWidgetPickerOption[]> {
        const provider = this.providerForReads;
        const rv = RunView.FromMetadataProvider(provider);
        const [widgetResult, distributionResult] = await rv.RunViews<CheckoutWidgetPickerRow | CheckoutDistributionPickerRow>(
            BuildCheckoutPickerViews(),
            provider.CurrentUser,
        );
        if (!widgetResult?.Success) {
            throw new Error(widgetResult?.ErrorMessage || 'Could not load checkout widgets.');
        }
        if (!distributionResult?.Success) {
            throw new Error(distributionResult?.ErrorMessage || 'Could not load checkout distributions.');
        }
        const widgets = (widgetResult.Results ?? []) as CheckoutWidgetPickerRow[];
        const distributions = (distributionResult.Results ?? []) as CheckoutDistributionPickerRow[];
        const productNames = await this.loadProductNames(widgets, provider);
        return BuildCheckoutWidgetOptions(widgets, distributions, productNames);
    }

    /**
     * Names for the products widgets reference without a `productName`, from the `OrdersEngine`
     * catalog (rule 1). A catalog this user cannot load (no permission, engine failure) yields no
     * names; the picker still lists every checkout, described by title, SKU or product count.
     */
    private async loadProductNames(widgets: readonly CheckoutWidgetPickerRow[], provider: IMetadataProvider): Promise<Map<string, string>> {
        const names = new Map<string, string>();
        const wanted = new Set<string>();
        for (const widget of widgets) {
            const summary = ParseCheckoutWidgetProductSummary(widget.Configuration);
            if (summary.ProductName) {
                continue;
            }
            for (const id of summary.ProductIDs) {
                wanted.add(id.toLowerCase());
            }
        }
        if (wanted.size === 0) {
            return names;
        }
        try {
            await LoadOrdersEngine(provider, provider.CurrentUser);
            for (const product of OrdersEngine.Instance.Products ?? []) {
                const id = product.ID.toLowerCase();
                if (wanted.has(id)) {
                    names.set(id, product.Name);
                }
            }
        } catch (err) {
            LogError(`[OrdersCheckoutPageWidgetConfig] Product names unavailable: ${err instanceof Error ? err.message : String(err)}`);
            names.clear();
        }
        return names;
    }
}

/** Tree-shaking anchor: referencing the class keeps its `@RegisterClass` in the bundle. */
export function LoadOrdersCheckoutPageWidgetConfig(): void {
    void OrdersCheckoutPageWidgetConfigComponent;
}
