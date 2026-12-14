import { LogError, RunQuery, RunView, type IMetadataProvider, type IRunQueryProvider } from '@memberjunction/core';
import type { MJOSummaryFigure } from '../panels/summary-strip.component';
import { FormatMoney } from '../panels/money-format';
import { MJO_ENTITIES } from '../data/entity-names';
import { OverdueFilter, Today } from '@mj-biz-apps/orders-entities';

export type PartyKind = 'person' | 'organization';

export const PARTY_ORDER_LIFETIME_QUERY = 'Party Order Lifetime';
export const PARTY_ORDER_LIFETIME_CATEGORY = 'Orders';
/** Shown for a figure that could not be read, the same dash formatTenure shows for no first order. */
const UNKNOWN_FIGURE = '—';

interface CountSpec {
    Label: string;
    EntityName: string;
    Filter: string;
    Tone?: MJOSummaryFigure['Tone'];
}

interface PartyLifetimeRow {
    OrderCount: number;
    OpenCount: number;
    OverdueCount: number;
    ActiveSubCount: number;
    LifetimeValue: number;
    FirstOrderDate: Date | string | null;
    YearsAsCustomer: number | null;
}

/**
 * Party-level order figures for the Person/Org header strip.
 *
 * Prefers the stored `Party Order Lifetime` query (one indexed aggregate:
 * counts + LTV + first order). Falls back to the original four count
 * RunViews when the query cannot run: not installed yet, or refused (MJ 6.3
 * refused it for every non-admin while it read a table function, #1225).
 * Either failure is logged, so the fallback is never silent.
 */
export async function LoadPartyOrderFigures(
    kind: PartyKind,
    partyId: string,
    provider: IMetadataProvider,
    runQuery: IRunQueryProvider,
): Promise<MJOSummaryFigure[]> {
    const fromQuery = await tryLoadLifetimeQuery(kind, partyId, runQuery);
    if (fromQuery) {
        return fromQuery;
    }
    return loadCountFigures(kind, partyId, provider);
}

export function FiguresFromLifetimeRow(row: PartyLifetimeRow): MJOSummaryFigure[] {
    return [
        { Label: 'Orders', Value: formatCount(row.OrderCount) },
        { Label: 'Open', Value: formatCount(row.OpenCount) },
        { Label: 'Overdue', Value: formatCount(row.OverdueCount), Tone: 'muted' },
        { Label: 'Active subs', Value: formatCount(row.ActiveSubCount) },
        { Label: 'LTV', Value: FormatMoney(row.LifetimeValue, { Round: true, Zero: '$0' }) },
        { Label: 'Customer', Value: formatTenure(row.FirstOrderDate, row.YearsAsCustomer) },
    ];
}

export function formatTenure(
    firstOrder: Date | string | null | undefined,
    years: number | null | undefined,
): string {
    const first = parseDate(firstOrder);
    if (!first) return '—';
    if (years != null && years >= 1) {
        return `${years} yr`;
    }
    return `since ${first.getUTCFullYear()}`;
}

async function tryLoadLifetimeQuery(
    kind: PartyKind,
    partyId: string,
    runQuery: IRunQueryProvider,
): Promise<MJOSummaryFigure[] | null> {
    const rq = new RunQuery(runQuery);
    const result = await rq.RunQuery({
        QueryName: PARTY_ORDER_LIFETIME_QUERY,
        CategoryPath: PARTY_ORDER_LIFETIME_CATEGORY,
        Parameters: {
            PartyKind: kind,
            PartyID: partyId,
        },
    });
    if (!result.Success) {
        LogError(`${PARTY_ORDER_LIFETIME_QUERY} could not run for ${kind} ${partyId}; using count views instead: ${result.ErrorMessage ?? 'no error message'}`);
        return null;
    }
    if (!result.Results || result.Results.length === 0) {
        return null;
    }
    const row = readLifetimeRow(result.Results[0]);
    return row ? FiguresFromLifetimeRow(row) : null;
}

function readLifetimeRow(raw: object): PartyLifetimeRow | null {
    const rec = raw as Record<string, string | number | Date | null>;
    const orderCount = toNumber(rec['OrderCount']);
    if (orderCount == null) return null;
    return {
        OrderCount: orderCount,
        OpenCount: toNumber(rec['OpenCount']) ?? 0,
        OverdueCount: toNumber(rec['OverdueCount']) ?? 0,
        ActiveSubCount: toNumber(rec['ActiveSubCount']) ?? 0,
        LifetimeValue: toNumber(rec['LifetimeValue']) ?? 0,
        FirstOrderDate: toDateOrString(rec['FirstOrderDate']),
        YearsAsCustomer: toNumber(rec['YearsAsCustomer']),
    };
}

async function loadCountFigures(
    kind: PartyKind,
    partyId: string,
    provider: IMetadataProvider,
): Promise<MJOSummaryFigure[]> {
    const partyCol = kind === 'person' ? 'BillToPersonID' : 'BillToOrganizationID';
    const subCol = kind === 'person' ? 'BeneficiaryPersonID' : 'HolderOrganizationID';
    const id = partyId.replace(/'/g, "''");

    const specs: CountSpec[] = [
        {
            Label: 'Orders',
            EntityName: MJO_ENTITIES.OrderHeader,
            Filter: `${partyCol}='${id}' AND Status<>'Voided'`,
        },
        {
            Label: 'Open',
            EntityName: MJO_ENTITIES.OrderHeader,
            Filter: `${partyCol}='${id}' AND Balance > 0 AND Status<>'Voided'`,
        },
        {
            Label: 'Overdue',
            EntityName: MJO_ENTITIES.OrderHeader,
            // ONE definition of overdue (overdue.ts): this used to retype it, and forgot Draft/Quoted.
            Filter: `${partyCol}='${id}' AND ${OverdueFilter(Today())}`,
            Tone: 'muted',
        },
        {
            Label: 'Active subs',
            EntityName: MJO_ENTITIES.Subscription,
            Filter: `${subCol}='${id}' AND Status='Active'`,
        },
    ];

    const rv = RunView.FromMetadataProvider(provider);
    const results = await rv.RunViews(
        specs.map((spec) => ({
            EntityName: spec.EntityName,
            ExtraFilter: spec.Filter,
            Fields: ['ID'],
            MaxRows: 1,
            ResultType: 'simple' as const,
        })),
    );

    return specs.map((spec, i) => {
        const result = results[i];
        if (!result?.Success) {
            // A failed count is unknown, not zero: "0" here read as a party with no orders.
            LogError(`Party header count '${spec.Label}' failed for ${kind} ${partyId}: ${result?.ErrorMessage ?? 'no result'}`);
            return { Label: spec.Label, Value: UNKNOWN_FIGURE, Tone: spec.Tone };
        }
        return {
            Label: spec.Label,
            Value: formatCount(result.TotalRowCount ?? result.Results?.length ?? 0),
            Tone: spec.Tone,
        };
    });
}

function formatCount(value: number): string {
    return value.toLocaleString();
}

function toNumber(value: string | number | Date | null | undefined): number | null {
    if (value == null) return null;
    if (typeof value === 'number' && !Number.isNaN(value)) return value;
    if (typeof value === 'string' && value.length > 0) {
        const n = Number(value);
        return Number.isNaN(n) ? null : n;
    }
    return null;
}

function toDateOrString(value: string | number | Date | null | undefined): Date | string | null {
    if (value == null) return null;
    if (value instanceof Date) return value;
    if (typeof value === 'string') return value;
    return null;
}

function parseDate(value: Date | string | null | undefined): Date | null {
    if (!value) return null;
    if (value instanceof Date && !Number.isNaN(value.getTime())) return value;
    if (typeof value === 'string') {
        const parsed = new Date(value);
        return Number.isNaN(parsed.getTime()) ? null : parsed;
    }
    return null;
}
