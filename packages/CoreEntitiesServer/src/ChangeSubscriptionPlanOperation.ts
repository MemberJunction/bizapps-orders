/**
 * @fileoverview `Orders.ChangeSubscriptionPlan` — upgrade or downgrade a subscription to another band (bc-aidp-next-golive#319).
 *
 * MODES:
 *   - `NextTerm` (default): moves the existing subscription onto `NewProductID` (and optionally its
 *     `SubscriptionTypeID` when `AdoptProductType` is true) so the next renewal books on the new
 *     band while preserving every historical `SubscriptionTerm` row untouched. Refuses when a
 *     pending renewal draft order already exists for the subscription (matching
 *     `Orders.ChangeSubscriptionProduct`).
 *   - `Immediate`: currently refused until the follow-up PR ships full mid-term term creation,
 *     adjustment order/credit billing, and gateway-billed guards.
 *
 * CONNECTS TO:
 *   CONTRACT: @mj-biz-apps/orders-entities (change-subscription-plan-operation.ts)
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { BaseRemotableOperation, RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    OrdersChangeSubscriptionPlanOperation as OrdersChangeSubscriptionPlanOperationBase,
    type mjBizAppsOrdersSubscriptionEntity,
    type OrdersChangeSubscriptionPlanInput,
    type OrdersChangeSubscriptionPlanOutput,
    type OrdersChangeSubscriptionPlanResultCode,
    type PlanChangeMode,
} from '@mj-biz-apps/orders-entities';
import { RequireUUID } from './sql-guards.js';

const SUBSCRIPTION_ENTITY = 'MJ_BizApps_Orders: Subscriptions';
const PRODUCT_ENTITY = 'MJ_BizApps_Orders: Products';

interface ProductRow {
    ID: string;
    Name: string;
    Status: string;
    CompanyID: string | null;
    SubscriptionTypeID: string | null;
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

        if (mode === 'Immediate') {
            return fail(
                'INVALID_STATUS',
                'Immediate mid-term plan changes are not yet supported; use Mode "NextTerm" to schedule the band change for the next renewal.',
            );
        }

        let subscriptionID: string;
        let newProductID: string;
        try {
            if (!input?.SubscriptionID) return fail('ERROR', 'SubscriptionID is required.');
            if (!input?.NewProductID) return fail('ERROR', 'NewProductID is required.');
            subscriptionID = RequireUUID(input.SubscriptionID, 'SubscriptionID');
            newProductID = RequireUUID(input.NewProductID, 'NewProductID');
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

        // Refuse when a pending renewal draft order already exists (matching Orders.ChangeSubscriptionProduct):
        // confirming that draft would overwrite the band change.
        const pendingRenewal = await this.pendingRenewalOrder(provider, subscriptionID);
        if (pendingRenewal) {
            return fail(
                'INVALID_STATUS',
                `Subscription ${sub.SubscriptionNumber ?? sub.ID} has a pending renewal order (${pendingRenewal.OrderNumber}, ${pendingRenewal.Status}). Void or update that renewal order before changing plans.`,
            );
        }

        const rv = new RunView(provider as unknown as IRunViewProvider);
        const [oldProdRes, newProdRes] = await rv.RunViews([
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

    /**
     * Check for a live renewal order for this subscription that has not yet produced a term
     * (matching `Orders.ChangeSubscriptionProduct.pendingRenewalOrder`).
     */
    private async pendingRenewalOrder(
        provider: IMetadataProvider,
        subscriptionID: string,
    ): Promise<{ OrderNumber: string; Status: string } | null> {
        const db = provider as unknown as {
            PlatformKey?: string;
            ExecuteSQL?: (sql: string) => Promise<unknown>;
        };
        if (typeof db.ExecuteSQL !== 'function') {
            return null;
        }
        const id = RequireUUID(subscriptionID, 'SubscriptionID');
        const isPg = db.PlatformKey === 'postgresql';
        const sql = isPg
            ? `SELECT oh."OrderNumber", oh."Status"
               FROM __mj_BizAppsOrders."OrderLine" ol
               JOIN __mj_BizAppsOrders."OrderHeader" oh ON oh."ID" = ol."OrderHeaderID"
               WHERE ol."RenewsSubscriptionID" = '${id}'
                 AND oh."Status" <> 'Voided'
                 AND NOT EXISTS (SELECT 1 FROM __mj_BizAppsOrders."SubscriptionTerm" st WHERE st."OrderLineID" = ol."ID")
               ORDER BY oh."OrderDate" DESC, oh."OrderNumber" DESC
               LIMIT 1`
            : `SELECT TOP 1 oh.OrderNumber, oh.Status
               FROM __mj_BizAppsOrders.OrderLine ol
               JOIN __mj_BizAppsOrders.OrderHeader oh ON oh.ID = ol.OrderHeaderID
               WHERE ol.RenewsSubscriptionID = '${id}'
                 AND oh.Status <> 'Voided'
                 AND NOT EXISTS (SELECT 1 FROM __mj_BizAppsOrders.SubscriptionTerm st WHERE st.OrderLineID = ol.ID)
               ORDER BY oh.OrderDate DESC, oh.OrderNumber DESC`;
        const rows = (await db.ExecuteSQL(sql)) as Array<{ OrderNumber: string; Status: string }>;
        const row = Array.isArray(rows) ? rows[0] : undefined;
        return row ? { OrderNumber: String(row.OrderNumber), Status: String(row.Status) } : null;
    }
}

/** Tree-shaking anchor — call from server bootstrap. */
export function LoadChangeSubscriptionPlanOperation(): void {
    void ChangeSubscriptionPlanOperation;
}
