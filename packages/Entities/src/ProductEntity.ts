/**
 * Shared Product subclass: a product takes its type's defaults when the type is chosen
 * (bc-aidp-next-golive#277).
 *
 * `ProductType` carries `DefaultRevenueRecognitionTypeID`, `DefaultSubscriptionTypeID` and
 * `DefaultIsTaxable`. Nothing copied them onto a new product, so `RevenueRecognitionTypeID` (NOT
 * NULL) refused the save until it was set by hand, and `SubscriptionTypeID` / `IsTaxable` saved null.
 *
 * Lives here rather than in the form so every caller gets it: the form, a Remote Operation, an
 * integration, a script.
 */
import {
    BaseEntity,
    type EntitySaveOptions,
    type FieldValueCollection,
    type IMetadataProvider,
    LogError,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import { mjBizAppsOrdersProductEntity, mjBizAppsOrdersProductTypeEntity } from './generated/entity_subclasses';
import { LoadOrdersEngine, OrdersEngine } from './pricing/OrdersEngine';
import { ResolveTaxability, type TaxabilityCategoryLevel } from './pricing/TaxResolver';

const ENTITY = 'MJ_BizApps_Orders: Products';
const PRODUCT_TYPE_ENTITY = 'MJ_BizApps_Orders: Product Types';

/** The product fields a product type supplies a default for. */
export type ProductDefaults = {
    RevenueRecognitionTypeID: string | null;
    SubscriptionTypeID: string | null;
    IsTaxable: boolean | null;
};

export const PRODUCT_DEFAULT_FIELDS = ['RevenueRecognitionTypeID', 'SubscriptionTypeID', 'IsTaxable'] as const;
export type ProductDefaultField = (typeof PRODUCT_DEFAULT_FIELDS)[number];

/** The lookups default resolution reads. `OrdersEngine` satisfies it. */
export type ProductDefaultsLookup = Pick<OrdersEngine, 'ProductTypeByID' | 'ProductCategoryByID' | 'CategoryChain'>;

/**
 * The defaults a product of this type, in this category, starts with. Null when the type is unknown.
 *
 * Taxability is the answer the taxability walk gives a product that says nothing itself — its
 * category chain, nearest first, then the type. The type's `DefaultIsTaxable` alone would stamp
 * "taxable" onto a product whose category is exempt.
 */
export function ResolveProductDefaults(
    lookup: ProductDefaultsLookup,
    productTypeID: string | null | undefined,
    productCategoryID: string | null | undefined,
): ProductDefaults | null {
    const type = lookup.ProductTypeByID(productTypeID);
    if (!type) return null;

    const chain: TaxabilityCategoryLevel[] = [];
    for (const id of lookup.CategoryChain(productCategoryID)) {
        const row = lookup.ProductCategoryByID(id);
        if (!row) break;
        chain.push({ ID: row.ID, DefaultIsTaxable: row.DefaultIsTaxable, DefaultTaxCategory: row.DefaultTaxCategory });
    }
    const taxability = ResolveTaxability(
        { IsTaxable: null, TaxCategory: null },
        chain,
        { DefaultIsTaxable: type.DefaultIsTaxable, DefaultTaxCategory: type.DefaultTaxCategory ?? null },
    );

    return {
        RevenueRecognitionTypeID: type.DefaultRevenueRecognitionTypeID?.trim() || null,
        SubscriptionTypeID: type.DefaultSubscriptionTypeID?.trim() || null,
        IsTaxable: taxability.IsTaxable,
    };
}

type DefaultValue = ProductDefaults[ProductDefaultField];

const isEmpty = (v: DefaultValue | undefined): boolean => v == null || (typeof v === 'string' && v.trim() === '');

const sameValue = (a: DefaultValue | undefined, b: DefaultValue | undefined): boolean => {
    if (isEmpty(a) && isEmpty(b)) return true;
    if (typeof a === 'string' && typeof b === 'string') return a.trim().toLowerCase() === b.trim().toLowerCase();
    return a === b;
};

/**
 * Which default fields to write, and with what.
 *
 * A field takes the new default when it is empty, or when it still holds the value this record
 * stamped earlier — i.e. it came from the previous type, not from the user. A value the user chose
 * is never overwritten. When the new type has no default for a field it stamped, the stamp is
 * cleared, so switching Subscription → Merchandise does not leave Annual Rolling behind.
 */
export function PlanProductDefaultWrites(
    current: ProductDefaults,
    stamped: Partial<ProductDefaults>,
    next: ProductDefaults,
): Partial<ProductDefaults> {
    const writes: Partial<ProductDefaults> = {};
    for (const field of PRODUCT_DEFAULT_FIELDS) {
        const stillStamped = field in stamped && sameValue(stamped[field], current[field]);
        if (!isEmpty(current[field]) && !stillStamped) continue;
        if (sameValue(current[field], next[field])) continue;
        (writes as Record<ProductDefaultField, DefaultValue>)[field] = next[field];
    }
    return writes;
}

/** Maximum hops allowed when walking a Product.SuccessorProductID edition chain. */
export const MAX_EDITION_CHAIN_HOPS = 200;

export interface ProductEditionNode {
    ID: string;
    Name?: string | null;
    EditionNumber?: number | null;
    SuccessorProductID?: string | null;
    SubscriptionTypeID?: string | null;
}

/**
 * Pure validation of a Product's `EditionNumber` and its `SuccessorProductID` chain (v1 B-1):
 *   1. `EditionNumber`, when set, must be a positive integer (> 0).
 *   2. A subscription product (`SubscriptionTypeID != null`) cannot carry an `EditionNumber`
 *      (prevents clashing with `RenewalPricing`'s successor walk).
 *   3. Walking `SuccessorProductID` from this product must never cycle and must not exceed 200 hops.
 *   4. Whenever both a product and its successor carry an `EditionNumber`, the successor's must be
 *      strictly greater.
 */
export function ValidateProductEditionChain(
    product: ProductEditionNode,
    lookupByID: (id: string) => ProductEditionNode | undefined,
    maxHops = MAX_EDITION_CHAIN_HOPS,
): string[] {
    const errors: string[] = [];
    if (product.EditionNumber != null) {
        if (!Number.isInteger(product.EditionNumber) || product.EditionNumber <= 0) {
            errors.push(`EditionNumber must be a positive integer (received ${product.EditionNumber}).`);
        }
        if (product.SubscriptionTypeID) {
            errors.push('A subscription product cannot set EditionNumber; edition chains are for physical fulfillable products.');
        }
    }

    if (!product.SuccessorProductID) return errors;

    const visited = new Set<string>([product.ID.toLowerCase()]);
    let current: ProductEditionNode = product;
    let hops = 0;

    while (current.SuccessorProductID) {
        hops++;
        if (hops > maxHops) {
            errors.push(`Product SuccessorProductID chain exceeds the maximum depth of ${maxHops} hops.`);
            break;
        }
        const nextId = current.SuccessorProductID.toLowerCase();
        if (visited.has(nextId)) {
            errors.push(`Cycle detected in Product SuccessorProductID chain involving '${current.SuccessorProductID}'.`);
            break;
        }
        visited.add(nextId);

        const next = lookupByID(current.SuccessorProductID);
        if (!next) break;

        if (current.EditionNumber != null && next.EditionNumber != null && next.EditionNumber <= current.EditionNumber) {
            errors.push(
                `Successor product '${next.Name ?? next.ID}' EditionNumber (${next.EditionNumber}) must be strictly greater than '${current.Name ?? current.ID}' (${current.EditionNumber}).`,
            );
            break;
        }
        current = next;
    }

    return errors;
}

@RegisterClass(BaseEntity, ENTITY)
export class ProductEntity extends mjBizAppsOrdersProductEntity {
    public override Validate(): ValidationResult {
        const result = super.Validate();
        const engine = OrdersEngine.Instance;
        const editionErrors = ValidateProductEditionChain(
            {
                ID: this.ID ?? '__unsaved__',
                Name: this.Name,
                EditionNumber: this.EditionNumber ?? null,
                SuccessorProductID: this.SuccessorProductID ?? null,
                SubscriptionTypeID: this.SubscriptionTypeID ?? null,
            },
            (id) => {
                if (!engine.Loaded) return undefined;
                const found = engine.ProductByID(id);
                if (!found) return undefined;
                return {
                    ID: found.ID,
                    Name: found.Name,
                    EditionNumber: found.EditionNumber ?? null,
                    SuccessorProductID: found.SuccessorProductID ?? null,
                    SubscriptionTypeID: found.SubscriptionTypeID ?? null,
                };
            },
        );
        for (const msg of editionErrors) {
            result.Success = false;
            result.Errors.push(new ValidationErrorInfo('EditionNumber', msg, this.EditionNumber, ValidationErrorType.Failure));
        }
        return result;
    }
    /** What this instance wrote from a type default, per field — the values it may replace later. */
    private stampedDefaults: Partial<ProductDefaults> = {};

    /**
     * Applies the defaults when the type or category changes. Form fields and the typed setters
     * both write through `Set`; loads do not (they use `SetMany`), so a loaded product is untouched.
     */
    public override Set(FieldName: string, Value: unknown): void {
        const watched = FieldName === 'ProductTypeID' || FieldName === 'ProductCategoryID';
        const before = watched ? this.Get(FieldName) : undefined;
        super.Set(FieldName, Value);
        if (watched && !sameValue(before as string | null, this.Get(FieldName) as string | null)) {
            this.applyTypeDefaults();
        }
    }

    /** A record created with `ProductTypeID` in `newValues` never passes through `Set`. */
    public override NewRecord(newValues?: FieldValueCollection): boolean {
        const created = super.NewRecord(newValues);
        if (created) this.applyTypeDefaults();
        return created;
    }

    /**
     * The same fill before a new product saves, after loading the engine — a caller whose engine
     * was not loaded when the type was set still saves with the type's defaults. Existing products
     * are not touched here: a null `IsTaxable` on a saved product is not this save's to change.
     *
     * Also clears `BaseEntity.ClearSubtypeLookupCache()` when an existing product's `ProductTypeID`
     * changes so `OrderLine`'s two-hop `SubtypeSelector` (`ProductID.ProductTypeID.OrderLineExtensionEntity`)
     * never serves a stale cached hop after a type change on MJ 6.1/6.2.
     */
    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const wasSaved = this.IsSaved;
        const productTypeDirty = Boolean(this.GetFieldByName('ProductTypeID')?.Dirty);
        if (!this.IsSaved) {
            try {
                await LoadOrdersEngine(this.ProviderToUse as unknown as IMetadataProvider, this.ContextCurrentUser);
                this.applyTypeDefaults();
            } catch (e) {
                LogError(`Product type defaults not applied — OrdersEngine unavailable: ${e}`);
            }
        }
        const saved = await super.Save(options);
        if (saved && wasSaved && productTypeDirty) {
            BaseEntity.ClearSubtypeLookupCache();
        }
        return saved;
    }

    /** Synchronous: reads the engine only when it is already loaded. */
    protected applyTypeDefaults(): void {
        const engine = OrdersEngine.Instance;
        if (!engine.Loaded) return;

        const next = ResolveProductDefaults(engine, this.ProductTypeID, this.ProductCategoryID);
        if (!next) return;

        const writes = PlanProductDefaultWrites(
            {
                RevenueRecognitionTypeID: this.RevenueRecognitionTypeID ?? null,
                SubscriptionTypeID: this.SubscriptionTypeID ?? null,
                IsTaxable: this.IsTaxable ?? null,
            },
            this.stampedDefaults,
            next,
        );
        if ('RevenueRecognitionTypeID' in writes) this.RevenueRecognitionTypeID = writes.RevenueRecognitionTypeID as string;
        if ('SubscriptionTypeID' in writes) this.SubscriptionTypeID = writes.SubscriptionTypeID ?? null;
        if ('IsTaxable' in writes) this.IsTaxable = writes.IsTaxable ?? null;
        this.stampedDefaults = { ...this.stampedDefaults, ...writes };
    }
}

/**
 * Shared ProductType subclass: clears `BaseEntity.ClearSubtypeLookupCache()` whenever a product
 * type's `OrderLineExtensionEntity` or `ProductExtensionEntity` changes so declarative
 * `SubtypeSelector` resolutions on `Product` and `OrderLine` refresh immediately without waiting
 * for a server restart.
 */
@RegisterClass(BaseEntity, PRODUCT_TYPE_ENTITY)
export class ProductTypeEntity extends mjBizAppsOrdersProductTypeEntity {
    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const extensionDirty =
            Boolean(this.GetFieldByName('OrderLineExtensionEntity')?.Dirty) ||
            Boolean(this.GetFieldByName('ProductExtensionEntity')?.Dirty);
        const saved = await super.Save(options);
        if (saved && extensionDirty) {
            BaseEntity.ClearSubtypeLookupCache();
        }
        return saved;
    }
}
