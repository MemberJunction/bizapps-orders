/**
 * Pure helper for resolving direct + inherited Dimension Defaults for a Product or Product Category
 * form's Dimensions section (golive #568).
 */
import { Today } from '@mj-biz-apps/orders-entities';
import type { MJODimensionOption } from '../data/orders-queries';

export interface DimensionDefaultLike {
    ID: string;
    EntityID: string;
    RecordID: string;
    DimensionID: string;
    DimensionValueID: string;
    Status: string;
    StartedAt?: Date | string | null;
    EndedAt?: Date | string | null;
}

export type DimensionSourceLevel = 'Direct' | 'Category' | 'Product Type' | 'Company';

export interface ResolvedDimensionRow {
    /** Underlying `DimensionDefault.ID` when direct, or the inherited row's ID. */
    ID: string;
    DimensionID: string;
    DimensionCode: string;
    DimensionName: string;
    DimensionValueID: string;
    DimensionValueCode: string;
    DimensionValueName: string;
    Status: string;
    Source: DimensionSourceLevel;
    Inherited: boolean;
    EndedAt: string | null;
}

export interface InheritanceTarget {
    EntityID: string;
    RecordID: string;
    Source: DimensionSourceLevel;
}

const lower = (v: string | null | undefined): string => String(v ?? '').toLowerCase();

function isActiveToday(row: DimensionDefaultLike, todayIso: string): boolean {
    if (lower(row.Status) !== 'active') return false;
    if (row.StartedAt) {
        const s = new Date(row.StartedAt).toISOString().slice(0, 10);
        if (s > todayIso) return false;
    }
    if (row.EndedAt) {
        const e = new Date(row.EndedAt).toISOString().slice(0, 10);
        if (e < todayIso) return false;
    }
    return true;
}

/**
 * Build the list of dimension defaults to display on a Product or Product Category form:
 *   1. All direct rows for `directTarget` (active first, then ended/inactive).
 *   2. Active inherited rows from `inheritedTargets` (in specificity order) for any dimension axis
 *      not already covered by an active direct row.
 */
export function BuildDimensionDefaultRows(input: {
    AllDefaults: readonly DimensionDefaultLike[];
    DirectTarget: { EntityID: string; RecordID: string };
    InheritedTargets: readonly InheritanceTarget[];
    Dimensions: readonly MJODimensionOption[];
    TodayIso?: string;
}): ResolvedDimensionRow[] {
    const today = input.TodayIso ?? Today();
    const dimByID = new Map(input.Dimensions.map((d) => [lower(d.ID), d]));
    const valByID = new Map<string, { Code: string; Name: string }>();
    for (const d of input.Dimensions) {
        for (const v of d.Values) valByID.set(lower(v.ID), { Code: v.Code, Name: v.Name });
    }

    const formatRow = (row: DimensionDefaultLike, source: DimensionSourceLevel): ResolvedDimensionRow => {
        const dim = dimByID.get(lower(row.DimensionID));
        const val = valByID.get(lower(row.DimensionValueID));
        const endedIso = row.EndedAt ? new Date(row.EndedAt).toISOString().slice(0, 10) : null;
        return {
            ID: row.ID,
            DimensionID: row.DimensionID,
            DimensionCode: dim?.Code ?? '',
            DimensionName: dim?.Name ?? row.DimensionID,
            DimensionValueID: row.DimensionValueID,
            DimensionValueCode: val?.Code ?? '',
            DimensionValueName: val?.Name ?? row.DimensionValueID,
            Status: row.Status,
            Source: source,
            Inherited: source !== 'Direct',
            EndedAt: endedIso,
        };
    };

    const directEntity = lower(input.DirectTarget.EntityID);
    const directRec = lower(input.DirectTarget.RecordID);
    const directMatches = input.AllDefaults.filter(
        (r) => lower(r.EntityID) === directEntity && lower(r.RecordID) === directRec,
    );

    const activeDirectAxes = new Set<string>();
    const directRows: ResolvedDimensionRow[] = [];
    for (const r of directMatches) {
        if (isActiveToday(r, today)) activeDirectAxes.add(lower(r.DimensionID));
        directRows.push(formatRow(r, 'Direct'));
    }

    const coveredAxes = new Set(activeDirectAxes);
    const inheritedRows: ResolvedDimensionRow[] = [];
    for (const target of input.InheritedTargets) {
        const tEntity = lower(target.EntityID);
        const tRec = lower(target.RecordID);
        if (!tEntity || !tRec) continue;
        for (const r of input.AllDefaults) {
            if (lower(r.EntityID) !== tEntity || lower(r.RecordID) !== tRec) continue;
            if (!isActiveToday(r, today)) continue;
            const axis = lower(r.DimensionID);
            if (coveredAxes.has(axis)) continue;
            coveredAxes.add(axis);
            inheritedRows.push(formatRow(r, target.Source));
        }
    }

    // Active direct first, then active inherited, then inactive/ended direct.
    const activeDirect = directRows.filter((r) => lower(r.Status) === 'active');
    const inactiveDirect = directRows.filter((r) => lower(r.Status) !== 'active');
    return [...activeDirect, ...inheritedRows, ...inactiveDirect];
}

/**
 * Filter a dimension's selectable values to those the company already books under, falling back to
 * all values when the company has no recorded values for that dimension (matching the order line editor).
 */
export function FilterDimensionValuesForCompany(
    dimension: MJODimensionOption | undefined,
    companyValueIDs: ReadonlySet<string> | null,
    showAll = false,
): Array<{ ID: string; Code: string; Name: string }> {
    if (!dimension) return [];
    if (showAll || !companyValueIDs || companyValueIDs.size === 0) return dimension.Values;
    const filtered = dimension.Values.filter((v) => companyValueIDs.has(lower(v.ID)));
    return filtered.length > 0 ? filtered : dimension.Values;
}

/**
 * True when an active, sellable product lacks an active `PRODUCT` dimension default (direct or
 * inherited), which would cause its orders to be refused at confirm (golive #568).
 */
export function IsMissingProductDimensionDefault(
    rows: readonly ResolvedDimensionRow[],
    productStatus: string | null | undefined,
    isSellableNew: boolean | null | undefined,
): boolean {
    if (lower(productStatus) !== 'active' || isSellableNew === false) return false;
    return !rows.some(
        (r) => lower(r.Status) === 'active' && r.DimensionCode.trim().toUpperCase() === 'PRODUCT',
    );
}
