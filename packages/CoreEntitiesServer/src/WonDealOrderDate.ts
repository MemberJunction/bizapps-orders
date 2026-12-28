/**
 * @fileoverview Align an order's `OrderDate` to its linked won deal's `ActualCloseDate` (bc-aidp-next-golive#570).
 *
 * WHY THIS EXISTS. When a deal closes won and confirms its order in the same step, Sales sets
 * `OrderDate` to the deal's `ActualCloseDate`. When a deal is won while the order stays Draft or
 * Quoted and Finance confirms the order later from Orders, nothing read the deal's close date, so
 * the order kept its creation date — putting the invoice, subscription start date and revenue
 * reporting in the wrong month.
 *
 * RULE:
 *   - On confirmation (`willBookOnThisSave`), if the caller did NOT explicitly modify `OrderDate`
 *     on this save (preserving Finance override), look up any won deal linked to this order via
 *     `Deal.OrderID`.
 *   - If a won deal exists with a non-null `ActualCloseDate`, return that calendar date so
 *     `OrderEntityServer` stamps `this.OrderDate` BEFORE due-date resolution, pricing, subscription
 *     creation and journal-entry booking.
 *   - If the order was already confirmed before the deal was won, `willBookOnThisSave` is false
 *     and the earlier confirmed `OrderDate` is preserved.
 *
 * OPTIONAL BY CONSTRUCTION. Orders has no hard dependency on Sales. Both entities are looked up by
 * name in metadata; on a host without Sales this returns null and confirmation proceeds unchanged.
 * A failed lookup is logged and swallowed for the same reason: an unreadable deal must never block
 * an order from confirming.
 *
 * CONNECTS TO:
 *   CALLERS: ./OrderEntityServer.ts (on booking save, before resolveDueDate)
 *   READS:   MJ_BizApps_Sales: Deals · MJ_BizApps_Sales: Deal Status Types
 */
import { LogError, RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { ToISODate } from '@mj-biz-apps/orders-entities';
import { RequireUUID } from './sql-guards.js';

export const SALES_DEALS_ENTITY = 'MJ_BizApps_Sales: Deals';
export const SALES_DEAL_STATUS_TYPES_ENTITY = 'MJ_BizApps_Sales: Deal Status Types';

interface DealRow {
    ID: string;
    DealStatusTypeID: string | null;
    ActualCloseDate: Date | string | null;
}

interface DealStatusTypeRow {
    ID: string;
    IsWon: boolean | number | null;
}

/** True when the Sales app's Deal and Deal Status Type entities are installed on this host. */
export function SalesDealsReadable(provider: IMetadataProvider): boolean {
    return !!provider.EntityByName(SALES_DEALS_ENTITY) && !!provider.EntityByName(SALES_DEAL_STATUS_TYPES_ENTITY);
}

/**
 * Normalize a calendar date (`YYYY-MM-DD` or `Date`) to a midnight-UTC `Date` so `OrderDate`
 * carries a clean calendar day without local-timezone drift.
 */
export function ToCalendarDateValue(value: Date | string | null | undefined): Date | null {
    const iso = ToISODate(value);
    if (!iso) return null;
    return new Date(`${iso}T00:00:00.000Z`);
}

/**
 * The `ActualCloseDate` (as a calendar-day `Date`) of the won deal linked to `orderHeaderID`,
 * or `null` when Sales is not installed, no deal is linked, no linked deal is won, or the won
 * deal has no `ActualCloseDate`.
 *
 * Uses two-step RLS-safe `RunView` reads (no raw SQL subqueries against RLS views).
 */
export async function WonDealCloseDateForOrder(
    provider: IMetadataProvider,
    user: UserInfo,
    orderHeaderID: string,
): Promise<Date | null> {
    if (!SalesDealsReadable(provider)) return null;
    const orderID = RequireUUID(orderHeaderID, 'OrderHeaderID');
    const rv = new RunView(provider as unknown as IRunViewProvider);

    const deals = await rv.RunView<DealRow>(
        {
            EntityName: SALES_DEALS_ENTITY,
            ExtraFilter: `OrderID='${orderID}' AND ActualCloseDate IS NOT NULL AND DealStatusTypeID IS NOT NULL`,
            Fields: ['ID', 'DealStatusTypeID', 'ActualCloseDate'],
            ResultType: 'simple',
        },
        user,
    );
    if (!deals.Success) {
        throw new Error(deals.ErrorMessage || `Could not read deals linked to order ${orderID}.`);
    }
    const candidates = (deals.Results ?? []).filter((d) => d.DealStatusTypeID && d.ActualCloseDate != null);
    if (!candidates.length) return null;

    const statusIDs = [...new Set(candidates.map((d) => RequireUUID(d.DealStatusTypeID!, 'DealStatusTypeID')))];
    const statuses = await rv.RunView<DealStatusTypeRow>(
        {
            EntityName: SALES_DEAL_STATUS_TYPES_ENTITY,
            ExtraFilter: `ID IN (${statusIDs.map((id) => `'${id}'`).join(',')})`,
            Fields: ['ID', 'IsWon'],
            ResultType: 'simple',
        },
        user,
    );
    if (!statuses.Success) {
        throw new Error(statuses.ErrorMessage || `Could not read deal status types for order ${orderID}.`);
    }
    const wonStatusIDs = new Set(
        (statuses.Results ?? [])
            .filter((s) => s.IsWon === true || s.IsWon === 1)
            .map((s) => String(s.ID).toLowerCase()),
    );
    if (!wonStatusIDs.size) return null;

    const wonDates = candidates
        .filter((d) => wonStatusIDs.has(String(d.DealStatusTypeID).toLowerCase()))
        .map((d) => ToISODate(d.ActualCloseDate))
        .filter((iso): iso is string => !!iso)
        .sort();

    if (!wonDates.length) return null;
    // When multiple won deals link to one order (rare), pick the earliest won date deterministically.
    return ToCalendarDateValue(wonDates[0]);
}

/** Minimal surface of an order header needed to align `OrderDate` on confirm. */
export interface OrderDateAlignSubject {
    ID: string | null;
    IsSaved: boolean;
    OrderDate: Date | null;
    GetFieldByName(name: string): { Dirty?: boolean } | null | undefined;
}

/**
 * Align `order.OrderDate` to its linked won deal's `ActualCloseDate` when confirming from Orders.
 *
 * Skips when:
 *   - The order is not yet saved (no `OrderID` could exist on a Deal yet).
 *   - The caller explicitly edited `OrderDate` on this save (`Dirty === true`), preserving Finance override.
 *   - Sales is not installed or no won deal with an `ActualCloseDate` is linked.
 *
 * Swallows and logs read errors so an unavailable Sales table never blocks order confirmation.
 */
export async function AlignOrderDateToWonDeal(
    order: OrderDateAlignSubject,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<boolean> {
    if (!order.IsSaved || !order.ID) return false;
    const orderDateField = order.GetFieldByName('OrderDate');
    if (orderDateField?.Dirty) return false;

    try {
        const wonDate = await WonDealCloseDateForOrder(provider, user, order.ID);
        if (!wonDate) return false;
        const currentIso = ToISODate(order.OrderDate);
        const wonIso = ToISODate(wonDate);
        if (currentIso === wonIso) return false;
        order.OrderDate = wonDate;
        return true;
    } catch (err) {
        LogError(`[BizAppsOrders] Could not align OrderDate to won deal for order ${order.ID}: ${err instanceof Error ? err.message : String(err)}`);
        return false;
    }
}
