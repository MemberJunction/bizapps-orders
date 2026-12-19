/**
 * Withdraws a Price or Scope concession that an edit to its draft line has put out of date (golive #511).
 *
 * A concession is approved at a value. When the line is edited afterwards:
 *
 *   gives away more or less, or changes form (Price / Scope)   withdrawn: nobody approved what it is now
 *   gives nothing away any more                                withdrawn: there is nothing left to approve
 *   gives away the same                                        kept
 *
 * Less is withdrawn too, although the confirm gate would let the larger approval cover it: the concession's
 * value is what the order's cumulative share and the concession reports count, and it would overstate them.
 *
 * A line whose product always needs approval and that gives nothing away against an engine price is
 * valued at its net amount, as recording it does.
 *
 * NEVER WHILE CONFIRMING. A saved draft's lines are written with their prorated quantities before the
 * header turns Confirmed, so by the stored status that write looks like a draft edit. The confirm gate has
 * already judged the concessions by then. The caller leaves that write out (`OrderEntityServer`).
 *
 * A FAILED READ IS NOT AN ANSWER. Only the price rules' own "this line has no price I can give" means the
 * concession can no longer be measured. Anything else (a timeout, a missing permission) is thrown, and the
 * save fails with nothing withdrawn.
 *
 * CONNECTS TO:
 *   CALLER: OrderEntityServer (an order saved with its lines) · OrderLineEntityServer (a line saved alone)
 *   READS:  ConcessionGate (the line's value, held discounts, sale approval)
 *   WRITES: Order Concessions (Status = Withdrawn, with the reason in DecisionNotes), which closes the
 *           concession's open tasks
 */
import { RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import {
    CONCESSION_MONEY_TOLERANCE,
    FormatConcessionMoney,
    NoApplicablePriceRuleError,
    RevenueBandRequiredError,
    SaleApprovalValuation,
} from '@mj-biz-apps/orders-entities';
import { HeldManualDiscounts, LinePriceConcessionFor, ProductsRequiringSaleApproval } from './ConcessionGate.js';
import { ORDER_CONCESSION_ENTITY } from './entity-names.js';
import type { OrderConcessionEntityServer } from './OrderConcessionEntityServer.js';
import { RequireUUID, RequireUUIDs } from './sql-guards.js';

/** The line columns a concession's value is measured from. Nothing is checked when none of them changed. */
export const CONCESSION_VALUE_FIELDS = [
    'ProductID',
    'Quantity',
    'UnitPrice',
    'ExtendedAmount',
    'ProductPriceID',
    'DiscountPct',
    'DiscountAmount',
] as const;

/** An edited line, as its concession is valued. */
export interface EditedLine {
    ID: string;
    LineNumber: number | null;
    ProductID: string | null;
    Quantity: number | null;
    UnitPrice: number | null;
    ExtendedAmount: number | null;
    ProductPriceID: string | null;
    DiscountPct: number | null;
    DiscountAmount: number | null;
    RenewsSubscriptionID: string | null;
}

/** A concession to withdraw, and the line whose edit put it out of date. */
export interface OutdatedConcession {
    ID: string;
    LineNumber: number | null;
    /** Why, in a sentence for the people who requested and approved it. */
    Reason: string;
}

interface ActiveConcessionRow {
    ID: string;
    OrderLineID: string;
    DeliveryForm: string;
    ComputedValue: number;
}

/** What a line gives away now. `Form` is null where either form covers it: an approval of the sale itself. */
interface CurrentValue {
    Form: 'Price' | 'Scope' | null;
    Value: number;
}

/** Why a line has no value to compare: it gives nothing away, or the price rules cannot price it. */
type NoValue = 'nothing' | 'unpriced';

/** The Pending and Approved Price or Scope concessions on `lines` that no longer match their line. Writes nothing. */
export async function FindOutdatedLineConcessions(
    orderHeaderID: string,
    lines: readonly EditedLine[],
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OutdatedConcession[]> {
    if (lines.length === 0) return [];
    const rows = await activeConcessions(lines.map((l) => l.ID), provider, user);
    if (rows.length === 0) return [];

    const held = await HeldManualDiscounts(orderHeaderID, provider, user);
    const outdated: OutdatedConcession[] = [];
    for (const line of lines) {
        const onLine = rows.filter((r) => r.OrderLineID.toLowerCase() === line.ID.toLowerCase());
        if (onLine.length === 0) continue;
        const now = await valueNow(orderHeaderID, line, held.get(line.ID.toLowerCase()) ?? 0, provider, user);
        for (const row of onLine) {
            const why = whyOutdated(row, now);
            if (why) outdated.push({ ID: row.ID, LineNumber: line.LineNumber, Reason: `Withdrawn because line ${line.LineNumber ?? '?'} was edited: ${why}.` });
        }
    }
    return outdated;
}

/** Withdraw each one, as the person whose edit put it out of date. Throws when one cannot be withdrawn. */
export async function WithdrawOutdatedConcessions(
    outdated: readonly OutdatedConcession[],
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<void> {
    for (const { ID, LineNumber, Reason } of outdated) {
        const concession = await provider.GetEntityObject<OrderConcessionEntityServer>(ORDER_CONCESSION_ENTITY, user);
        const refuse = (why: string | undefined) =>
            new Error(`The concession on line ${LineNumber ?? '?'} no longer matches it and could not be withdrawn: ${why ?? 'unknown error'}`);
        if (!(await concession.Load(ID))) throw refuse('it could not be read');
        concession.LineEditWithdrawalReason = Reason;
        concession.Status = 'Withdrawn';
        if (!(await concession.Save())) throw refuse(concession.LatestResult?.CompleteMessage);
    }
}

/** Why the concession is no longer the one its line carries, or null while it is. */
function whyOutdated(row: ActiveConcessionRow, now: CurrentValue | NoValue): string | null {
    if (now === 'nothing') return 'it no longer gives anything away';
    if (now === 'unpriced') return 'no price applies to it now, so what it gives away cannot be measured';
    if (now.Form !== null && now.Form !== row.DeliveryForm) {
        return `what it gives away is now a ${now.Form} concession, not a ${row.DeliveryForm} one`;
    }
    const covered = Number(row.ComputedValue ?? 0);
    if (Math.abs(now.Value - covered) <= CONCESSION_MONEY_TOLERANCE) return null;
    const value = FormatConcessionMoney(now.Value);
    return `${now.Form === null ? `its sale is now worth ${value}` : `it now gives away ${value}`}, ${now.Value > covered ? 'more' : 'less'} than the ${FormatConcessionMoney(covered)} this concession covers`;
}

async function valueNow(
    orderHeaderID: string,
    line: EditedLine,
    heldDiscount: number,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<CurrentValue | NoValue> {
    if (!line.ProductID) return 'unpriced';
    try {
        const concession = await LinePriceConcessionFor(
            {
                ProductID: line.ProductID,
                OrderHeaderID: orderHeaderID,
                Quantity: line.Quantity,
                UnitPrice: line.UnitPrice,
                ProductPriceID: line.ProductPriceID,
                DiscountPct: line.DiscountPct,
                RenewsSubscriptionID: line.RenewsSubscriptionID,
                PriceStated: true,
                HeldDiscount: heldDiscount,
            },
            provider,
            user,
        );
        if (concession) return { Form: concession.Form, Value: concession.Valuation.Value };
    } catch (err) {
        // The price rules cannot price the line (no band picked, no rule for this quantity), so what it
        // gives away cannot be measured and no earlier approval can be shown to cover it.
        if (err instanceof RevenueBandRequiredError || err instanceof NoApplicablePriceRuleError) return 'unpriced';
        throw err;
    }
    // A renewal's sale was approved when it was first sold, as the gate has it.
    if (line.RenewsSubscriptionID) return 'nothing';
    const required = await ProductsRequiringSaleApproval([line.ProductID], provider, user);
    return required.has(line.ProductID.toLowerCase()) ? { Form: null, Value: SaleApprovalValuation(line).Value } : 'nothing';
}

async function activeConcessions(lineIDs: readonly string[], provider: IMetadataProvider, user: UserInfo): Promise<ActiveConcessionRow[]> {
    const ids = RequireUUIDs([...lineIDs], 'OrderLineID').map((id) => `'${id}'`).join(', ');
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const res = await rv.RunView<ActiveConcessionRow>(
        {
            EntityName: ORDER_CONCESSION_ENTITY,
            ExtraFilter:
                `OrderLineID IN (${ids}) AND SubscriptionTermID IS NULL AND NewAmount IS NULL ` +
                `AND DeliveryForm IN ('Price', 'Scope') AND Status IN ('Pending', 'Approved')`,
            Fields: ['ID', 'OrderLineID', 'DeliveryForm', 'ComputedValue'],
            ResultType: 'simple',
            BypassCache: true,
        },
        user,
    );
    if (!res?.Success) throw new Error(`Could not read the line's concessions: ${res?.ErrorMessage}`);
    return res.Results ?? [];
}

/** An order line entity as {@link FindOutdatedLineConcessions} reads it. */
export function AsEditedLine(line: EditedLine): EditedLine {
    return {
        ID: RequireUUID(line.ID, 'OrderLineID'),
        LineNumber: line.LineNumber ?? null,
        ProductID: line.ProductID ?? null,
        Quantity: line.Quantity,
        UnitPrice: line.UnitPrice,
        ExtendedAmount: line.ExtendedAmount ?? null,
        ProductPriceID: line.ProductPriceID ?? null,
        DiscountPct: line.DiscountPct ?? null,
        DiscountAmount: line.DiscountAmount ?? null,
        RenewsSubscriptionID: line.RenewsSubscriptionID ?? null,
    };
}
