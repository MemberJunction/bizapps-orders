/**
 * @fileoverview `OrderLineEntity` — shared entity subclass for Order Lines.
 *
 * @module @mj-biz-apps/orders-entities
 */
import {
    BaseEntity,
    EntitySavePlan,
    Metadata,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
    type IMetadataProvider,
    type UserInfo,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import { mjBizAppsOrdersOrderLineEntity } from './generated/entity_subclasses';
import { OrderLineExtensionCompanion } from './OrderLineExtensionCompanion';
import { ORDER_LINE_MONEY_FIELDS, ORDER_LINE_SERVICE_PERIOD_FIELDS } from './booked-money';
import { anyFieldIsDirty } from './field-dirty';
import { BuildLinePriceContext, PickedUndecidedBand } from './pricing/linePriceContext';
import {
    isEnginePrice,
    isNamedListPick,
    priceOverrideCatalogInstalled,
    userPriceOverrideKind,
} from './pricing/priceOverride';
import { ListApplicablePrices, PriceResolutionError, ResolvePrice, RevenueBandRequiredError } from './pricing/PriceResolver';

@RegisterClass(BaseEntity, 'MJ_BizApps_Orders: Order Lines')
export class OrderLineEntity extends mjBizAppsOrdersOrderLineEntity {
    /**
     * Extension entity (e.g. `EventOrderLine`) companion riding with this line.
     */
    public readonly Extension = this.RegisterCompanion(new OrderLineExtensionCompanion(this));

    /**
     * A line is deleted as ONE record; the server's line delete takes its choices.
     *
     * The generated class declares `Choices` with `OnRemove: 'delete'`, so MJ's plan puts every LOADED
     * choice ahead of the line: in the browser one mutation per choice, not atomically. On the server
     * every delete of a saved line clears its Order Line Choices by query first (`OrderLineDependents.ts`,
     * the same list for a line deleted on its own, removed from its order, or deleted with it), so a
     * loaded collection would then delete those rows a second time. The plan leaves them out on both
     * tiers, as `OrderHeaderEntity.BuildDeletePlan` does for the order's children; the extension leg
     * (an `EventOrderLine`) stays where MJ put it.
     */
    protected override BuildDeletePlan(): EntitySavePlan {
        const ownedByServerDelete = new Set<unknown>([...this.Choices.Items, ...this.Choices.Removed]);
        const plan = new EntitySavePlan(this);
        for (const node of super.BuildDeletePlan().Nodes) {
            if (!ownedByServerDelete.has(node.Entity)) plan.Add(node);
        }
        return plan;
    }

    /**
     * True when any of the named fields has unsaved changes. See {@link anyFieldIsDirty}.
     */
    public FieldIsDirty(...fieldNames: string[]): boolean {
        return anyFieldIsDirty(this, fieldNames);
    }

    /**
     * Runs validation on this line and fans out to the extension companion.
     */
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override Validate(): ValidationResult {
        const result = super.Validate();
        this.Extension.Validate(result);
        this.refuseBookedMoneyEdits(result);
        this.refuseBackwardsServicePeriod(result);
        return result;
    }

    /**
     * `CK_OrderLine_ServicePeriod` refuses an end before the start too, but as a raw constraint error
     * at save that names neither the line nor the fix. Said here, it reaches the screen as a message.
     */
    private refuseBackwardsServicePeriod(result: ValidationResult): void {
        const start = this.ServicePeriodStart ? new Date(this.ServicePeriodStart).getTime() : NaN;
        const end = this.ServicePeriodEnd ? new Date(this.ServicePeriodEnd).getTime() : NaN;
        if (Number.isNaN(start) || Number.isNaN(end) || end >= start) return;
        result.Success = false;
        result.Errors.push(
            new ValidationErrorInfo(
                'ServicePeriodEnd',
                'Service period end date must be on or after the start date.',
                this.ServicePeriodEnd,
                ValidationErrorType.Failure,
            ),
        );
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        await this.assertPriceOverride(result);
        return result;
    }

    /**
     * A stated UnitPrice / ProductPriceID that is not the engine result needs
     * OverrideList (named pick) or OverrideAny (typed amount). Skip when the
     * authorization catalog is not synced, and when money fields did not change.
     */
    private async assertPriceOverride(result: ValidationResult): Promise<void> {
        const priceDirty = this.FieldIsDirty('UnitPrice', 'ProductPriceID');
        if (this.IsSaved && !priceDirty) return;
        if (!this.ProductID) return;

        const provider = this.ProviderToUse as unknown as IMetadataProvider | undefined;
        const user = (this.ContextCurrentUser ?? new Metadata().CurrentUser) as UserInfo | null;
        if (!provider || !user) return;
        if (!priceOverrideCatalogInstalled(provider)) return;

        const stated = this.FieldIsDirty('UnitPrice') || (this.UnitPrice ?? 0) > 0;
        if (!stated && !this.ProductPriceID) return;

        try {
            const ctx = await BuildLinePriceContext(this, provider, user);
            if (!ctx) return;

            const engine = await ResolvePrice(ctx, provider, user);
            if (engine && isEnginePrice(this, engine)) return;

            const kind = userPriceOverrideKind(user, provider);
            if (kind === 'any') return;
            if (kind === 'list' && engine) {
                const applicable = await ListApplicablePrices(ctx, provider, user);
                if (isNamedListPick(this, applicable)) return;
                result.Success = false;
                result.Errors.push(
                    new ValidationErrorInfo(
                        'ProductPriceID',
                        'This line uses a price that is not one of the named applicable prices. OverrideList lets you pick another named price; typing an amount needs OverrideAny.',
                        this.ProductPriceID,
                        ValidationErrorType.Failure,
                    ),
                );
                return;
            }
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'UnitPrice',
                    engine
                        ? `This price differs from the standard price (${engine.PriceName ?? engine.ProductPriceID} · ${engine.UnitPrice}). You don't have permission to override prices.`
                        : "This product has no standard price, and you don't have permission to enter a custom price.",
                    this.UnitPrice,
                    ValidationErrorType.Failure,
                ),
            );
        } catch (err) {
            if (err instanceof RevenueBandRequiredError) {
                // The buyer's revenue is unknown, so the band is the rep's to choose; any band is
                // allowed without a grant. Anything else still needs OverrideAny.
                try {
                    const ctx = await BuildLinePriceContext(this, provider, user);
                    const applicable = ctx ? await ListApplicablePrices(ctx, provider, user) : [];
                    if (PickedUndecidedBand(this, applicable)) return;
                } catch {
                    // Fall through to the refusal below.
                }
            }
            if (err instanceof PriceResolutionError) {
                if (userPriceOverrideKind(user, provider) === 'any') return;
                result.Success = false;
                result.Errors.push(
                    new ValidationErrorInfo(
                        'UnitPrice',
                        err.message,
                        this.UnitPrice,
                        ValidationErrorType.Failure,
                    ),
                );
            }
            // Unreadable provider / missing metadata: leave the line to the confirm-path resolver.
        }
    }

    /**
     * Whether this save is Orders' own re-dating of a booked line's service period: a subscription
     * term amendment that moves the term and then the line with it (golive #391).
     *
     * False here, on every tier. Only the server subclass can answer true, and only for an object its
     * own amendment code sanctioned, so a client that set a flag on its own object is still refused.
     * The sanction covers the two date columns and nothing else; the money stays frozen. Trigger 51003
     * is the backstop: it lets a booked line's dates change only to one of its own terms' windows.
     */
    protected BookedServicePeriodChangeSanctioned(): boolean {
        return false;
    }

    /**
     * A line that already carries its booking journal cannot change quantity,
     * price or service period. New lines on a booked order are refused on the
     * header (graph save) and again in the server subclass (standalone save).
     */
    private refuseBookedMoneyEdits(result: ValidationResult): void {
        if (!this.JournalEntryID) return;
        const redating = this.BookedServicePeriodChangeSanctioned();
        const dirty = ORDER_LINE_MONEY_FIELDS.filter(
            (name) => this.FieldIsDirty(name) && !(redating && ORDER_LINE_SERVICE_PERIOD_FIELDS.includes(name)),
        );
        if (dirty.length === 0) return;
        result.Success = false;
        result.Errors.push(
            new ValidationErrorInfo(
                dirty[0],
                `This line is booked — it cannot change ${dirty.join(', ')}. ` +
                    `Voiding the order is how booked money is undone.`,
                this.GetFieldByName(dirty[0])?.Value,
                ValidationErrorType.Failure,
            ),
        );
    }
}
