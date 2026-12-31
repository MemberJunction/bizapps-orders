/**
 * @fileoverview Server entity validation subclasses for Standing Orders:
 *   - `StandingOrderEntityServer`: 3 mutually exclusive payment modes, active & bill-to-owned
 *     `CustomerPaymentMethod`, auto-generated `StandingOrderNumber`.
 *   - `StandingOrderLineEntityServer`: line dates must narrow header window (v2 §5 rule 3),
 *     refuse duplicate active lines tracking the same `SuccessorProductID` edition chain,
 *     enforce quantity bounds.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import {
    BaseEntity,
    RunView,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
    type EntitySaveOptions,
    type IMetadataProvider,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    LoadOrdersEngine,
    OrdersEngine,
    mjBizAppsOrdersStandingOrderEntity,
    mjBizAppsOrdersStandingOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { RunViewsBatch } from './run-views-batch.js';
import {
    StandingOrderBehavior,
    ValidateLineDateNarrowing,
    ValidateStandingOrderPaymentMode,
    type EditionProductFacts,
} from './StandingOrderBehavior.js';
import { RequireUUID } from './sql-guards.js';

export const STANDING_ORDER_ENTITY = 'MJ_BizApps_Orders: Standing Orders';
export const STANDING_ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Standing Order Lines';
export const STANDING_ORDER_FULFILLMENT_ENTITY = 'MJ_BizApps_Orders: Standing Order Fulfillments';
const CUSTOMER_PAYMENT_METHOD_ENTITY = 'MJ_BizApps_Orders: Customer Payment Methods';

@RegisterClass(BaseEntity, STANDING_ORDER_ENTITY)
export class StandingOrderEntityServer extends mjBizAppsOrdersStandingOrderEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    /**
     * F-13 & F-16: Auto-generate `StandingOrderNumber` on new rows, clear pause audit fields on
     * resume to `Active`, and re-stamp `PausedAt`/`PausedByUserID`/`PauseSource` on every
     * transition into `Paused` unless the caller explicitly set them in the same save.
     */
    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        if (!this.IsSaved && !(this.StandingOrderNumber ?? '').trim()) {
            const stamp = Date.now().toString(36).toUpperCase();
            const rand = Math.floor(Math.random() * 0xffff)
                .toString(16)
                .toUpperCase()
                .padStart(4, '0');
            this.StandingOrderNumber = `SO-${stamp}-${rand}`;
        }
        const statusDirty = !this.IsSaved || Boolean(this.GetFieldByName('Status')?.Dirty);
        if (this.Status === 'Active' && statusDirty) {
            this.PausedAt = null;
            this.PausedByUserID = null;
            this.PauseSource = null;
            this.PauseReason = null;
        } else if (this.Status === 'Paused') {
            if (!this.PausedAt || (statusDirty && !this.GetFieldByName('PausedAt')?.Dirty)) {
                this.PausedAt = new Date();
            }
            if (!this.PauseSource || (statusDirty && !this.GetFieldByName('PauseSource')?.Dirty)) {
                this.PauseSource = 'Manual';
            }
            if (
                this.ContextCurrentUser?.ID &&
                (!this.PausedByUserID || (statusDirty && !this.GetFieldByName('PausedByUserID')?.Dirty))
            ) {
                this.PausedByUserID = this.ContextCurrentUser.ID;
            }
        }
        return super.Save(options);
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo | undefined;

        // 1. Validate 3 mutually exclusive payment modes
        const paymentCheck = ValidateStandingOrderPaymentMode({
            IsFreeOrder: Boolean(this.IsFreeOrder),
            FreeOrderReason: this.FreeOrderReason ?? null,
            CustomerPaymentMethodID: this.CustomerPaymentMethodID ?? null,
            PaymentTermsTypeID: this.PaymentTermsTypeID ?? null,
        });
        if (paymentCheck.Valid === false) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo('IsFreeOrder', paymentCheck.Error, this.IsFreeOrder, ValidationErrorType.Failure),
            );
            return result;
        }

        // 2. Saved card mode (F-10): require an active CustomerPaymentMethod ONLY when creating a new
        // standing order, changing CustomerPaymentMethodID, or saving Status === 'Active'. Pausing or
        // ending an existing standing order whose card went inactive MUST succeed!
        const cpmDirty = Boolean(this.GetFieldByName('CustomerPaymentMethodID')?.Dirty);
        const requireActiveCard = !this.IsSaved || cpmDirty || this.Status === 'Active';
        if (paymentCheck.Mode === 'SavedCard' && this.CustomerPaymentMethodID && provider) {
            const cpmID = RequireUUID(this.CustomerPaymentMethodID, 'CustomerPaymentMethodID');
            const rv = new RunView(provider as unknown as IRunViewProvider);
            const cpmRes = await rv.RunView<{
                ID: string;
                IsActive: boolean;
                OwnerPersonID: string | null;
                OwnerOrganizationID: string | null;
            }>(
                {
                    EntityName: CUSTOMER_PAYMENT_METHOD_ENTITY,
                    ExtraFilter: `ID = '${cpmID}'`,
                    Fields: ['ID', 'IsActive', 'OwnerPersonID', 'OwnerOrganizationID'],
                    MaxRows: 1,
                    ResultType: 'simple',
                },
                user,
            );
            const cpm = cpmRes.Success ? cpmRes.Results?.[0] : undefined;
            if (!cpm) {
                result.Success = false;
                result.Errors.push(
                    new ValidationErrorInfo(
                        'CustomerPaymentMethodID',
                        `CustomerPaymentMethod '${cpmID}' was not found.`,
                        cpmID,
                        ValidationErrorType.Failure,
                    ),
                );
            } else {
                if (requireActiveCard && !cpm.IsActive) {
                    result.Success = false;
                    result.Errors.push(
                        new ValidationErrorInfo(
                            'CustomerPaymentMethodID',
                            'CustomerPaymentMethod must be active (IsActive = true).',
                            cpmID,
                            ValidationErrorType.Failure,
                        ),
                    );
                }
                const matchesPerson =
                    Boolean(this.BillToPersonID) &&
                    Boolean(cpm.OwnerPersonID) &&
                    this.BillToPersonID!.toLowerCase() === cpm.OwnerPersonID!.toLowerCase();
                const matchesOrg =
                    Boolean(this.BillToOrganizationID) &&
                    Boolean(cpm.OwnerOrganizationID) &&
                    this.BillToOrganizationID!.toLowerCase() === cpm.OwnerOrganizationID!.toLowerCase();
                if (!matchesPerson && !matchesOrg) {
                    result.Success = false;
                    result.Errors.push(
                        new ValidationErrorInfo(
                            'CustomerPaymentMethodID',
                            'CustomerPaymentMethod must be owned by the standing order Bill-To person or organization.',
                            cpmID,
                            ValidationErrorType.Failure,
                        ),
                    );
                }
            }
        }

        // 3. Pause consistency (after Save stamps PausedAt/PauseSource if missing)
        if (this.Status === 'Paused' && !(this.PauseReason ?? '').trim()) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'PauseReason',
                    'Paused standing orders require a non-empty PauseReason.',
                    this.PauseReason,
                    ValidationErrorType.Failure,
                ),
            );
        }

        return result;
    }
}

@RegisterClass(BaseEntity, STANDING_ORDER_LINE_ENTITY)
export class StandingOrderLineEntityServer extends mjBizAppsOrdersStandingOrderLineEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async Save(options?: EntitySaveOptions): Promise<boolean> {
        const statusDirty = !this.IsSaved || Boolean(this.GetFieldByName('Status')?.Dirty);
        if (this.Status === 'Active' && statusDirty) {
            this.PausedAt = null;
            this.PausedByUserID = null;
            this.PauseSource = null;
            this.PauseReason = null;
        } else if (this.Status === 'Paused') {
            if (!this.PausedAt || (statusDirty && !this.GetFieldByName('PausedAt')?.Dirty)) {
                this.PausedAt = new Date();
            }
            if (!this.PauseSource || (statusDirty && !this.GetFieldByName('PauseSource')?.Dirty)) {
                this.PauseSource = 'Manual';
            }
            if (
                this.ContextCurrentUser?.ID &&
                (!this.PausedByUserID || (statusDirty && !this.GetFieldByName('PausedByUserID')?.Dirty))
            ) {
                this.PausedByUserID = this.ContextCurrentUser.ID;
            }
        }
        return super.Save(options);
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo | undefined;

        // Quantity bounds
        const qty = Number(this.Quantity ?? 0);
        if (qty <= 0) {
            result.Success = false;
            result.Errors.push(new ValidationErrorInfo('Quantity', 'Quantity must be greater than zero.', qty, ValidationErrorType.Failure));
        }
        if (this.MinQuantity != null && qty < Number(this.MinQuantity)) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo('Quantity', `Quantity (${qty}) cannot be less than MinQuantity (${this.MinQuantity}).`, qty, ValidationErrorType.Failure),
            );
        }
        if (this.MaxQuantity != null && qty > Number(this.MaxQuantity)) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo('Quantity', `Quantity (${qty}) cannot exceed MaxQuantity (${this.MaxQuantity}).`, qty, ValidationErrorType.Failure),
            );
        }

        if (!provider || !this.StandingOrderID) return result;

        const soID = RequireUUID(this.StandingOrderID, 'StandingOrderID');
        const [headerRes, siblingsRes] = await RunViewsBatch(
            provider as unknown as IRunViewProvider,
            [
                {
                    EntityName: STANDING_ORDER_ENTITY,
                    ExtraFilter: `ID = '${soID}'`,
                    Fields: ['ID', 'StartDate', 'EndDate', 'Status'],
                    MaxRows: 1,
                    ResultType: 'simple',
                },
                {
                    EntityName: STANDING_ORDER_LINE_ENTITY,
                    ExtraFilter: `StandingOrderID = '${soID}'`,
                    Fields: ['ID', 'TrackedProductID', 'Status'],
                    IgnoreMaxRows: true,
                    ResultType: 'simple',
                },
            ],
            user,
        );

        const header = headerRes?.Success
            ? (headerRes.Results?.[0] as { ID: string; StartDate: Date | string; EndDate: Date | string | null; Status: string } | undefined)
            : undefined;
        if (header) {
            const narrowErr = ValidateLineDateNarrowing(header, {
                StartDate: this.StartDate ?? null,
                EndDate: this.EndDate ?? null,
            });
            if (narrowErr) {
                result.Success = false;
                result.Errors.push(new ValidationErrorInfo('StartDate', narrowErr, this.StartDate, ValidationErrorType.Failure));
            }
        }

        // Refuse two active lines on the same standing order tracking the same edition chain (v1 B-1)
        const lineIsEnded = this.Status === 'Ended';
        if (!lineIsEnded && this.TrackedProductID) {
            await LoadOrdersEngine(provider, user);
            const productsByID = new Map<string, EditionProductFacts>(
                OrdersEngine.Instance.Products.map((p) => [
                    p.ID.toLowerCase(),
                    {
                        ID: p.ID,
                        Name: p.Name,
                        Status: p.Status,
                        EditionNumber: p.EditionNumber ?? null,
                        SuccessorProductID: p.SuccessorProductID ?? null,
                        AvailableFrom: p.AvailableFrom ?? null,
                        AvailableTo: p.AvailableTo ?? null,
                        IsSellableNew: Boolean(p.IsSellableNew),
                    },
                ]),
            );
            const myChainIDs = new Set(
                StandingOrderBehavior.WalkEditionChain(this.TrackedProductID, productsByID).Chain.map((p) => p.ID.toLowerCase()),
            );

            const siblings = (siblingsRes?.Success ? siblingsRes.Results ?? [] : []) as Array<{
                ID: string;
                TrackedProductID: string;
                Status: string | null;
            }>;
            for (const sib of siblings) {
                if (this.ID && sib.ID.toLowerCase() === this.ID.toLowerCase()) continue;
                if (sib.Status === 'Ended') continue;
                const sibChain = StandingOrderBehavior.WalkEditionChain(sib.TrackedProductID, productsByID).Chain;
                const overlap = sibChain.some((p) => myChainIDs.has(p.ID.toLowerCase()));
                if (overlap) {
                    result.Success = false;
                    result.Errors.push(
                        new ValidationErrorInfo(
                            'TrackedProductID',
                            'Another active line on this standing order already tracks the same product edition series.',
                            this.TrackedProductID,
                            ValidationErrorType.Failure,
                        ),
                    );
                    break;
                }
            }
        }

        return result;
    }
}

export function LoadStandingOrderEntityServers(): void {
    // tree-shaking anchor
}
