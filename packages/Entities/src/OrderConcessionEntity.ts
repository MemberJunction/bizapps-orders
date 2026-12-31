/**
 * Shared (client + server) subclass for Order Concessions.
 *
 * Allows a client to save `Status = 'Withdrawn'` without supplying `WithdrawnByUserID` or
 * `WithdrawnAt` (#1139): `OrderConcessionEntityServer` stamps both server-side and rejects
 * caller-supplied values. When only one is supplied, or when withdrawal fields appear on a
 * non-Withdrawn status, the generated validator still runs.
 */
import { BaseEntity, type ValidationResult } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import { mjBizAppsOrdersOrderConcessionEntity } from './generated/entity_subclasses';

const ENTITY = 'MJ_BizApps_Orders: Order Concessions';

@RegisterClass(BaseEntity, ENTITY)
export class OrderConcessionEntity extends mjBizAppsOrdersOrderConcessionEntity {
    public override ValidateWithdrawalDetailsByStatus(result: ValidationResult): void {
        if (this.Status === 'Withdrawn' && this.WithdrawnByUserID == null && this.WithdrawnAt == null) {
            return;
        }
        super.ValidateWithdrawalDetailsByStatus(result);
    }
}
