/**
 * @fileoverview Pure domain rules for Standing Orders — zero database dependencies.
 *
 * Implements the approved v2 design verbatim:
 *   - Three mutually exclusive payment modes (`Free` | `SavedCard` | `InvoiceTerms`)
 *   - `StandingOrderBehavior.EffectiveLine(header, line, asOf)` 6-rule precedence matrix
 *   - `WalkEditionChain` with cycle detection + 200-hop guard
 *   - `QualifyingEditions`: release window, newest-only permanent skip of older editions, `MaxEditions`
 *   - `StandingOrderGroupKey`: `(Company, BillTo, ShipToAddress, PaymentMode, CPM | TermsType)`
 *   - Biweekly cadence interval check (`StandingOrderRunIntervalDays`)
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { MAX_EDITION_CHAIN_HOPS, Today } from '@mj-biz-apps/orders-entities';

export type StandingOrderStatus = 'Active' | 'Paused' | 'Ended';
export type StandingOrderPauseSource = 'Manual' | 'CRMSignal' | 'PaymentFailure' | 'Customer';
export type StandingOrderPaymentMode = 'Free' | 'SavedCard' | 'InvoiceTerms';
export type StandingOrderHoldReason =
    | 'PriceCapExceeded'
    | 'PaymentDeclined'
    | 'AuthenticationRequired'
    | 'PaymentOutcomeUnknown'
    | 'NoShipToAddress'
    | 'CardInactive'
    | 'OrderConfirmFailed';
export type StandingOrderSkipReason = 'SupersededByNewerEdition' | 'MaxEditionsReached' | 'ManualSkip';

export interface StandingOrderPaymentFacts {
    IsFreeOrder: boolean;
    FreeOrderReason: string | null;
    CustomerPaymentMethodID: string | null;
    PaymentTermsTypeID: string | null;
}

/** Validate the 3 mutually exclusive payment modes (`CK_StandingOrder_PaymentMode`). */
export function ValidateStandingOrderPaymentMode(
    facts: StandingOrderPaymentFacts,
): { Valid: true; Mode: StandingOrderPaymentMode } | { Valid: false; Error: string } {
    const isFree = Boolean(facts.IsFreeOrder);
    const hasReason = Boolean((facts.FreeOrderReason ?? '').trim());
    const hasCpm = Boolean((facts.CustomerPaymentMethodID ?? '').trim());
    const hasTerms = Boolean((facts.PaymentTermsTypeID ?? '').trim());

    if (isFree) {
        if (!hasReason) {
            return { Valid: false, Error: 'A free standing order requires a non-empty FreeOrderReason.' };
        }
        if (hasCpm || hasTerms) {
            return {
                Valid: false,
                Error: 'A free standing order cannot also set CustomerPaymentMethodID or PaymentTermsTypeID.',
            };
        }
        return { Valid: true, Mode: 'Free' };
    }

    if (hasCpm && hasTerms) {
        return {
            Valid: false,
            Error: 'StandingOrder must specify either CustomerPaymentMethodID (Saved Card) OR PaymentTermsTypeID (Invoice Terms), not both.',
        };
    }
    if (!hasCpm && !hasTerms) {
        return {
            Valid: false,
            Error: 'Non-free StandingOrder must specify either CustomerPaymentMethodID or PaymentTermsTypeID.',
        };
    }
    return { Valid: true, Mode: hasCpm ? 'SavedCard' : 'InvoiceTerms' };
}

export interface StandingOrderHeaderWindowFacts {
    Status: StandingOrderStatus;
    StartDate: Date | string;
    EndDate: Date | string | null;
    MaxEditions: number | null;
}

export interface StandingOrderLineOverrideFacts {
    Status: StandingOrderStatus | null;
    StartDate: Date | string | null;
    EndDate: Date | string | null;
    MaxEditions: number | null;
}

export interface EffectiveStandingOrderLine {
    Eligible: boolean;
    EffectiveStatus: StandingOrderStatus;
    EffectiveStartDate: string;
    EffectiveEndDate: string | null;
    EffectiveMaxEditions: number | null;
    IneligibleReason: string | null;
}

function toIsoDay(d: Date | string | null | undefined): string | null {
    if (d == null) return null;
    if (typeof d === 'string') {
        const trimmed = d.trim();
        if (/^\d{4}-\d{2}-\d{2}/.test(trimmed)) return trimmed.slice(0, 10);
        const parsed = new Date(trimmed);
        return Number.isNaN(parsed.getTime()) ? null : parsed.toISOString().slice(0, 10);
    }
    return Number.isNaN(d.getTime()) ? null : d.toISOString().slice(0, 10);
}

/**
 * Validate that a line's override dates narrow (never widen) the header's date window (v2 §5 rule 3).
 */
export function ValidateLineDateNarrowing(
    header: Pick<StandingOrderHeaderWindowFacts, 'StartDate' | 'EndDate'>,
    line: Pick<StandingOrderLineOverrideFacts, 'StartDate' | 'EndDate'>,
): string | null {
    const hStart = toIsoDay(header.StartDate);
    const hEnd = toIsoDay(header.EndDate);
    const lStart = toIsoDay(line.StartDate);
    const lEnd = toIsoDay(line.EndDate);

    if (lStart && hStart && lStart < hStart) {
        return `StandingOrderLine.StartDate (${lStart}) cannot be earlier than StandingOrder.StartDate (${hStart}).`;
    }
    if (lEnd && hEnd && lEnd > hEnd) {
        return `StandingOrderLine.EndDate (${lEnd}) cannot be later than StandingOrder.EndDate (${hEnd}).`;
    }
    if (lStart && lEnd && lEnd < lStart) {
        return `StandingOrderLine.EndDate (${lEnd}) cannot be earlier than StandingOrderLine.StartDate (${lStart}).`;
    }
    if (lStart && hEnd && lStart > hEnd) {
        return `StandingOrderLine.StartDate (${lStart}) cannot be later than StandingOrder.EndDate (${hEnd}).`;
    }
    if (lEnd && hStart && lEnd < hStart) {
        return `StandingOrderLine.EndDate (${lEnd}) cannot be earlier than StandingOrder.StartDate (${hStart}).`;
    }
    return null;
}

export interface EditionProductFacts {
    ID: string;
    Name: string;
    Status: string;
    EditionNumber: number | null;
    SuccessorProductID: string | null;
    AvailableFrom: Date | string | null;
    AvailableTo: Date | string | null;
    IsSellableNew?: boolean;
}

export interface ExistingFulfillmentFacts {
    FulfilledProductID: string;
    Status: 'Ordered' | 'Held' | 'Skipped' | 'Cancelled' | string;
}

export interface QualifyingEditionsOutcome {
    /** The single newest qualifying edition to order on this pass, or null if none. */
    Chosen: EditionProductFacts | null;
    /** Older qualifying editions that must be permanently recorded as Skipped / SupersededByNewerEdition. */
    Superseded: EditionProductFacts[];
    /** Editions skipped because EffectiveMaxEditions was already reached. */
    MaxEditionsSkipped: EditionProductFacts[];
    /** True when EffectiveMaxEditions is reached and the line has no remaining editions. */
    Exhausted: boolean;
}

export interface StandingOrderGroupKeyFacts {
    CompanyID: string;
    BillToPersonID: string | null;
    BillToOrganizationID: string | null;
    ShipToAddressID: string;
    PaymentMode: StandingOrderPaymentMode;
    CustomerPaymentMethodID: string | null;
    PaymentTermsTypeID: string | null;
}

export class StandingOrderBehavior {
    /**
     * Exact v2 §5 precedence matrix:
     *   1. Header gates everything: if header is Paused or Ended, line cannot run regardless of line.Status.
     *   2. Line's own status: `line.Status ?? 'Active'`.
     *   3. Dates narrow header window: `EffStart = max(header.StartDate, line.StartDate ?? header.StartDate)`,
     *      `EffEnd = min(header.EndDate, line.EndDate)` (null = open). Runs iff `EffStart <= asOf <= EffEnd`.
     *   4. `MaxEditions`: `line.MaxEditions ?? header.MaxEditions` (counted per line as Ordered rows).
     */
    public static EffectiveLine(
        header: StandingOrderHeaderWindowFacts,
        line: StandingOrderLineOverrideFacts,
        asOf: Date | string,
    ): EffectiveStandingOrderLine {
        const asOfDay = toIsoDay(asOf) ?? Today();
        const hStart = toIsoDay(header.StartDate) ?? asOfDay;
        const hEnd = toIsoDay(header.EndDate);
        const lStart = toIsoDay(line.StartDate);
        const lEnd = toIsoDay(line.EndDate);

        const effStart = lStart && lStart > hStart ? lStart : hStart;
        const effEnd =
            hEnd && lEnd ? (lEnd < hEnd ? lEnd : hEnd) : hEnd ?? lEnd ?? null;
        const effMax = line.MaxEditions ?? header.MaxEditions ?? null;

        // Rule 1: Header gates everything
        if (header.Status === 'Ended') {
            return {
                Eligible: false,
                EffectiveStatus: 'Ended',
                EffectiveStartDate: effStart,
                EffectiveEndDate: effEnd,
                EffectiveMaxEditions: effMax,
                IneligibleReason: 'Header is Ended',
            };
        }
        if (header.Status === 'Paused') {
            return {
                Eligible: false,
                EffectiveStatus: 'Paused',
                EffectiveStartDate: effStart,
                EffectiveEndDate: effEnd,
                EffectiveMaxEditions: effMax,
                IneligibleReason: 'Header is Paused',
            };
        }

        // Rule 2: Line's own status
        const lineStatus: StandingOrderStatus = line.Status ?? 'Active';
        if (lineStatus === 'Ended') {
            return {
                Eligible: false,
                EffectiveStatus: 'Ended',
                EffectiveStartDate: effStart,
                EffectiveEndDate: effEnd,
                EffectiveMaxEditions: effMax,
                IneligibleReason: 'Line is Ended',
            };
        }
        if (lineStatus === 'Paused') {
            return {
                Eligible: false,
                EffectiveStatus: 'Paused',
                EffectiveStartDate: effStart,
                EffectiveEndDate: effEnd,
                EffectiveMaxEditions: effMax,
                IneligibleReason: 'Line is Paused',
            };
        }

        // Rule 3: Narrowed date window
        if (effEnd && effEnd < effStart) {
            return {
                Eligible: false,
                EffectiveStatus: 'Ended',
                EffectiveStartDate: effStart,
                EffectiveEndDate: effEnd,
                EffectiveMaxEditions: effMax,
                IneligibleReason: 'Effective date window is empty',
            };
        }
        if (asOfDay < effStart) {
            return {
                Eligible: false,
                EffectiveStatus: 'Active',
                EffectiveStartDate: effStart,
                EffectiveEndDate: effEnd,
                EffectiveMaxEditions: effMax,
                IneligibleReason: `Before effective start date (${effStart})`,
            };
        }
        if (effEnd && asOfDay > effEnd) {
            return {
                Eligible: false,
                EffectiveStatus: 'Ended',
                EffectiveStartDate: effStart,
                EffectiveEndDate: effEnd,
                EffectiveMaxEditions: effMax,
                IneligibleReason: `Past effective end date (${effEnd})`,
            };
        }

        return {
            Eligible: true,
            EffectiveStatus: 'Active',
            EffectiveStartDate: effStart,
            EffectiveEndDate: effEnd,
            EffectiveMaxEditions: effMax,
            IneligibleReason: null,
        };
    }

    /**
     * Walk a product's `SuccessorProductID` chain starting at `trackedProductID` with cycle & hop guard.
     * Returns products in chain order (index 0 = `trackedProductID`).
     */
    public static WalkEditionChain(
        trackedProductID: string,
        productsByID: ReadonlyMap<string, EditionProductFacts>,
        maxHops = MAX_EDITION_CHAIN_HOPS,
    ): { Chain: EditionProductFacts[]; CycleDetected: boolean; HopLimitExceeded: boolean } {
        const chain: EditionProductFacts[] = [];
        const visited = new Set<string>();
        let currentID: string | null | undefined = trackedProductID;
        let hops = 0;

        while (currentID) {
            const key = currentID.toLowerCase();
            if (visited.has(key)) {
                return { Chain: chain, CycleDetected: true, HopLimitExceeded: false };
            }
            if (hops > maxHops) {
                return { Chain: chain, CycleDetected: false, HopLimitExceeded: true };
            }
            const prod = productsByID.get(key);
            if (!prod) break;
            visited.add(key);
            chain.push(prod);
            currentID = prod.SuccessorProductID;
            hops++;
        }

        return { Chain: chain, CycleDetected: false, HopLimitExceeded: false };
    }

    /**
     * Qualify editions for one eligible line (v1 B-1 & B-2):
     *   - Starts at `TrackedProductID` (included iff `IncludeCurrentEdition === true`, else strictly successors).
     *   - Releases qualify when `Status === 'Active'`, `AvailableFrom <= asOf`, `AvailableTo >= asOf`
     *     (null bounds open; `IsSellableNew` ignored).
     *   - Skips `Draft` / `Discontinued` / `EOL` while continuing to walk past them!
     *   - Excludes any edition that already has ANY `StandingOrderFulfillment` row (`Ordered|Held|Skipped|Cancelled`).
     *   - Newest-only: picks the highest `EditionNumber` (or furthest along chain if unnumbered) and returns
     *     all older qualifying editions in `Superseded` so they are permanently skipped.
     *   - Enforces `effectiveMaxEditions` against existing `Status === 'Ordered'` rows.
     */
    public static QualifyingEditions(
        params: {
            TrackedProductID: string;
            IncludeCurrentEdition: boolean;
            EffectiveMaxEditions: number | null;
        },
        productsByID: ReadonlyMap<string, EditionProductFacts>,
        existingFulfillments: readonly ExistingFulfillmentFacts[],
        asOf: Date | string,
    ): QualifyingEditionsOutcome {
        const asOfDay = toIsoDay(asOf) ?? Today();
        const decidedProductIDs = new Set(existingFulfillments.map((f) => f.FulfilledProductID.toLowerCase()));
        const orderedCount = existingFulfillments.filter((f) => f.Status === 'Ordered').length;

        const { Chain } = StandingOrderBehavior.WalkEditionChain(params.TrackedProductID, productsByID);

        // F-11: Newest-only rule — compute the furthest decided chain position (Ordered or Held)
        // so that if a newer edition is Held (e.g. PriceCapExceeded), the next run NEVER falls back
        // to ship an older edition!
        const chainIndexById = new Map(Chain.map((p, idx) => [p.ID.toLowerCase(), idx]));
        let maxDecidedIndex = -1;
        let maxDecidedEdition: number | null = null;
        for (const ef of existingFulfillments) {
            if (ef.Status !== 'Ordered' && ef.Status !== 'Held') continue;
            const key = ef.FulfilledProductID.toLowerCase();
            const idx = chainIndexById.get(key);
            if (idx !== undefined && idx > maxDecidedIndex) maxDecidedIndex = idx;
            const prod = productsByID.get(key);
            if (prod?.EditionNumber != null && (maxDecidedEdition == null || prod.EditionNumber > maxDecidedEdition)) {
                maxDecidedEdition = prod.EditionNumber;
            }
        }

        const candidatesWithIndex = Chain
            .map((product, index) => ({ product, index }))
            .filter(({ product, index }) => {
                if (index === 0 && !params.IncludeCurrentEdition) return false;
                if (decidedProductIDs.has(product.ID.toLowerCase())) return false;
                if (maxDecidedIndex >= 0 && index < maxDecidedIndex) return false;
                if (maxDecidedEdition != null && product.EditionNumber != null && product.EditionNumber < maxDecidedEdition) {
                    return false;
                }
                if (product.Status !== 'Active') return false;
                const availFrom = toIsoDay(product.AvailableFrom);
                const availTo = toIsoDay(product.AvailableTo);
                if (availFrom && availFrom > asOfDay) return false;
                if (availTo && availTo < asOfDay) return false;
                return true;
            });

        if (candidatesWithIndex.length === 0) {
            const exhausted = params.EffectiveMaxEditions != null && orderedCount >= params.EffectiveMaxEditions;
            return { Chosen: null, Superseded: [], MaxEditionsSkipped: [], Exhausted: exhausted };
        }

        // Check MaxEditions cap
        if (params.EffectiveMaxEditions != null && orderedCount >= params.EffectiveMaxEditions) {
            return {
                Chosen: null,
                Superseded: [],
                MaxEditionsSkipped: candidatesWithIndex.map((c) => c.product),
                Exhausted: true,
            };
        }

        // Pick newest: highest EditionNumber if present, else furthest chain index
        const sorted = [...candidatesWithIndex].sort((a, b) => {
            const ea = a.product.EditionNumber;
            const eb = b.product.EditionNumber;
            if (ea != null && eb != null && ea !== eb) return eb - ea;
            return b.index - a.index;
        });

        const chosen = sorted[0].product;
        const superseded = sorted.slice(1).map((s) => s.product);

        return {
            Chosen: chosen,
            Superseded: superseded,
            MaxEditionsSkipped: [],
            Exhausted: false,
        };
    }

    /** True when the header should auto-end (v2 §5 rule 6): header EndDate passed, or every line is effectively Ended / exhausted. */
    public static ShouldAutoEndHeader(
        header: StandingOrderHeaderWindowFacts,
        lines: readonly (StandingOrderLineOverrideFacts & { OrderedCount: number })[],
        asOf: Date | string,
    ): { ShouldEnd: boolean; Reason: string | null } {
        const asOfDay = toIsoDay(asOf) ?? Today();
        const hEnd = toIsoDay(header.EndDate);
        if (hEnd && asOfDay > hEnd) {
            return { ShouldEnd: true, Reason: 'EndDate reached' };
        }
        if (lines.length === 0) return { ShouldEnd: false, Reason: null };

        const allEnded = lines.every((l) => {
            const eff = StandingOrderBehavior.EffectiveLine(header, l, asOfDay);
            if (eff.EffectiveStatus === 'Ended') return true;
            if (eff.EffectiveMaxEditions != null && l.OrderedCount >= eff.EffectiveMaxEditions) return true;
            return false;
        });
        return allEnded
            ? { ShouldEnd: true, Reason: 'All standing order lines ended or reached MaxEditions' }
            : { ShouldEnd: false, Reason: null };
    }

    /** Stable grouping key for combining multiple standing orders/lines into one OrderHeader (v2 §7). */
    public static GroupKey(facts: StandingOrderGroupKeyFacts): string {
        const payer = facts.BillToOrganizationID
            ? `org:${facts.BillToOrganizationID.toLowerCase()}`
            : `person:${(facts.BillToPersonID ?? '').toLowerCase()}`;
        const paymentRef =
            facts.PaymentMode === 'Free'
                ? 'free'
                : facts.PaymentMode === 'SavedCard'
                ? `cpm:${(facts.CustomerPaymentMethodID ?? '').toLowerCase()}`
                : `terms:${(facts.PaymentTermsTypeID ?? '').toLowerCase()}`;
        return [
            facts.CompanyID.toLowerCase(),
            payer,
            facts.ShipToAddressID.toLowerCase(),
            facts.PaymentMode,
            paymentRef,
        ].join('|');
    }

    /** Biweekly/interval gate: returns true if `asOfDate - latestLastRunAt >= intervalDays` (or never run). */
    public static IsIntervalElapsed(
        latestLastRunAt: Date | string | null | undefined,
        asOfDate: Date | string,
        intervalDays: number,
    ): boolean {
        if (!latestLastRunAt || intervalDays <= 1) return true;
        const lastMs = new Date(latestLastRunAt).getTime();
        const asOfDay = toIsoDay(asOfDate);
        const asOfMs = asOfDay ? Date.parse(`${asOfDay}T23:59:59.999Z`) : new Date(asOfDate).getTime();
        if (Number.isNaN(lastMs) || Number.isNaN(asOfMs)) return true;
        const elapsedDays = (asOfMs - lastMs) / (24 * 60 * 60 * 1000);
        return elapsedDays >= intervalDays - 0.05; // small clock tolerance for same-hour weekly cron
    }
}
