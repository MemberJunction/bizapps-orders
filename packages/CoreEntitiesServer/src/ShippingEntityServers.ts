/**
 * @fileoverview Server entity validation subclasses for Shipping Engine tables:
 *   - `ShippingProviderAccountEntityServer` (v2 §1: credential type match, active credential guard, zero secrets in ConfigJSON)
 *   - `OrderShipmentEntityServer` (v1 A-1: freeze ShipToAddressSnapshot once past Pending)
 *   - `OrderShipmentLineEntityServer` (v1 A-1: same order, fulfillable non-rollup non-reversal line, quantity cap, editable only while Pending)
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import {
    BaseEntity,
    RunView,
    ValidationErrorInfo,
    ValidationErrorType,
    ValidationResult,
    type IMetadataProvider,
    type IRunViewProvider,
    type UserInfo,
} from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    LoadOrdersEngine,
    OrdersEngine,
    mjBizAppsOrdersOrderShipmentEntity,
    mjBizAppsOrdersOrderShipmentLineEntity,
    mjBizAppsOrdersShippingProviderAccountEntity,
} from '@mj-biz-apps/orders-entities';
import { IntegrationSystemUser } from './BillComGateway.js';
import {
    DefaultLabelFormatForCarrier,
    FindSecretKeyInConfigJSON,
    SupportedLabelFormatsForCarrier,
} from './ShippingBehavior.js';
import { RunViewsBatch } from './run-views-batch.js';
import { RequireUUID } from './sql-guards.js';

export const SHIPPING_PROVIDER_ACCOUNT_ENTITY = 'MJ_BizApps_Orders: Shipping Provider Accounts';
export const ORDER_SHIPMENT_ENTITY = 'MJ_BizApps_Orders: Order Shipments';
export const ORDER_SHIPMENT_LINE_ENTITY = 'MJ_BizApps_Orders: Order Shipment Lines';
const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';
const CREDENTIAL_ENTITY = 'MJ: Credentials';

@RegisterClass(BaseEntity, SHIPPING_PROVIDER_ACCOUNT_ENTITY)
export class ShippingProviderAccountEntityServer extends mjBizAppsOrdersShippingProviderAccountEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo | undefined;

        // 1. Refuse secret-looking keys in ConfigJSON (secrets belong ONLY in MJ: Credentials)
        if (this.ConfigJSON && this.ConfigJSON.trim()) {
            try {
                const parsed = JSON.parse(this.ConfigJSON) as unknown;
                const secretKey = FindSecretKeyInConfigJSON(parsed);
                if (secretKey) {
                    result.Success = false;
                    result.Errors.push(
                        new ValidationErrorInfo(
                            'ConfigJSON',
                            `ConfigJSON must not store secrets (found '${secretKey}'). Store carrier secrets in MJ: Credentials and reference them via CredentialID.`,
                            secretKey,
                            ValidationErrorType.Failure,
                        ),
                    );
                }
            } catch {
                result.Success = false;
                result.Errors.push(
                    new ValidationErrorInfo(
                        'ConfigJSON',
                        'ConfigJSON must be valid JSON.',
                        this.ConfigJSON,
                        ValidationErrorType.Failure,
                    ),
                );
            }
        }

        // 2. Provider CredentialTypeID & active credential check (v2 §1)
        if (this.ShippingProviderID && provider) {
            await LoadOrdersEngine(provider, user);
            const carrier = OrdersEngine.Instance.ShippingProviderByID(this.ShippingProviderID);
            if (!carrier) {
                result.Success = false;
                result.Errors.push(
                    new ValidationErrorInfo(
                        'ShippingProviderID',
                        `ShippingProvider '${this.ShippingProviderID}' was not found.`,
                        this.ShippingProviderID,
                        ValidationErrorType.Failure,
                    ),
                );
                return result;
            }

            // F-11: Default & validate LabelFormat against the carrier's supported label formats
            const supportedFormats = SupportedLabelFormatsForCarrier(carrier.Code);
            if (!this.LabelFormat) {
                this.LabelFormat = DefaultLabelFormatForCarrier(carrier.Code);
            } else if (!supportedFormats.includes(this.LabelFormat as 'PDF' | 'PNG' | 'ZPL')) {
                result.Success = false;
                result.Errors.push(
                    new ValidationErrorInfo(
                        'LabelFormat',
                        `ShippingProvider '${carrier.Name}' does not support LabelFormat '${this.LabelFormat}'. Supported formats: ${supportedFormats.join(', ')}.`,
                        this.LabelFormat,
                        ValidationErrorType.Failure,
                    ),
                );
            }

            if (carrier.CredentialTypeID) {
                if (!this.CredentialID) {
                    result.Success = false;
                    result.Errors.push(
                        new ValidationErrorInfo(
                            'CredentialID',
                            `ShippingProvider '${carrier.Name}' requires a linked MJ: Credentials record.`,
                            this.CredentialID,
                            ValidationErrorType.Failure,
                        ),
                    );
                    return result;
                }

                // Read credential metadata using elevated system user (non-admin roles lack Read on MJ: Credentials)
                const sysUser = user ? IntegrationSystemUser(user) : undefined;
                const rv = new RunView(provider as unknown as IRunViewProvider);
                const credView = await rv.RunView<{
                    ID: string;
                    CredentialTypeID: string;
                    IsActive: boolean;
                    ExpiresAt: Date | string | null;
                }>(
                    {
                        EntityName: CREDENTIAL_ENTITY,
                        ExtraFilter: `ID = '${RequireUUID(this.CredentialID, 'CredentialID')}'`,
                        Fields: ['ID', 'CredentialTypeID', 'IsActive', 'ExpiresAt'],
                        MaxRows: 1,
                        ResultType: 'simple',
                    },
                    sysUser,
                );
                const cred = credView.Success ? credView.Results?.[0] : undefined;
                if (!cred) {
                    result.Success = false;
                    result.Errors.push(
                        new ValidationErrorInfo(
                            'CredentialID',
                            `Referenced MJ Credential '${this.CredentialID}' was not found.`,
                            this.CredentialID,
                            ValidationErrorType.Failure,
                        ),
                    );
                } else {
                    if ((cred.CredentialTypeID ?? '').toLowerCase() !== carrier.CredentialTypeID.toLowerCase()) {
                        result.Success = false;
                        result.Errors.push(
                            new ValidationErrorInfo(
                                'CredentialID',
                                `Credential type mismatch: '${carrier.Name}' requires CredentialType '${carrier.CredentialTypeID}', not '${cred.CredentialTypeID}'.`,
                                this.CredentialID,
                                ValidationErrorType.Failure,
                            ),
                        );
                    }
                    if (this.Status === 'Active' && !cred.IsActive) {
                        result.Success = false;
                        result.Errors.push(
                            new ValidationErrorInfo(
                                'Status',
                                `ShippingProviderAccount cannot be Active while its referenced MJ Credential is inactive.`,
                                this.Status,
                                ValidationErrorType.Failure,
                            ),
                        );
                    }
                }
            }
        }

        return result;
    }
}

@RegisterClass(BaseEntity, ORDER_SHIPMENT_ENTITY)
export class OrderShipmentEntityServer extends mjBizAppsOrdersOrderShipmentEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();

        // Freeze ShipToAddressSnapshot once a label has been created (v1 A-1)
        if (this.IsSaved) {
            const statusField = this.GetFieldByName('Status');
            const priorStatus = String(statusField?.OldValue ?? this.Status);
            const pastLabel = !['Pending', 'LabelRequested', 'LabelFailed'].includes(priorStatus);
            if (pastLabel && this.GetFieldByName('ShipToAddressSnapshot')?.Dirty) {
                result.Success = false;
                result.Errors.push(
                    new ValidationErrorInfo(
                        'ShipToAddressSnapshot',
                        'ShipToAddressSnapshot is immutable once a shipment label has been created.',
                        this.ShipToAddressSnapshot,
                        ValidationErrorType.Failure,
                    ),
                );
            }
        }

        return result;
    }
}

@RegisterClass(BaseEntity, ORDER_SHIPMENT_LINE_ENTITY)
export class OrderShipmentLineEntityServer extends mjBizAppsOrdersOrderShipmentLineEntity {
    public override get DefaultSkipAsyncValidation(): boolean {
        return false;
    }

    public override async ValidateAsync(): Promise<ValidationResult> {
        const result = await super.ValidateAsync();
        const provider = this.ProviderToUse as unknown as IMetadataProvider;
        const user = this.ContextCurrentUser as UserInfo | undefined;
        if (!provider || !this.OrderShipmentID || !this.OrderLineID) return result;

        const shipmentID = RequireUUID(this.OrderShipmentID, 'OrderShipmentID');
        const orderLineID = RequireUUID(this.OrderLineID, 'OrderLineID');

        // Single batched RunViews read (Rule 3)
        const [shipRes, lineRes, siblingsRes] = await RunViewsBatch(
            provider as unknown as IRunViewProvider,
            [
                {
                    EntityName: ORDER_SHIPMENT_ENTITY,
                    ExtraFilter: `ID = '${shipmentID}'`,
                    Fields: ['ID', 'OrderHeaderID', 'Status'],
                    MaxRows: 1,
                    ResultType: 'simple',
                },
                {
                    EntityName: ORDER_LINE_ENTITY,
                    ExtraFilter: `ID = '${orderLineID}'`,
                    Fields: ['ID', 'OrderHeaderID', 'ProductID', 'Quantity', 'IsRollupParent', 'ReversesOrderLineID'],
                    MaxRows: 1,
                    ResultType: 'simple',
                },
                {
                    EntityName: ORDER_SHIPMENT_LINE_ENTITY,
                    ExtraFilter: `OrderLineID = '${orderLineID}'`,
                    Fields: ['ID', 'OrderShipmentID', 'Quantity'],
                    IgnoreMaxRows: true,
                    ResultType: 'simple',
                },
            ],
            user,
        );

        const shipment = shipRes?.Success
            ? (shipRes.Results?.[0] as { ID: string; OrderHeaderID: string; Status: string } | undefined)
            : undefined;
        const orderLine = lineRes?.Success
            ? (lineRes.Results?.[0] as
                  | {
                        ID: string;
                        OrderHeaderID: string;
                        ProductID: string;
                        Quantity: number;
                        IsRollupParent: boolean;
                        ReversesOrderLineID: string | null;
                    }
                  | undefined)
            : undefined;

        if (!shipment) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo('OrderShipmentID', `OrderShipment '${shipmentID}' was not found.`, shipmentID, ValidationErrorType.Failure),
            );
            return result;
        }
        if (shipment.Status !== 'Pending') {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'OrderShipmentID',
                    `Shipment lines can only be edited while the shipment is Pending (current status: '${shipment.Status}').`,
                    this.OrderShipmentID,
                    ValidationErrorType.Failure,
                ),
            );
        }
        if (!orderLine) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo('OrderLineID', `OrderLine '${orderLineID}' was not found.`, orderLineID, ValidationErrorType.Failure),
            );
            return result;
        }

        // 1. Same OrderHeaderID
        if (orderLine.OrderHeaderID.toLowerCase() !== shipment.OrderHeaderID.toLowerCase()) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'OrderLineID',
                    'OrderShipmentLine must reference an OrderLine on the same OrderHeader as its OrderShipment.',
                    this.OrderLineID,
                    ValidationErrorType.Failure,
                ),
            );
        }

        // 2. Exclude rollup parents, reversals, and non-fulfillable product types
        if (orderLine.IsRollupParent) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'OrderLineID',
                    'Bundle rollup parent lines cannot be packed; pack the bundle component lines instead.',
                    this.OrderLineID,
                    ValidationErrorType.Failure,
                ),
            );
        }
        if (orderLine.ReversesOrderLineID) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'OrderLineID',
                    'Reversal order lines cannot be packed into outbound shipments.',
                    this.OrderLineID,
                    ValidationErrorType.Failure,
                ),
            );
        }

        await LoadOrdersEngine(provider, user);
        if (!OrdersEngine.Instance.ProductRequiresFulfillment(orderLine.ProductID)) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'OrderLineID',
                    'This product type does not require physical fulfillment and cannot be packed in a shipment.',
                    this.OrderLineID,
                    ValidationErrorType.Failure,
                ),
            );
        }

        // 3. Sum of non-Cancelled shipment quantities <= OrderLine.Quantity
        const siblingRows = (siblingsRes?.Success ? siblingsRes.Results ?? [] : []) as Array<{
            ID: string;
            OrderShipmentID: string;
            Quantity: number;
        }>;
        const otherShipmentIDs = [
            ...new Set(
                siblingRows
                    .filter((s) => !this.ID || s.ID.toLowerCase() !== this.ID.toLowerCase())
                    .map((s) => s.OrderShipmentID),
            ),
        ];
        const cancelledShipments = new Set<string>();
        if (otherShipmentIDs.length > 0) {
            const rv = new RunView(provider as unknown as IRunViewProvider);
            const quoted = otherShipmentIDs.map((id) => `'${RequireUUID(id, 'OrderShipmentID')}'`).join(',');
            const otherShips = await rv.RunView<{ ID: string; Status: string }>(
                {
                    EntityName: ORDER_SHIPMENT_ENTITY,
                    ExtraFilter: `ID IN (${quoted})`,
                    Fields: ['ID', 'Status'],
                    IgnoreMaxRows: true,
                    ResultType: 'simple',
                },
                user,
            );
            for (const s of otherShips.Results ?? []) {
                if (s.Status === 'Cancelled') cancelledShipments.add(s.ID.toLowerCase());
            }
        }

        const otherQty = siblingRows
            .filter(
                (s) =>
                    (!this.ID || s.ID.toLowerCase() !== this.ID.toLowerCase()) &&
                    !cancelledShipments.has(s.OrderShipmentID.toLowerCase()),
            )
            .reduce((sum, s) => sum + Number(s.Quantity ?? 0), 0);

        const totalPlanned = otherQty + Number(this.Quantity ?? 0);
        const lineQty = Number(orderLine.Quantity ?? 0);
        if (totalPlanned > lineQty + 1e-6) {
            result.Success = false;
            result.Errors.push(
                new ValidationErrorInfo(
                    'Quantity',
                    `Total packed quantity (${totalPlanned}) across active shipments exceeds OrderLine.Quantity (${lineQty}).`,
                    this.Quantity,
                    ValidationErrorType.Failure,
                ),
            );
        }

        return result;
    }
}

export function LoadShippingEntityServers(): void {
    // tree-shaking anchor
}
