/**
 * @fileoverview `orders-product-edition-chain` — L2 standalone component visualizing & validating
 * a `Product.EditionNumber` + `Product.SuccessorProductID` edition series for Standing Orders.
 *
 * Follows `docs/ui-architecture.md` & Rule 1: reads cached `OrdersEngine.Instance.Products` and
 * `OrdersEngine.Instance.ProductPrices` with zero ad-hoc per-node queries.
 */
import { ChangeDetectionStrategy, ChangeDetectorRef, Component, Input, OnChanges, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { Metadata, type IMetadataProvider } from '@memberjunction/core';
import {
    LoadOrdersEngine,
    OrdersEngine,
    type mjBizAppsOrdersProductEntity,
    type mjBizAppsOrdersProductPriceEntity,
} from '@mj-biz-apps/orders-entities';

export interface ProductEditionNodeVM {
    ID: string;
    Name: string;
    SKU: string;
    EditionNumber: number | null;
    Status: string;
    AvailableFrom: Date | string | null;
    AvailableTo: Date | string | null;
    SuccessorProductID: string | null;
    UnitPrice: number | null;
    IsLatestActive: boolean;
    IsSuperseded: boolean;
}

export interface ProductEditionChainResult {
    Nodes: ProductEditionNodeVM[];
    Valid: boolean;
    ValidationMessage: string;
}

/** Walk `Product.SuccessorProductID` (cycle-safe, max 200 hops) and validate strictly increasing `EditionNumber`. */
export function BuildProductEditionChain(
    startProductId: string,
    products: readonly mjBizAppsOrdersProductEntity[],
    prices: readonly mjBizAppsOrdersProductPriceEntity[] = [],
): ProductEditionChainResult {
    const byId = new Map(products.map((p) => [p.ID.toLowerCase(), p]));
    const priceByProd = new Map<string, number>();
    for (const pr of prices) {
        if (!pr.ProductID) continue;
        const key = pr.ProductID.toLowerCase();
        if (!priceByProd.has(key) && pr.Amount != null) {
            priceByProd.set(key, Number(pr.Amount));
        }
    }

    const visited = new Set<string>();
    const raw: mjBizAppsOrdersProductEntity[] = [];
    // Walk backward to the earliest predecessor (cycle-safe) so opening Edition 2 or Edition 3
    // still shows the full edition series from Edition 1 forward.
    const predBySuccessor = new Map<string, mjBizAppsOrdersProductEntity>();
    for (const p of products) {
        if (p.SuccessorProductID) {
            predBySuccessor.set(p.SuccessorProductID.toLowerCase(), p);
        }
    }
    let root = byId.get(startProductId.toLowerCase()) ?? null;
    const backVisited = new Set<string>();
    while (root && backVisited.size < 200) {
        const key = root.ID.toLowerCase();
        if (backVisited.has(key)) break;
        backVisited.add(key);
        const pred = predBySuccessor.get(key);
        if (!pred || backVisited.has(pred.ID.toLowerCase())) break;
        root = pred;
    }
    let cursor = root;
    let valid = true;
    let msg = 'Strictly increasing EditionNumber chain verified (cycle-free).';

    while (cursor && raw.length < 200) {
        const key = cursor.ID.toLowerCase();
        if (visited.has(key)) {
            valid = false;
            msg = 'Cycle detected in Product.SuccessorProductID chain.';
            break;
        }
        visited.add(key);
        raw.push(cursor);
        cursor = cursor.SuccessorProductID ? (byId.get(cursor.SuccessorProductID.toLowerCase()) ?? null) : null;
    }

    for (let i = 1; i < raw.length; i++) {
        const prev = raw[i - 1].EditionNumber;
        const curr = raw[i].EditionNumber;
        if (prev != null && curr != null && curr <= prev) {
            valid = false;
            msg = `EditionNumber must strictly increase (${prev} -> ${curr}).`;
            break;
        }
    }

    const activeEditions = raw.filter((p) => p.Status === 'Active');
    const latestActiveId = activeEditions.length > 0 ? activeEditions[activeEditions.length - 1].ID.toLowerCase() : null;

    const nodes: ProductEditionNodeVM[] = raw.map((p) => {
        const isLatest = latestActiveId != null && p.ID.toLowerCase() === latestActiveId;
        return {
            ID: p.ID,
            Name: p.Name,
            SKU: p.SKU ?? '—',
            EditionNumber: p.EditionNumber ?? null,
            Status: p.Status,
            AvailableFrom: p.AvailableFrom ?? null,
            AvailableTo: p.AvailableTo ?? null,
            SuccessorProductID: p.SuccessorProductID ?? null,
            UnitPrice: priceByProd.get(p.ID.toLowerCase()) ?? null,
            IsLatestActive: isLatest,
            IsSuperseded: p.Status === 'Active' && !isLatest && Boolean(p.SuccessorProductID),
        };
    });

    return { Nodes: nodes, Valid: valid, ValidationMessage: msg };
}

@Component({
    selector: 'orders-product-edition-chain',
    standalone: true,
    imports: [CommonModule],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <section class="mjo-ec-card" data-testid="product-edition-chain">
            <header class="mjo-ec-head">
                <div>
                    <h2 class="mjo-ec-title">{{ SeriesTitle }}</h2>
                    <p class="mjo-ec-sub">
                        Standing Orders walk <code>Product.SuccessorProductID</code> with strictly increasing
                        <code>Product.EditionNumber</code> (max 200 hops, non-subscription physical editions).
                    </p>
                </div>
                <span class="mjo-ec-pill" [class.mjo-ec-pill--ok]="Chain.Valid" [class.mjo-ec-pill--err]="!Chain.Valid" data-testid="edition-chain-validation">
                    <i class="fa-solid" [class.fa-circle-check]="Chain.Valid" [class.fa-triangle-exclamation]="!Chain.Valid"></i>
                    {{ Chain.ValidationMessage }}
                </span>
            </header>

            <div class="mjo-ec-strip" data-testid="edition-chain-nodes">
                @for (node of Chain.Nodes; track node.ID; let last = $last) {
                    <article class="mjo-ec-node" [class.is-latest]="node.IsLatestActive" [attr.data-edition]="node.EditionNumber" data-testid="edition-node-card">
                        <div class="mjo-ec-node-top">
                            <span class="mjo-ec-ed-badge">Edition {{ node.EditionNumber ?? '—' }}</span>
                            @if (node.IsLatestActive) {
                                <span class="mjo-ec-pill mjo-ec-pill--ok">Latest Active</span>
                            } @else if (node.IsSuperseded) {
                                <span class="mjo-ec-pill mjo-ec-pill--muted">Superseded</span>
                            } @else {
                                <span class="mjo-ec-pill mjo-ec-pill--warn">{{ node.Status }}</span>
                            }
                        </div>

                        <h3 class="mjo-ec-node-name">{{ node.Name }}</h3>
                        <div class="mjo-ec-node-sku">{{ node.SKU }}</div>

                        <dl class="mjo-ec-kv">
                            <div>
                                <dt>Catalog Price</dt>
                                <dd>{{ node.UnitPrice != null ? FormatMoney(node.UnitPrice) : '—' }}</dd>
                            </div>
                            <div>
                                <dt>Available Window</dt>
                                <dd>{{ FormatDate(node.AvailableFrom) }} → {{ FormatDate(node.AvailableTo) }}</dd>
                            </div>
                            <div>
                                <dt>Successor Link</dt>
                                <dd>{{ node.SuccessorProductID ? 'Linked → Ed. ' + ((node.EditionNumber ?? 0) + 1) : 'Head of Series (NULL)' }}</dd>
                            </div>
                        </dl>
                    </article>

                    @if (!last) {
                        <div class="mjo-ec-arrow" aria-hidden="true">
                            <i class="fa-solid fa-arrow-right-long"></i>
                            <span>SuccessorProductID</span>
                        </div>
                    }
                }
            </div>
        </section>
    `,
    styles: [
        `
            .mjo-ec-card {
                background: var(--mj-bg-surface-card, var(--mj-bg-surface));
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-lg, 12px);
                padding: var(--mj-space-4, 16px) var(--mj-space-5, 20px);
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-4, 16px);
                color: var(--mj-text-primary);
            }
            .mjo-ec-head {
                display: flex;
                justify-content: space-between;
                align-items: flex-start;
                gap: 12px;
                flex-wrap: wrap;
                border-bottom: 1px solid var(--mj-border-subtle);
                padding-bottom: 12px;
            }
            .mjo-ec-title {
                margin: 0;
                font-size: var(--mj-text-lg, 18px);
                font-weight: 700;
            }
            .mjo-ec-sub {
                margin: 4px 0 0;
                font-size: 12px;
                color: var(--mj-text-muted);
            }
            .mjo-ec-pill {
                display: inline-flex;
                align-items: center;
                gap: 5px;
                padding: 3px 10px;
                border-radius: 999px;
                font-size: 11px;
                font-weight: 600;
            }
            .mjo-ec-pill--ok {
                background: var(--mj-status-success-bg, #ecfdf5);
                color: var(--mj-status-success-text, #047857);
                border: 1px solid var(--mj-status-success-border, #a7f3d0);
            }
            .mjo-ec-pill--warn {
                background: var(--mj-status-warning-bg, #fffbeb);
                color: var(--mj-status-warning-text, #b45309);
                border: 1px solid var(--mj-status-warning-border, #fde68a);
            }
            .mjo-ec-pill--err {
                background: var(--mj-status-error-bg, #fef2f2);
                color: var(--mj-status-error-text, #b91c1c);
                border: 1px solid var(--mj-status-error-border, #fecaca);
            }
            .mjo-ec-pill--muted {
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-secondary);
                border: 1px solid var(--mj-border-subtle);
            }
            .mjo-ec-strip {
                display: flex;
                align-items: stretch;
                gap: 8px;
                overflow-x: auto;
                padding-bottom: 4px;
            }
            .mjo-ec-node {
                flex: 1 1 0;
                min-width: 195px;
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md, 8px);
                padding: 12px 14px;
                background: var(--mj-bg-surface);
                display: flex;
                flex-direction: column;
                gap: 6px;
            }
            .mjo-ec-node.is-latest {
                border-color: var(--mj-brand-primary, #2563eb);
                box-shadow: 0 0 0 1px var(--mj-brand-primary, #2563eb);
            }
            .mjo-ec-node-top {
                display: flex;
                justify-content: space-between;
                align-items: center;
                gap: 8px;
            }
            .mjo-ec-ed-badge {
                padding: 3px 8px;
                border-radius: 6px;
                font-size: 11px;
                font-weight: 700;
                background: var(--mj-status-info-bg, #eff6ff);
                color: var(--mj-brand-primary, #1d4ed8);
            }
            .mjo-ec-node-name {
                margin: 0;
                font-size: 14px;
                font-weight: 700;
            }
            .mjo-ec-node-sku {
                font-family: var(--mj-font-family-mono, monospace);
                font-size: 11px;
                color: var(--mj-text-muted);
            }
            .mjo-ec-kv {
                margin: 4px 0 0;
                padding-top: 8px;
                border-top: 1px solid var(--mj-border-subtle);
                display: flex;
                flex-direction: column;
                gap: 6px;
            }
            .mjo-ec-kv > div {
                display: flex;
                justify-content: space-between;
                gap: 8px;
                font-size: 12px;
            }
            .mjo-ec-kv dt {
                color: var(--mj-text-muted);
            }
            .mjo-ec-kv dd {
                margin: 0;
                font-weight: 600;
                color: var(--mj-text-primary);
            }
            .mjo-ec-arrow {
                display: flex;
                flex-direction: column;
                align-items: center;
                justify-content: center;
                gap: 3px;
                color: var(--mj-brand-primary, #2563eb);
                font-size: 14px;
                flex: 0 0 auto;
                padding: 0 2px;
            }
            .mjo-ec-arrow span {
                font-size: 9px;
                font-family: var(--mj-font-family-mono, monospace);
                color: var(--mj-text-muted);
            }
        `,
    ],
})
export class BizAppsProductEditionChainComponent implements OnInit, OnChanges {
    private readonly cdr = inject(ChangeDetectorRef);

    @Input() RootProductID = '';
    @Input() SeriesTitle = 'Product Edition Series (EditionNumber + SuccessorProductID)';
    @Input() Provider: IMetadataProvider | null = null;
    @Input() ProductsInput: readonly mjBizAppsOrdersProductEntity[] | null = null;
    @Input() PricesInput: readonly mjBizAppsOrdersProductPriceEntity[] | null = null;

    public Chain: ProductEditionChainResult = {
        Nodes: [],
        Valid: true,
        ValidationMessage: 'No editions loaded.',
    };

    public async ngOnInit(): Promise<void> {
        if (!this.ProductsInput) {
            const provider = this.Provider ?? Metadata.Provider;
            if (provider) {
                await LoadOrdersEngine(provider, provider.CurrentUser);
            }
        }
        this.rebuild();
    }

    public ngOnChanges(): void {
        this.rebuild();
    }

    private rebuild(): void {
        const products = this.ProductsInput ?? OrdersEngine.Instance.Products ?? [];
        const prices = this.PricesInput ?? OrdersEngine.Instance.ProductPrices ?? [];
        this.Chain = this.RootProductID
            ? BuildProductEditionChain(this.RootProductID, products, prices)
            : { Nodes: [], Valid: true, ValidationMessage: 'Select a series product.' };
        this.cdr.markForCheck();
    }

    public FormatMoney(amount: number): string {
        return `$${Number(amount).toFixed(2)}`;
    }

    public FormatDate(val: Date | string | null | undefined): string {
        if (!val) return 'Open';
        const d = val instanceof Date ? val : new Date(val);
        return Number.isNaN(d.getTime()) ? 'Open' : d.toISOString().slice(0, 10);
    }
}
