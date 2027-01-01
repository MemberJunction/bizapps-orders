/**
 * Pure helpers for carrying prior order line text and multi-installment payment schedules onto
 * renewal orders (golive #529).
 *
 * Keeps date shifting, money-figure detection, schedule shape matching, and proportional penny-exact
 * installment splitting completely pure and unit-testable without a database.
 */
import { SplitExactly } from './BundleBehavior.js';

export interface PriorLineTextFacts {
    OrderLineID: string;
    OrderHeaderID: string;
    InvoiceText: string | null;
    Description: string | null;
    PriorOrderIsFreeOrder?: boolean | number | null;
}

export interface PriorScheduleRow {
    OrderHeaderID: string;
    InstallmentNumber: number;
    DueDate: string;
    Amount: number;
    InvoiceText: string | null;
    Description: string | null;
}

export interface CarriedScheduleRow {
    CompanyID: string;
    InstallmentNumber: number;
    DueDate: string;
    Amount: number;
    InvoiceText: string | null;
    Description: string | null;
}

export interface CarriedScheduleResult {
    Rows: CarriedScheduleRow[];
    /** Non-null when a multi-installment prior schedule was present but could not be copied cleanly. */
    ReasonSkipped?: string;
}

const ISO_DATE_RE = /^\d{4}-\d{2}-\d{2}/;

function parseIsoDay(iso: string): { y: number; m: number; d: number } | null {
    const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(iso ?? '').trim());
    if (!m) return null;
    return { y: Number(m[1]), m: Number(m[2]), d: Number(m[3]) };
}

function daysInMonth(year: number, month1Based: number): number {
    return new Date(Date.UTC(year, month1Based, 0)).getUTCDate();
}

function isMonthEnd(y: number, m: number, d: number): boolean {
    return d === daysInMonth(y, m);
}

function toIsoDay(y: number, m: number, d: number): string {
    return `${String(y).padStart(4, '0')}-${String(m).padStart(2, '0')}-${String(d).padStart(2, '0')}`;
}

function daysBetweenIso(a: string, b: string): number {
    const pa = parseIsoDay(a);
    const pb = parseIsoDay(b);
    if (!pa || !pb) return 0;
    const msA = Date.UTC(pa.y, pa.m - 1, pa.d);
    const msB = Date.UTC(pb.y, pb.m - 1, pb.d);
    return Math.round((msB - msA) / 86400000);
}

/**
 * Compute the whole-month shift between `priorTermStart` and `newTermStart` when aligned to a
 * calendar month boundary, or fall back to an exact day delta otherwise.
 */
export function ShiftIsoDateByTerm(
    isoDate: string,
    priorTermStart: string,
    newTermStart: string,
): string {
    const src = parseIsoDay(isoDate);
    const ps = parseIsoDay(priorTermStart);
    const ns = parseIsoDay(newTermStart);
    if (!src || !ps || !ns) return isoDate;

    const wholeMonths = (ns.y - ps.y) * 12 + (ns.m - ps.m);
    const sameDayOrMonthEnd =
        ps.d === ns.d || (isMonthEnd(ps.y, ps.m, ps.d) && isMonthEnd(ns.y, ns.m, ns.d));

    if (wholeMonths > 0 && sameDayOrMonthEnd) {
        const totalMonths = src.y * 12 + (src.m - 1) + wholeMonths;
        const targetY = Math.floor(totalMonths / 12);
        const targetM = (totalMonths % 12) + 1;
        const maxD = daysInMonth(targetY, targetM);
        // Preserve month-end alignment: e.g. 02/28/2027 + 12 months -> 02/29/2028, 01/31 + 1 mo -> 02/28.
        const targetD = isMonthEnd(src.y, src.m, src.d) ? maxD : Math.min(src.d, maxD);
        return toIsoDay(targetY, targetM, targetD);
    }

    const deltaDays = daysBetweenIso(priorTermStart, newTermStart);
    const shifted = new Date(Date.UTC(src.y, src.m - 1, src.d + deltaDays));
    return shifted.toISOString().slice(0, 10);
}

type DateStyle = 'iso' | 'mdy-padded' | 'mdy-short';

function formatInStyle(isoDate: string, style: DateStyle): string {
    const p = parseIsoDay(isoDate);
    if (!p) return isoDate;
    if (style === 'iso') return toIsoDay(p.y, p.m, p.d);
    if (style === 'mdy-padded') {
        return `${String(p.m).padStart(2, '0')}/${String(p.d).padStart(2, '0')}/${String(p.y).padStart(4, '0')}`;
    }
    return `${p.m}/${p.d}/${p.y}`;
}

/**
 * Shift dates stated inside copied InvoiceText or Description from the expiring term to the new
 * renewal term (golive #529). Preserves the original date format (`MM/DD/YYYY`, `M/D/YYYY`, or
 * `YYYY-MM-DD`). Exact matches of `priorTermStart` / `priorTermEnd` map directly to
 * `newTermStart` / `newTermEnd`; other dates (e.g. installment sub-windows) shift by the term length.
 */
export function ShiftTextDates(
    text: string | null | undefined,
    priorTermStart: string,
    priorTermEnd: string,
    newTermStart: string,
    newTermEnd: string,
): string | null {
    if (text == null) return null;
    const trimmed = text.trim();
    if (!trimmed) return null;

    const pStart = ISO_DATE_RE.test(priorTermStart) ? priorTermStart.slice(0, 10) : '';
    const pEnd = ISO_DATE_RE.test(priorTermEnd) ? priorTermEnd.slice(0, 10) : '';
    const nStart = ISO_DATE_RE.test(newTermStart) ? newTermStart.slice(0, 10) : '';
    const nEnd = ISO_DATE_RE.test(newTermEnd) ? newTermEnd.slice(0, 10) : '';
    if (!pStart || !nStart) return text;

    const shiftOne = (iso: string, style: DateStyle): string => {
        if (iso === pStart) return formatInStyle(nStart, style);
        if (pEnd && nEnd && iso === pEnd) return formatInStyle(nEnd, style);
        return formatInStyle(ShiftIsoDateByTerm(iso, pStart, nStart), style);
    };

    // Match YYYY-MM-DD or MM/DD/YYYY or M/D/YYYY.
    return text.replace(
        /\b(\d{4})-(\d{2})-(\d{2})\b|\b(\d{1,2})\/(\d{1,2})\/(\d{4})\b/g,
        (match, yIso, mIso, dIso, mSlash, dSlash, ySlash) => {
            if (yIso) {
                const m = Number(mIso);
                const d = Number(dIso);
                if (m < 1 || m > 12 || d < 1 || d > 31) return match;
                return shiftOne(`${yIso}-${mIso}-${dIso}`, 'iso');
            }
            const m = Number(mSlash);
            const d = Number(dSlash);
            const y = Number(ySlash);
            if (m < 1 || m > 12 || d < 1 || d > 31) return match;
            const padded = mSlash.length === 2 && dSlash.length === 2;
            return shiftOne(toIsoDay(y, m, d), padded ? 'mdy-padded' : 'mdy-short');
        },
    );
}

/**
 * True when copied text states explicit currency/money figures (e.g. `$4,140.26`, `AUD 6,300.00`,
 * `USD 4,140.26`) that date-shifting alone cannot update safely (golive #529).
 */
export function TextStatesMoneyFigures(text: string | null | undefined): boolean {
    if (!text) return false;
    // Currency symbol followed by a number, OR 3-letter ISO currency code followed by a number.
    return /(?:[$€£¥]\s?\d[\d,]*(?:\.\d{1,2})?|\b(?:USD|AUD|CAD|EUR|GBP|NZD)\s+\d[\d,]*(?:\.\d{1,2})?\b)/i.test(text);
}

/**
 * True when every member's prior order in a grouped renewal had the same multi-installment shape
 * (same count > 1, matching due dates and relative proportions), so one carried schedule fits all.
 */
export function PriorSchedulesMatchShape(
    schedules: ReadonlyArray<ReadonlyArray<PriorScheduleRow>>,
): boolean {
    if (!schedules.length) return false;
    const first = schedules[0];
    if (first.length <= 1) return false;
    const firstTotal = first.reduce((s, r) => s + Number(r.Amount ?? 0), 0);
    if (!(firstTotal > 0)) return false;
    const firstShares = first.map((r) => Number(r.Amount ?? 0) / firstTotal);

    for (let i = 1; i < schedules.length; i++) {
        const other = schedules[i];
        if (other.length !== first.length) return false;
        const otherTotal = other.reduce((s, r) => s + Number(r.Amount ?? 0), 0);
        if (!(otherTotal > 0)) return false;
        for (let k = 0; k < first.length; k++) {
            if (first[k].DueDate.slice(0, 10) !== other[k].DueDate.slice(0, 10)) return false;
            const share = Number(other[k].Amount ?? 0) / otherTotal;
            if (Math.abs(share - firstShares[k]) > 0.005) return false;
        }
    }
    return true;
}

/**
 * Build carried multi-installment schedule rows for a renewal order from the prior order's schedule
 * (golive #529). Returns empty `Rows` when the prior order had 0 or 1 installment, or when the
 * prior schedule looks like a converted/irregular schedule whose dates fall outside the expiring term.
 */
export function BuildCarriedRenewalSchedule(input: {
    PriorRows: ReadonlyArray<PriorScheduleRow>;
    PriorTermStart: string;
    PriorTermEnd: string;
    NewTermStart: string;
    NewTermEnd: string;
    NewGrossTotal: number;
    OrderCompanyID: string;
}): CarriedScheduleResult {
    const prior = [...input.PriorRows].sort((a, b) => a.InstallmentNumber - b.InstallmentNumber);
    if (prior.length <= 1) return { Rows: [] };

    const priorTotal = prior.reduce((s, r) => s + Number(r.Amount ?? 0), 0);
    if (!(priorTotal > 0) || !(input.NewGrossTotal > 0)) {
        return { Rows: [], ReasonSkipped: 'prior schedule total or renewal gross is not positive' };
    }

    // Guard against converted schedules whose rows span earlier terms (more than 90 days outside
    // the expiring term window).
    for (const row of prior) {
        const due = row.DueDate.slice(0, 10);
        if (daysBetweenIso(input.PriorTermStart, due) < -90 || daysBetweenIso(input.PriorTermEnd, due) > 90) {
            return {
                Rows: [],
                ReasonSkipped: `prior installment ${row.InstallmentNumber} (${due}) falls outside the expiring term (${input.PriorTermStart} to ${input.PriorTermEnd})`,
            };
        }
    }

    const amounts = SplitExactly(
        input.NewGrossTotal,
        prior.map((r) => Number(r.Amount ?? 0)),
    );

    const rows: CarriedScheduleRow[] = prior.map((row, i) => ({
        CompanyID: input.OrderCompanyID,
        InstallmentNumber: i + 1,
        DueDate: ShiftIsoDateByTerm(row.DueDate.slice(0, 10), input.PriorTermStart, input.NewTermStart),
        Amount: amounts[i],
        InvoiceText: ShiftTextDates(row.InvoiceText, input.PriorTermStart, input.PriorTermEnd, input.NewTermStart, input.NewTermEnd),
        Description: ShiftTextDates(row.Description, input.PriorTermStart, input.PriorTermEnd, input.NewTermStart, input.NewTermEnd),
    }));

    return { Rows: rows };
}
