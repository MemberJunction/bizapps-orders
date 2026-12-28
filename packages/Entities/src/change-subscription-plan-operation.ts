/**
 * @fileoverview Client-safe remote operation contract for `Orders.ChangeSubscriptionPlan` (bc-aidp-next-golive#319).
 *
 * Books an upgrade or downgrade to another band/product on an existing subscription:
 *   - `NextTerm`: switches the subscription's `ProductID` (and optionally `SubscriptionTypeID`) so
 *     the next renewal books on the new band while preserving historical `SubscriptionTerm` rows.
 *   - `Immediate`: mid-term band change with exact Decimal.js proration (unused credit for the old
 *     band vs. prorated charge for the remaining term on the new band), transitioning the old
 *     subscription to `Status = 'Migrated'` and creating the successor linked via
 *     `MigratesFromSubscriptionID` ↔ `MigratesToSubscriptionID` so full history is preserved.
 *
 * @module @mj-biz-apps/orders-entities
 */
import { BaseRemotableOperation } from '@memberjunction/core';
import type { ProrationConvention } from './financial/subscription-proration.js';

export type PlanChangeMode = 'NextTerm' | 'Immediate';

export interface OrdersChangeSubscriptionPlanInput {
    /** The active (or trialing) subscription being upgraded or downgraded. */
    SubscriptionID: string;
    /** The target Active subscription product (band) to move onto. */
    NewProductID: string;
    /** Whether the change takes effect immediately (mid-term proration) or at the next term. Defaults to `'NextTerm'`. */
    Mode?: PlanChangeMode;
    /** Effective date (`YYYY-MM-DD`). Defaults to today for `Immediate` or `CurrentTermEnd + 1 day` for `NextTerm`. */
    EffectiveDate?: string | null;
    /** When true, also moves the subscription's `SubscriptionTypeID` to match the new product's type. */
    AdoptProductType?: boolean;
    /**
     * Optional override for the current band's full-term amount (used for `Immediate` proration).
     * When omitted, read from the subscription's latest term/order line.
     */
    CurrentBandAmount?: number | null;
    /**
     * Optional override for the new band's full-term amount (used for `Immediate` proration).
     * When omitted, read from the new product's active price.
     */
    NewBandAmount?: number | null;
    /** Proration convention for `Immediate` changes. Defaults to `'daily-actual'`. */
    ProrationConvention?: ProrationConvention;
    /** Optional business reason recorded in subscription notes. */
    Reason?: string | null;
    /** When true, computes the plan change and proration breakdown without writing any records. */
    Preview?: boolean;
}

export interface PlanChangeProrationBreakdown {
    EffectiveDate: string;
    TermStart: string;
    TermEnd: string;
    Convention: ProrationConvention;
    RemainingFraction: string;
    CurrentBandAmount: number;
    NewBandAmount: number;
    /** Credit for the unused portion of the current band. */
    UnusedCredit: number;
    /** Prorated charge for the remaining portion of the term on the new band. */
    NewBandCharge: number;
    /** `NewBandCharge - UnusedCredit` (positive = upgrade debit, negative = downgrade credit). */
    NetAdjustment: number;
    Direction: 'Upgrade' | 'Downgrade' | 'Lateral';
}

export type OrdersChangeSubscriptionPlanResultCode =
    | 'CHANGED'
    | 'PREVIEWED'
    | 'UNCHANGED'
    | 'NOT_FOUND'
    | 'INVALID_STATUS'
    | 'INVALID_PRODUCT'
    | 'TYPE_MISMATCH'
    | 'INVALID_DATE'
    | 'ERROR';

export interface OrdersChangeSubscriptionPlanOutput {
    Success: boolean;
    ResultCode: OrdersChangeSubscriptionPlanResultCode;
    Message: string;
    Mode: PlanChangeMode;
    OldSubscriptionID?: string | null;
    OldSubscriptionNumber?: string | null;
    NewSubscriptionID?: string | null;
    NewSubscriptionNumber?: string | null;
    PreviousProductID?: string | null;
    PreviousProductName?: string | null;
    NewProductID?: string | null;
    NewProductName?: string | null;
    TypeMoved?: boolean;
    Proration?: PlanChangeProrationBreakdown | null;
}

/**
 * `Orders.ChangeSubscriptionPlan` — upgrade or downgrade a subscription to another band (next-term or mid-term prorated).
 */
export class OrdersChangeSubscriptionPlanOperation extends BaseRemotableOperation<
    OrdersChangeSubscriptionPlanInput,
    OrdersChangeSubscriptionPlanOutput
> {
    public readonly OperationKey = 'Orders.ChangeSubscriptionPlan';
    public readonly ExecutionMode = 'Sync' as const;
    public readonly RequiredScope = 'orders:subscriptions:write';
    public readonly RequiresSystemUser = false;
}
