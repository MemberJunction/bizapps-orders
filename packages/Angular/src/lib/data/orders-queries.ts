/**
 * @fileoverview The reads the list and detail surfaces make, as plain functions over `RunView`.
 *
 * WHAT THIS REPLACED, AND WHY
 *
 * `MJOOrdersDataService` — an `@Injectable` every page took in its constructor, returning
 * `Record<string, unknown>` rows and two hand-written row interfaces (`MJOOrderRow`,
 * `MJOPaymentRow`). It predates `docs/ui-architecture.md`, and it is the shape that document names:
 * a data-access service layer whose real cost is the TYPING.
 *
 * The cost was not hypothetical. `MJOOrderRow` declared `OriginChannel?: string | null`. There is no
 * such column and never was — so a filter, a table column, a chip class and a whole preset were
 * written against a field the schema does not have, and the compiler had nothing to say, because the
 * type was hand-written. The feature survived behind a `MJO_ORIGIN_CHANNEL_AVAILABLE = false` flag
 * precisely BECAUSE nothing could tell anyone it was fiction. Typing these reads from the schema
 * deleted it: `mjBizAppsOrdersOrderHeaderEntity` has no `OriginChannel`, so the code stopped
 * compiling and had to go.
 *
 * WHAT DID NOT CHANGE, AND WHY IT IS NOT A SERVICE
 *
 * These are QUERIES, not an abstraction over MJ. Each one is an entity name, a filter that encodes a
 * real rule, and an order-by. They live together so four screens do not independently decide what
 * "open" means — and they are functions rather than an injected class because there is no state to
 * hold and no lifetime to manage. A caller wanting something unusual still writes `RunView` directly;
 * that was always true and is the point.
 *
 * `ResultType: 'entity_object'` — the screens hold REAL ENTITIES, which is what
 * `docs/ui-architecture.md` asks for and also what makes the types honest. Declaring one shape and
 * returning another is how this code came to hold `String(r.OrderDate).slice(0, 4)` to read a year:
 * it works only while the value is secretly a string, and on a `Date` it yields `'Mon '`.
 *
 * Which shape a `'simple'` read returns is not a fact worth encoding in call sites — it used to be
 * the raw transport value and MJ now normalizes date columns to `Date` there too. Read date cells
 * with `ToISODate`/`IsBefore` from the entities package and the question stops needing an answer.
 *
 * The one exception is {@link GetOrderSummary}, which reduces up to 5,000 rows into six numbers and
 * has no use for entity behaviour. It reads the four columns it needs and says so.
 *
 * CONNECTS TO:
 *   DOC:    docs/ui-architecture.md — the rule this file exists to satisfy
 *   TYPES:  @mj-biz-apps/orders-entities generated entity classes
 *
 * @module @mj-biz-apps/orders-ng
 */
import { Metadata, RunView, type IMetadataProvider, type RunViewParams, type UserInfo } from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';
import { NetLines, type NetGroup, type NettableLine } from '@mj-biz-apps/accounting-engine-base';
import {
    FindExistingHolding,
    IsBefore,
    LoadOrdersEngine,
    OrdersEngine,
    OverdueFilter,
    ResolveSubscriptionTypeID,
    Today,
    ToISODate,
    UnpaidInstalmentClauses,
    type DateCell,
} from '@mj-biz-apps/orders-entities';
import type {
    HoldingReactivation,
    mjBizAppsOrdersChargeTypeEntity,
    mjBizAppsOrdersCustomerTaxExemptionEntity,
    mjBizAppsOrdersOrderHeaderEntity,
    mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
    mjBizAppsOrdersOrderLineDimensionEntity,
    mjBizAppsOrdersOrderLineEntity,
    mjBizAppsOrdersPaymentHeaderEntity,
    mjBizAppsOrdersPaymentLineEntity,
    mjBizAppsOrdersPaymentTypeEntity,
    mjBizAppsOrdersPriceListEntity,
    mjBizAppsOrdersPriceTierEntity,
    mjBizAppsOrdersProductCategoryEntity,
    mjBizAppsOrdersProductEntity,
    mjBizAppsOrdersProductPriceEntity,
    mjBizAppsOrdersProductTypeEntity,
    mjBizAppsOrdersPromotionEntity,
    mjBizAppsOrdersSalesAuthorityEntity,
    mjBizAppsOrdersSubscriptionEntity,
    mjBizAppsOrdersSubscriptionEventEntity,
    mjBizAppsOrdersSubscriptionTermEntity,
} from '@mj-biz-apps/orders-entities';
import type {
    mjBizAppsAccountingDimensionEntity,
    mjBizAppsAccountingDimensionValueEntity,
    mjBizAppsAccountingJournalEntryEntity,
} from '@mj-biz-apps/accounting-entities';
import { MJO_ACCOUNTING_ENTITIES, MJO_COMMON_ENTITIES, MJO_ENTITIES } from './entity-names';
import { FormatDate } from '../panels/money-format';
import { CREDITS_HELD_WHERE } from './credit-statuses';

/** Ids reach filter strings as SQL text, so they are shape-checked first. */
const UUID_PATTERN = /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/;

/** A company an order can be raised under. */
export interface MJOCompanyOption {
    ID: string;
    Name: string;
}

/** Counts and totals for the orders list header. */
export interface MJOOrderSummary {
    Total: number;
    TotalValue: number;
    OpenBalance: number;
    /** A positive magnitude — the strip renders the direction, not the sign. */
    CreditsHeld: number;
    /** Keyed by preset, for the chip pills. */
    Counts: Record<string, number>;
}

/** A customer the picker can offer — an organization or a person, presented identically. */
export interface MJOCustomerOption {
    ID: string;
    Name: string;
    IsOrganization: boolean;
    Email: string | null;
}

/**
 * Entities whose last read came back capped.
 *
 * Module-scoped rather than per-instance because it is a DIAGNOSTIC REGISTER, not application state:
 * the question it answers ("did anything get truncated in this session") has one answer for the whole
 * page, and nobody should be able to get a second opinion by injecting a different copy.
 *
 * Deliberately NOT a UI element — the fix for a truncated total is a server-side aggregate, not a
 * disclaimer next to a wrong number. This exists so the condition is *detectable* (by a test, by a
 * caller that wants to refuse to render a total, or by anyone reading the console) instead of being
 * invisible until someone reconciles by hand.
 */
const truncated = new Set<string>();

/** True when the last read of `entityName` was capped by its default `MaxRows`. */
export function WasTruncated(entityName: string): boolean {
    return truncated.has(entityName);
}

/**
 * Thrown by {@link run} and {@link runRows} when a `RunView` read fails, so pages can distinguish a
 * failed query from an empty result set and render an error banner instead of a reassuring empty state.
 */
export class MJOQueryError extends Error {
    public readonly EntityName: string;
    public readonly ExtraFilter: string;

    constructor(entityName: string, extraFilter: string, reason?: string | null) {
        const detail = reason?.trim() || 'no error message supplied';
        super(`Could not load ${entityName}: ${detail}`);
        this.name = 'MJOQueryError';
        this.EntityName = entityName;
        this.ExtraFilter = extraFilter;
    }
}

/**
 * Runs an async page load that calls `orders-queries` functions and captures any {@link MJOQueryError}
 * (or other thrown error) into a banner message string, returning `null` when the load succeeds.
 */
export async function RunOrdersPageLoad(work: () => Promise<void>): Promise<string | null> {
    try {
        await work();
        return null;
    } catch (err) {
        return err instanceof Error ? err.message : String(err);
    }
}

/**
 * One `RunView`, with the provider resolved the standard way.
 *
 * `MaxRows` defaults to 500 rather than being unbounded: these are worklists, and the tail of a
 * ten-thousand-row aging list is not something anyone works through in a table. A screen that needs
 * more should say so explicitly.
 */
async function run<T>(
    entityName: string,
    filters: string[],
    orderBy: string,
    maxRows?: number,
    user?: UserInfo,
): Promise<T[]> {
    const rv = new RunView();
    const extraFilter = filters.filter(Boolean).join(' AND ');
    const effectiveLimit = maxRows !== undefined && maxRows > 0 ? maxRows : undefined;
    const result = await rv.RunView<T>(
        {
            EntityName: entityName,
            ExtraFilter: extraFilter,
            OrderBy: orderBy,
            ...(effectiveLimit !== undefined ? { MaxRows: effectiveLimit } : { IgnoreMaxRows: true }),
            ResultType: 'entity_object',
        },
        user ?? currentUser(),
    );

    if (!result.Success) {
        // NEVER fail silently into an empty list. Every caller renders an empty state, and an empty
        // state is the most reassuring thing on the screen — "no orders", "nothing overdue", "no
        // payments". A failed query that reads as good news is the worst outcome available.
        //
        // This is not theoretical: two entity names were wrong for the entire build, and the only
        // symptom was dashboards reporting zero against a database with 73 orders.
        console.error(
            `[orders-queries] Query failed for "${entityName}" — throwing MJOQueryError so the ` +
                `screen renders an error banner instead of an empty state.\n` +
                `  Filter: ${extraFilter || '(none)'}\n` +
                `  Reason: ${result.ErrorMessage ?? 'no error message supplied'}`,
        );
        throw new MJOQueryError(entityName, extraFilter, result.ErrorMessage);
    }

    // A TRUNCATED read is not an error, so nothing above catches it — and a truncated read that
    // feeds a TOTAL is a wrong number rather than a short list. Past the cap the headline figure
    // silently understates with nothing on screen to say so: the same class of failure as the
    // empty-state case, since a plausible number is more dangerous than an obvious blank.
    //
    // ONLY the implicit default is reported. A caller that passed its own `maxRows` chose a short
    // list on purpose — the typeahead asks for a handful of products out of hundreds and is right
    // to. Flagging those buries the real signal under noise.
    if (maxRows === undefined && (result.TotalRowCount ?? 0) > result.RowCount) {
        truncated.add(entityName);
        console.error(
            `[orders-queries] TRUNCATED read of "${entityName}" — returned ${result.RowCount} of ` +
                `${result.TotalRowCount} matching rows.\n` +
                `  Any TOTAL derived from this read is UNDERSTATED by the remainder.\n` +
                `  Filter: ${filters.filter(Boolean).join(' AND ') || '(none)'}\n` +
                `  Fix: pass an explicit MaxRows for a worklist, or aggregate server-side (RunQuery) ` +
                `for a figure. See BACKLOG.md task 11d.`,
        );
    }
    return result.Results ?? [];
}

/**
 * The acting user.
 *
 * The browser session supplies one; on the server a caller passes it explicitly. Read lazily so these
 * functions work in both places without anything to construct.
 */
function currentUser(): UserInfo | undefined {
    return new Metadata().CurrentUser;
}

/** One read of a {@link runRowsBatch}; null where the caller has nothing to ask. */
interface BatchRead {
    Entity: string;
    Filter: string;
    Fields: string[];
}

/**
 * Several independent reads in one request, each ordered by ID. A read that is null, or that fails,
 * answers with no rows, as {@link runRows} does for a failure; the failure is logged.
 */
async function runRowsBatch(reads: Array<BatchRead | null>, maxRows: number, user: UserInfo | undefined): Promise<unknown[][]> {
    const asked = reads.filter((read): read is BatchRead => read !== null);
    if (!asked.length) return reads.map(() => []);
    const results = await new RunView().RunViews(
        asked.map((read) => ({ EntityName: read.Entity, ExtraFilter: read.Filter, OrderBy: 'ID', MaxRows: maxRows, Fields: read.Fields, ResultType: 'simple' as const })),
        user ?? currentUser(),
    );
    let next = 0;
    return reads.map((read) => {
        if (!read) return [];
        const result = results[next++];
        if (!result?.Success) {
            console.error(`[orders-queries] Read failed for "${read.Entity}": ${result?.ErrorMessage ?? 'no result'}`);
            return [];
        }
        return (result.Results ?? []) as unknown[];
    });
}

/**
 * The four columns {@link GetOrderSummary} reduces, as they arrive ON THE WIRE.
 *
 * Deliberately NOT the generated entity type. Four fields for an arithmetic strip is not a mirror of
 * an order, and claiming a shape nobody delivers is what made the old `MJOOrderRow` a hazard.
 *
 * `DueDate` is a {@link DateCell} rather than a `string` because what a `'simple'` read hands back
 * has changed underneath this code once already: it used to be the raw transport value (an ISO
 * string), and MJ now normalizes date columns on simple rows into real `Date`s to match
 * `'entity_object'`. Either is fine — `IsBefore` reads both — but a field TYPED `string` that holds
 * a `Date` is worse than an honest union, because the compiler then certifies the string operations
 * that are about to go quietly wrong.
 */
interface MJOSummaryRow {
    Status?: string;
    Balance?: number;
    TotalGross?: number;
    DueDate?: DateCell;
    NextDueDate?: DateCell;
}

/**
 * A `'simple'` read — raw rows, no entities.
 *
 * For AGGREGATES only. `GetOrderSummary` reduces up to 5,000 orders into six numbers, and
 * materialising 5,000 `BaseEntity` instances to sum three columns is work with no answer attached to
 * it. Everything a screen RENDERS goes through {@link run} and gets real entities.
 */
async function runRows<T>(
    entityName: string,
    filters: string[],
    orderBy: string,
    maxRows: number,
    user: UserInfo | undefined,
    fields: string[],
): Promise<T[]> {
    const rv = new RunView();
    const extraFilter = filters.filter(Boolean).join(' AND ');
    const result = await rv.RunView<T>(
        {
            EntityName: entityName,
            ExtraFilter: extraFilter,
            OrderBy: orderBy,
            ...(maxRows > 0 ? { MaxRows: maxRows } : { IgnoreMaxRows: true }),
            Fields: fields,
            ResultType: 'simple',
        },
        user ?? currentUser(),
    );
    if (!result.Success) {
        console.error(
            `[orders-queries] Aggregate read failed for "${entityName}" — throwing MJOQueryError.\n` +
                `  Reason: ${result.ErrorMessage ?? 'no error message supplied'}`,
        );
        throw new MJOQueryError(entityName, extraFilter, result.ErrorMessage);
    }
    return result.Results ?? [];
}

/** Quoted, comma-separated ids, or null when none survive validation. */
function uuidList(ids: string[]): string | null {
    const safe = [...new Set(ids)].filter((id) => UUID_PATTERN.test(id));
    return safe.length ? safe.map((id) => `'${id}'`).join(',') : null;
}

/** Escape a user-typed fragment for a LIKE clause. */
function likeText(value: string): string {
    return value.replace(/'/g, "''");
}

/* ── Orders ──────────────────────────────────────────────────────────────────── */

/**
 * `booked` WAS `notposted`, WHICH NAMED A STATUS THAT NO LONGER EXISTS.
 *
 * `ORDER_STATUSES` is `Draft | Quoted | Confirmed | Voided` — there is no `Posted`, and has not been
 * since the lifecycle collapsed (KI-27). The preset had no callers at all, so the stale name was
 * costing nothing yet and would have cost the next reader the time it took to find that out.
 *
 * Renamed for what it selects rather than what it once excluded: an order that has BOOKED, which is
 * `IsBooked` in `OrderStatusBehavior` — "journal entries exist and the receivable is real".
 */
export type MJOOrderPreset = 'all' | 'overdue' | 'unpaid' | 'booked' | 'returnable' | 'drafts' | 'credits';

export interface MJOGetOrdersOptions {
    Preset?: MJOOrderPreset;
    /** One specific order. Cheaper and exact where a caller already has the ID. */
    OrderHeaderID?: string;
    Search?: string;
    CompanyID?: string;
    BillToOrganizationID?: string;
    /**
     * Filter to ONE person's orders, server-side.
     *
     * Its absence was a real performance bug, not an omission: fast entry's customer picker called
     * this with no filter — every order in the database — and filtered in the browser. That is
     * invisible on a fresh instance and gets steadily worse with every order taken, which is exactly
     * how it presented: "selecting a customer started getting slow".
     */
    BillToPersonID?: string;
    MaxRows?: number;
    User?: UserInfo;
}

/**
 * Orders matching a preset.
 *
 * The presets are the business rules, and each is a filter rather than a stored flag because every
 * one of them changes with the clock or with a rollup:
 *
 * - `overdue` — a balance past its due date. Never a column: it changes as time passes, not as
 *   anything is written, so storing it would need a nightly job whose only purpose is keeping it
 *   honest.
 * - `unpaid` — a balance owing on an order that has confirmed. Drafts are excluded because a draft
 *   owes nothing yet.
 * - `booked` — the order has confirmed, so journal entries exist and the receivable is real. This
 *   is `IsBooked` in `OrderStatusBehavior`, and it is what a return reverses.
 * - `returnable` — `booked`, minus return orders themselves. A return made on the Returns page is
 *   typed `Return` and reverses line by line, so its header `ReversesOrderHeaderID` can be empty;
 *   either marks it. A return cannot be returned, so the Returns picker offers only these (#835).
 * - `credits` — a NEGATIVE balance on a confirmed order, which IS the customer's credit. There is no
 *   separate instrument to look up. A Draft, Quoted or Voided order's negative balance is no credit
 *   (`credit-statuses.ts`; Orders.ApplyAccountCredit refuses it).
 */
export async function GetOrders(
    options: MJOGetOrdersOptions = {},
): Promise<mjBizAppsOrdersOrderHeaderEntity[]> {
    const filters: string[] = [];
    const today = Today();

    switch (options.Preset) {
        case 'overdue':
            // ONE definition of overdue (overdue.ts) — reads NextDueDate, so an instalment order
            // ages on its next unpaid instalment rather than the header date.
            filters.push(OverdueFilter(today));
            break;
        case 'unpaid':
            filters.push(`Balance > 0 AND Status NOT IN ('Draft','Quoted','Voided')`);
            break;
        case 'booked':
            // The SQL says `Confirmed` because `IsBooked` does. Kept as a literal rather than
            // imported because this builds a server-side filter string, not a client-side test —
            // but if `IsBooked` ever widens, this is the other half that has to widen with it.
            filters.push(`Status = 'Confirmed'`);
            break;
        case 'returnable':
            filters.push(`Status = 'Confirmed' AND ReversesOrderHeaderID IS NULL AND (OrderType IS NULL OR OrderType <> 'Return')`);
            break;
        case 'drafts':
            filters.push(`Status IN ('Draft','Quoted')`);
            break;
        case 'credits':
            // Only a confirmed order's negative balance is a credit (credit-statuses.ts; the server refuses the rest).
            filters.push(CREDITS_HELD_WHERE);
            break;
        default:
            filters.push(`Status <> 'Voided'`);
            break;
    }

    // Guarded rather than interpolated raw. The server package has `RequireUUID` for exactly this,
    // but it does not ship to the browser, so this is the same idea locally: an id that is not a
    // UUID never reaches the filter string.
    if (options.OrderHeaderID) {
        if (!UUID_PATTERN.test(options.OrderHeaderID)) {
            throw new Error(`OrderHeaderID is not a UUID: ${options.OrderHeaderID}`);
        }
        filters.push(`ID = '${options.OrderHeaderID}'`);
    }
    if (options.CompanyID) filters.push(`CompanyID = '${options.CompanyID}'`);
    if (options.BillToPersonID && options.BillToOrganizationID) {
        filters.push(`(BillToOrganizationID = '${options.BillToOrganizationID}' OR BillToPersonID = '${options.BillToPersonID}')`);
    } else {
        if (options.BillToPersonID) filters.push(`BillToPersonID = '${options.BillToPersonID}'`);
        if (options.BillToOrganizationID) filters.push(`BillToOrganizationID = '${options.BillToOrganizationID}'`);
    }
    if (options.Search?.trim()) {
        const escaped = likeText(options.Search.trim());
        filters.push(
            `(OrderNumber LIKE '%${escaped}%' OR Description LIKE '%${escaped}%' ` +
                `OR ExternalDocumentNumber LIKE '%${escaped}%' ` +
                `OR BillToOrganization LIKE '%${escaped}%' OR BillToPerson LIKE '%${escaped}%')`,
        );
    }

    return run<mjBizAppsOrdersOrderHeaderEntity>(
        MJO_ENTITIES.OrderHeader,
        filters,
        'OrderDate DESC',
        options.MaxRows,
        options.User,
    );
}

/**
 * The counts and totals the orders list shows above its table.
 *
 * ONE query, not one per preset. The presets partition the same population six different ways, so
 * six COUNT round trips would ask the database the same question repeatedly to fill one strip. This
 * reads the few columns the arithmetic needs and derives every figure from them.
 *
 * The filters mirror `GetOrders` exactly. They are stated once here as the same expressions rather
 * than re-queried, because a count that disagrees with the list it labels is worse than no count.
 */
export async function GetOrderSummary(user?: UserInfo): Promise<MJOOrderSummary> {
    const rows = await runRows<MJOSummaryRow>(
        MJO_ENTITIES.OrderHeader,
        [`Status <> 'Voided'`],
        'OrderDate DESC',
        5000,
        user,
        // Four columns, because that is what the arithmetic reads. Fetching fifty to sum three is
        // work with no answer attached.
        // `NextDueDate` because the overdue list this count labels filters on it (`OverdueFilter`).
        ['Status', 'Balance', 'TotalGross', 'DueDate', 'NextDueDate'],
    );
    // The operator's calendar day, not a UTC instant: an order due today is not overdue at 8pm in
    // New York just because it is already tomorrow in London.
    const today = Today();
    const settleable = (o: MJOSummaryRow): boolean => !['Draft', 'Quoted', 'Voided'].includes(o.Status ?? '');

    const credits = rows.filter((o) => settleable(o) && Number(o.Balance ?? 0) < 0);
    const owing = rows.filter((o) => settleable(o) && Number(o.Balance ?? 0) > 0);

    return {
        Total: rows.length,
        TotalValue: rows.reduce((sum, o) => sum + Number(o.TotalGross ?? 0), 0),
        OpenBalance: owing.reduce((sum, o) => sum + Number(o.Balance ?? 0), 0),
        CreditsHeld: Math.abs(credits.reduce((sum, o) => sum + Number(o.Balance ?? 0), 0)),
        Counts: {
            all: rows.length,
            // The next unpaid instalment's day, as the `overdue` preset reads it; the header date
            // counted an instalment order by a day that never moves (golive#481).
            overdue: owing.filter((o) => IsBefore(o.NextDueDate ?? o.DueDate, today)).length,
            unpaid: owing.length,
            booked: rows.filter((o) => o.Status === 'Confirmed').length,
            drafts: rows.filter((o) => ['Draft', 'Quoted'].includes(o.Status ?? '')).length,
            credits: credits.length,
        },
    };
}

/**
 * Lightweight projection of `MJ_BizApps_Orders: Order Headers` for the Orders executive dashboard.
 *
 * Derived directly from {@link mjBizAppsOrdersOrderHeaderEntity} so value-list unions (`Status`,
 * `FulfillmentStatus`) stay in lockstep with CodeGen.
 */
export type MJODashboardOrderRow = Pick<
    mjBizAppsOrdersOrderHeaderEntity,
    | 'ID'
    | 'OrderNumber'
    | 'OrderDate'
    | 'DueDate'
    | 'NextDueDate'
    | 'Status'
    | 'FulfillmentStatus'
    | 'TotalGross'
    | 'Balance'
    | 'BillToOrganizationID'
    | 'BillToOrganization'
    | 'BillToPersonID'
    | 'BillToPerson'
>;

const DASHBOARD_ORDER_FIELDS: Array<keyof MJODashboardOrderRow & string> = [
    'ID',
    'OrderNumber',
    'OrderDate',
    'DueDate',
    'NextDueDate',
    'Status',
    'FulfillmentStatus',
    'TotalGross',
    'Balance',
    'BillToOrganizationID',
    'BillToOrganization',
    'BillToPersonID',
    'BillToPerson',
];

/**
 * Uncapped `'simple'` read of non-voided order headers for the Orders executive dashboard.
 *
 * Avoids both the 500-row entity cap on `GetOrders({ Preset: 'all' })` (which truncated KPIs and
 * logged a console.error on datasets > 500 orders) and the cost of instantiating thousands of full
 * `BaseEntity` objects when only summary columns are needed.
 */
export async function GetDashboardOrders(user?: UserInfo): Promise<MJODashboardOrderRow[]> {
    return runRows<MJODashboardOrderRow>(
        MJO_ENTITIES.OrderHeader,
        [`Status <> 'Voided'`],
        'OrderDate DESC',
        0,
        user,
        DASHBOARD_ORDER_FIELDS,
    );
}

/** An unpaid instalment's three aging facts. */
export type MJOOpenInstalmentRow = Pick<mjBizAppsOrdersOrderHeaderPaymentScheduleEntity, 'OrderHeaderID' | 'DueDate' | 'Balance'>;

/**
 * Every unpaid instalment, for the Orders dashboard's aging (bc-aidp-next-golive#481). Customer A/R
 * reads the same rows with their invoice facts through {@link GetOpenInstalmentDetails}.
 *
 * The rows are the ones `vwOrderHeaders.NextDueDate` reads, from the same `UnpaidInstalmentClauses`
 * (`overdue.ts`): live rows that still owe something. A second definition here would let the aging
 * bar and the overdue flag disagree about which instalments count.
 *
 * Earliest due first, which is the order {@link AddOrderToAgingBuckets} takes them in.
 *
 * Uncapped and `'simple'`, like {@link GetDashboardOrders}: a capped read would silently age the
 * instalments past the cap on their order's header date.
 */
export async function GetOpenInstalments(user?: UserInfo): Promise<MJOOpenInstalmentRow[]> {
    return runRows<MJOOpenInstalmentRow>(
        MJO_ENTITIES.OrderHeaderPaymentSchedule,
        UnpaidInstalmentClauses(),
        'DueDate',
        0,
        user,
        ['OrderHeaderID', 'DueDate', 'Balance'],
    );
}

/**
 * An uncapped `'simple'` read that THROWS when the read fails.
 *
 * `runRows` logs a failure and hands back an empty list, which is right for a tile that can show a
 * dash. It is wrong for a page that totals what it is given: "the read failed" and "nobody owes
 * anything" would render the same, and after a refresh the failed read would empty a page that was
 * correct a moment ago. The Customer A/R page keeps what it has when this throws.
 */
async function requireRows<T>(entityName: string, filters: string[], orderBy: string, user: UserInfo | undefined, fields: string[]): Promise<T[]> {
    const result = await new RunView().RunView<T>(
        { EntityName: entityName, ExtraFilter: filters.filter(Boolean).join(' AND '), OrderBy: orderBy, IgnoreMaxRows: true, Fields: fields, ResultType: 'simple' },
        user ?? currentUser(),
    );
    if (!result.Success) throw new Error(result.ErrorMessage || `"${entityName}" could not be read.`);
    return result.Results ?? [];
}

/** The entity-object counterpart of {@link requireRows}: a capped read that throws when it fails. */
async function requireEntities<T>(entityName: string, filters: string[], orderBy: string, maxRows: number, user: UserInfo | undefined): Promise<T[]> {
    const result = await new RunView().RunView<T>(
        { EntityName: entityName, ExtraFilter: filters.filter(Boolean).join(' AND '), OrderBy: orderBy, MaxRows: maxRows, ResultType: 'entity_object' },
        user ?? currentUser(),
    );
    if (!result.Success) throw new Error(result.ErrorMessage || `"${entityName}" could not be read.`);
    return result.Results ?? [];
}

/**
 * Batch dashboard orders + unpaid instalments in a single `rv.RunViews([...])` GraphQL request.
 */
export async function GetDashboardOrdersAndInstalments(
    user?: UserInfo,
): Promise<{ Orders: MJODashboardOrderRow[]; Instalments: MJOOpenInstalmentRow[] }> {
    const rv = new RunView();
    const effectiveUser = user ?? currentUser();
    const [ordersRes, instalmentsRes] = await rv.RunViews(
        [
            {
                EntityName: MJO_ENTITIES.OrderHeader,
                ExtraFilter: `Status <> 'Voided'`,
                OrderBy: 'OrderDate DESC',
                IgnoreMaxRows: true,
                Fields: DASHBOARD_ORDER_FIELDS,
                ResultType: 'simple',
            },
            {
                EntityName: MJO_ENTITIES.OrderHeaderPaymentSchedule,
                ExtraFilter: UnpaidInstalmentClauses().filter(Boolean).join(' AND '),
                OrderBy: 'DueDate',
                IgnoreMaxRows: true,
                Fields: ['OrderHeaderID', 'DueDate', 'Balance'],
                ResultType: 'simple',
            },
        ],
        effectiveUser,
    );
    if (!ordersRes?.Success) {
        console.error(
            `[orders-queries] Aggregate read failed for "${MJO_ENTITIES.OrderHeader}" — ${ordersRes?.ErrorMessage ?? 'no error message supplied'}`,
        );
    }
    if (!instalmentsRes?.Success) {
        console.error(
            `[orders-queries] Aggregate read failed for "${MJO_ENTITIES.OrderHeaderPaymentSchedule}" — ${instalmentsRes?.ErrorMessage ?? 'no error message supplied'}`,
        );
    }
    return {
        Orders: ordersRes?.Success ? ((ordersRes.Results as MJODashboardOrderRow[] | undefined) ?? []) : [],
        Instalments: instalmentsRes?.Success ? ((instalmentsRes.Results as MJOOpenInstalmentRow[] | undefined) ?? []) : [],
    };
}

/**
 * The invoicing service each company sends its invoices through, by company id (lower case): the
 * provider type's name, for example "Bill.com". A company with no active one is absent.
 *
 * Read synchronously from `OrdersEngine` (0 extra HTTP round trips). For wording only ("this sends
 * the invoice through …"). A failure returns an empty map: the order bills the same way whether or
 * not the screen can name the service.
 */
export async function GetInvoiceServiceByCompany(user?: UserInfo): Promise<Map<string, string>> {
    const services = new Map<string, string>();
    try {
        const md = new Metadata();
        await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
        const engine = OrdersEngine.Instance;
        const nameOf = new Map<string, string>();
        for (const code of INVOICE_SERVICE_TYPE_CODES) {
            const typeRow = engine.PaymentProviderTypeByCode(code);
            if (typeRow?.ID && typeRow.Name) {
                nameOf.set(typeRow.ID.toLowerCase(), typeRow.Name);
            }
        }
        if (!nameOf.size) return services;
        const activeProviders = engine.PaymentProviders
            .filter((p) => p.IsActive && p.PaymentProviderTypeID && nameOf.has(p.PaymentProviderTypeID.toLowerCase()))
            .sort((a, b) => (a.Name ?? '').localeCompare(b.Name ?? ''));
        for (const p of activeProviders) {
            const name = nameOf.get(String(p.PaymentProviderTypeID).toLowerCase());
            if (name && p.CompanyID) services.set(p.CompanyID.toLowerCase(), name);
        }
    } catch {
        /* wording only */
    }
    return services;
}

/** Provider type codes that send invoices to the customer. The Billing worklist keeps the same list. */
const INVOICE_SERVICE_TYPE_CODES = ['BillCom'];

/** An order with a balance, as the Customer A/R page reads it. */
export type MJOReceivableOrderRow = Pick<
    mjBizAppsOrdersOrderHeaderEntity,
    | 'ID'
    | 'OrderNumber'
    | 'Status'
    | 'OrderDate'
    | 'DueDate'
    | 'TotalGross'
    | 'AmountPaid'
    | 'Balance'
    | 'CompanyID'
    | 'Company'
    | 'BillToOrganizationID'
    | 'BillToOrganization'
    | 'BillToPersonID'
    | 'BillToPerson'
>;

/**
 * Every live order with a non-zero balance, for the Customer A/R page: what is owed, and credit held.
 *
 * UNCAPPED. The read it replaces took 5,000 entity objects newest first, so past the cap it was the
 * OLDEST orders that dropped out, which on an aging page are the ones that matter most, and nothing
 * said so. This reads plain rows of the fourteen columns the page uses, and throws on failure (see
 * `requireRows`).
 */
export async function GetReceivableOrders(
    user?: UserInfo,
    companyIDs?: string[] | null,
): Promise<MJOReceivableOrderRow[]> {
    const filters = [`Status NOT IN ('Draft','Quoted','Voided')`, `Balance <> 0`];
    if (companyIDs != null) {
        const list = uuidList(companyIDs);
        if (!list) return [];
        filters.push(`CompanyID IN (${list})`);
    }
    return requireRows<MJOReceivableOrderRow>(
        MJO_ENTITIES.OrderHeader,
        filters,
        'OrderDate DESC',
        user,
        ['ID', 'OrderNumber', 'Status', 'OrderDate', 'DueDate', 'TotalGross', 'AmountPaid', 'Balance', 'CompanyID', 'Company', 'BillToOrganizationID', 'BillToOrganization', 'BillToPersonID', 'BillToPerson'],
    );
}

/** An unpaid instalment with what the Customer A/R page shows of it: its number, invoice and state. */
export type MJOOpenInstalmentDetailRow = Pick<
    mjBizAppsOrdersOrderHeaderPaymentScheduleEntity,
    'ID' | 'OrderHeaderID' | 'InstallmentNumber' | 'DueDate' | 'Amount' | 'AmountPaid' | 'Balance' | 'Status' | 'DocumentNumber' | 'InvoicedAt'
>;

/**
 * Every unpaid instalment with its invoice facts, for the Customer A/R page (bc-aidp-next-golive#481).
 *
 * The same rows as {@link GetOpenInstalments}, from the same `UnpaidInstalmentClauses`, with the
 * columns that say whether a row has been invoiced (`Status`, `DocumentNumber`, `InvoicedAt`). A
 * `Scheduled` row has no invoice behind it, so the page lists it beside the receivable, not in it.
 *
 * Earliest due first and uncapped, for the reasons given on {@link GetOpenInstalments}. Throws on
 * failure, like {@link GetReceivableOrders}.
 */
export async function GetOpenInstalmentDetails(user?: UserInfo): Promise<MJOOpenInstalmentDetailRow[]> {
    return requireRows<MJOOpenInstalmentDetailRow>(
        MJO_ENTITIES.OrderHeaderPaymentSchedule,
        UnpaidInstalmentClauses(),
        'DueDate, InstallmentNumber',
        user,
        ['ID', 'OrderHeaderID', 'InstallmentNumber', 'DueDate', 'Amount', 'AmountPaid', 'Balance', 'Status', 'DocumentNumber', 'InvoicedAt'],
    );
}

/**
 * Batch Customer A/R receivable orders + unpaid instalment details in a single `rv.RunViews([...])`
 * request. Throws on failure of either read so the page preserves its last known totals.
 */
export async function GetReceivableOrdersAndInstalments(
    user?: UserInfo,
    companyIDs?: string[] | null,
): Promise<{ Orders: MJOReceivableOrderRow[]; Instalments: MJOOpenInstalmentDetailRow[] }> {
    const orderFilters = [`Status NOT IN ('Draft','Quoted','Voided')`, `Balance <> 0`];
    if (companyIDs != null) {
        const list = uuidList(companyIDs);
        if (!list) return { Orders: [], Instalments: [] };
        orderFilters.push(`CompanyID IN (${list})`);
    }
    const rv = new RunView();
    const effectiveUser = user ?? currentUser();
    const [ordersRes, instalmentsRes] = await rv.RunViews(
        [
            {
                EntityName: MJO_ENTITIES.OrderHeader,
                ExtraFilter: orderFilters.join(' AND '),
                OrderBy: 'OrderDate DESC',
                IgnoreMaxRows: true,
                Fields: ['ID', 'OrderNumber', 'Status', 'OrderDate', 'DueDate', 'TotalGross', 'AmountPaid', 'Balance', 'CompanyID', 'Company', 'BillToOrganizationID', 'BillToOrganization', 'BillToPersonID', 'BillToPerson'],
                ResultType: 'simple',
            },
            {
                EntityName: MJO_ENTITIES.OrderHeaderPaymentSchedule,
                ExtraFilter: UnpaidInstalmentClauses().filter(Boolean).join(' AND '),
                OrderBy: 'DueDate, InstallmentNumber',
                IgnoreMaxRows: true,
                Fields: ['ID', 'OrderHeaderID', 'InstallmentNumber', 'DueDate', 'Amount', 'AmountPaid', 'Balance', 'Status', 'DocumentNumber', 'InvoicedAt'],
                ResultType: 'simple',
            },
        ],
        effectiveUser,
    );
    if (!ordersRes?.Success) {
        throw new Error(ordersRes?.ErrorMessage || `"${MJO_ENTITIES.OrderHeader}" could not be read.`);
    }
    if (!instalmentsRes?.Success) {
        throw new Error(instalmentsRes?.ErrorMessage || `"${MJO_ENTITIES.OrderHeaderPaymentSchedule}" could not be read.`);
    }
    return {
        Orders: (ordersRes.Results as MJOReceivableOrderRow[] | undefined) ?? [],
        Instalments: (instalmentsRes.Results as MJOOpenInstalmentDetailRow[] | undefined) ?? [],
    };
}

/** Lines belonging to one order. */
export async function GetOrderLines(
    orderHeaderID: string,
    user?: UserInfo,
): Promise<mjBizAppsOrdersOrderLineEntity[]> {
    if (!UUID_PATTERN.test(orderHeaderID)) return [];
    return run<mjBizAppsOrdersOrderLineEntity>(
        MJO_ENTITIES.OrderLine,
        [`OrderHeaderID = '${orderHeaderID}'`],
        'LineNumber',
        undefined,
        user,
    );
}

/**
 * Lines for MANY orders in one query, grouped by order id.
 *
 * WHY THIS EXISTS ALONGSIDE `GetOrderLines`. The fulfillment board needs the lines of every posted
 * order, and asking per order is one round trip per order — fine against a seeded fixture, visibly
 * slow the moment a company has a few hundred posted orders. The single-order function stays because
 * the editor genuinely wants one order's lines.
 */
export async function GetOrderLinesForOrders(
    orderHeaderIDs: string[],
    user?: UserInfo,
): Promise<Map<string, mjBizAppsOrdersOrderLineEntity[]>> {
    const grouped = new Map<string, mjBizAppsOrdersOrderLineEntity[]>();
    const list = uuidList(orderHeaderIDs);
    if (!list) return grouped;

    const rows = await run<mjBizAppsOrdersOrderLineEntity>(
        MJO_ENTITIES.OrderLine,
        [`OrderHeaderID IN (${list})`],
        'LineNumber',
        // One cap for the whole board rather than per order, so a single enormous order cannot
        // silently crowd out every other one.
        5000,
        user,
    );

    for (const row of rows) {
        const key = String(row.OrderHeaderID ?? '');
        const existing = grouped.get(key);
        if (existing) existing.push(row);
        else grouped.set(key, [row]);
    }
    return grouped;
}

/**
 * The ids of an order's lines — the key both consequence grids filter on.
 *
 * @returns Line ids in line-number order. Empty when the order has no lines or the id is not a
 *          UUID; callers must treat empty as "there is nothing to show", never as a filter.
 */
export async function GetOrderLineIDs(orderHeaderID: string, user?: UserInfo): Promise<string[]> {
    const lines = await GetOrderLines(orderHeaderID, user);
    return lines.map((line) => String(line.ID ?? '')).filter((id) => UUID_PATTERN.test(id));
}

/* ── The order's consequences: what it booked, and what it started ─────────────
 *
 * The subscriptions tab renders through `mj-entity-data-grid` (@memberjunction/ng-entity-viewer),
 * which takes a `RunViewParams` and does its own loading, paging and column generation — so the job
 * for that one is NOT to fetch and reshape rows, it is to hand the grid the right question. A
 * subscription records the line that brought it into existence (`OrderLineID`, D39/D40), so it is
 * keyed on the order's LINES and an order with no lines can have none.
 *
 * The accounting tab used to work the same way and no longer can: a journal entry names the one
 * record that caused it (`LinkedRecordID`, D25), and for a single order that is four different
 * kinds of record. See the section below.
 */

/* ── The order's accounting tab: origins, dates, and the gross rollup ─────────
 *
 * THE BUG THIS SHAPE EXISTS TO PREVENT (golive #183). The rollup used to fetch journals for the
 * ORDER LINES only, throw away the dates, and hand the lines to `NetLines`. `NetLines` nets debits
 * against credits per (company × account × dimensions) and DROPS any group that comes out at zero —
 * correct for building a GL batch, wrong for a display. On an event order the November recognition
 * debit cancelled the booking credit, so the Deferred Revenue row vanished and the screen read
 * `Dr AR 895 / Cr Sales 895`: revenue, on a screen, for an event that has not happened.
 *
 * So this section keeps debits and credits apart ({@link GrossLines}), keeps every group, and reads
 * the dates it needs to answer "as of when?" — and `NetLines` is left exactly as it is, because the
 * server's batch engine shares it and netting is right there.
 *
 * ONE LOAD, THREE VIEWS. {@link LoadOrderJournalData} fetches once; {@link BuildOrderJournalRollup}
 * and {@link BuildOrderJournalEntryRows} are pure functions over that snapshot. Rolled up and By
 * line therefore cannot disagree about what is included, and moving the As-of date re-renders
 * without another round trip.
 */

/** Which date decides whether an entry is "in" — the entry's own, or its batch's GL date. */
export type OrderJournalDateBasis = 'effective' | 'posting';

/** The two controls above the accounting tab, shared by Rolled up and By line. */
export interface OrderJournalViewOptions {
    /** `YYYY-MM-DD` (or anything {@link ToISODate} reads), null/undefined for lifetime — the default. */
    AsOf?: DateCell;
    /** Defaults to `'effective'`. */
    Basis?: OrderJournalDateBasis;
}

/**
 * Every record whose journal entries belong to an order.
 *
 * A JE points at the ONE record that caused it (`LinkedRecordID`, D25), and for a single order that
 * is four different kinds of record: the order line (booking, and an event's recognition entries),
 * the subscription term (a membership's recognition entries — `OrderJournalEntryFactory.ts:435`
 * picks the term over the line whenever there is one), the payment allocation line (Dr Cash / Cr AR,
 * intercompany legs, refund reversals) and the payment header (the processing fee).
 *
 * Filtering on the lines alone — which is what the rollup and the By line grid both used to do —
 * therefore misses every membership recognition entry and every payment entry on the order.
 */
export interface OrderJournalOrigins {
    /** Ids to match `LinkedRecordID` against. Empty means "this order has no journals", never "all". */
    IDs: string[];
    /** Just the ledger side — order lines and their subscription terms. What rev-rec charts. */
    LineAndTermIDs: string[];
    /** Payment header id (lowercased) → how many OTHER orders that payment is also allocated to. */
    SharedPaymentOrderCounts: Record<string, number>;
}

const NO_ORIGINS: OrderJournalOrigins = { IDs: [], LineAndTermIDs: [], SharedPaymentOrderCounts: {} };

interface PaymentAllocationRow {
    ID: string;
    PaymentHeaderID: string;
    OrderHeaderID: string | null;
}

/**
 * How many OTHER orders each payment is allocated to. Pure.
 *
 * A payment's header entry (the processing fee) is one JE, and a payment can settle several orders.
 * Andrew's call on #183 is to show it in FULL on each order and say so, rather than pro-rate a fee
 * across orders and have four screens each showing a number that appears nowhere in the ledger.
 *
 * @param rows Allocation lines for the payments in question — every order, not just this one.
 * @param orderHeaderID The order being displayed; it is not counted as one of the "other" orders.
 */
export function CountSharedPaymentOrders(
    rows: Array<{ PaymentHeaderID?: string | null; OrderHeaderID?: string | null }>,
    orderHeaderID: string,
): Record<string, number> {
    const mine = orderHeaderID.toLowerCase();
    const others = new Map<string, Set<string>>();
    for (const row of rows) {
        const payment = (row.PaymentHeaderID ?? '').toLowerCase();
        const order = (row.OrderHeaderID ?? '').toLowerCase();
        if (!payment || !order || order === mine) continue;
        const seen = others.get(payment) ?? new Set<string>();
        seen.add(order);
        others.set(payment, seen);
    }
    const counts: Record<string, number> = {};
    for (const [payment, seen] of others) counts[payment] = seen.size;
    return counts;
}

/**
 * Resolve every origin whose journals belong to this order.
 *
 * Several reads, because there is no single column that names the order: terms hang off the lines,
 * installments and allocations name the order header, and the payment headers come from the allocations.
 *
 * @returns Empty ids when the order has no lines AND no payments — callers must treat that as
 *          "nothing to show", never as an unfiltered query.
 */
export async function GetOrderJournalOrigins(
    orderHeaderID: string,
    orderLineIDs: string[],
    user?: UserInfo,
): Promise<OrderJournalOrigins> {
    const lineList = uuidList(orderLineIDs);
    const isOrder = UUID_PATTERN.test(orderHeaderID);
    if (!lineList && !isOrder) return NO_ORIGINS;

    // One request for the three reads that do not depend on each other. An installment's invoice posts
    // its billing entry (AR against deferred revenue) on the schedule row, not on a line, so an order
    // billed by installment showed no AR at all without the third.
    const [terms, allocations, instalments] = await runRowsBatch(
        [
            lineList ? { Entity: MJO_ENTITIES.SubscriptionTerm, Filter: `OrderLineID IN (${lineList})`, Fields: ['ID'] } : null,
            isOrder ? { Entity: MJO_ENTITIES.PaymentLine, Filter: `OrderHeaderID = '${orderHeaderID}'`, Fields: ['ID', 'PaymentHeaderID', 'OrderHeaderID'] } : null,
            isOrder ? { Entity: MJO_ENTITIES.OrderHeaderPaymentSchedule, Filter: `OrderHeaderID = '${orderHeaderID}'`, Fields: ['ID'] } : null,
        ],
        500,
        user,
    ) as [Array<{ ID: string }>, PaymentAllocationRow[], Array<{ ID: string }>];

    const paymentIDs = [
        ...new Set(allocations.map((row) => row.PaymentHeaderID ?? '').filter((id) => UUID_PATTERN.test(id))),
    ];

    // Second pass over the SAME payments, this time unfiltered by order, to learn who else they pay.
    const paymentList = uuidList(paymentIDs);
    const siblings = paymentList
        ? await runRows<PaymentAllocationRow>(
              MJO_ENTITIES.PaymentLine,
              [`PaymentHeaderID IN (${paymentList})`],
              'ID',
              1000,
              user,
              ['ID', 'PaymentHeaderID', 'OrderHeaderID'],
          )
        : [];

    const isUUID = (id: string): boolean => UUID_PATTERN.test(id);
    const LineAndTermIDs = [...orderLineIDs, ...terms.map((term) => term.ID)].filter(isUUID);
    const IDs = [
        ...LineAndTermIDs,
        ...instalments.map((instalment) => instalment.ID),
        ...allocations.map((allocation) => allocation.ID),
        ...paymentIDs,
    ].filter(isUUID);

    return {
        IDs,
        LineAndTermIDs,
        SharedPaymentOrderCounts: CountSharedPaymentOrders(siblings, orderHeaderID),
    };
}

/** A dimension tag on a rolled-up journal line, already labeled. */
export interface OrderJournalDimension {
    Name: string;
    Value: string;
}

/** One row of the display-only order journal — gross, so an account may carry BOTH columns. */
export interface OrderJournalRollupRow {
    Key: string;
    CompanyID: string;
    Company: string;
    GLAccountID: string;
    AccountCode: string;
    AccountName: string;
    Dimensions: OrderJournalDimension[];
    /** Which way the account nets. A gross row can still show a debit AND a credit. */
    Side: NetGroup['side'];
    Debit: number;
    Credit: number;
    SourceLineCount: number;
}

/** One company's books — a real JE is single-company, so the rollup is too. */
export interface OrderJournalCard {
    CompanyID: string;
    Company: string;
    Rows: OrderJournalRollupRow[];
    TotalDebit: number;
    TotalCredit: number;
}

/** The order-level JE is a UI aggregation of the per-line journals — never a stored row. */
export interface OrderJournalRollup {
    Cards: OrderJournalCard[];
    TotalDebit: number;
    TotalCredit: number;
    JournalCount: number;
    /** Entries the As-of date pushed out of view. */
    ExcludedAfterAsOf: number;
    /** Entries excluded on the posting-date basis because their batch is still on its way (or absent). */
    ExcludedNotPosted: number;
    /**
     * Entries excluded on the posting-date basis because their batch was Cancelled, Failed or
     * Archived: it will not post as it stands, so they are not "not yet posted" (#790).
     */
    ExcludedStoppedBatch: number;
    /** One line per payment whose fee entry is also carried in full on other orders. */
    SharedPaymentNotes: string[];
}

/** One stored journal entry, with the batch context By line shows next to it. */
export interface OrderJournalEntryRow {
    ID: string;
    EntryNumber: string;
    Company: string;
    Description: string;
    EffectiveDate: DateCell;
    BatchNumber: string;
    BatchStatus: string;
    BatchPostingDate: DateCell;
    Debit: number;
    Credit: number;
    /** >0 when this entry is a payment fee shown in full on this many other orders as well. */
    SharedWithOtherOrders: number;
    /** The entry's own lines, for the row's expansion: account, dimensions and amounts. */
    Lines: OrderJournalEntryLine[];
}

/** One line of a journal entry as the Entries view lists it under its entry. */
export interface OrderJournalEntryLine {
    ID: string;
    AccountCode: string;
    AccountName: string;
    Dimensions: OrderJournalDimension[];
    Debit: number;
    Credit: number;
}

export interface JournalHeaderRow {
    ID: string;
    CompanyID: string;
    Company: string;
    EntryNumber: string | null;
    /** The entry type's name — Order Booking, Payment Receipt, a recognition type. */
    EntryType: string | null;
    Description: string | null;
    EffectiveDate: DateCell;
    JournalEntryBatchID: string | null;
    LinkedRecordID: string | null;
}

export interface JournalLineRow {
    ID: string;
    JournalEntryID: string;
    GLAccountID: string;
    GLAccount: string;
    DebitAmount: number | null;
    CreditAmount: number | null;
}

export interface JournalLineDimRow {
    JournalEntryLineID: string;
    DimensionID: string;
    DimensionValueID: string;
    Dimension: string;
    DimensionValue: string;
}

export interface JournalBatchRow {
    ID: string;
    JournalEntryBatchNumber: string | null;
    Status: string | null;
    PostingDate: DateCell;
}

export interface GLAccountRow {
    ID: string;
    Code: string;
    Name: string;
}

export interface RollupLabels {
    Company: Record<string, string>;
    Account: Record<string, { Code: string; Name: string }>;
    Dimension: Record<string, string>;
    DimensionValue: Record<string, string>;
}

/** Everything the accounting tab needs, fetched once and then filtered in memory. */
export interface OrderJournalData {
    Journals: JournalHeaderRow[];
    Lines: JournalLineRow[];
    Dims: JournalLineDimRow[];
    Accounts: GLAccountRow[];
    /** Batch id, lowercased → the batch. Entries with no batch are simply absent. */
    Batches: Record<string, JournalBatchRow>;
    /** Payment header id, lowercased → other orders sharing that payment's fee entry. */
    SharedPaymentOrderCounts: Record<string, number>;
}

const EMPTY_DATA: OrderJournalData = {
    Journals: [],
    Lines: [],
    Dims: [],
    Accounts: [],
    Batches: {},
    SharedPaymentOrderCounts: {},
};

const EMPTY_ROLLUP: OrderJournalRollup = {
    Cards: [],
    TotalDebit: 0,
    TotalCredit: 0,
    JournalCount: 0,
    ExcludedAfterAsOf: 0,
    ExcludedNotPosted: 0,
    ExcludedStoppedBatch: 0,
    SharedPaymentNotes: [],
};

/**
 * Fetch every journal behind an order, once.
 *
 * `EffectiveDate` and `JournalEntryBatchID` are on the select list deliberately: the old rollup read
 * `['ID','CompanyID','Company']` and so had no way to answer "as of when", which is how a
 * forward-dated recognition entry came to be silently folded into today's picture.
 */
export async function LoadOrderJournalData(
    origins: OrderJournalOrigins,
    user?: UserInfo,
): Promise<OrderJournalData> {
    const list = uuidList(origins.IDs);
    if (!list) return EMPTY_DATA;

    const Journals = await runRows<JournalHeaderRow>(
        MJO_ACCOUNTING_ENTITIES.JournalEntry,
        [`LinkedRecordID IN (${list})`],
        'EffectiveDate',
        500,
        user,
        [
            'ID',
            'CompanyID',
            'Company',
            'EntryNumber',
            'EntryType',
            'Description',
            'EffectiveDate',
            'JournalEntryBatchID',
            'LinkedRecordID',
        ],
    );
    if (Journals.length === 0) return { ...EMPTY_DATA, SharedPaymentOrderCounts: origins.SharedPaymentOrderCounts };

    const { lines: Lines, dims: Dims } = await loadJournalLinesAndDims(Journals.map((j) => j.ID), user);
    const Accounts = await loadGLAccounts(Lines.map((line) => line.GLAccountID), user);
    const Batches = await loadJournalBatches(Journals.map((j) => j.JournalEntryBatchID), user);
    return { Journals, Lines, Dims, Accounts, Batches, SharedPaymentOrderCounts: origins.SharedPaymentOrderCounts };
}

/** What the As-of date and the basis toggle left in, and what they took out. */
export interface OrderJournalDateFilter {
    Journals: JournalHeaderRow[];
    ExcludedAfterAsOf: number;
    ExcludedNotPosted: number;
    ExcludedStoppedBatch: number;
}

/** Batch statuses that end without posting: an entry in one is not on its way to the GL. */
const STOPPED_BATCH_STATUSES = new Set(['Cancelled', 'Failed', 'Archived']);

/**
 * Apply the As-of date and the date basis. Pure.
 *
 * On the **effective** basis an entry is dated by its own `EffectiveDate` — the subledger date — and
 * every entry has one.
 *
 * On the **posting** basis an entry is dated by the `PostingDate` of the batch it belongs to, and
 * only a `Posted` batch counts: an entry sitting in a Pending, Approved or Sent batch, or in no
 * batch at all, has not reached the GL and so is excluded outright, As-of date or not. An entry in
 * a Cancelled, Failed or Archived batch is excluded too, and counted apart from those still on
 * their way.
 */
export function FilterOrderJournals(
    data: OrderJournalData,
    options: OrderJournalViewOptions = {},
): OrderJournalDateFilter {
    const asOf = options.AsOf ? ToISODate(options.AsOf) : null;
    const posting = options.Basis === 'posting';
    const result: OrderJournalDateFilter = { Journals: [], ExcludedAfterAsOf: 0, ExcludedNotPosted: 0, ExcludedStoppedBatch: 0 };

    for (const journal of data.Journals) {
        const batch = batchOf(data, journal);
        if (posting && (batch?.Status ?? '') !== 'Posted') {
            if (STOPPED_BATCH_STATUSES.has(batch?.Status ?? '')) result.ExcludedStoppedBatch += 1;
            else result.ExcludedNotPosted += 1;
            continue;
        }
        const day = ToISODate(posting ? batch?.PostingDate : journal.EffectiveDate);
        if (asOf && (day === null || day > asOf)) {
            result.ExcludedAfterAsOf += 1;
            continue;
        }
        result.Journals.push(journal);
    }
    return result;
}

/** One (company × GL account × dimension combo), with debits and credits kept apart. */
export interface GrossGroup {
    companyId: string;
    glAccountId: string;
    accountCode?: string;
    dims: NettableLine['dims'];
    dimKey: string;
    debit: number;
    credit: number;
    sourceLineCount: number;
}

/**
 * The gross sibling of `NetLines`: same grouping, but debits and credits stay in their own columns
 * and NO group is dropped. Pure.
 *
 * This is the actual fix for #183. `NetLines` collapses each group to one side and deletes anything
 * that nets to zero, which is right for a GL batch and destructive for a display — an account that
 * received money and then released it reads as if it was never involved. Here the same account keeps
 * both figures, so the reader watches 895 arrive in Deferred Revenue and leave again.
 */
export function GrossLines(
    lines: NettableLine[],
    accounts?: Readonly<Record<string, { Code: string; Name: string }>>,
): GrossGroup[] {
    const map = new Map<string, GrossGroup>();
    for (const line of lines) {
        const dims = [...line.dims].sort((a, b) => a.DimensionID.localeCompare(b.DimensionID));
        const dimKey = dims.map((d) => `${d.DimensionID}:${d.DimensionValueID}`).join('|');
        const key = `${line.companyId}#${line.glAccountId}#${dimKey}`;
        let group = map.get(key);
        if (!group) {
            const accountCode = accounts?.[line.glAccountId.toLowerCase()]?.Code;
            group = {
                companyId: line.companyId,
                glAccountId: line.glAccountId,
                ...(accountCode ? { accountCode } : {}),
                dims,
                dimKey,
                debit: 0,
                credit: 0,
                sourceLineCount: 0,
            };
            map.set(key, group);
        }
        group.debit += line.debit;
        group.credit += line.credit;
        group.sourceLineCount += 1;
    }
    return sortAsJournal([...map.values()]);
}

/** A journal lists every debit, then every credit, company by company. A both-sided row nets first. */
function sortAsJournal(groups: GrossGroup[]): GrossGroup[] {
    return [...groups].sort((a, b) => {
        const byCompany = a.companyId.localeCompare(b.companyId);
        if (byCompany !== 0) return byCompany;
        const sideA = a.debit >= a.credit ? 0 : 1;
        const sideB = b.debit >= b.credit ? 0 : 1;
        if (sideA !== sideB) return sideA - sideB;
        const codeA = a.accountCode ?? '';
        const codeB = b.accountCode ?? '';
        if (codeA !== codeB) {
            if (!codeA) return 1;
            if (!codeB) return -1;
            return codeA.localeCompare(codeB);
        }
        return a.glAccountId.localeCompare(b.glAccountId);
    });
}

/**
 * Turn grouped journal lines into display rows. Pure — the form never aggregates itself.
 *
 * Preserves the caller's order. Labels are looked up by lowercased id so SQL Server / PostgreSQL
 * UUID casing cannot split a key.
 */
export function PresentOrderJournalRollup(groups: GrossGroup[], labels: RollupLabels): OrderJournalRollupRow[] {
    return groups.map((group) => {
        const account = labels.Account[group.glAccountId.toLowerCase()];
        return {
            Key: `${group.companyId}#${group.glAccountId}#${group.dimKey}`,
            CompanyID: group.companyId,
            Company: labels.Company[group.companyId.toLowerCase()] || group.companyId,
            GLAccountID: group.glAccountId,
            AccountCode: account?.Code ?? '',
            AccountName: account?.Name || group.glAccountId,
            Dimensions: presentDimensions(group.dims, labels),
            Side: group.debit >= group.credit ? 'Debit' : 'Credit',
            Debit: group.debit,
            Credit: group.credit,
            SourceLineCount: group.sourceLineCount,
        };
    });
}

/** Split a flat rollup into one card per company, keeping the incoming order inside each. */
export function GroupOrderJournalByCompany(rows: OrderJournalRollupRow[]): OrderJournalCard[] {
    const cards: OrderJournalCard[] = [];
    const index = new Map<string, OrderJournalCard>();
    for (const row of rows) {
        const key = row.CompanyID.toLowerCase();
        let card = index.get(key);
        if (!card) {
            card = {
                CompanyID: row.CompanyID,
                Company: row.Company,
                Rows: [],
                TotalDebit: 0,
                TotalCredit: 0,
            };
            index.set(key, card);
            cards.push(card);
        }
        card.Rows.push(row);
        card.TotalDebit += row.Debit;
        card.TotalCredit += row.Credit;
    }
    return cards;
}

/**
 * The order-level journal: every entry from every origin, gross, as of the chosen date and basis.
 *
 * A DISPLAY aggregation. Orders books one JE per line (and per term, per allocation, per payment);
 * there is no stored "order journal" row. Pure over {@link LoadOrderJournalData}'s snapshot.
 */
export function BuildOrderJournalRollup(
    data: OrderJournalData,
    options: OrderJournalViewOptions = {},
): OrderJournalRollup {
    const filtered = FilterOrderJournals(data, options);
    if (filtered.Journals.length === 0) {
        return {
            ...EMPTY_ROLLUP,
            ExcludedAfterAsOf: filtered.ExcludedAfterAsOf,
            ExcludedNotPosted: filtered.ExcludedNotPosted,
            ExcludedStoppedBatch: filtered.ExcludedStoppedBatch,
        };
    }

    const kept = new Set(filtered.Journals.map((journal) => journal.ID.toLowerCase()));
    const lines = data.Lines.filter((line) => kept.has(line.JournalEntryID.toLowerCase()));
    const labels = rollupLabels(filtered.Journals, lines, data.Dims, data.Accounts);
    const rows = PresentOrderJournalRollup(
        GrossLines(toNettableLines(filtered.Journals, lines, data.Dims), labels.Account),
        labels,
    );
    const cards = GroupOrderJournalByCompany(rows);
    return {
        Cards: cards,
        TotalDebit: cards.reduce((sum, card) => sum + card.TotalDebit, 0),
        TotalCredit: cards.reduce((sum, card) => sum + card.TotalCredit, 0),
        JournalCount: filtered.Journals.length,
        ExcludedAfterAsOf: filtered.ExcludedAfterAsOf,
        ExcludedNotPosted: filtered.ExcludedNotPosted,
        ExcludedStoppedBatch: filtered.ExcludedStoppedBatch,
        SharedPaymentNotes: sharedPaymentNotes(data, filtered.Journals),
    };
}

/**
 * Every included entry, unnetted, with its batch context. Pure.
 *
 * Same snapshot and same filter as {@link BuildOrderJournalRollup}, which is the only way the two
 * views can be guaranteed to agree about what is in scope.
 */
export function BuildOrderJournalEntryRows(
    data: OrderJournalData,
    options: OrderJournalViewOptions = {},
): OrderJournalEntryRow[] {
    const filtered = FilterOrderJournals(data, options);
    const labels = rollupLabels(filtered.Journals, data.Lines, data.Dims, data.Accounts);
    const dimsByLine = new Map<string, OrderJournalDimension[]>();
    for (const dim of data.Dims) {
        const key = dim.JournalEntryLineID.toLowerCase();
        const list = dimsByLine.get(key) ?? [];
        list.push(...presentDimensions([{ DimensionID: dim.DimensionID, DimensionValueID: dim.DimensionValueID }], labels));
        dimsByLine.set(key, list);
    }
    const linesByJournal = new Map<string, OrderJournalEntryLine[]>();
    const totals = new Map<string, { Debit: number; Credit: number }>();
    for (const line of data.Lines) {
        const key = line.JournalEntryID.toLowerCase();
        const total = totals.get(key) ?? { Debit: 0, Credit: 0 };
        total.Debit += line.DebitAmount ?? 0;
        total.Credit += line.CreditAmount ?? 0;
        totals.set(key, total);
        const account = labels.Account[line.GLAccountID.toLowerCase()];
        const list = linesByJournal.get(key) ?? [];
        list.push({
            ID: line.ID,
            AccountCode: account?.Code ?? '',
            AccountName: account?.Name || line.GLAccount,
            Dimensions: dimsByLine.get(line.ID.toLowerCase()) ?? [],
            Debit: line.DebitAmount ?? 0,
            Credit: line.CreditAmount ?? 0,
        });
        linesByJournal.set(key, list);
    }

    return filtered.Journals.map((journal) => {
        const batch = batchOf(data, journal);
        const total = totals.get(journal.ID.toLowerCase());
        return {
            ID: journal.ID,
            EntryNumber: journal.EntryNumber ?? '',
            Company: journal.Company,
            Description: journal.Description ?? '',
            EffectiveDate: journal.EffectiveDate,
            BatchNumber: batch?.JournalEntryBatchNumber ?? '',
            BatchStatus: batch?.Status ?? '',
            BatchPostingDate: batch?.PostingDate ?? null,
            Debit: total?.Debit ?? 0,
            Credit: total?.Credit ?? 0,
            SharedWithOtherOrders: sharedCount(data, journal),
            // Debits first, then credits, as an entry is read; each side in the order it was written.
            Lines: [...(linesByJournal.get(journal.ID.toLowerCase()) ?? [])].sort((x, y) => Number(y.Debit > 0) - Number(x.Debit > 0)),
        };
    });
}

/** A column of an accounting-tab export. Matches MJ's `ExportColumn`, so it goes to the export dialog as is. */
export interface OrderJournalExportColumn {
    name: string;
    displayName: string;
    dataType: 'string' | 'number' | 'dateonly';
    numberFormat?: string;
}

export type OrderJournalExportRow = Record<string, string | number | null>;

/** Rows and columns for the export dialog. Dimension columns depend on which dimensions the rows carry. */
export interface OrderJournalExport {
    Columns: OrderJournalExportColumn[];
    Rows: OrderJournalExportRow[];
}

const EXPORT_AMOUNT_FORMAT = '#,##0.00';

function textColumn(name: string, displayName: string): OrderJournalExportColumn {
    return { name, displayName, dataType: 'string' };
}

function dayColumn(name: string, displayName: string): OrderJournalExportColumn {
    return { name, displayName, dataType: 'dateonly' };
}

function amountColumn(name: string, displayName: string): OrderJournalExportColumn {
    return { name, displayName, dataType: 'number', numberFormat: EXPORT_AMOUNT_FORMAT };
}

/**
 * One column per dimension name, sorted, keyed `Dim1`, `Dim2`… so a dimension called "Name" or
 * "Debit" cannot overwrite a fixed column.
 */
function dimensionColumns(dimensionSets: OrderJournalDimension[][]): {
    Columns: OrderJournalExportColumn[];
    Cells: (dims: OrderJournalDimension[]) => OrderJournalExportRow;
} {
    const names = [...new Set(dimensionSets.flat().map((dim) => dim.Name))].sort((a, b) => a.localeCompare(b));
    const keyByName = new Map(names.map((name, index) => [name, `Dim${index + 1}`]));
    return {
        Columns: names.map((name) => textColumn(keyByName.get(name) ?? name, name)),
        Cells: (dims) => {
            const cells: OrderJournalExportRow = {};
            for (const name of names) cells[keyByName.get(name) ?? name] = null;
            for (const dim of dims) cells[keyByName.get(dim.Name) ?? dim.Name] = dim.Value;
            return cells;
        },
    };
}

/**
 * The By line export: one row per journal LINE of every entry By line shows, with the entry's fields
 * repeated on each of its lines. Pure.
 *
 * The screen shows one row per entry; the export goes one level down because tying out to the GL
 * needs the account and dimensions, which only a line has. Same snapshot and same filter as the
 * screen, so the file holds exactly the entries in view.
 */
export function BuildOrderJournalLineExport(
    data: OrderJournalData,
    options: OrderJournalViewOptions = {},
): OrderJournalExport {
    const filtered = FilterOrderJournals(data, options);
    const labels = rollupLabels(filtered.Journals, data.Lines, data.Dims, data.Accounts);
    const linesByJournal = new Map<string, JournalLineRow[]>();
    for (const line of data.Lines) {
        const key = line.JournalEntryID.toLowerCase();
        const list = linesByJournal.get(key) ?? [];
        list.push(line);
        linesByJournal.set(key, list);
    }
    const dimsByLine = new Map<string, OrderJournalDimension[]>();
    for (const dim of data.Dims) {
        const key = dim.JournalEntryLineID.toLowerCase();
        const list = dimsByLine.get(key) ?? [];
        list.push(...presentDimensions([{ DimensionID: dim.DimensionID, DimensionValueID: dim.DimensionValueID }], labels));
        dimsByLine.set(key, list);
    }

    const pairs = filtered.Journals.flatMap((journal) =>
        (linesByJournal.get(journal.ID.toLowerCase()) ?? []).map((line) => ({ journal, line })),
    );
    const dimensions = dimensionColumns(pairs.map(({ line }) => dimsByLine.get(line.ID.toLowerCase()) ?? []));

    const Rows = pairs.map(({ journal, line }) => {
        const batch = batchOf(data, journal);
        const account = labels.Account[line.GLAccountID.toLowerCase()];
        return {
            EntryNumber: journal.EntryNumber ?? '',
            EntryType: journal.EntryType ?? '',
            Description: journal.Description ?? '',
            Company: journal.Company,
            EffectiveDate: ToISODate(journal.EffectiveDate),
            PostingDate: ToISODate(batch?.PostingDate),
            Batch: batch?.JournalEntryBatchNumber ?? '',
            BatchStatus: batch?.Status ?? 'Not batched',
            AccountCode: account?.Code ?? '',
            AccountName: account?.Name || line.GLAccount,
            Debit: line.DebitAmount ?? 0,
            Credit: line.CreditAmount ?? 0,
            ...dimensions.Cells(dimsByLine.get(line.ID.toLowerCase()) ?? []),
        };
    });

    return {
        Columns: [
            textColumn('EntryNumber', 'Entry'),
            textColumn('EntryType', 'Entry type'),
            textColumn('Description', 'Description'),
            textColumn('Company', 'Company'),
            dayColumn('EffectiveDate', 'Effective date'),
            dayColumn('PostingDate', 'Posting date'),
            textColumn('Batch', 'Batch'),
            textColumn('BatchStatus', 'Batch status'),
            textColumn('AccountCode', 'Account code'),
            textColumn('AccountName', 'Account'),
            amountColumn('Debit', 'Debit'),
            amountColumn('Credit', 'Credit'),
            ...dimensions.Columns,
        ],
        Rows,
    };
}

/** The Rolled up export: the cards' rows, flattened, one row per company × account × dimension set. Pure. */
export function BuildOrderJournalRollupExport(rollup: OrderJournalRollup): OrderJournalExport {
    const rows = rollup.Cards.flatMap((card) => card.Rows);
    const dimensions = dimensionColumns(rows.map((row) => row.Dimensions));
    return {
        Columns: [
            textColumn('Company', 'Company'),
            textColumn('AccountCode', 'Account code'),
            textColumn('AccountName', 'Account'),
            amountColumn('Debit', 'Debit'),
            amountColumn('Credit', 'Credit'),
            amountColumn('Net', 'Net'),
            { name: 'SourceLineCount', displayName: 'Source lines', dataType: 'number' },
            ...dimensions.Columns,
        ],
        Rows: rows.map((row) => ({
            Company: row.Company,
            AccountCode: row.AccountCode,
            AccountName: row.AccountName,
            Debit: row.Debit,
            Credit: row.Credit,
            // Debit less credit, to the cent, as the Summary's Net column shows it.
            Net: (Math.round(row.Debit * 100) - Math.round(row.Credit * 100)) / 100,
            SourceLineCount: row.SourceLineCount,
            ...dimensions.Cells(row.Dimensions),
        })),
    };
}

/**
 * The one-line "what you are not seeing" note under the rollup, or null when nothing is hidden.
 *
 * The As-of date is written the way the rest of the order form writes dates (#791).
 *
 * @example ExcludedEntriesLabel(rollup, '2026-09-10') // '3 entries scheduled after 09/10/2026'
 */
export function ExcludedEntriesLabel(rollup: OrderJournalRollup, asOf?: DateCell): string | null {
    const parts: string[] = [];
    if (rollup.ExcludedAfterAsOf > 0) {
        parts.push(`${plural(rollup.ExcludedAfterAsOf)} scheduled after ${ToISODate(asOf) ? FormatDate(asOf, { Numeric: true }) : 'the As-of date'}`);
    }
    if (rollup.ExcludedNotPosted > 0) {
        parts.push(`${plural(rollup.ExcludedNotPosted)} not yet posted`);
    }
    if (rollup.ExcludedStoppedBatch > 0) {
        const one = rollup.ExcludedStoppedBatch === 1;
        parts.push(`${plural(rollup.ExcludedStoppedBatch)} in ${one ? 'a canceled, failed or archived batch' : 'canceled, failed or archived batches'}`);
    }
    // A semicolon, not a comma: the formatted date carries its own comma ("Sep 1, 2026").
    return parts.length ? parts.join('; ') : null;
}

function plural(count: number): string {
    return `${count} ${count === 1 ? 'entry' : 'entries'}`;
}

function batchOf(data: OrderJournalData, journal: JournalHeaderRow): JournalBatchRow | undefined {
    return journal.JournalEntryBatchID ? data.Batches[journal.JournalEntryBatchID.toLowerCase()] : undefined;
}

function sharedCount(data: OrderJournalData, journal: JournalHeaderRow): number {
    return data.SharedPaymentOrderCounts[(journal.LinkedRecordID ?? '').toLowerCase()] ?? 0;
}

function sharedPaymentNotes(data: OrderJournalData, journals: JournalHeaderRow[]): string[] {
    const notes: string[] = [];
    for (const journal of journals) {
        const others = sharedCount(data, journal);
        if (others > 0) {
            notes.push(
                `${journal.EntryNumber || 'A payment fee entry'} is shared with ${others} other ` +
                    `${others === 1 ? 'order' : 'orders'} and is shown in full, not prorated.`,
            );
        }
    }
    return notes;
}

/**
 * The recognition entries the Rev-Rec waterfall charts.
 *
 * Behaviour is unchanged from the copy that used to sit inline on the order form — #183 item 10 is
 * "no change" to the waterfall. It moved here so it shares the ONE origin resolver instead of
 * running its own subscription-term lookup, and so its two swallowed `catch {}` blocks could go.
 *
 * Fed line + term origins ONLY, deliberately: payment entries are not rev-rec, and the fallback on
 * the last line would otherwise sweep them onto the chart whenever an order has no recognition
 * entries at all.
 */
export async function LoadRevRecJournalEntries(
    lineAndTermIDs: string[],
    user?: UserInfo,
): Promise<mjBizAppsAccountingJournalEntryEntity[]> {
    const list = uuidList(lineAndTermIDs);
    if (!list) return [];

    const entries = await run<mjBizAppsAccountingJournalEntryEntity>(
        MJO_ACCOUNTING_ENTITIES.JournalEntry,
        [`LinkedRecordID IN (${list})`],
        'EffectiveDate',
        500,
        user,
    );
    await Promise.all(entries.map((entry) => loadEntryLines(entry)));
    const recognition = entries.filter(IsRecognitionEntry);
    return recognition.length > 0 ? recognition : entries;
}

/** A recognition entry names itself, in either the description or the entry type. Pure. */
export function IsRecognitionEntry(entry: { Description?: string | null; EntryType?: string | null }): boolean {
    const description = (entry.Description || '').toLowerCase();
    const type = (entry.EntryType || '').toLowerCase();
    return description.includes('recognize') || type.includes('recognition');
}

async function loadEntryLines(entry: mjBizAppsAccountingJournalEntryEntity): Promise<void> {
    if (!entry.Lines || typeof entry.Lines.Load !== 'function') return;
    try {
        await entry.Lines.Load();
    } catch (error) {
        // One entry's lines failing must not blank the whole chart — but it must not be silent
        // either, which is what the bare `catch {}` this replaced did.
        console.error(`[orders-queries] Could not load lines for journal entry ${entry.ID}:`, error);
    }
}

/**
 * Filter expression resolving all journal entries linked to a payment header
 * or its payment line allocations.
 */
export function BuildPaymentJournalFilter(payment: mjBizAppsOrdersPaymentHeaderEntity): string {
    if (!payment?.IsSaved || !payment.ID) return '1 = 0';
    const filters: string[] = [];
    if (payment.JournalEntryID) {
        filters.push(`ID = '${payment.JournalEntryID}'`);
    }
    filters.push(`LinkedRecordID = '${payment.ID}'`);
    filters.push(`LinkedRecordID IN (SELECT ID FROM [__mj_BizAppsOrders].[vwPaymentLines] WHERE PaymentHeaderID = '${payment.ID}')`);
    return filters.join(' OR ');
}

/**
 * Rollup of all journal entries produced by a payment and its line allocations.
 *
 * Still NETTED, deliberately: this is the payment form's own summary and #183 was about the ORDER
 * rollup. `netToGross` is the adapter, not a behaviour change.
 */
export async function GetPaymentJournalRollup(
    payment: mjBizAppsOrdersPaymentHeaderEntity,
    user?: UserInfo,
): Promise<OrderJournalRollup> {
    if (!payment?.IsSaved || !payment.ID) return EMPTY_ROLLUP;
    const filter = BuildPaymentJournalFilter(payment);
    const journals = await runRows<JournalHeaderRow>(
        MJO_ACCOUNTING_ENTITIES.JournalEntry,
        [filter],
        '__mj_CreatedAt DESC',
        500,
        user,
        ['ID', 'CompanyID', 'Company'],
    );
    if (journals.length === 0) return EMPTY_ROLLUP;

    const { lines, dims } = await loadJournalLinesAndDims(journals.map((j) => j.ID), user);
    const accounts = await loadGLAccounts(lines.map((line) => line.GLAccountID), user);
    const nettable = toNettableLines(journals, lines, dims);
    const groups = NetLines(nettable).map(netToGross);
    const rows = PresentOrderJournalRollup(groups, rollupLabels(journals, lines, dims, accounts));
    const cards = GroupOrderJournalByCompany(rows);
    return {
        ...EMPTY_ROLLUP,
        Cards: cards,
        TotalDebit: cards.reduce((sum, card) => sum + card.TotalDebit, 0),
        TotalCredit: cards.reduce((sum, card) => sum + card.TotalCredit, 0),
        JournalCount: journals.length,
    };
}

/** A netted group, re-expressed in the gross row shape — one side populated, the other zero. */
function netToGross(group: NetGroup): GrossGroup {
    const amount = Math.abs(group.net);
    return {
        companyId: group.companyId,
        glAccountId: group.glAccountId,
        dims: group.dims,
        dimKey: group.dimKey,
        debit: group.side === 'Debit' ? amount : 0,
        credit: group.side === 'Credit' ? amount : 0,
        sourceLineCount: group.sourceLineCount,
    };
}

function presentDimensions(dims: NettableLine['dims'], labels: RollupLabels): OrderJournalDimension[] {
    return dims.map((dim) => ({
        Name: labels.Dimension[dim.DimensionID.toLowerCase()] || dim.DimensionID,
        Value: labels.DimensionValue[dim.DimensionValueID.toLowerCase()] || dim.DimensionValueID,
    }));
}

async function loadJournalLinesAndDims(
    journalIDs: string[],
    user?: UserInfo,
): Promise<{ lines: JournalLineRow[]; dims: JournalLineDimRow[] }> {
    const jeList = uuidList(journalIDs);
    if (!jeList) return { lines: [], dims: [] };

    const lines = await runRows<JournalLineRow>(
        MJO_ACCOUNTING_ENTITIES.JournalEntryLine,
        [`JournalEntryID IN (${jeList})`],
        'LineNumber',
        2000,
        user,
        ['ID', 'JournalEntryID', 'GLAccountID', 'GLAccount', 'DebitAmount', 'CreditAmount'],
    );
    const lineList = uuidList(lines.map((line) => line.ID));
    if (!lineList) return { lines, dims: [] };

    const dims = await runRows<JournalLineDimRow>(
        MJO_ACCOUNTING_ENTITIES.JournalEntryLineDimension,
        [`JournalEntryLineID IN (${lineList})`],
        'DimensionID',
        2000,
        user,
        ['JournalEntryLineID', 'DimensionID', 'DimensionValueID', 'Dimension', 'DimensionValue'],
    );
    return { lines, dims };
}

async function loadGLAccounts(ids: string[], user?: UserInfo): Promise<GLAccountRow[]> {
    const list = uuidList(ids);
    if (!list) return [];
    return runRows<GLAccountRow>(
        MJO_ACCOUNTING_ENTITIES.GLAccount,
        [`ID IN (${list})`],
        'Code',
        500,
        user,
        ['ID', 'Code', 'Name'],
    );
}

/** The batches the fetched entries belong to, keyed by lowercased id. Entries with no batch are absent. */
async function loadJournalBatches(
    ids: Array<string | null>,
    user?: UserInfo,
): Promise<Record<string, JournalBatchRow>> {
    const list = uuidList(ids.filter((id): id is string => !!id));
    if (!list) return {};
    const rows = await runRows<JournalBatchRow>(
        MJO_ACCOUNTING_ENTITIES.JournalEntryBatch,
        [`ID IN (${list})`],
        'PostingDate',
        500,
        user,
        ['ID', 'JournalEntryBatchNumber', 'Status', 'PostingDate'],
    );
    const byID: Record<string, JournalBatchRow> = {};
    for (const row of rows) byID[row.ID.toLowerCase()] = row;
    return byID;
}

function toNettableLines(
    journals: JournalHeaderRow[],
    lines: JournalLineRow[],
    dims: JournalLineDimRow[],
): NettableLine[] {
    const companyByJE = new Map(journals.map((j) => [j.ID.toLowerCase(), j.CompanyID]));
    const dimsByLine = new Map<string, NettableLine['dims']>();
    for (const dim of dims) {
        const key = dim.JournalEntryLineID.toLowerCase();
        const existing = dimsByLine.get(key) ?? [];
        existing.push({ DimensionID: dim.DimensionID, DimensionValueID: dim.DimensionValueID });
        dimsByLine.set(key, existing);
    }
    return lines.map((line) => ({
        companyId: companyByJE.get(line.JournalEntryID.toLowerCase()) ?? '',
        glAccountId: line.GLAccountID,
        debit: line.DebitAmount ?? 0,
        credit: line.CreditAmount ?? 0,
        dims: dimsByLine.get(line.ID.toLowerCase()) ?? [],
    }));
}

function rollupLabels(
    journals: JournalHeaderRow[],
    lines: JournalLineRow[],
    dims: JournalLineDimRow[],
    accounts: GLAccountRow[],
): RollupLabels {
    const Company: Record<string, string> = {};
    for (const journal of journals) {
        Company[journal.CompanyID.toLowerCase()] = journal.Company;
    }
    const Account: Record<string, { Code: string; Name: string }> = {};
    for (const line of lines) {
        Account[line.GLAccountID.toLowerCase()] = { Code: '', Name: line.GLAccount };
    }
    for (const account of accounts) {
        Account[account.ID.toLowerCase()] = { Code: account.Code, Name: account.Name || Account[account.ID.toLowerCase()]?.Name || '' };
    }
    const Dimension: Record<string, string> = {};
    const DimensionValue: Record<string, string> = {};
    for (const dim of dims) {
        Dimension[dim.DimensionID.toLowerCase()] = dim.Dimension;
        DimensionValue[dim.DimensionValueID.toLowerCase()] = dim.DimensionValue;
    }
    return { Company, Account, Dimension, DimensionValue };
}

/**
 * Subscriptions touched by this order, as grid params: both subscriptions started by its lines
 * (`OrderLineID IN (...)`) and subscriptions renewed or extended by its lines (`ID IN (...)`,
 * from `OrderLine.SubscriptionID` and `OrderLine.RenewsSubscriptionID`, golive #522).
 * Null when the order has no lines and no referenced subscriptions.
 */
export function SubscriptionViewParams(
    orderLineIDs: string[],
    subscriptionIDs: string[] = [],
): RunViewParams | null {
    const lineList = uuidList(orderLineIDs);
    const subList = uuidList(subscriptionIDs);
    const clauses: string[] = [];
    if (lineList) clauses.push(`OrderLineID IN (${lineList})`);
    if (subList) clauses.push(`ID IN (${subList})`);
    if (!clauses.length) return null;
    return {
        EntityName: MJO_ENTITIES.Subscription,
        ExtraFilter: clauses.join(' OR '),
        OrderBy: 'StartDate DESC',
        ResultType: 'entity_object',
    };
}

/** One analysis axis a line can be filed under, with the values it permits today. */
export interface MJODimensionOption {
    ID: string;
    Code: string;
    Name: string;
    DisplayOrder: number;
    Values: Array<{ ID: string; Code: string; Name: string }>;
}

/**
 * The dimensions an order line can be tagged with, each carrying its selectable values.
 *
 * Accounting owns these rows and orders only reads them (D44) — they arrive from Business Central
 * through accounting's ERP sync, so this list is whatever BC currently defines and is never seeded
 * here.
 *
 * `EffectiveFrom`/`EffectiveTo` are filtered in MEMORY rather than in the WHERE clause. The window
 * is judged against the date the tag will be booked under, which is the order's date and not
 * today's — a back-dated order must offer the values that were live when it was placed, and a
 * database-side `GETDATE()` comparison cannot see that date. A dimension whose values have all
 * lapsed still comes back, with an empty `Values`, because a picker that silently omits an axis the
 * GL account requires is how a line ends up untagged with nothing on screen to explain it.
 */
/**
 * Whether a dimension value is in effect on a given date.
 *
 * Both bounds are INCLUSIVE and either may be absent, meaning open-ended in that direction — which
 * matches `CK_DimensionValue_EffectiveRange`, the only rule the database itself enforces
 * (`EffectiveTo >= EffectiveFrom`). Exported so the boundary days are testable: a value whose window
 * opens on the order's own date belongs in the picker, and getting that wrong drops a legitimate
 * value on exactly the day someone is most likely to use it.
 */
export function DimensionValueCoversDate(
    value: { EffectiveFrom?: Date | string | null; EffectiveTo?: Date | string | null },
    asOf: Date,
): boolean {
    const from = value.EffectiveFrom ? new Date(value.EffectiveFrom) : null;
    const to = value.EffectiveTo ? new Date(value.EffectiveTo) : null;
    if (from && asOf < from) return false;
    if (to && asOf > to) return false;
    return true;
}

export async function GetDimensionOptions(
    asOf: Date,
    user?: UserInfo,
): Promise<MJODimensionOption[]> {
    const rv = new RunView();
    const effectiveUser = user ?? currentUser();
    const [dimensionsRes, valuesRes] = await rv.RunViews(
        [
            {
                EntityName: MJO_ACCOUNTING_ENTITIES.Dimension,
                ExtraFilter: 'IsActive = 1',
                OrderBy: 'DisplayOrder ASC, Name ASC',
                MaxRows: 500,
                ResultType: 'entity_object',
            },
            {
                EntityName: MJO_ACCOUNTING_ENTITIES.DimensionValue,
                ExtraFilter: 'IsActive = 1',
                OrderBy: 'Code ASC',
                MaxRows: 2000,
                ResultType: 'entity_object',
            },
        ],
        effectiveUser,
    );
    const dimensions = dimensionsRes?.Success ? ((dimensionsRes.Results as mjBizAppsAccountingDimensionEntity[] | undefined) ?? []) : [];
    const values = valuesRes?.Success ? ((valuesRes.Results as mjBizAppsAccountingDimensionValueEntity[] | undefined) ?? []) : [];

    const byDimension = new Map<string, Array<{ ID: string; Code: string; Name: string }>>();
    for (const value of values) {
        if (!DimensionValueCoversDate(value, asOf)) continue;
        const key = value.DimensionID.toLowerCase();
        const list = byDimension.get(key) ?? [];
        list.push({ ID: value.ID, Code: value.Code, Name: value.Name });
        byDimension.set(key, list);
    }

    return dimensions.map((dimension) => ({
        ID: dimension.ID,
        Code: dimension.Code,
        Name: dimension.Name,
        DisplayOrder: dimension.DisplayOrder,
        Values: byDimension.get(dimension.ID.toLowerCase()) ?? [],
    }));
}

/** The MJ entity a company-level Dimension Default hangs off. */
const COMPANY_ENTITY_NAME = 'MJ: Companies';

/** The fields of a Dimension Default row the company scoping reads. */
export interface MJODimensionDefaultScopeRow {
    Entity: string;
    RecordID: string;
    DimensionValueID: string;
}

/**
 * The dimension values a company's own Dimension Defaults use.
 *
 * WHY THIS IS THE SOURCE. Dimensions and their values are shared by every company — accounting has
 * no company on either — so there is nothing on a value that says which company sells under it. The
 * defaults do: each hangs off a company, or a product or category that belongs to one. A value one
 * of those uses is a value that company books under.
 *
 * PRODUCT TYPES ARE LEFT OUT. A type is shared by every company, so a default on one says nothing
 * about which company's lines it is meant for.
 */
export function CompanyDimensionValueIDs(
    defaults: readonly MJODimensionDefaultScopeRow[],
    companyID: string,
    companyProductIDs: readonly string[],
    companyCategoryIDs: readonly string[],
): Set<string> {
    const key = (id: string) => id.toLowerCase();
    const products = new Set(companyProductIDs.map(key));
    const categories = new Set(companyCategoryIDs.map(key));
    const company = key(companyID);

    const out = new Set<string>();
    for (const row of defaults) {
        const record = key(row.RecordID);
        const belongs =
            (row.Entity === COMPANY_ENTITY_NAME && record === company) ||
            (row.Entity === MJO_ENTITIES.Product && products.has(record)) ||
            (row.Entity === MJO_ENTITIES.ProductCategory && categories.has(record));
        if (belongs) out.add(key(row.DimensionValueID));
    }
    return out;
}

/**
 * Read the dimension values the given company's active Dimension Defaults use, lower-cased.
 * An id that is not a UUID returns an empty set rather than reaching a filter.
 */
export async function GetCompanyDimensionValueIDs(companyID: string, user?: UserInfo): Promise<Set<string>> {
    const company = uuidList([companyID]);
    if (!company) return new Set();

    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    const engine = OrdersEngine.Instance;
    const companyKey = companyID.toLowerCase();
    const defaults: MJODimensionDefaultScopeRow[] = engine.DimensionDefaults
        .filter((d) => d.Status === 'Active')
        .map((d) => ({
            Entity: d.Entity ?? '',
            RecordID: d.RecordID,
            DimensionValueID: d.DimensionValueID,
        }));
    const productIDs = engine.Products
        .filter((p) => (p.CompanyID ?? '').toLowerCase() === companyKey)
        .map((p) => p.ID);
    const categoryIDs = engine.ProductCategories
        .filter((c) => (c.CompanyID ?? '').toLowerCase() === companyKey)
        .map((c) => c.ID);

    return CompanyDimensionValueIDs(defaults, companyID, productIDs, categoryIDs);
}

/** Dimension tags on an order's lines — the analysis axes a line was filed under. */
export async function GetLineDimensionsForOrder(
    orderLineIDs: string[],
    user?: UserInfo,
): Promise<mjBizAppsOrdersOrderLineDimensionEntity[]> {
    const list = uuidList(orderLineIDs);
    if (!list) return [];
    return run<mjBizAppsOrdersOrderLineDimensionEntity>(
        MJO_ENTITIES.OrderLineDimension,
        [`OrderLineID IN (${list})`],
        'Dimension',
        undefined,
        user,
    );
}

/* ── Payments ────────────────────────────────────────────────────────────────── */

export type MJOPaymentPreset = 'all' | 'captured' | 'pending' | 'refunds';

/** Payments, newest first. */
export async function GetPayments(
    options: { Preset?: MJOPaymentPreset; Search?: string; MaxRows?: number; User?: UserInfo } = {},
): Promise<mjBizAppsOrdersPaymentHeaderEntity[]> {
    const filters: string[] = [];
    switch (options.Preset) {
        case 'captured':
            filters.push(`Status = 'Captured'`);
            break;
        case 'pending':
            filters.push(`Status = 'Pending'`);
            break;
        case 'refunds':
            filters.push(`Status = 'Refunded'`);
            break;
        default:
            break;
    }
    if (options.Search?.trim()) {
        const escaped = likeText(options.Search);
        filters.push(`(PaymentNumber LIKE '%${escaped}%' OR Description LIKE '%${escaped}%')`);
    }
    return run<mjBizAppsOrdersPaymentHeaderEntity>(
        MJO_ENTITIES.PaymentHeader,
        filters,
        'PaymentDate DESC',
        options.MaxRows,
        options.User,
    );
}

/**
 * One customer's payments.
 *
 * The A/R screen shows a customer at a time, so this is fetched for the SELECTED customer rather
 * than for everyone up front — a hundred customers' payment histories to render one is work with no
 * answer attached to it.
 */
export async function GetPaymentsForCustomer(
    customer: { OrganizationID?: string | null; PersonID?: string | null; CompanyIDs?: string[] | null },
    user?: UserInfo,
): Promise<mjBizAppsOrdersPaymentHeaderEntity[]> {
    const filters: string[] = [];
    if (customer.OrganizationID && UUID_PATTERN.test(customer.OrganizationID)) {
        filters.push(`BillToOrganizationID = '${customer.OrganizationID}'`);
    } else if (customer.PersonID && UUID_PATTERN.test(customer.PersonID)) {
        filters.push(`BillToPersonID = '${customer.PersonID}'`);
    } else {
        return [];
    }
    if (customer.CompanyIDs != null) {
        const list = uuidList(customer.CompanyIDs);
        if (!list) return [];
        filters.push(`ReceivingCompanyID IN (${list})`);
    }
    // Throws on failure: "no payments" and "could not read the payments" must not look the same.
    return requireEntities<mjBizAppsOrdersPaymentHeaderEntity>(MJO_ENTITIES.PaymentHeader, filters, 'PaymentDate DESC', 50, user);
}

/**
 * Payments that have landed on one order.
 *
 * An allocation LINE, not a payment header: one payment can settle several orders, so the amount
 * that matters here is what reached THIS order rather than what the customer handed over.
 */
export async function GetPaymentLinesForOrder(
    orderHeaderID: string,
    user?: UserInfo,
): Promise<mjBizAppsOrdersPaymentLineEntity[]> {
    if (!UUID_PATTERN.test(orderHeaderID)) return [];
    return run<mjBizAppsOrdersPaymentLineEntity>(
        MJO_ENTITIES.PaymentLine,
        [`OrderHeaderID = '${orderHeaderID}'`],
        'AllocatedAt DESC',
        undefined,
        user,
    );
}

/**
 * Payment numbers for a set of payment ids.
 *
 * WHY THIS EXISTS. `PaymentLine` carries `PaymentHeaderID` and nothing else about the payment — no
 * number, because the base view does not join one. The order editor's "applied payments" table
 * rendered `line['PaymentHeader']`, a field that has never existed, so its Payment column showed a
 * dash on every row of every order that had ever been paid. Nothing failed; the column was simply
 * always empty, and an empty column reads as "no data" rather than as a wrong field name.
 *
 * One query for the whole set, keyed by id, rather than one per line.
 */
export async function GetPaymentNumbers(
    paymentHeaderIDs: string[],
    user?: UserInfo,
): Promise<Map<string, string>> {
    const numbers = new Map<string, string>();
    const list = uuidList(paymentHeaderIDs);
    if (!list) return numbers;

    const rows = await run<mjBizAppsOrdersPaymentHeaderEntity>(
        MJO_ENTITIES.PaymentHeader,
        [`ID IN (${list})`],
        'PaymentDate DESC',
        undefined,
        user,
    );
    for (const row of rows) {
        if (row.ID && row.PaymentNumber) numbers.set(String(row.ID).toLowerCase(), row.PaymentNumber);
    }
    return numbers;
}

/** A tender the customer can pay with. */
export interface MJOTenderOption {
    ID: string;
    Code: string;
    Name: string;
    RequiresReference: boolean;
    RequiresInstrument: boolean;
}

/**
 * Tenders a payment can be taken on, in the order they should be offered.
 *
 * Reversal types are excluded because they are not something a person CHOOSES — a refund creates
 * one, and offering it here would let someone record a reversal with nothing to reverse.
 */
export async function GetPaymentTypes(user?: UserInfo): Promise<mjBizAppsOrdersPaymentTypeEntity[]> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    return OrdersEngine.Instance.PaymentTypes
        .filter((t) => t.IsActive && !t.IsReversal)
        .sort((a, b) => Number(a.Sequence ?? 0) - Number(b.Sequence ?? 0));
}

/**
 * Batch a customer's recent payments and subscriptions in a single `rv.RunViews([...])` request.
 * Throws on failure of either read (same contract as `GetPaymentsForCustomer` / `GetSubscriptionsForCustomer`).
 */
export async function GetCustomerPaymentsAndSubscriptions(
    customer: { OrganizationID?: string | null; PersonID?: string | null; CompanyIDs?: string[] | null },
    user?: UserInfo,
): Promise<{
    Payments: mjBizAppsOrdersPaymentHeaderEntity[];
    Subscriptions: mjBizAppsOrdersSubscriptionEntity[];
}> {
    const paymentFilters: string[] = [];
    const subClauses: string[] = [];
    if (customer.OrganizationID && UUID_PATTERN.test(customer.OrganizationID)) {
        paymentFilters.push(`BillToOrganizationID = '${customer.OrganizationID}'`);
        subClauses.push(`HolderOrganizationID = '${customer.OrganizationID}'`);
    }
    if (customer.PersonID && UUID_PATTERN.test(customer.PersonID)) {
        if (!paymentFilters.length) {
            paymentFilters.push(`BillToPersonID = '${customer.PersonID}'`);
        }
        subClauses.push(`BeneficiaryPersonID = '${customer.PersonID}'`);
    }
    if (!paymentFilters.length || !subClauses.length) {
        return { Payments: [], Subscriptions: [] };
    }
    const subFilters = [`(${subClauses.join(' OR ')})`];
    if (customer.CompanyIDs != null) {
        const list = uuidList(customer.CompanyIDs);
        if (!list) return { Payments: [], Subscriptions: [] };
        paymentFilters.push(`ReceivingCompanyID IN (${list})`);
        subFilters.push(`CompanyID IN (${list})`);
    }
    const rv = new RunView();
    const effectiveUser = user ?? currentUser();
    const [paymentsRes, subsRes] = await rv.RunViews(
        [
            {
                EntityName: MJO_ENTITIES.PaymentHeader,
                ExtraFilter: paymentFilters.join(' AND '),
                OrderBy: 'PaymentDate DESC',
                MaxRows: 50,
                ResultType: 'entity_object',
            },
            {
                EntityName: MJO_ENTITIES.Subscription,
                ExtraFilter: subFilters.join(' AND '),
                OrderBy: 'EndDate DESC',
                MaxRows: 50,
                ResultType: 'entity_object',
            },
        ],
        effectiveUser,
    );
    if (!paymentsRes?.Success) {
        throw new Error(paymentsRes?.ErrorMessage || `"${MJO_ENTITIES.PaymentHeader}" could not be read.`);
    }
    if (!subsRes?.Success) {
        throw new Error(subsRes?.ErrorMessage || `"${MJO_ENTITIES.Subscription}" could not be read.`);
    }
    return {
        Payments: (paymentsRes.Results as mjBizAppsOrdersPaymentHeaderEntity[] | undefined) ?? [],
        Subscriptions: (subsRes.Results as mjBizAppsOrdersSubscriptionEntity[] | undefined) ?? [],
    };
}

/* ── Subscriptions ───────────────────────────────────────────────────────────── */

/**
 * Subscriptions a customer holds or benefits from.
 *
 * Both sides are checked because they are genuinely different roles — an employer HOLDS a seat that
 * an employee BENEFITS from, and the A/R screen wants either to count as "theirs".
 */
export async function GetSubscriptionsForCustomer(
    customer: { OrganizationID?: string | null; PersonID?: string | null; CompanyIDs?: string[] | null },
    user?: UserInfo,
): Promise<mjBizAppsOrdersSubscriptionEntity[]> {
    const clauses: string[] = [];
    if (customer.OrganizationID && UUID_PATTERN.test(customer.OrganizationID)) {
        clauses.push(`HolderOrganizationID = '${customer.OrganizationID}'`);
    }
    if (customer.PersonID && UUID_PATTERN.test(customer.PersonID)) {
        clauses.push(`BeneficiaryPersonID = '${customer.PersonID}'`);
    }
    if (!clauses.length) return [];
    const filters = [`(${clauses.join(' OR ')})`];
    if (customer.CompanyIDs != null) {
        const list = uuidList(customer.CompanyIDs);
        if (!list) return [];
        filters.push(`CompanyID IN (${list})`);
    }
    // Throws on failure, like GetPaymentsForCustomer.
    return requireEntities<mjBizAppsOrdersSubscriptionEntity>(MJO_ENTITIES.Subscription, filters, 'EndDate DESC', 50, user);
}

/**
 * Coverage terms for one subscription, oldest first.
 *
 * A term is a PERIOD of coverage, and renewals APPEND one rather than moving a pointer. That is why
 * "current" is not a field: it is the term whose window covers today, which cannot go stale.
 */
export async function GetSubscriptionTerms(
    subscriptionID: string,
    user?: UserInfo,
): Promise<mjBizAppsOrdersSubscriptionTermEntity[]> {
    if (!UUID_PATTERN.test(subscriptionID)) return [];
    return run<mjBizAppsOrdersSubscriptionTermEntity>(
        MJO_ENTITIES.SubscriptionTerm,
        [`SubscriptionID = '${subscriptionID}'`],
        'TermNumber',
        undefined,
        user,
    );
}

/**
 * The two facts that decide whether a renewal's term start is dictated by the rules.
 *
 * Mirrors the server's `loadSubscriptionState` deliberately: a screen that predicts the term start
 * differently from the engine that computes it is worse than a screen that predicts nothing.
 */
export interface MJOSubscriptionContinuation {
    Status: string;
    /** End of the LATEST coverage term — not `Subscription.EndDate`, which is something else. */
    LatestTermEnd: Date | null;
}

/**
 * Where coverage on `subscriptionID` currently ends, and whether it is live.
 *
 * `LatestTermEnd` comes from the highest-numbered `SubscriptionTerm` rather than from
 * `Subscription.EndDate`, which is the reachable-looking wrong answer: that column is the FINAL
 * service date after a cancellation or migration, so it is null on every healthy subscription and
 * would read as "no coverage" for exactly the subscriptions that have some.
 *
 * Two reads because they answer two questions, and neither is derivable from the other: a canceled
 * subscription still has terms, and a live one's coverage end lives only on its latest term.
 */
export async function GetSubscriptionContinuation(
    subscriptionID: string,
    user?: UserInfo,
): Promise<MJOSubscriptionContinuation | null> {
    if (!UUID_PATTERN.test(subscriptionID)) return null;

    const subs = await run<mjBizAppsOrdersSubscriptionEntity>(
        MJO_ENTITIES.Subscription,
        [`ID = '${subscriptionID}'`],
        'ID',
        1,
        user,
    );
    const sub = subs[0];
    if (!sub) return null;

    // Newest term first, one row: the same ordering the server reads, so the two agree about which
    // term is "latest" even for a subscription whose terms were not written in order.
    const terms = await run<mjBizAppsOrdersSubscriptionTermEntity>(
        MJO_ENTITIES.SubscriptionTerm,
        [`SubscriptionID = '${subscriptionID}'`],
        'TermNumber DESC',
        1,
        user,
    );

    return { Status: sub.Status, LatestTermEnd: terms[0]?.EndDate ?? null };
}

/**
 * When a term continuing this coverage would begin — the day after it ends — or null when no
 * coverage dictates the start.
 *
 * Null is the answer for a subscription that is NOT live, and for a live one with no terms yet.
 * Both cases run the ordinary start rules on the server (`ComputeAction` only forces
 * `ExtendExisting` for an `Active`/`Trialing` target, and an extension with no prior term end falls
 * through to `ComputeStartDate`), which means a stated start is honored and a caller must not
 * present the start as dictated.
 */
export function ContinuationStartFrom(state: MJOSubscriptionContinuation | null): Date | null {
    if (!state) return null;
    if (state.Status !== 'Active' && state.Status !== 'Trialing') return null;
    if (!state.LatestTermEnd) return null;

    const end = state.LatestTermEnd instanceof Date ? state.LatestTermEnd : new Date(state.LatestTermEnd);
    if (Number.isNaN(end.getTime())) return null;

    // UTC components on purpose. A SQL `date` round-trips as UTC midnight, so reading LOCAL parts
    // west of Greenwich would land a day early and hand back the day coverage ends as the day the
    // next term starts.
    return new Date(Date.UTC(end.getUTCFullYear(), end.getUTCMonth(), end.getUTCDate() + 1));
}

/**
 * The term start a renewal line shows once its order is booked: the period confirm wrote on the line.
 *
 * `ContinuationStartFrom` is a forecast, and only a line that has not booked a term may use it.
 * Confirm creates the term the line bought, so from then on the subscription's latest term IS this
 * line's, and "the day after it ends" is the start of the NEXT renewal. Read on a booked line it
 * shows a term start one whole term late, after the term end beside it.
 *
 * Null when the line carries no period, so the caller falls back to the ordinary display.
 */
export function BookedTermStart(servicePeriodStart: Date | string | null | undefined): Date | null {
    if (!servicePeriodStart) return null;
    const start = servicePeriodStart instanceof Date ? servicePeriodStart : new Date(servicePeriodStart);
    if (Number.isNaN(start.getTime())) return null;
    // UTC components, for the reason `ContinuationStartFrom` gives: a SQL `date` is UTC midnight.
    return new Date(Date.UTC(start.getUTCFullYear(), start.getUTCMonth(), start.getUTCDate()));
}

/**
 * A live subscription the subscriber already holds for a product, with where its coverage ends —
 * what a new line for that product would extend at confirm (golive #299).
 */
export interface MJOExistingHolding extends MJOSubscriptionContinuation {
    SubscriptionID: string;
    SubscriptionNumber: string;
    /** The type's reactivation rule, for a holding the server would reactivate rather than extend. */
    Reactivation?: HoldingReactivation | null;
}

/**
 * The live subscription to `productID` held by this organization or naming this person, or null.
 * The rule is `FindExistingHolding` in orders-entities, shared with the server-side checks that
 * refuse a close or confirm on an unanswered line.
 *
 * A failed read is logged and returns null here: the screen then does not ask, and the server
 * still applies its rule and the confirm reports a moved start.
 */
export async function GetExistingHolding(
    productID: string,
    organizationID: string | null,
    personID: string | null,
    user?: UserInfo,
): Promise<MJOExistingHolding | null> {
    try {
        return await FindExistingHolding(
            productID,
            { OrganizationID: organizationID, PersonID: personID },
            undefined,
            user ?? currentUser(),
        );
    } catch (err) {
        console.error(`[orders-queries] ${err instanceof Error ? err.message : String(err)}`);
        return null;
    }
}

/** What happened to a subscription, newest first. */
export async function GetSubscriptionEvents(
    subscriptionID: string,
    user?: UserInfo,
): Promise<mjBizAppsOrdersSubscriptionEventEntity[]> {
    if (!UUID_PATTERN.test(subscriptionID)) return [];
    return run<mjBizAppsOrdersSubscriptionEventEntity>(
        MJO_ENTITIES.SubscriptionEvent,
        [`SubscriptionID = '${subscriptionID}'`],
        'OccurredAt DESC',
        undefined,
        user,
    );
}

/** Subscription term id (either case) → the label the recognition waterfall colours it by. */
export type SubscriptionTermLookup = Record<string, { TermNumber: number; Label: string }>;

/**
 * A subscription's revenue recognition journal entries, with their lines loaded.
 *
 * A recognition entry points at the TERM it recognizes (`LinkedRecordID`, D25), so the search runs
 * over the subscription's terms as well as the subscription and its originating order line. The
 * subscription form and the Receivables subscription panel both read the schedule through here, so
 * the two cannot disagree about what is scheduled.
 *
 * Pass `terms` when the caller has already loaded them, so they are not read a second time. Lines
 * for every entry come back in one batched query (`IncludeRelatedRecords`), not one per entry.
 *
 * `CanRead` is false when the user has no read permission on journal entries; nothing is queried
 * then, so the caller can say why the schedule is empty instead of showing an empty chart.
 */
export async function LoadSubscriptionRevRec(
    record: { ID: string; OrderLineID?: string | null },
    provider: IMetadataProvider,
    terms?: ReadonlyArray<{ ID: string; TermNumber?: number | null }>,
): Promise<{
    Entries: mjBizAppsAccountingJournalEntryEntity[];
    TermLookup: SubscriptionTermLookup;
    TermIDs: string[];
    CanRead: boolean;
}> {
    const rv = RunView.FromMetadataProvider(provider);
    const user = provider.CurrentUser;
    const loadedTerms = terms ?? (await loadTermKeys(rv, record.ID, user));
    const termIds = loadedTerms.map((t) => t.ID);
    const lookup: SubscriptionTermLookup = {};
    loadedTerms.forEach((term, index) => {
        const num = term.TermNumber ?? index + 1;
        const label = `Term ${num}`;
        lookup[term.ID.toLowerCase()] = { TermNumber: num, Label: label };
        lookup[term.ID.toUpperCase()] = { TermNumber: num, Label: label };
    });

    const journalEntity = provider.Entities?.find((e) => e.Name === MJO_ACCOUNTING_ENTITIES.JournalEntry);
    const canRead = !journalEntity || !user || journalEntity.GetUserPermisions(user).CanRead;
    if (!canRead) {
        return { Entries: [], TermLookup: lookup, TermIDs: termIds, CanRead: false };
    }

    const targets = [...termIds, record.ID];
    if (record.OrderLineID) targets.push(record.OrderLineID);
    const quoted = targets.map((id) => `'${id}'`).join(',');
    const jeRes = await rv.RunView<mjBizAppsAccountingJournalEntryEntity>({
        EntityName: MJO_ACCOUNTING_ENTITIES.JournalEntry,
        ExtraFilter: `LinkedRecordID IN (${quoted})`,
        OrderBy: 'EffectiveDate ASC',
        ResultType: 'entity_object',
        IncludeRelatedRecords: ['Lines'],
        MaxRows: 500,
    }, user);
    const all = jeRes.Success && jeRes.Results ? jeRes.Results : [];
    const recognized = FilterRecognitionEntries(all, termIds);
    return {
        Entries: recognized.length > 0 ? recognized : all,
        TermLookup: lookup,
        TermIDs: termIds,
        CanRead: true,
    };
}

async function loadTermKeys(
    rv: RunView,
    subscriptionID: string,
    user: UserInfo | undefined,
): Promise<Array<{ ID: string; TermNumber?: number }>> {
    const termsRes = await rv.RunView<{ ID: string; TermNumber?: number }>({
        EntityName: MJO_ENTITIES.SubscriptionTerm,
        ExtraFilter: `SubscriptionID = '${subscriptionID}'`,
        OrderBy: 'TermNumber ASC',
        Fields: ['ID', 'TermNumber'],
        ResultType: 'simple',
        MaxRows: 200,
    }, user);
    return termsRes.Success && termsRes.Results ? termsRes.Results : [];
}

/**
 * The subscription type's renewal lead days — the fallback the renewal engine uses when the
 * subscription does not set its own. Null when the type has none or cannot be read.
 */
export async function GetSubscriptionTypeRenewalLeadDays(
    subscriptionTypeID: string,
    user?: UserInfo,
): Promise<number | null> {
    if (!UUID_PATTERN.test(subscriptionTypeID)) return null;
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    return OrdersEngine.Instance.SubscriptionTypeByID(subscriptionTypeID)?.RenewalLeadDays ?? null;
}

function FilterRecognitionEntries(
    entries: mjBizAppsAccountingJournalEntryEntity[],
    termIds: string[],
): mjBizAppsAccountingJournalEntryEntity[] {
    return entries.filter((je) => {
        const desc = (je.Description || '').toLowerCase();
        const type = (je.EntryType || '').toLowerCase();
        const isTerm = termIds.some((id) => id.toLowerCase() === String(je.LinkedRecordID).toLowerCase());
        return isTerm || desc.includes('recognize') || type.includes('recognition');
    });
}

/* ── Catalog ─────────────────────────────────────────────────────────────────── */

/**
 * Active products, for a picker.
 *
 * `MaxRows` is OPTIONAL AND UNBOUNDED BY DEFAULT, unlike the worklist reads above. This is not a
 * `RunView` — `OrdersEngine` has already loaded the whole Products table into memory
 * (`IgnoreMaxRows: true`, as every BaseEngine dataset does), so a cap here does not save a round
 * trip or a row read. It only throws away rows the process is already holding.
 *
 * That distinction was invisible while the cap was 500: products whose names sort past the 500th
 * were unreachable from the add-product picker no matter what the user typed, because the slice ran
 * BEFORE the search did. Pass `MaxRows` only when a caller genuinely wants a short list (a probe, a
 * preview); a picker that searches must not.
 */
export async function GetProducts(
    options: { Search?: string; MaxRows?: number; IncludeInactive?: boolean; User?: UserInfo } = {},
): Promise<mjBizAppsOrdersProductEntity[]> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, options.User ?? md.CurrentUser);
    const q = options.Search?.trim().toLowerCase() ?? '';
    const matches = OrdersEngine.Instance.Products.filter((p) => {
        if (!options.IncludeInactive && p.Status !== 'Active') return false;
        if (p.Name?.startsWith('IT-ORD-')) return false;
        if (q && !p.Name?.toLowerCase().includes(q) && !(p.SKU ?? '').toLowerCase().includes(q)) return false;
        return true;
    }).sort((a, b) => (a.Name ?? '').localeCompare(b.Name ?? ''));
    return options.MaxRows === undefined ? matches : matches.slice(0, options.MaxRows);
}

/** Price rules, highest priority first — that is the order that resolves a tie. */
export async function GetProductPrices(user?: UserInfo): Promise<mjBizAppsOrdersProductPriceEntity[]> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    return [...OrdersEngine.Instance.ProductPrices].sort(
        (a, b) => Number(b.Priority || 0) - Number(a.Priority || 0),
    );
}

/** A catalog row as the product picker shows it. */
export interface MJOProductOption {
    ID: string;
    Name: string;
    SKU: string;
    TypeName: string;
    ProductTypeID: string;
    /** MJ entity name of the IS-A Order Line extension, when the type has one. */
    OrderLineExtensionEntity: string | null;
    CompanyName: string;
    CompanyID: string;
    /** First base price row's amount; NULL when the product has none, so the picker can say so. */
    ListPrice: number | null;
    Taxable: boolean;
    /** NULL = no cap. 1 = one unit per line (conference tickets). */
    MaxQuantityPerLine: number | null;
    /**
     * Set when buying this product starts a subscription: the product's own type, or its product
     * type's default, resolved the way the server decides which lines get a term
     * (`OrderEntityServer.subscriptionLines`, golive #339).
     *
     * The catalog row carries it because a line editor otherwise cannot tell a membership from a
     * mug: `TypeName` is the product TYPE, and a subscription is a property of the product. Fields
     * that only apply to a term — the term start — would either have to render on every line or
     * force a per-line catalog lookup in the browser.
     */
    SubscriptionTypeID: string | null;
    /**
     * A bundle with a subscription product among its components (u623.1). The bundle line's term start
     * reaches those components when the bundle expands (`InheritedFields` in the server package), so
     * the line editor offers the field on the bundle line too.
     */
    ContainsSubscription: boolean;
    /**
     * The product's `IsSellableNew` is off, or its `Status` is not `'Active'` (e.g. Discontinued).
     * Only set when the caller asked `GetCatalogOptions` to keep such products: the line editor
     * needs them to describe lines already on an order, and leaves them out of the add-product
     * picker itself (golive #524).
     */
    NotSellableNew?: boolean;
    /** The product's current catalog status (`'Active'`, `'Discontinued'`, `'Draft'`, etc.). */
    Status?: string;
}

/** Flatten a product + its type into the picker row. */
export function CatalogOptionFrom(
    product: Pick<
        mjBizAppsOrdersProductEntity,
        | 'ID'
        | 'Name'
        | 'SKU'
        | 'ProductType'
        | 'ProductTypeID'
        | 'CompanyID'
        | 'Company'
        | 'IsTaxable'
        | 'MaxQuantityPerLine'
        | 'SubscriptionTypeID'
    >,
    type: Pick<mjBizAppsOrdersProductTypeEntity, 'OrderLineExtensionEntity' | 'DefaultSubscriptionTypeID'> | undefined,
    listPrice: number | null,
    containsSubscription = false,
): MJOProductOption {
    return {
        ID: product.ID,
        Name: product.Name,
        SKU: product.SKU ?? '',
        TypeName: product.ProductType ?? '',
        ProductTypeID: product.ProductTypeID,
        OrderLineExtensionEntity: type?.OrderLineExtensionEntity ?? null,
        CompanyName: product.Company ?? '',
        CompanyID: product.CompanyID ?? '',
        ListPrice: listPrice,
        Taxable: !!product.IsTaxable,
        MaxQuantityPerLine: readMaxQuantityPerLine(product),
        SubscriptionTypeID: ResolveSubscriptionTypeID(product.SubscriptionTypeID, type?.DefaultSubscriptionTypeID),
        ContainsSubscription: containsSubscription,
    };
}

/** One row of `Product Bundle Items`, as much as {@link BundlesWithSubscription} reads. */
export interface MJOBundleItemRow {
    BundleProductID: string;
    ComponentProductID: string;
}

/**
 * The bundles (lower-cased ids) with a subscription product among their components. A component sells
 * a subscription when its product names a subscription type or inherits its product type's, the same
 * test bundle expansion uses to decide which components take the bundle line's term start.
 */
export function BundlesWithSubscription(
    items: readonly MJOBundleItemRow[],
    isSubscription: (productID: string) => boolean,
): Set<string> {
    const out = new Set<string>();
    for (const item of items) {
        if (item.BundleProductID && item.ComponentProductID && isSubscription(item.ComponentProductID)) {
            out.add(item.BundleProductID.toLowerCase());
        }
    }
    return out;
}

function readMaxQuantityPerLine(product: { MaxQuantityPerLine?: number | null }): number | null {
    const value = product.MaxQuantityPerLine;
    return typeof value === 'number' && Number.isFinite(value) ? value : null;
}

/**
 * The fields {@link RankCatalogMatches} reads. Any product row carrying them can be ranked, so another
 * app's picker (the deal line editor in sales) ranks its own rows without building a full
 * {@link MJOProductOption}. Nullable because a SKU is optional and lookup rows carry it as null.
 */
export interface RankableProduct {
    Name: string | null;
    SKU?: string | null;
    CompanyID?: string | null;
}

/**
 * Catalog rows matching `query`, most useful first.
 *
 * A plain `includes()` over the catalog is what an order taker experiences as a broken picker: type
 * `sum` and "Executive Summary Report" sits level with "Summit Ticket", in whatever order the
 * catalog array happened to arrive in. Both ARE matches; only one is what was being typed.
 *
 * The ranking is three tiers, then two tiebreaks:
 *   0. the NAME starts with the query
 *   1. the SKU starts with the query
 *   2. either merely contains it
 *   ...then the order's own selling company before other companies, then alphabetically by name.
 *
 * The name comparison reads numbers by value (`CompareProductNames`), so revenue bands list as
 * "$1M-$2M", "$2M-$5M", "$10M-$15M". Character order puts "$10M" before "$1M-", which reads as a
 * broken ladder.
 *
 * RELEVANCE OUTRANKS COMPANY, deliberately. Cross-company selling is intended — BCC sells SoundPost
 * products — so a company is a disambiguator between similar names, not a filter: burying an exact
 * name match under every own-company partial match would hide the row the user typed out in full.
 * Company still decides every tie, which is where it actually helps.
 *
 * An empty query ranks everything at tier 0, so the unsearched list is own-company-first and
 * alphabetical — the ordering a picker opens with.
 *
 * Pure and exported so the ordering can be tested without Angular; the component only slices it.
 */
export function RankCatalogMatches<T extends RankableProduct>(
    options: readonly T[],
    query: string,
    ownCompanyID?: string | null,
): T[] {
    const q = query.trim().toLowerCase();
    const ranked: { option: T; tier: number; own: number }[] = [];
    for (const option of options) {
        const name = (option.Name ?? '').toLowerCase();
        const sku = (option.SKU ?? '').toLowerCase();
        let tier: number;
        if (!q || name.startsWith(q)) tier = 0;
        else if (sku.startsWith(q)) tier = 1;
        else if (name.includes(q) || sku.includes(q)) tier = 2;
        else continue;
        const own = ownCompanyID && option.CompanyID && UUIDsEqual(option.CompanyID, ownCompanyID) ? 0 : 1;
        ranked.push({ option, tier, own });
    }
    return ranked
        .sort(
            (a, b) =>
                a.tier - b.tier ||
                a.own - b.own ||
                CompareProductNames(a.option.Name ?? '', b.option.Name ?? ''),
        )
        .map((r) => r.option);
}

/**
 * The products a picker offers when "Only selling company products" is checked.
 *
 * The picker opens with the box checked, so a user sees their own company's catalog by default and
 * unchecks it to sell another company's product on a multi-company deal. With no selling company there
 * is nothing to narrow to, so every product is returned rather than none.
 */
export function KeepSellingCompanyProducts<T extends RankableProduct>(
    options: readonly T[],
    sellingCompanyID: string | null | undefined,
): T[] {
    if (!sellingCompanyID) return [...options];
    return options.filter((option) => !!option.CompanyID && UUIDsEqual(option.CompanyID, sellingCompanyID));
}

/** A number in a product name: digits, with an optional decimal part ("10", "1.25"). */
const NAME_NUMBER = /(\d+(?:\.\d+)?)/;

/**
 * Order two product names with each number in them read by value, decimals included, so "$1.25M"
 * sorts before "$1.5M" and "$2M" before "$10M". `Intl.Collator`'s numeric mode reads "1.25" as the
 * two numbers 1 and 25, which puts "$1.5M" first.
 *
 * Numbers compare digit by digit rather than through `Number`, so a run longer than
 * `MAX_SAFE_INTEGER` still orders exactly. Text between numbers compares ignoring case and accents
 * first; a full comparison breaks the remaining ties, so the order is total.
 */
export function CompareProductNames(a: string, b: string): number {
    const pa = a.split(NAME_NUMBER);
    const pb = b.split(NAME_NUMBER);
    // split with a capture group alternates text and number: odd indexes are numbers.
    for (let i = 0; i < Math.min(pa.length, pb.length); i++) {
        const c =
            i % 2 === 1
                ? compareDecimalText(pa[i], pb[i])
                : pa[i].localeCompare(pb[i], undefined, { sensitivity: 'base' });
        if (c !== 0) return c;
    }
    return pa.length - pb.length || a.localeCompare(b, undefined, { numeric: true });
}

/** Compare two non-negative decimals written as digits ("007", "1.25") by value. */
function compareDecimalText(a: string, b: string): number {
    const [aInt, aFrac = ''] = a.split('.');
    const [bInt, bFrac = ''] = b.split('.');
    const ai = aInt.replace(/^0+(?=\d)/, '');
    const bi = bInt.replace(/^0+(?=\d)/, '');
    if (ai.length !== bi.length) return ai.length - bi.length;
    if (ai !== bi) return ai < bi ? -1 : 1;
    const width = Math.max(aFrac.length, bFrac.length);
    const af = aFrac.padEnd(width, '0');
    const bf = bFrac.padEnd(width, '0');
    return af === bf ? 0 : af < bf ? -1 : 1;
}

/**
 * Products the picker can add, with an indicative list price. A product whose `IsSellableNew` is off
 * is left out, unless `includeNotSellableNew` is set: then it is kept and marked `NotSellableNew`, for
 * a caller that also describes existing lines from the same list.
 *
 * The figure comes from the PRICE RULES, not `StandaloneSellingPrice`: the line
 * prices only from rules, so showing SSP advertises a price the line will not
 * use. A product with no base rule gets NULL, not $0.00, which would tell an
 * order taker the item is free. The engine still resolves the real price on
 * the line. Catalog rows come from OrdersEngine — live, not a session snapshot.
 */
export async function GetCatalogOptions(user?: UserInfo, includeNotSellableNew = false): Promise<MJOProductOption[]> {
    // Not offered for a new sale (bc-aidp-next-golive#360): catch-all products imported invoice lines book
    // to, and products kept for converted subscriptions. Only the picker skips them; pricing does not
    // read the flag, so orders and renewals that already hold them keep saving.
    const products = (await GetProducts({ User: user, IncludeInactive: includeNotSellableNew })).filter(
        (p) => includeNotSellableNew || p.IsSellableNew !== false,
    );
    const engine = OrdersEngine.Instance;
    const withSubscription = await getBundlesWithSubscription(user);
    return products.map((product) => {
        const list = engine.BaseProductPrices(product.ID)[0];
        const option = CatalogOptionFrom(
            product,
            engine.ProductTypeByID(product.ProductTypeID),
            list ? Number(list.Amount) : null,
            withSubscription.has(product.ID.toLowerCase()),
        );
        option.Status = product.Status ?? 'Active';
        if (product.IsSellableNew === false || product.Status !== 'Active') option.NotSellableNew = true;
        return option;
    });
}

/**
 * Which bundles contain a subscription product, derived synchronously from `OrdersEngine`
 * (`ProductBundleItems` + `ResolveSubscriptionTypeID`).
 */
async function getBundlesWithSubscription(user?: UserInfo): Promise<Set<string>> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    const engine = OrdersEngine.Instance;
    return BundlesWithSubscription(
        (engine.ProductBundleItems ?? []).map((item) => ({
            BundleProductID: item.BundleProductID,
            ComponentProductID: item.ComponentProductID,
        })),
        (id) => !!engine.ResolveSubscriptionTypeID(id),
    );
}

/** Promotions, newest window first. */
export async function GetPromotions(user?: UserInfo): Promise<mjBizAppsOrdersPromotionEntity[]> {
    return run<mjBizAppsOrdersPromotionEntity>(
        MJO_ENTITIES.Promotion,
        [],
        // The window columns are EffectiveFrom/EffectiveTo. `StartDate` does not exist on this
        // entity, and ordering by it made SQL Server reject the whole query — so the promotions
        // screen showed "No promotions", which reads as an empty catalog rather than a broken one.
        'EffectiveFrom DESC',
        undefined,
        user,
    );
}

/** Categories, which supply a product's defaults when it states none. */
export async function GetProductCategories(user?: UserInfo): Promise<mjBizAppsOrdersProductCategoryEntity[]> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    return OrdersEngine.Instance.ProductCategories
        .filter((c) => c.IsActive)
        .sort((a, b) => (a.Name ?? '').localeCompare(b.Name ?? ''));
}

/**
 * Product types — the behaviour root.
 *
 * A type decides recognition, taxability, fulfilment and recurrence, and every order line inherits
 * those answers. That is why an order screen never asks.
 */
export async function GetProductTypes(user?: UserInfo): Promise<mjBizAppsOrdersProductTypeEntity[]> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    return OrdersEngine.Instance.ProductTypes.filter((t) => t.IsActive).sort((a, b) =>
        (a.Name ?? '').localeCompare(b.Name ?? ''),
    );
}

/** Price lists — the named sets a customer can be assigned to. */
export async function GetPriceLists(user?: UserInfo): Promise<mjBizAppsOrdersPriceListEntity[]> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    return [...OrdersEngine.Instance.PriceLists].sort((a, b) =>
        (a.Name ?? '').localeCompare(b.Name ?? ''),
    );
}

/**
 * Quantity bands, in the order they are read.
 *
 * A band belongs to a PRICE, not a product: the same product can be banded differently on two price
 * lists, which is the point of having price lists.
 */
export async function GetPriceTiers(user?: UserInfo): Promise<mjBizAppsOrdersPriceTierEntity[]> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    return [...OrdersEngine.Instance.PriceTiers].sort((a, b) =>
        Number(a.SortOrder ?? 0) - Number(b.SortOrder ?? 0),
    );
}

/** Charge types, in the sequence they compute. */
export async function GetChargeTypes(user?: UserInfo): Promise<mjBizAppsOrdersChargeTypeEntity[]> {
    const md = new Metadata();
    await LoadOrdersEngine(Metadata.Provider, user ?? md.CurrentUser);
    return [...OrdersEngine.Instance.ChargeTypes].sort((a, b) =>
        Number(a.Sequence ?? 0) - Number(b.Sequence ?? 0),
    );
}

/** Customer exemption certificates, newest first. */
export async function GetTaxExemptions(user?: UserInfo): Promise<mjBizAppsOrdersCustomerTaxExemptionEntity[]> {
    return run<mjBizAppsOrdersCustomerTaxExemptionEntity>(MJO_ENTITIES.TaxExemption, [], 'StartedAt DESC', undefined, user);
}

/* ── Tax reference data, read from ACCOUNTING ─────────────────────────────────
 *
 * Jurisdictions, rates and nexus belong to the accounting app; Orders consumes them. That direction
 * is deliberate (D44) — cross-app references point UP the graph, so tax can be reasoned about
 * without knowing anything about orders.
 *
 * Typed as `Record<string, unknown>` rather than an accounting row type: importing accounting's
 * generated types into this package would pull a second app's schema into every screen's compile,
 * and these three feed a read-only reference table. The moment one of them drives a DECISION here,
 * it should take the real type.
 */

/** Tax jurisdictions with their current rates. */
export async function GetTaxJurisdictions(user?: UserInfo): Promise<Array<Record<string, unknown>>> {
    return run<Record<string, unknown>>(MJO_ACCOUNTING_ENTITIES.TaxJurisdiction, [`IsActive = 1`], 'Name', undefined, user);
}

/** Rates, newest effective window first. */
export async function GetTaxRates(user?: UserInfo): Promise<Array<Record<string, unknown>>> {
    return run<Record<string, unknown>>(MJO_ACCOUNTING_ENTITIES.TaxRate, [], 'EffectiveFrom DESC', undefined, user);
}

/**
 * Where each company is registered to collect.
 *
 * Nexus is the question that decides whether tax applies at all — a rate without a registration is a
 * rate we must NOT charge.
 */
export async function GetTaxNexus(user?: UserInfo): Promise<Array<Record<string, unknown>>> {
    return run<Record<string, unknown>>(MJO_ACCOUNTING_ENTITIES.CompanyTaxNexus, [], 'RegisteredFrom DESC', undefined, user);
}

/* ── Parties ─────────────────────────────────────────────────────────────────── */

/**
 * Customers matching a query — organizations and people together.
 *
 * BOTH are searched because an order can be billed to either, and making the user choose which KIND
 * of party they are looking for before they have found it is a question the screen can answer itself.
 *
 * Typed as `Record<string, unknown>` inside: the party model belongs to the COMMON app, and its
 * generated types are not a dependency of this package. The shape that leaves here is
 * `MJOCustomerOption`, which is what the picker actually renders.
 */
/**
 * Batch tax jurisdictions, rates, nexus, and exemptions into a single `rv.RunViews([...])` call.
 */
export async function GetTaxOverviewData(user?: UserInfo): Promise<{
    Jurisdictions: Array<Record<string, unknown>>;
    Rates: Array<Record<string, unknown>>;
    Nexus: Array<Record<string, unknown>>;
    Exemptions: mjBizAppsOrdersCustomerTaxExemptionEntity[];
}> {
    const rv = new RunView();
    const effectiveUser = user ?? currentUser();
    const [jurisdictionsRes, ratesRes, nexusRes, exemptionsRes] = await rv.RunViews(
        [
            {
                EntityName: MJO_ACCOUNTING_ENTITIES.TaxJurisdiction,
                ExtraFilter: 'IsActive = 1',
                OrderBy: 'Name',
                MaxRows: 500,
                ResultType: 'simple',
            },
            {
                EntityName: MJO_ACCOUNTING_ENTITIES.TaxRate,
                ExtraFilter: '',
                OrderBy: 'EffectiveFrom DESC',
                MaxRows: 500,
                ResultType: 'simple',
            },
            {
                EntityName: MJO_ACCOUNTING_ENTITIES.CompanyTaxNexus,
                ExtraFilter: '',
                OrderBy: 'RegisteredFrom DESC',
                MaxRows: 500,
                ResultType: 'simple',
            },
            {
                EntityName: MJO_ENTITIES.TaxExemption,
                ExtraFilter: '',
                OrderBy: 'StartedAt DESC',
                MaxRows: 500,
                ResultType: 'entity_object',
            },
        ],
        effectiveUser,
    );
    return {
        Jurisdictions: jurisdictionsRes?.Success ? ((jurisdictionsRes.Results as Array<Record<string, unknown>> | undefined) ?? []) : [],
        Rates: ratesRes?.Success ? ((ratesRes.Results as Array<Record<string, unknown>> | undefined) ?? []) : [],
        Nexus: nexusRes?.Success ? ((nexusRes.Results as Array<Record<string, unknown>> | undefined) ?? []) : [],
        Exemptions: exemptionsRes?.Success ? ((exemptionsRes.Results as mjBizAppsOrdersCustomerTaxExemptionEntity[] | undefined) ?? []) : [],
    };
}

export async function SearchCustomers(query: string, user?: UserInfo): Promise<MJOCustomerOption[]> {
    const text = query.trim();
    if (text.length < 2) return [];
    const escaped = likeText(text);

    const rv = new RunView();
    const effectiveUser = user ?? currentUser();
    const [orgsRes, peopleRes] = await rv.RunViews(
        [
            {
                EntityName: MJO_COMMON_ENTITIES.Organization,
                ExtraFilter: `Name LIKE '%${escaped}%'`,
                OrderBy: 'Name',
                MaxRows: 20,
                Fields: ['ID', 'Name', 'Email'],
                ResultType: 'simple',
            },
            {
                EntityName: MJO_COMMON_ENTITIES.Person,
                ExtraFilter: `(FirstName LIKE '%${escaped}%' OR LastName LIKE '%${escaped}%' OR Email LIKE '%${escaped}%')`,
                OrderBy: 'LastName',
                MaxRows: 20,
                Fields: ['ID', 'FirstName', 'LastName', 'Email'],
                ResultType: 'simple',
            },
        ],
        effectiveUser,
    );
    const orgs = orgsRes?.Success ? ((orgsRes.Results as Array<{ ID: string; Name?: string | null; Email?: string | null }> | undefined) ?? []) : [];
    const people = peopleRes?.Success ? ((peopleRes.Results as Array<{ ID: string; FirstName?: string | null; LastName?: string | null; Email?: string | null }> | undefined) ?? []) : [];

    return [
        ...orgs.map((o) => ({
            ID: String(o.ID),
            Name: String(o.Name ?? ''),
            IsOrganization: true,
            Email: o.Email ?? null,
        })),
        ...people.map((p) => ({
            ID: String(p.ID),
            Name: [p.FirstName, p.LastName].filter(Boolean).join(' ').trim() || String(p.Email ?? ''),
            IsOrganization: false,
            Email: p.Email ?? null,
        })),
    ];
}

/**
 * The customers this desk has billed most recently, newest first.
 *
 * WHY THIS EXISTS. The customer field only searched, and only from two characters in — so an order
 * taker facing an empty box had to already know a name to type. On seeded data that is close to
 * unusable, and even on real data it makes the commonest case — the customer you billed an hour ago
 * — the slowest one.
 *
 * RECENCY, not alphabetical: a desk bills the same handful of accounts over and over, so the last
 * few orders predict the next one far better than the top of the alphabet does. Derived from recent
 * orders rather than stored, because "who we deal with" is already recorded there and a second list
 * would be one more thing to keep true.
 *
 * Returns the same shape as {@link SearchCustomers} so the picker renders both through one template
 * and selection behaves identically.
 */
export async function RecentCustomers(limit = 8, user?: UserInfo): Promise<MJOCustomerOption[]> {
    const orders = await run<mjBizAppsOrdersOrderHeaderEntity>(
        MJO_ENTITIES.OrderHeader,
        [],
        'OrderDate DESC',
        80,
        user,
    );

    const seen = new Set<string>();
    const out: MJOCustomerOption[] = [];
    for (const order of orders) {
        // An order can carry BOTH a bill-to organization and a bill-to person (an employee ordering
        // against their employer's account), and either is a legitimate thing to start the next
        // order from — so consider both.
        const candidates = [
            { id: String(order.BillToOrganizationID ?? ''), name: String(order.BillToOrganization ?? ''), isOrg: true },
            { id: String(order.BillToPersonID ?? ''), name: String(order.BillToPerson ?? ''), isOrg: false },
        ];
        for (const c of candidates) {
            if (!c.id || !c.name || seen.has(c.id)) continue;
            seen.add(c.id);
            out.push({ ID: c.id, Name: c.name, IsOrganization: c.isOrg, Email: null });
            if (out.length >= limit) return out;
        }
    }
    return out;
}

/**
 * The companies this instance can SELL as, ordered by name.
 *
 * Derived from which companies own PRODUCTS rather than from the Company table: a company with
 * nothing to sell cannot raise an order, and the Company table is MJ-core-wide, so it carries every
 * company any app ever created. Note this does NOT exclude integration-test fixture companies —
 * those own products too, so they appear here until the fixture data is purged
 * (`test-harnesses/purge-fixture-data.mjs`).
 */
export async function GetSellingCompanies(user?: UserInfo): Promise<MJOCompanyOption[]> {
    // Uncapped on purpose: this derives the company list from which companies own products, so a cap
    // does not shorten a list of companies — it silently DROPS companies whose products all sort
    // past the cap, and a company missing here cannot raise an order at all.
    const products = await GetProducts({ User: user });
    const byID = new Map<string, string>();
    for (const p of products) {
        const id = String(p.CompanyID ?? '');
        if (!id) continue;
        if (!byID.has(id)) byID.set(id, String(p.Company ?? ''));
    }
    return [...byID].map(([ID, Name]) => ({ ID, Name })).sort((a, b) => a.Name.localeCompare(b.Name));
}

/**
 * What the signed-in user may give away, as their `SalesAuthority` states it.
 *
 * `MaxDiscountPct` null means the authority sets no cap, which is NOT the same as having no
 * authority — `AuthorizeManualDiscount` refuses a discount from a user with no row at all, on the
 * rule that absence is not permission. So the two cases are told apart by the return value here:
 * null is "no authority", a row with a null cap is "no ceiling".
 */
export interface MJODiscountAuthority {
    ID: string;
    MaxDiscountPct: number | null;
}

/**
 * The active sales authority held by a user, or null when they hold none.
 *
 * Read on the client so the discount editor can say up front what this user may do, rather than
 * letting them compose a concession the server will refuse at save. The server check is still the
 * one that decides — this only stops the screen from offering what cannot happen.
 */
export async function GetDiscountAuthority(user?: UserInfo): Promise<MJODiscountAuthority | null> {
    const userID = String((user ?? currentUser())?.ID ?? '');
    if (!UUID_PATTERN.test(userID)) return null;
    const rows = await run<mjBizAppsOrdersSalesAuthorityEntity>(
        MJO_ENTITIES.SalesAuthority,
        [`SalesRepUserID = '${userID}'`, 'IsActive = 1'],
        'ID ASC',
        1,
        user,
    );
    const hit = rows[0];
    if (!hit) return null;
    return { ID: hit.ID, MaxDiscountPct: hit.MaxDiscountPct == null ? null : Number(hit.MaxDiscountPct) };
}
