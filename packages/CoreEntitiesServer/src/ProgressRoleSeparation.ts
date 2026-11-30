/**
 * One person may not both record and replace progress on the same order (golive #397).
 *
 * WHY. Finance's control: on any one order, the Engagement Lead (who attests progress) and the
 * Orders Revenue Supervisor (who replaces a posted entry) must be different people. Recording posts
 * revenue and replacing reverses and re-posts it, so one person doing both on an order would review
 * their own numbers. A user may hold both roles — someone can be an Engagement Lead on some orders and
 * the alternate supervisor on others — so the roles alone cannot enforce it; what the user has already
 * done on the order decides.
 *
 * WHAT COUNTS AS ACTING IN EACH ROLE. The posted observation rows the user signed, on any line of the
 * order: one that replaces nothing is a recording; one that names `SupersedesMeasurementID` is a
 * replacement. A draft row posted nothing and does not count. The order is the unit, not the line:
 * the rule is about who reviews whose revenue on the engagement.
 *
 * CONNECTS TO:
 *   RecordProgressOperation (refuses) · GetProgressWorklistOperation (tells the screen, per row)
 */
import { UUIDsEqual } from '@memberjunction/global';

/** What the rule reads from an observation row. */
export interface SignedObservation {
    AttestedByUserID?: string | null;
    SupersedesMeasurementID?: string | null;
}

/** The two acts the rule keeps apart. */
export type ProgressAct = 'Record' | 'Supersede';

const RULE = 'Finance requires the Engagement Lead and the Orders Revenue Supervisor on an order to be different people.';

/**
 * Why `userID` may not perform `act` on the order with `orderNumber`, or null when they may.
 *
 * `postedOnOrder` is the order's posted observations; rows other people signed are ignored, so a
 * caller may pass every posted row on the order or only the user's own.
 */
export function RoleSeparationRefusal(act: ProgressAct, userID: string, orderNumber: string, postedOnOrder: SignedObservation[]): string | null {
    const own = postedOnOrder.filter((r) => !!r.AttestedByUserID && UUIDsEqual(r.AttestedByUserID, userID));
    if (act === 'Supersede' && own.some((r) => !r.SupersedesMeasurementID)) {
        return `You recorded progress on order ${orderNumber}, so someone else must replace its entries. ${RULE}`;
    }
    if (act === 'Record' && own.some((r) => !!r.SupersedesMeasurementID)) {
        return `You replaced a progress entry on order ${orderNumber}, so someone else must record its progress. ${RULE}`;
    }
    return null;
}
