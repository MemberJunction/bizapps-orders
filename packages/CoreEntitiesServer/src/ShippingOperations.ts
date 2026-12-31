/**
 * @fileoverview Remote Operations for the Shipping Engine:
 *   - `Orders.PlanShipments`
 *   - `Orders.CreateShipmentLabels`
 *   - `Orders.GetShipmentDocuments`
 *   - `Orders.CancelShipment`
 *   - `Orders.RetryShipmentLabels`
 *   - `Orders.RecordShipmentEvent`
 *   - `Orders.PollShipmentTracking`
 *
 * Each delegates to `ShipmentService` so there is one source of truth and zero Angular service layer.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { BaseRemotableOperation, type IMetadataProvider, type UserInfo } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    OrdersCancelShipmentOperation as OrdersCancelShipmentOperationBase,
    OrdersCreateShipmentLabelsOperation as OrdersCreateShipmentLabelsOperationBase,
    OrdersGetShipmentDocumentsOperation as OrdersGetShipmentDocumentsOperationBase,
    OrdersPlanShipmentsOperation as OrdersPlanShipmentsOperationBase,
    OrdersPollShipmentTrackingOperation as OrdersPollShipmentTrackingOperationBase,
    OrdersRecordShipmentEventOperation as OrdersRecordShipmentEventOperationBase,
    OrdersRetryShipmentLabelsOperation as OrdersRetryShipmentLabelsOperationBase,
    type OrdersCancelShipmentInput,
    type OrdersCancelShipmentOutput,
    type OrdersCreateShipmentLabelsInput,
    type OrdersCreateShipmentLabelsOutput,
    type OrdersGetShipmentDocumentsInput,
    type OrdersGetShipmentDocumentsOutput,
    type OrdersPlanShipmentsInput,
    type OrdersPlanShipmentsOutput,
    type OrdersPollShipmentTrackingInput,
    type OrdersPollShipmentTrackingOutput,
    type OrdersRecordShipmentEventInput,
    type OrdersRecordShipmentEventOutput,
    type OrdersRetryShipmentLabelsInput,
    type OrdersRetryShipmentLabelsOutput,
} from '@mj-biz-apps/orders-entities';
import {
    CancelShipment,
    CreateShipmentLabels,
    GetShipmentDocuments,
    PlanShipments,
    PollShipmentTracking,
    RecordManualShipmentEvent,
    RetryShipmentLabels,
} from './ShipmentService.js';

@RegisterClass(BaseRemotableOperation, 'Orders.PlanShipments')
export class PlanShipmentsOperation extends OrdersPlanShipmentsOperationBase {
    protected async InternalExecute(
        input: OrdersPlanShipmentsInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersPlanShipmentsOutput> {
        return PlanShipments(input, provider, user);
    }
}

@RegisterClass(BaseRemotableOperation, 'Orders.CreateShipmentLabels')
export class CreateShipmentLabelsOperation extends OrdersCreateShipmentLabelsOperationBase {
    protected async InternalExecute(
        input: OrdersCreateShipmentLabelsInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersCreateShipmentLabelsOutput> {
        return CreateShipmentLabels(input, provider, user);
    }
}

@RegisterClass(BaseRemotableOperation, 'Orders.GetShipmentDocuments')
export class GetShipmentDocumentsOperation extends OrdersGetShipmentDocumentsOperationBase {
    protected async InternalExecute(
        input: OrdersGetShipmentDocumentsInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersGetShipmentDocumentsOutput> {
        return GetShipmentDocuments(input, provider, user);
    }
}

@RegisterClass(BaseRemotableOperation, 'Orders.CancelShipment')
export class CancelShipmentOperation extends OrdersCancelShipmentOperationBase {
    protected async InternalExecute(
        input: OrdersCancelShipmentInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersCancelShipmentOutput> {
        return CancelShipment(input.OrderShipmentID, input.Reason, provider, user, {
            ConfirmNoExistingLabel: input.ConfirmNoExistingLabel,
            OperatorConfirmationNote: input.OperatorConfirmationNote,
        });
    }
}

@RegisterClass(BaseRemotableOperation, 'Orders.RetryShipmentLabels')
export class RetryShipmentLabelsOperation extends OrdersRetryShipmentLabelsOperationBase {
    protected async InternalExecute(
        input: OrdersRetryShipmentLabelsInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersRetryShipmentLabelsOutput> {
        return RetryShipmentLabels(input, provider, user);
    }
}

@RegisterClass(BaseRemotableOperation, 'Orders.RecordShipmentEvent')
export class RecordShipmentEventOperation extends OrdersRecordShipmentEventOperationBase {
    protected async InternalExecute(
        input: OrdersRecordShipmentEventInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersRecordShipmentEventOutput> {
        return RecordManualShipmentEvent(input, provider, user);
    }
}

@RegisterClass(BaseRemotableOperation, 'Orders.PollShipmentTracking')
export class PollShipmentTrackingOperation extends OrdersPollShipmentTrackingOperationBase {
    protected async InternalExecute(
        input: OrdersPollShipmentTrackingInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersPollShipmentTrackingOutput> {
        return PollShipmentTracking(input, provider, user);
    }
}

export function LoadShippingOperations(): void {
    // tree-shaking anchor
}
