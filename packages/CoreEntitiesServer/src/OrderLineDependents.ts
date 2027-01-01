/**
 * The rows that point at a draft order line, and how they come out before the line does.
 *
 * ONE IMPLEMENTATION FOR EVERY WAY A LINE IS DELETED. A line goes three ways: removed from a draft
 * order's save (`OrderEntityServer.deleteRemovedLines`), with its whole draft order
 * (`OrderEntityServer.deleteDraftOrderRows`), and on its own (`OrderLineEntityServer.Delete`). Only the
 * first two cleared these rows, so a line deleted on its own failed on the first foreign key: in AIDP
 * production, deleting ORD-004906 from the Orders form sent a delete for each of its lines and the first
 * one failed on FK_OrderLineDimension_OrderLine. All three now clear through here.
 *
 * `spDeleteOrderLine` is a bare `DELETE ... WHERE ID = @ID` and none of the foreign keys into
 * `OrderLine` cascades, so a line that has been saved even once — which means it has price components
 * and dimension tags — cannot be deleted until these come out first.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { BaseEntity, RunView, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { UserCache } from '@memberjunction/generic-database-provider';
import { ChildLinesFirst, DescendantLines } from '@mj-biz-apps/orders-entities';
import { ExtractEntityErrorMessage } from './entity-error-message.js';
import { RequireUUID } from './sql-guards.js';

/**
 * What has to come out before a DRAFT line can be deleted — child before parent, because an
 * allocation points at its adjustment.
 *
 * The list is what a draft line carries: what its own save path writes, and the buyer's choices
 * (Order Line Choices), which checkout records on its draft lines and a renewal draft copies from the
 * line it renews. Subscriptions, terms, entitlement grants, payment lines and gift-card accounts are
 * all written at BOOKING, and a booked line is refused before this runs, so they cannot be reached from
 * here. An `EventOrderLine` is an IS-A child rather than a dependent row, and `BaseEntity.Delete()`
 * already walks that chain itself. A bundle's component lines point at it too
 * (FK_OrderLine_ParentOrderLine); they are lines, not rows of the line, and go first through
 * {@link DeleteComponentLines} or the order's own child-first loop.
 */
export const ORDER_LINE_DEPENDENT_ENTITIES = [
    'MJ_BizApps_Orders: Order Concessions',
    'MJ_BizApps_Orders: Order Line Price Components',
    'MJ_BizApps_Orders: Order Charge Allocations',
    'MJ_BizApps_Orders: Order Adjustment Allocations',
    'MJ_BizApps_Orders: Order Adjustments',
    'MJ_BizApps_Orders: Order Line Dimensions',
    // What instalments are allocated to the line (golive #505). The instalment is then short of its
    // amount, which the confirm refuses until the schedule is put right.
    'MJ_BizApps_Orders: Instalment Line Allocations',
    // The options the buyer chose for the line (#291). They decide its entitlements once booked; on a
    // draft they mean nothing without the line. FK_OrderLineChoice_OrderLine does not cascade.
    'MJ_BizApps_Orders: Order Line Choices',
] as const;

const ORDER_LINE_ENTITY = 'MJ_BizApps_Orders: Order Lines';

/** Per-table ceiling on one line's dependent rows. Reaching it is a refusal, not a page. */
export const DEPENDENT_ROW_CAP = 1000;

/**
 * The user a draft's cleanup reads and deletes as, once the person's own right has been checked.
 *
 * The rows a removed draft line or a deleted draft order leaves behind — the line itself, its price
 * components, dimensions, concessions, adjustments and allocations — are written by Orders' own saves
 * and never edited by hand, so the business roles hold Create and Update on them and not Delete.
 * Deleting them as the signed-in user refused every line removal for those roles (golive #461). The
 * person's right is checked once, at the order or at the line, and the deletes that follow are
 * Orders' own. The change log names the system user as the deleter.
 */
export function DraftCleanupUser(): UserInfo {
    const system = UserCache.Instance.GetSystemUser();
    if (!system) throw new Error('Deleting a draft order line needs the MJ system user, and the user cache does not hold it.');
    return system;
}

/** The two things the clear needs from the line: what to filter by and what to call it in a message. */
export interface LineToClear {
    ID: string;
    LineNumber?: number | null;
}

/**
 * Delete every row in {@link ORDER_LINE_DEPENDENT_ENTITIES} that points at `line`, child first.
 *
 * Reads and deletes through `provider`, so the work joins whatever transaction the caller holds on
 * it, and as `user` ({@link DraftCleanupUser} for every caller today). Deletes go through the entity
 * so the change log sees them. Throws on the first read or delete that fails, naming it; the caller
 * owns the transaction and rolls it back.
 *
 * A failed read is an error, not "no rows": reading it as empty only moved the failure to the line's
 * own delete, which then reported a foreign key instead of the read that actually failed.
 */
export async function DeleteOrderLineDependents(line: LineToClear, provider: IRunViewProvider, user: UserInfo): Promise<void> {
    const rv = new RunView(provider);
    const filter = `OrderLineID='${RequireUUID(line.ID, 'OrderLineID')}'`;
    const label = `order line ${line.LineNumber ?? line.ID}`;

    for (const entityName of ORDER_LINE_DEPENDENT_ENTITIES) {
        const result = await rv.RunView<BaseEntity>(
            { EntityName: entityName, ExtraFilter: filter, ResultType: 'entity_object', MaxRows: DEPENDENT_ROW_CAP },
            user,
        );
        if (!result?.Success) {
            throw new Error(`Failed to read ${entityName} for ${label}: ${result?.ErrorMessage ?? 'unknown error'}`);
        }
        const rows = result.Results ?? [];
        // The cap is a guard, not a page size: silently deleting the first thousand and leaving the
        // rest would fail the line's own delete with an opaque FK error a row later.
        if (rows.length >= DEPENDENT_ROW_CAP) {
            throw new Error(
                `Order line ${line.LineNumber ?? ''} has ${DEPENDENT_ROW_CAP} or more ${entityName} rows; ` +
                    `refusing to delete it rather than clearing only part of them.`,
            );
        }
        for (const row of rows) {
            // A concession on a draft line goes with the line, decided or not: the line it priced
            // no longer exists, and the order has committed no customer to it.
            if ('WithdrawWithDraftLine' in row) (row as { WithdrawWithDraftLine: boolean }).WithdrawWithDraftLine = true;
            // An adjustment refuses a direct delete; it goes with the line it discounted.
            if ('RemovedByOrderSave' in row) (row as { RemovedByOrderSave: boolean }).RemovedByOrderSave = true;
            if (!(await row.Delete())) {
                throw new Error(`Failed to delete ${entityName} for ${label}: ${ExtractEntityErrorMessage(row)}`);
            }
        }
    }

    // F-5: Detach any StandingOrderFulfillment rows pointing at this draft line (FK_SOF_OrderLine
    // does not cascade, and the fulfillment audit row itself must be preserved rather than deleted).
    const sofRes = await rv.RunView<
        BaseEntity & { Status: string; OrderLineID: string | null; OrderHeaderID: string | null }
    >(
        {
            EntityName: 'MJ_BizApps_Orders: Standing Order Fulfillments',
            ExtraFilter: filter,
            ResultType: 'entity_object',
            MaxRows: DEPENDENT_ROW_CAP,
        },
        user,
    );
    if (!sofRes?.Success) {
        throw new Error(
            `Failed to read MJ_BizApps_Orders: Standing Order Fulfillments for ${label}: ${sofRes?.ErrorMessage ?? 'unknown error'}`,
        );
    }
    for (const sof of sofRes.Results ?? []) {
        sof.OrderLineID = null;
        if (sof.Status === 'Ordered') {
            sof.Status = 'Cancelled';
            sof.OrderHeaderID = null;
        }
        if (!(await sof.Save())) {
            throw new Error(`Failed to detach Standing Order Fulfillment for ${label}: ${ExtractEntityErrorMessage(sof)}`);
        }
    }
}

/** A line as {@link DeleteComponentLines} needs it: which order, and where it sits in a bundle. */
export interface BundleLineToClear extends LineToClear {
    OrderHeaderID: string | null;
    ParentOrderLineID: string | null;
    BypassExternalEditVeto?: boolean;
}

/** A component line as read for the delete. */
type ComponentLine = BaseEntity & BundleLineToClear;

/**
 * Delete every line beneath `line` — a bundle's components, theirs, and so on — children first, each
 * with its own dependents ({@link DeleteOrderLineDependents}). Returns how many lines went.
 *
 * A bundle goes with every line beneath it (#793): `OrderHeaderEntity.RemoveLine` does that for the
 * editor and `OrderEntityServer` for an order's save and delete, but a bundle line deleted on its own
 * went straight to its own delete and failed on FK_OrderLine_ParentOrderLine. The caller has already
 * checked the person's right to delete `line` and that its order is a draft, and owns the transaction.
 *
 * Each component is deleted through its entity, so the external edit veto is asked for it as for any
 * line; it is marked cleared first ({@link MarkDependentsCleared}), so it does not check and clear
 * again. Reads and deletes through `provider`, as `user`. Throws on the first failure, naming it.
 */
export async function DeleteComponentLines(line: BundleLineToClear, provider: IRunViewProvider, user: UserInfo): Promise<number> {
    if (!line.OrderHeaderID) return 0;
    const rv = new RunView(provider);
    const result = await rv.RunView<ComponentLine>(
        {
            EntityName: ORDER_LINE_ENTITY,
            ExtraFilter: `OrderHeaderID='${RequireUUID(line.OrderHeaderID, 'OrderHeaderID')}' AND ParentOrderLineID IS NOT NULL`,
            ResultType: 'entity_object',
            MaxRows: DEPENDENT_ROW_CAP,
        },
        user,
    );
    const label = `order line ${line.LineNumber ?? line.ID}`;
    if (!result?.Success) {
        throw new Error(`Failed to read the component lines of ${label}: ${result?.ErrorMessage ?? 'unknown error'}`);
    }
    const lines = result.Results ?? [];
    if (lines.length >= DEPENDENT_ROW_CAP) {
        throw new Error(
            `The order of ${label} has ${DEPENDENT_ROW_CAP} or more component lines; refusing to delete it rather than ` +
                `deleting only part of them.`,
        );
    }
    const components = ChildLinesFirst(DescendantLines(line, lines));
    for (const component of components) {
        await DeleteOrderLineDependents(component, provider, user);
        MarkDependentsCleared(component);
        if (line.BypassExternalEditVeto) {
            type Leg = { BypassExternalEditVeto?: boolean; ISAParent?: Leg | null };
            for (let leg = component as unknown as Leg | null | undefined; leg; leg = leg.ISAParent) {
                leg.BypassExternalEditVeto = true;
            }
        }
        if (!(await component.Delete())) {
            throw new Error(
                `Failed to delete component line ${component.LineNumber ?? component.ID} of ${label}: ` +
                    `${ExtractEntityErrorMessage(component)}`,
            );
        }
    }
    return components.length;
}

/**
 * Tell a line (and every parent leg of an IS-A line) its dependents are already gone, so its own
 * `Delete()` does not clear them again.
 *
 * Set by the order's cleanup after {@link DeleteOrderLineDependents} has run for the line. That path
 * has also already established the order is a draft, so the line skips its own status read too. A
 * FUNCTION, like `MarkAsOrdersOwnWrite`, so the cast to the server subclass lives in one place.
 */
export function MarkDependentsCleared(line: unknown): void {
    type Leg = { DependentsCleared?: boolean; ISAParent?: Leg | null };
    for (let leg = line as Leg | null | undefined; leg; leg = leg.ISAParent) {
        leg.DependentsCleared = true;
    }
}
