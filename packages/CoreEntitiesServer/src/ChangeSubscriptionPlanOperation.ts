/**
 * @fileoverview `Orders.ChangeSubscriptionPlan` — upgrade or downgrade a subscription to another band (bc-aidp-next-golive#319).
 *
 * MODES:
 *   - `NextTerm` (default): moves the existing subscription onto `NewProductID` (and optionally its
 *     `SubscriptionTypeID` when `AdoptProductType` is true) so the next renewal books on the new
 *     band while preserving every historical `SubscriptionTerm` row untouched.
 *   - `Immediate`: mid-term upgrade or downgrade with exact Decimal.js proration via
 *     `calculateSubscriptionProration`. Computes `UnusedCredit` for the remaining days on the old
 *     band and `NewBandCharge` for the remaining days on the new band (`NetAdjustment = NewBandCharge - UnusedCredit`),
 *     creates the successor subscription linked via `MigratesFromSubscriptionID` ↔ `MigratesToSubscriptionID`
 *     with `StartDate = effectiveDate`, and transitions the old subscription to `Status = 'Migrated'`
 *     with `EndDate = effectiveDate - 1 day` so full subscription history is preserved.
 *
 * CONNECTS TO:
 *   CONTRACT: @mj-biz-apps/orders-entities (change-subscription-plan-operation.ts)
 *   MATH:     @mj-biz-apps/orders-entities (financial/subscription-proration.ts)
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { BaseRemotableOperation, RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    calculateSubscriptionProration,
    OrdersChangeSubscriptionPlanOperation as OrdersChangeSubscriptionPlanOperationBase,
    Today,
    ToISODate,
    type mjBizAppsOrdersSubscriptionEntity,
    type OrdersChangeSubscriptionPlanInput,
    type OrdersChangeSubscriptionPlanOutput,
    type OrdersChangeSubscriptionPlanResultCode,
    type PlanChangeMode,
    type PlanChangeProrationBreakdown,
    type ProrationConvention,
} from '@mj-biz-apps/orders-entities';
import { CalendarDayOrToday } from './calendar-day.js';
import { RequireOptionalDay, RequireUUID } from './sql-guards.js';

const SUBSCRIPTION_ENTITY = 'MJ_BizApps_Orders: Subscriptions';
const SUBSCRIPTION_TERM_ENTITY = 'MJ_BizApps_Orders: Subscription Terms';
const PRODUCT_ENTITY = 'MJ_BizApps_Orders: Products';
const PRODUCT_PRICE_ENTITY = 'MJ_BizApps_Orders: Product Prices';

interface ProductRow {
    ID: string;
    Name: string;
    Status: string;
    CompanyID: string | null;
    SubscriptionTypeID: string | null;
}

interface TermRow {
    ID: string;
    StartDate: Date | string;
    EndDate: Date | string;
    Amount: number | string;
    Status: string;
    TermNumber: number;
}

interface ProductPriceRow {
    ID: string;
    Amount: number | string;
    Status: string;
    Priority: number | null;
}

function addDaysISO(isoDay: string, deltaDays: number): string {
    const d = new Date(`${isoDay}T00:00:00.000Z`);
    d.setUTCDate(d.getUTCDate() + deltaDays);
    return d.toISOString().slice(0, 10);
}

@RegisterClass(BaseRemotableOperation, 'Orders.ChangeSubscriptionPlan')
export class ChangeSubscriptionPlanOperation extends OrdersChangeSubscriptionPlanOperationBase {
    protected async InternalExecute(
        input: OrdersChangeSubscriptionPlanInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersChangeSubscriptionPlanOutput> {
        const mode: PlanChangeMode = input?.Mode === 'Immediate' ? 'Immediate' : 'NextTerm';
        const fail = (ResultCode: OrdersChangeSubscriptionPlanResultCode, Message: string): OrdersChangeSubscriptionPlanOutput => ({
            Success: false,
            ResultCode,
            Message,
            Mode: mode,
        });

        let subscriptionID: string;
        let newProductID: string;
        let requestedEffectiveDate: string | null;
        try {
            if (!input?.SubscriptionID) return fail('ERROR', 'SubscriptionID is required.');
            if (!input?.NewProductID) return fail('ERROR', 'NewProductID is required.');
            subscriptionID = RequireUUID(input.SubscriptionID, 'SubscriptionID');
            newProductID = RequireUUID(input.NewProductID, 'NewProductID');
            requestedEffectiveDate = ToISODate(RequireOptionalDay(input.EffectiveDate, 'EffectiveDate'));
        } catch (err) {
            return fail('ERROR', err instanceof Error ? err.message : String(err));
        }

        const sub = await provider.GetEntityObject<mjBizAppsOrdersSubscriptionEntity>(SUBSCRIPTION_ENTITY, user);
        const loaded = await sub.Load(subscriptionID);
        if (!loaded) {
            return fail('NOT_FOUND', `Subscription ${subscriptionID} was not found.`);
        }
        if (sub.Status !== 'Active' && sub.Status !== 'Trialing') {
            return fail(
                'INVALID_STATUS',
                `Subscription ${sub.SubscriptionNumber ?? sub.ID} has status '${sub.Status}'. Only Active or Trialing subscriptions can change plans.`,
            );
        }
        if (String(sub.ProductID).toLowerCase() === newProductID.toLowerCase()) {
            return {
                Success: true,
                ResultCode: 'UNCHANGED',
                Message: `Subscription ${sub.SubscriptionNumber ?? sub.ID} is already on the requested product.`,
                Mode: mode,
                OldSubscriptionID: sub.ID,
                OldSubscriptionNumber: sub.SubscriptionNumber ?? null,
                PreviousProductID: sub.ProductID,
                NewProductID: sub.ProductID,
                TypeMoved: false,
                Proration: null,
            };
        }

        const rv = new RunView(provider as unknown as IRunViewProvider);
        const [oldProdRes, newProdRes, termsRes, pricesRes] = await rv.RunViews([
            {
                EntityName: PRODUCT_ENTITY,
                ExtraFilter: `ID='${RequireUUID(sub.ProductID, 'CurrentProductID')}'`,
                Fields: ['ID', 'Name', 'Status', 'CompanyID', 'SubscriptionTypeID'],
                ResultType: 'simple',
            },
            {
                EntityName: PRODUCT_ENTITY,
                ExtraFilter: `ID='${newProductID}'`,
                Fields: ['ID', 'Name', 'Status', 'CompanyID', 'SubscriptionTypeID'],
                ResultType: 'simple',
            },
            {
                EntityName: SUBSCRIPTION_TERM_ENTITY,
                ExtraFilter: `SubscriptionID='${subscriptionID}' AND Status IN ('Active','Scheduled')`,
                OrderBy: 'TermNumber DESC',
                ResultType: 'simple',
                Fields: ['ID', 'StartDate', 'EndDate', 'Amount', 'Status', 'TermNumber'],
            },
            {
                EntityName: PRODUCT_PRICE_ENTITY,
                ExtraFilter: `ProductID='${newProductID}' AND Status='Active'`,
                OrderBy: 'Priority ASC',
                ResultType: 'simple',
                Fields: ['ID', 'Amount', 'Status', 'Priority'],
            },
        ], user);

        const oldProduct = (oldProdRes.Success ? (oldProdRes.Results?.[0] as ProductRow | undefined) : undefined) ?? null;
        const newProduct = (newProdRes.Success ? (newProdRes.Results?.[0] as ProductRow | undefined) : undefined) ?? null;

        if (!newProduct) {
            return fail('INVALID_PRODUCT', `Product ${newProductID} was not found.`);
        }
        if (String(newProduct.Status).toLowerCase() !== 'active') {
            return fail('INVALID_PRODUCT', `${newProduct.Name} is '${newProduct.Status}', not Active.`);
        }
        if (!newProduct.SubscriptionTypeID) {
            return fail('INVALID_PRODUCT', `${newProduct.Name} is not a subscription product (no SubscriptionTypeID).`);
        }

        const typeDiffers = String(sub.SubscriptionTypeID).toLowerCase() !== String(newProduct.SubscriptionTypeID).toLowerCase();
        if (typeDiffers && !input.AdoptProductType) {
            return fail(
                'TYPE_MISMATCH',
                `${newProduct.Name} uses a different subscription type than ${sub.SubscriptionNumber ?? sub.ID}. Pass AdoptProductType: true to move the subscription type as well.`,
            );
        }

        // NextTerm mode: update ProductID (and optionally SubscriptionTypeID) in place so next renewal books on the new band.
        if (mode === 'NextTerm') {
            const previousProductID = sub.ProductID;
            if (input.Preview) {
                return {
                    Success: true,
                    ResultCode: 'PREVIEWED',
                    Message: `Preview: ${sub.SubscriptionNumber ?? sub.ID} will switch from ${oldProduct?.Name ?? previousProductID} to ${newProduct.Name} at next renewal.`,
                    Mode: mode,
                    OldSubscriptionID: sub.ID,
                    OldSubscriptionNumber: sub.SubscriptionNumber ?? null,
                    NewSubscriptionID: sub.ID,
                    NewSubscriptionNumber: sub.SubscriptionNumber ?? null,
                    PreviousProductID: previousProductID,
                    PreviousProductName: oldProduct?.Name ?? null,
                    NewProductID: newProduct.ID,
                    NewProductName: newProduct.Name,
                    TypeMoved: typeDiffers,
                    Proration: null,
                };
            }

            sub.ProductID = newProduct.ID;
            if (typeDiffers && input.AdoptProductType) {
                sub.SubscriptionTypeID = newProduct.SubscriptionTypeID;
            }
            const saved = await sub.Save();
            if (!saved) {
                return fail('ERROR', sub.LatestResult?.CompleteMessage || `Could not save plan change on ${sub.SubscriptionNumber ?? sub.ID}.`);
            }

            return {
                Success: true,
                ResultCode: 'CHANGED',
                Message: `${sub.SubscriptionNumber ?? sub.ID} moved from ${oldProduct?.Name ?? previousProductID} to ${newProduct.Name} for next renewal.`,
                Mode: mode,
                OldSubscriptionID: sub.ID,
                OldSubscriptionNumber: sub.SubscriptionNumber ?? null,
                NewSubscriptionID: sub.ID,
                NewSubscriptionNumber: sub.SubscriptionNumber ?? null,
                PreviousProductID: previousProductID,
                PreviousProductName: oldProduct?.Name ?? null,
                NewProductID: newProduct.ID,
                NewProductName: newProduct.Name,
                TypeMoved: typeDiffers,
                Proration: null,
            };
        }

        // Immediate mode: mid-term band change with exact Decimal.js proration and Migrated -> successor linkage.
        const activeTerm = (termsRes.Success ? (termsRes.Results?.[0] as TermRow | undefined) : undefined) ?? null;
        const termStart = ToISODate(activeTerm?.StartDate ?? sub.StartDate);
        const termEnd = ToISODate(activeTerm?.EndDate ?? sub.EndDate);
        if (!termStart || !termEnd) {
            return fail('INVALID_DATE', `Subscription ${sub.SubscriptionNumber ?? sub.ID} has no active term dates to prorate against.`);
        }

        const todayObj = await CalendarDayOrToday(null, provider, user);
        const effectiveDate = requestedEffectiveDate ?? ToISODate(todayObj) ?? Today();
        if (effectiveDate < termStart || effectiveDate > termEnd) {
            return fail(
                'INVALID_DATE',
                `EffectiveDate (${effectiveDate}) must fall within the current term (${termStart} to ${termEnd}).`,
            );
        }

        const currentBandAmount =
            input.CurrentBandAmount != null
                ? Number(input.CurrentBandAmount)
                : activeTerm?.Amount != null
                    ? Number(activeTerm.Amount)
                    : 0;
        const activePriceRow = (pricesRes.Success ? (pricesRes.Results?.[0] as ProductPriceRow | undefined) : undefined) ?? null;
        const newBandAmount =
            input.NewBandAmount != null
                ? Number(input.NewBandAmount)
                : activePriceRow?.Amount != null
                    ? Number(activePriceRow.Amount)
                    : 0;

        if (!Number.isFinite(currentBandAmount) || currentBandAmount < 0 || !Number.isFinite(newBandAmount) || newBandAmount < 0) {
            return fail('ERROR', 'CurrentBandAmount and NewBandAmount must be non-negative numbers.');
        }

        const convention: ProrationConvention = input.ProrationConvention ?? 'daily-actual';
        const direction: PlanChangeProrationBreakdown['Direction'] =
            newBandAmount > currentBandAmount ? 'Upgrade' : newBandAmount < currentBandAmount ? 'Downgrade' : 'Lateral';
        const changeType = direction === 'Downgrade' ? 'downgrade' : 'upgrade';

        const prorationResult = calculateSubscriptionProration({
            changeType,
            convention,
            termStart,
            termEnd,
            effectiveDate,
            oldTermPrice: currentBandAmount,
            newTermPrice: newBandAmount,
        });

        const proration: PlanChangeProrationBreakdown = {
            EffectiveDate: effectiveDate,
            TermStart: termStart,
            TermEnd: termEnd,
            Convention: convention,
            RemainingFraction: prorationResult.exact.prorationFactor,
            CurrentBandAmount: prorationResult.oldTermPrice,
            NewBandAmount: prorationResult.newTermPrice,
            UnusedCredit: prorationResult.unusedOldCredit,
            NewBandCharge: prorationResult.proratedNewCharge,
            NetAdjustment: prorationResult.netAmountDue,
            Direction: direction,
        };

        if (input.Preview) {
            return {
                Success: true,
                ResultCode: 'PREVIEWED',
                Message: `Preview (${direction}): change ${sub.SubscriptionNumber ?? sub.ID} from ${oldProduct?.Name ?? sub.ProductID} to ${newProduct.Name} effective ${effectiveDate}. Net adjustment: ${proration.NetAdjustment.toFixed(2)}.`,
                Mode: mode,
                OldSubscriptionID: sub.ID,
                OldSubscriptionNumber: sub.SubscriptionNumber ?? null,
                NewSubscriptionID: null,
                NewSubscriptionNumber: null,
                PreviousProductID: sub.ProductID,
                PreviousProductName: oldProduct?.Name ?? null,
                NewProductID: newProduct.ID,
                NewProductName: newProduct.Name,
                TypeMoved: typeDiffers,
                Proration: proration,
            };
        }

        // Create successor subscription linked to the old subscription via MigratesFromSubscriptionID.
        const successor = await provider.GetEntityObject<mjBizAppsOrdersSubscriptionEntity>(SUBSCRIPTION_ENTITY, user);
        successor.NewRecord();
        successor.CompanyID = sub.CompanyID;
        successor.OrderLineID = sub.OrderLineID;
        successor.ProductID = newProduct.ID;
        successor.SubscriptionTypeID = typeDiffers && input.AdoptProductType ? newProduct.SubscriptionTypeID : sub.SubscriptionTypeID;
        successor.HolderOrganizationID = sub.HolderOrganizationID;
        successor.BeneficiaryPersonID = sub.BeneficiaryPersonID;
        successor.Status = 'Active';
        successor.StartDate = new Date(`${effectiveDate}T00:00:00.000Z`);
        successor.EndDate = new Date(`${termEnd}T00:00:00.000Z`);
        successor.AutoRenew = sub.AutoRenew;
        successor.RenewalLeadDays = sub.RenewalLeadDays;
        successor.RenewalIncreasePercent = sub.RenewalIncreasePercent;
        successor.DefaultCustomerPaymentMethodID = sub.DefaultCustomerPaymentMethodID;
        successor.MigratesFromSubscriptionID = sub.ID;

        const successorSaved = await successor.Save();
        if (!successorSaved) {
            return fail('ERROR', successor.LatestResult?.CompleteMessage || `Could not create successor subscription for ${sub.SubscriptionNumber ?? sub.ID}.`);
        }

        // Transition original subscription to Migrated and link forward to the successor.
        const oldEndISO = effectiveDate > termStart ? addDaysISO(effectiveDate, -1) : effectiveDate;
        sub.Status = 'Migrated';
        sub.EndDate = new Date(`${oldEndISO}T00:00:00.000Z`);
        sub.MigratesToSubscriptionID = successor.ID;

        const oldSaved = await sub.Save();
        if (!oldSaved) {
            return fail('ERROR', sub.LatestResult?.CompleteMessage || `Successor ${successor.ID} was created, but original subscription ${sub.SubscriptionNumber ?? sub.ID} could not be marked Migrated.`);
        }

        return {
            Success: true,
            ResultCode: 'CHANGED',
            Message: `${direction}: migrated ${sub.SubscriptionNumber ?? sub.ID} from ${oldProduct?.Name ?? sub.ProductID} to ${newProduct.Name} effective ${effectiveDate} (net adjustment ${proration.NetAdjustment.toFixed(2)}).`,
            Mode: mode,
            OldSubscriptionID: sub.ID,
            OldSubscriptionNumber: sub.SubscriptionNumber ?? null,
            NewSubscriptionID: successor.ID,
            NewSubscriptionNumber: successor.SubscriptionNumber ?? null,
            PreviousProductID: sub.ProductID,
            PreviousProductName: oldProduct?.Name ?? null,
            NewProductID: newProduct.ID,
            NewProductName: newProduct.Name,
            TypeMoved: typeDiffers,
            Proration: proration,
        };
    }
}

/** Tree-shaking anchor — call from server bootstrap. */
export function LoadChangeSubscriptionPlanOperation(): void {
    void ChangeSubscriptionPlanOperation;
}
