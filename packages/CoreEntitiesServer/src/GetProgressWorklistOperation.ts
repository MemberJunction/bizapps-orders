/**
 * `Orders.GetProgressWorklist` — the monthly attestation list (plan §9.4, version 1; W11).
 *
 * Every booked percentage-of-completion line, its last posted observation, and what has been
 * recognised so far — so the delivery lead can state this period's percent. That is the whole
 * feedback loop Jeremy said was missing; it needs an owner and a cadence, not automation.
 *
 * Built like `Orders.GetBillingWorklist`: the set is computed per request from the rows, because
 * "open" moves as observations post. POC-ness is decided the way booking decides it — the product's
 * revenue recognition type, else its product type's default — so this list and the ledger agree.
 */
import { BaseRemotableOperation, RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    LoadOrdersEngine,
    OrdersEngine,
    OrdersGetProgressWorklistOperation as OrdersGetProgressWorklistOperationBase,
    ToISODate,
    UserHasAuthorization,
    type OrdersGetProgressWorklistInput,
    type OrdersGetProgressWorklistOutput,
    type ProgressWorklistRow,
} from '@mj-biz-apps/orders-entities';
import { ORDER_HEADER_ENTITY, ORDER_LINE_ENTITY, ORDER_LINE_PROGRESS_MEASUREMENT_ENTITY } from './entity-names.js';
import { RoleSeparationRefusal } from './ProgressRoleSeparation.js';
import { EffectiveObservations, PROGRESS_SUPERSEDE_AUTH, WorklistVisibleToUser } from './ProgressSupersede.js';
import { RunViewsBatch } from './run-views-batch.js';
import { RequireUUID } from './sql-guards.js';
import { ResolveRevenueRecognitionTypeID } from './SubscriptionBehavior.js';

const money = (v: number): number => Math.round((Number(v) + Number.EPSILON) * 100) / 100;

/** A datetimeoffset cell as an ISO instant, whichever form the driver handed over; null when unreadable. */
function isoInstant(value: unknown): string | null {
    if (value == null || value === '') return null;
    const d = value instanceof Date ? value : new Date(String(value));
    return Number.isNaN(d.getTime()) ? null : d.toISOString();
}

interface LineShape extends Record<string, unknown> {
    ID: string;
    OrderHeaderID: string;
    ProductID: string;
    Product?: string | null;
    CompanyID: string;
    Company?: string | null;
    LineNumber: number;
    LineTotalNet: number | null;
    ServicePeriodStart?: unknown;
    ServicePeriodEnd?: unknown;
}

interface OrderShape extends Record<string, unknown> {
    ID: string;
    OrderNumber: string;
    Status: string;
    ConfirmedAt?: unknown;
    BillToOrganization?: string | null;
    BillToPerson?: string | null;
    EngagementLeadUserID?: string | null;
    EngagementLeadUser?: string | null;
}

export interface ProgressWorklistBuildOptions {
    /** When true, do not filter out orders assigned to another Engagement Lead (used by the nightly unattested-progress detector). */
    IncludeAllEngagementLeads?: boolean;
}

interface MeasurementShape extends Record<string, unknown> {
    ID: string;
    OrderLineID: string;
    SupersedesMeasurementID?: string | null;
    MeasurementDate: unknown;
    PercentComplete: number;
    RecognitionAmount: number | null;
    AttestedByUserID?: string | null;
    AttestedByUser?: string | null;
}

@RegisterClass(BaseRemotableOperation, 'Orders.GetProgressWorklist')
export class GetProgressWorklistOperation extends OrdersGetProgressWorklistOperationBase {
    protected async InternalExecute(
        input: OrdersGetProgressWorklistInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersGetProgressWorklistOutput> {
        return this.Build(input, provider, user);
    }

    /**
     * The worklist itself, callable in-process by a server caller that needs the same set of lines
     * rather than a second query that could come to disagree with this one — the nightly
     * unattested-progress detector (golive #279) is that caller.
     */
    public async Build(
        input: OrdersGetProgressWorklistInput,
        provider: IMetadataProvider,
        user: UserInfo,
        options?: ProgressWorklistBuildOptions,
    ): Promise<OrdersGetProgressWorklistOutput> {
        const maxCount = input?.MaxCount != null ? Math.max(1, Math.floor(Number(input.MaxCount))) : null;
        // Said so the screen can offer the action; `Orders.RecordProgress` checks again, so a stale
        // answer here can hide the button but never grant it.
        // Asked directly, not through `SupersedeRefusal`, which logs an error when the authorization is not installed.
        const canSupersede = UserHasAuthorization(PROGRESS_SUPERSEDE_AUTH, user, provider);
        const pocProductIDs = await this.pocProductIDs(provider, user);
        if (pocProductIDs.length === 0) return { Success: true, Rows: [], RowCount: 0, Truncated: false, CanSupersede: canSupersede };

        // CONFIRMED, NOT "HAS A BOOKING ENTRY" — the same test `Orders.RecordProgress` applies.
        // A POC project on a payment schedule books no value entry at confirm (D92): its value is
        // booked as each instalment is invoiced, and that entry is stamped on the schedule row
        // rather than on the line. Filtering on `JournalEntryID` therefore hid exactly the case this
        // screen exists for, and hid it silently — the line was simply absent, not refused.
        //
        // The order view is named from entity metadata, not a literal schema, so a host that installs
        // the app under another schema name still gets a working list (#804).
        const headerEntity = provider.EntityByName(ORDER_HEADER_ENTITY);
        if (!headerEntity) {
            return { Success: false, Message: `Entity '${ORDER_HEADER_ENTITY}' is not in metadata.`, Rows: [], RowCount: 0, Truncated: false, CanSupersede: canSupersede };
        }
        const filters = [
            `ProductID IN (${pocProductIDs.map((id) => `'${RequireUUID(id, 'ProductID')}'`).join(',')})`,
            `OrderHeaderID IN (SELECT ID FROM [${headerEntity.SchemaName}].[${headerEntity.BaseView}] WHERE ConfirmedAt IS NOT NULL)`,
        ];
        if (input?.CompanyIDs?.length) {
            filters.push(`CompanyID IN (${input.CompanyIDs.map((id) => `'${RequireUUID(id, 'CompanyIDs')}'`).join(',')})`);
        }
        const rv = RunView.FromMetadataProvider(provider);
        const lines = await rv.RunView<LineShape>(
            {
                EntityName: ORDER_LINE_ENTITY,
                ExtraFilter: filters.join(' AND '),
                Fields: ['ID', 'OrderHeaderID', 'ProductID', 'Product', 'CompanyID', 'Company', 'LineNumber', 'LineTotalNet', 'RecognizedToDate', 'ServicePeriodStart', 'ServicePeriodEnd'],
                IgnoreMaxRows: true,
                OrderBy: 'OrderHeaderID, LineNumber',
                ResultType: 'simple',
            },
            user,
        );
        if (!lines.Success) return { Success: false, Message: `Could not read the order lines: ${lines.ErrorMessage ?? 'unknown error'}`, Rows: [], RowCount: 0, Truncated: false, CanSupersede: canSupersede };
        const lineRows = lines.Results ?? [];
        if (lineRows.length === 0) return { Success: true, Rows: [], RowCount: 0, Truncated: false, CanSupersede: canSupersede };

        const lineIDs = lineRows.map((l) => `'${RequireUUID(l.ID, 'ID')}'`).join(',');
        const orderIDs = [...new Set(lineRows.map((l) => `'${RequireUUID(l.OrderHeaderID, 'OrderHeaderID')}'`))].join(',');
        const [orders, measurements] = await RunViewsBatch(
            provider as unknown as IRunViewProvider,
            [
                {
                    EntityName: ORDER_HEADER_ENTITY,
                    ExtraFilter: `ID IN (${orderIDs})`,
                    Fields: ['ID', 'OrderNumber', 'Status', 'ConfirmedAt', 'BillToOrganization', 'BillToPerson', 'EngagementLeadUserID', 'EngagementLeadUser'],
                    IgnoreMaxRows: true,
                    ResultType: 'simple',
                },
                {
                    EntityName: ORDER_LINE_PROGRESS_MEASUREMENT_ENTITY,
                    ExtraFilter: `OrderLineID IN (${lineIDs}) AND Status = 'Posted'`,
                    Fields: ['ID', 'OrderLineID', 'SupersedesMeasurementID', 'MeasurementDate', 'PercentComplete', 'RecognitionAmount', 'AttestedByUserID', 'AttestedByUser'],
                    OrderBy: 'MeasurementDate',
                    IgnoreMaxRows: true,
                    ResultType: 'simple',
                    BypassCache: true,
                },
            ],
            user,
        );
        if (!orders?.Success || !measurements?.Success) {
            return { Success: false, Message: `Could not read the orders or observations: ${orders?.ErrorMessage ?? measurements?.ErrorMessage ?? 'unknown error'}`, Rows: [], RowCount: 0, Truncated: false, CanSupersede: canSupersede };
        }

        const orderByID = new Map(((orders.Results as OrderShape[] | undefined) ?? []).map((o) => [String(o.ID).toLowerCase(), o]));
        // Observations arrive oldest first, so the last write per line wins. They are read for the
        // LAST one only: what is recognised to date comes off the line itself (D92), not from summing
        // these rows. The two agreed while progress was the only thing that recognised revenue on a
        // POC line, and a screen that keeps its own running total is a second answer waiting to
        // disagree with the operation's.
        //
        // A SUPERSEDED observation is not "last" (golive #260): it was replaced, and its successor is
        // what the line now stands on. Its id is what a supersede from this screen would name.
        const byLine = new Map<string, MeasurementShape[]>();
        for (const m of (measurements.Results as MeasurementShape[] | undefined) ?? []) {
            const key = String(m.OrderLineID).toLowerCase();
            byLine.set(key, [...(byLine.get(key) ?? []), m]);
        }
        const lastByLine = new Map<string, MeasurementShape>();
        for (const [key, rows] of byLine) {
            const last = EffectiveObservations(rows).at(-1);
            if (last) lastByLine.set(key, last);
        }

        // WHO MAY DO WHAT ON EACH ORDER (golive #397): the posted rows on the order's lines, read
        // above, are the ones the rule judges. Every observation is on a POC line, and every POC line
        // of a confirmed order is in this read, so nothing the rule needs is missing — the
        // `IncludeComplete` filter and the cap apply only after.
        const postedByOrder = new Map<string, MeasurementShape[]>();
        for (const l of lineRows) {
            const orderKey = String(l.OrderHeaderID).toLowerCase();
            postedByOrder.set(orderKey, [...(postedByOrder.get(orderKey) ?? []), ...(byLine.get(String(l.ID).toLowerCase()) ?? [])]);
        }

        const includeAllLeads = canSupersede || !!options?.IncludeAllEngagementLeads;
        const visibleLines = lineRows.filter((l) => {
            const order = orderByID.get(String(l.OrderHeaderID).toLowerCase());
            return WorklistVisibleToUser(order?.EngagementLeadUserID, user?.ID, includeAllLeads);
        });
        const all: ProgressWorklistRow[] = visibleLines.map((l) => {
            const key = String(l.ID).toLowerCase();
            const order = orderByID.get(String(l.OrderHeaderID).toLowerCase());
            const last = lastByLine.get(key);
            const onOrder = postedByOrder.get(String(l.OrderHeaderID).toLowerCase()) ?? [];
            const orderNumber = order?.OrderNumber ?? '—';
            const row: ProgressWorklistRow & {
                EngagementLeadUserID?: string | null;
                EngagementLeadName?: string | null;
            } = {
                OrderLineID: l.ID,
                OrderHeaderID: l.OrderHeaderID,
                OrderNumber: orderNumber,
                LineNumber: Number(l.LineNumber),
                ProductName: l.Product ?? '—',
                CompanyID: l.CompanyID,
                CompanyName: l.Company ?? '',
                CustomerName: order?.BillToOrganization ?? order?.BillToPerson ?? '—',
                LineAmount: money(Math.abs(Number(l.LineTotalNet ?? 0))),
                ServicePeriodStart: ToISODate(l.ServicePeriodStart),
                ServicePeriodEnd: ToISODate(l.ServicePeriodEnd),
                LastMeasurementID: last?.ID ?? null,
                LastMeasurementDate: last ? ToISODate(last.MeasurementDate) : null,
                LastPercentComplete: last ? Number(last.PercentComplete) : 0,
                RecognizedToDate: money(Number(l.RecognizedToDate ?? 0)),
                LastAttestedBy: last?.AttestedByUser ?? null,
                LastAttestedByUserID: last?.AttestedByUserID ?? null,
                OrderStatus: order?.Status ?? '—',
                ConfirmedAt: isoInstant(order?.ConfirmedAt),
                EngagementLeadUserID: order?.EngagementLeadUserID ?? null,
                EngagementLeadName: order?.EngagementLeadUser ?? null,
                RecordBlockedReason: RoleSeparationRefusal('Record', user.ID, orderNumber, onOrder),
                SupersedeBlockedReason: canSupersede ? RoleSeparationRefusal('Supersede', user.ID, orderNumber, onOrder) : null,
            };
            return row;
        });
        const open = input?.IncludeComplete ? all : all.filter((r) => r.LastPercentComplete < 1);
        const truncated = maxCount != null && open.length > maxCount;
        const rows = truncated ? open.slice(0, maxCount) : open;
        return { Success: true, Rows: rows, RowCount: rows.length, Truncated: truncated, CanSupersede: canSupersede };
    }

    /** Products whose EFFECTIVE revenue recognition type is OnMeasurement — the product's own, else its type's default. */
    private async pocProductIDs(provider: IMetadataProvider, user: UserInfo): Promise<string[]> {
        await LoadOrdersEngine(provider, user);
        const engine = OrdersEngine.Instance;
        const pocTypeIDs = new Set(engine.RevenueRecognitionTypes.filter((t) => t.ScheduleBasis === 'OnMeasurement').map((t) => t.ID.toLowerCase()));
        if (pocTypeIDs.size === 0) return [];
        return engine.Products
            .filter((p) => {
                const id = ResolveRevenueRecognitionTypeID(p.RevenueRecognitionTypeID, engine.ProductTypeByID(p.ProductTypeID)?.DefaultRevenueRecognitionTypeID);
                return !!id && pocTypeIDs.has(id.toLowerCase());
            })
            .map((p) => RequireUUID(p.ID, 'ProductID'));
    }
}

/** Registers {@link GetProgressWorklistOperation}. Called from the server bootstrap. */
export function LoadGetProgressWorklistOperation(): void {
    void GetProgressWorklistOperation;
}
