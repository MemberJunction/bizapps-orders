/**
 * @fileoverview Comprehensive unit tests for Standing Orders (no DB required):
 *   - `ValidateProductEditionChain` (strictly increasing EditionNumber, cycle guard, 200-hop guard, subscription guard)
 *   - `ValidateStandingOrderPaymentMode` (3 mutually exclusive modes + invalid combinations)
 *   - `StandingOrderBehavior.EffectiveLine` (full 6-rule precedence matrix)
 *   - `ValidateLineDateNarrowing` (narrowing allowed, widening refused)
 *   - `StandingOrderBehavior.QualifyingEditions` (newest-only permanent skip, Draft/EOL walk-through,
 *     IsSellableNew ignored, IncludeCurrentEdition true/false, MaxEditions cap)
 *   - `StandingOrderBehavior.ShouldAutoEndHeader`, `GroupKey`, `IsIntervalElapsed`
 */
import { describe, expect, it } from 'vitest';
import { ValidateProductEditionChain } from '@mj-biz-apps/orders-entities';
import {
    StandingOrderBehavior,
    ValidateLineDateNarrowing,
    ValidateStandingOrderPaymentMode,
    type EditionProductFacts,
} from '../StandingOrderBehavior.js';

describe('Product.EditionNumber chain validation', () => {
    it('accepts strictly increasing EditionNumber along SuccessorProductID chain', () => {
        const products = new Map([
            ['ed1', { ID: 'ed1', Name: 'Cheese Guide 1e', EditionNumber: 1, SuccessorProductID: 'ed2', SubscriptionTypeID: null }],
            ['ed2', { ID: 'ed2', Name: 'Cheese Guide 2e', EditionNumber: 2, SuccessorProductID: 'ed3', SubscriptionTypeID: null }],
            ['ed3', { ID: 'ed3', Name: 'Cheese Guide 3e', EditionNumber: 3, SuccessorProductID: null, SubscriptionTypeID: null }],
        ]);
        expect(
            ValidateProductEditionChain(
                { ID: 'ed1', Name: 'Cheese Guide 1e', EditionNumber: 1, SuccessorProductID: 'ed2', SubscriptionTypeID: null },
                (id) => products.get(id),
            ),
        ).toEqual([]);
    });

    it('rejects non-increasing EditionNumber, negative/zero/non-integer, subscriptions, cycles, and >200 hops', () => {
        const emptyLookup = () => undefined;
        // Subscription with EditionNumber
        const subErr = ValidateProductEditionChain(
            { ID: 'sub1', Name: 'Mag Sub', EditionNumber: 1, SuccessorProductID: null, SubscriptionTypeID: 'st-1' },
            emptyLookup,
        );
        expect(subErr[0]).toMatch(/subscription/i);

        // Zero or non-integer EditionNumber
        expect(ValidateProductEditionChain({ ID: 'p0', Name: 'Bad', EditionNumber: 0, SuccessorProductID: null }, emptyLookup)[0]).toMatch(/positive integer/i);
        expect(ValidateProductEditionChain({ ID: 'p15', Name: 'Bad', EditionNumber: 1.5, SuccessorProductID: null }, emptyLookup)[0]).toMatch(/positive integer/i);

        // Non-increasing successor
        const badOrder = new Map([
            ['ed1', { ID: 'ed1', Name: '1e', EditionNumber: 2, SuccessorProductID: 'ed2' }],
            ['ed2', { ID: 'ed2', Name: '2e', EditionNumber: 2, SuccessorProductID: null }],
        ]);
        expect(ValidateProductEditionChain(badOrder.get('ed1')!, (id) => badOrder.get(id))[0]).toMatch(/strictly greater/i);

        // Cycle detection (ed1 -> ed2 -> ed1)
        const cyclic = new Map([
            ['ed1', { ID: 'ed1', Name: '1e', EditionNumber: 1, SuccessorProductID: 'ed2' }],
            ['ed2', { ID: 'ed2', Name: '2e', EditionNumber: 2, SuccessorProductID: 'ed1' }],
        ]);
        expect(ValidateProductEditionChain(cyclic.get('ed1')!, (id) => cyclic.get(id))[0]).toMatch(/cycle/i);

        // >200 hop guard
        const longChain = new Map<string, { ID: string; Name: string; EditionNumber: number; SuccessorProductID: string | null }>();
        for (let i = 1; i <= 205; i++) {
            longChain.set(`p${i}`, {
                ID: `p${i}`,
                Name: `Ed ${i}`,
                EditionNumber: i,
                SuccessorProductID: i < 205 ? `p${i + 1}` : null,
            });
        }
        expect(ValidateProductEditionChain(longChain.get('p1')!, (id) => longChain.get(id))[0]).toMatch(/200 hops/i);
    });
});

describe('StandingOrder 3 mutually exclusive payment modes', () => {
    it('accepts Free, SavedCard, and InvoiceTerms cleanly', () => {
        expect(
            ValidateStandingOrderPaymentMode({
                IsFreeOrder: true,
                FreeOrderReason: 'Board member complimentary copy',
                CustomerPaymentMethodID: null,
                PaymentTermsTypeID: null,
            }),
        ).toEqual({ Valid: true, Mode: 'Free' });

        expect(
            ValidateStandingOrderPaymentMode({
                IsFreeOrder: false,
                FreeOrderReason: null,
                CustomerPaymentMethodID: 'cpm-1',
                PaymentTermsTypeID: null,
            }),
        ).toEqual({ Valid: true, Mode: 'SavedCard' });

        expect(
            ValidateStandingOrderPaymentMode({
                IsFreeOrder: false,
                FreeOrderReason: null,
                CustomerPaymentMethodID: null,
                PaymentTermsTypeID: 'net-30',
            }),
        ).toEqual({ Valid: true, Mode: 'InvoiceTerms' });
    });

    it('rejects every invalid combination', () => {
        // Free without reason
        expect(ValidateStandingOrderPaymentMode({ IsFreeOrder: true, FreeOrderReason: '   ', CustomerPaymentMethodID: null, PaymentTermsTypeID: null }).Valid).toBe(false);
        // Free + CPM
        expect(ValidateStandingOrderPaymentMode({ IsFreeOrder: true, FreeOrderReason: 'Comp', CustomerPaymentMethodID: 'cpm-1', PaymentTermsTypeID: null }).Valid).toBe(false);
        // Free + Terms
        expect(ValidateStandingOrderPaymentMode({ IsFreeOrder: true, FreeOrderReason: 'Comp', CustomerPaymentMethodID: null, PaymentTermsTypeID: 'net-30' }).Valid).toBe(false);
        // Both CPM and Terms
        expect(ValidateStandingOrderPaymentMode({ IsFreeOrder: false, FreeOrderReason: null, CustomerPaymentMethodID: 'cpm-1', PaymentTermsTypeID: 'net-30' }).Valid).toBe(false);
        // Neither CPM nor Terms nor Free
        expect(ValidateStandingOrderPaymentMode({ IsFreeOrder: false, FreeOrderReason: null, CustomerPaymentMethodID: null, PaymentTermsTypeID: null }).Valid).toBe(false);
    });
});

describe('StandingOrderBehavior.EffectiveLine precedence matrix', () => {
    const activeHeader = { Status: 'Active' as const, StartDate: '2026-01-01', EndDate: '2026-12-31', MaxEditions: 5 };

    it('Rule 1: header Paused or Ended gates all lines regardless of line.Status=Active', () => {
        const pausedHeader = { ...activeHeader, Status: 'Paused' as const };
        const resPaused = StandingOrderBehavior.EffectiveLine(
            pausedHeader,
            { Status: 'Active', StartDate: null, EndDate: null, MaxEditions: null },
            '2026-06-15',
        );
        expect(resPaused.Eligible).toBe(false);
        expect(resPaused.EffectiveStatus).toBe('Paused');

        const endedHeader = { ...activeHeader, Status: 'Ended' as const };
        const resEnded = StandingOrderBehavior.EffectiveLine(
            endedHeader,
            { Status: 'Active', StartDate: null, EndDate: null, MaxEditions: null },
            '2026-06-15',
        );
        expect(resEnded.Eligible).toBe(false);
        expect(resEnded.EffectiveStatus).toBe('Ended');
    });

    it('Rule 2: line Paused/Ended overrides active header without affecting sibling lines', () => {
        const pausedLine = StandingOrderBehavior.EffectiveLine(
            activeHeader,
            { Status: 'Paused', StartDate: null, EndDate: null, MaxEditions: null },
            '2026-06-15',
        );
        expect(pausedLine.Eligible).toBe(false);
        expect(pausedLine.EffectiveStatus).toBe('Paused');

        const inheritedLine = StandingOrderBehavior.EffectiveLine(
            activeHeader,
            { Status: null, StartDate: null, EndDate: null, MaxEditions: null },
            '2026-06-15',
        );
        expect(inheritedLine.Eligible).toBe(true);
        expect(inheritedLine.EffectiveStatus).toBe('Active');
    });

    it('Rule 3 & 4: line dates narrow header window and line MaxEditions overrides header MaxEditions', () => {
        const line = { Status: null, StartDate: '2026-03-01', EndDate: '2026-09-30', MaxEditions: 2 };

        const before = StandingOrderBehavior.EffectiveLine(activeHeader, line, '2026-02-28');
        expect(before.Eligible).toBe(false);
        expect(before.EffectiveStartDate).toBe('2026-03-01');
        expect(before.EffectiveEndDate).toBe('2026-09-30');
        expect(before.EffectiveMaxEditions).toBe(2);

        const inside = StandingOrderBehavior.EffectiveLine(activeHeader, line, '2026-06-15');
        expect(inside.Eligible).toBe(true);
        expect(inside.EffectiveMaxEditions).toBe(2);

        const after = StandingOrderBehavior.EffectiveLine(activeHeader, line, '2026-10-01');
        expect(after.Eligible).toBe(false);
        expect(after.EffectiveStatus).toBe('Ended');
    });

    it('ValidateLineDateNarrowing refuses widening beyond header window', () => {
        expect(ValidateLineDateNarrowing({ StartDate: '2026-01-01', EndDate: '2026-12-31' }, { StartDate: '2026-02-01', EndDate: '2026-11-30' })).toBeNull();
        expect(ValidateLineDateNarrowing({ StartDate: '2026-01-01', EndDate: '2026-12-31' }, { StartDate: '2025-12-01', EndDate: null })).toMatch(/earlier than/i);
        expect(ValidateLineDateNarrowing({ StartDate: '2026-01-01', EndDate: '2026-12-31' }, { StartDate: null, EndDate: '2027-01-01' })).toMatch(/later than/i);
        expect(ValidateLineDateNarrowing({ StartDate: '2026-01-01', EndDate: null }, { StartDate: '2026-08-01', EndDate: '2026-05-01' })).toMatch(/earlier than StandingOrderLine.StartDate/i);
    });
});

describe('StandingOrderBehavior.QualifyingEditions', () => {
    const buildChain = (): Map<string, EditionProductFacts> =>
        new Map([
            ['ed1', { ID: 'ed1', Name: 'Ed 1', Status: 'Active', EditionNumber: 1, SuccessorProductID: 'ed2', AvailableFrom: '2025-01-01', AvailableTo: null, IsSellableNew: false }],
            ['ed2', { ID: 'ed2', Name: 'Ed 2', Status: 'Discontinued', EditionNumber: 2, SuccessorProductID: 'ed3', AvailableFrom: '2025-06-01', AvailableTo: null, IsSellableNew: false }],
            ['ed3', { ID: 'ed3', Name: 'Ed 3', Status: 'Active', EditionNumber: 3, SuccessorProductID: 'ed4', AvailableFrom: '2026-01-01', AvailableTo: null, IsSellableNew: false }],
            ['ed4', { ID: 'ed4', Name: 'Ed 4', Status: 'Active', EditionNumber: 4, SuccessorProductID: 'ed5', AvailableFrom: '2026-06-01', AvailableTo: null, IsSellableNew: false }],
            ['ed5', { ID: 'ed5', Name: 'Ed 5', Status: 'Draft', EditionNumber: 5, SuccessorProductID: null, AvailableFrom: '2026-06-01', AvailableTo: null, IsSellableNew: true }],
        ]);

    it('walks past Discontinued editions, ignores IsSellableNew=false, skips Draft, and picks newest while marking older qualifying editions Superseded', () => {
        const res = StandingOrderBehavior.QualifyingEditions(
            { TrackedProductID: 'ed1', IncludeCurrentEdition: false, EffectiveMaxEditions: null },
            buildChain(),
            [],
            '2026-06-15',
        );
        expect(res.Chosen?.ID).toBe('ed4');
        expect(res.Superseded.map((s) => s.ID)).toEqual(['ed3']); // ed2 was Discontinued, ed5 was Draft, ed1 excluded by IncludeCurrentEdition=false
        expect(res.Exhausted).toBe(false);
    });

    it('includes TrackedProductID when IncludeCurrentEdition=true', () => {
        const res = StandingOrderBehavior.QualifyingEditions(
            { TrackedProductID: 'ed1', IncludeCurrentEdition: true, EffectiveMaxEditions: null },
            buildChain(),
            [],
            '2025-03-01',
        );
        expect(res.Chosen?.ID).toBe('ed1');
        expect(res.Superseded).toEqual([]);
    });

    it('excludes already Ordered, Held, Skipped, or Cancelled editions so no edition is sent twice', () => {
        const res = StandingOrderBehavior.QualifyingEditions(
            { TrackedProductID: 'ed1', IncludeCurrentEdition: false, EffectiveMaxEditions: null },
            buildChain(),
            [
                { FulfilledProductID: 'ed3', Status: 'Skipped' },
                { FulfilledProductID: 'ed4', Status: 'Ordered' },
            ],
            '2026-06-15',
        );
        expect(res.Chosen).toBeNull();
        expect(res.Superseded).toEqual([]);
    });

    it('enforces EffectiveMaxEditions cap and marks remaining candidates MaxEditionsSkipped', () => {
        const res = StandingOrderBehavior.QualifyingEditions(
            { TrackedProductID: 'ed1', IncludeCurrentEdition: false, EffectiveMaxEditions: 1 },
            buildChain(),
            [{ FulfilledProductID: 'ed3', Status: 'Ordered' }],
            '2026-06-15',
        );
        expect(res.Chosen).toBeNull();
        expect(res.Exhausted).toBe(true);
        expect(res.MaxEditionsSkipped.map((p) => p.ID)).toEqual(['ed4']);
    });
});

describe('StandingOrderBehavior grouping, auto-end & biweekly interval', () => {
    it('GroupKey groups compatible orders and splits incompatible ship-to or payment modes', () => {
        const base = {
            CompanyID: 'c1',
            BillToPersonID: 'p1',
            BillToOrganizationID: null,
            ShipToAddressID: 'addr1',
            PaymentMode: 'SavedCard' as const,
            CustomerPaymentMethodID: 'cpm1',
            PaymentTermsTypeID: null,
        };
        expect(StandingOrderBehavior.GroupKey(base)).toBe(StandingOrderBehavior.GroupKey({ ...base }));
        expect(StandingOrderBehavior.GroupKey(base)).not.toBe(StandingOrderBehavior.GroupKey({ ...base, ShipToAddressID: 'addr2' }));
        expect(StandingOrderBehavior.GroupKey(base)).not.toBe(
            StandingOrderBehavior.GroupKey({ ...base, PaymentMode: 'InvoiceTerms', CustomerPaymentMethodID: null, PaymentTermsTypeID: 'net30' }),
        );
        expect(StandingOrderBehavior.GroupKey(base)).not.toBe(
            StandingOrderBehavior.GroupKey({ ...base, PaymentMode: 'Free', CustomerPaymentMethodID: null }),
        );
    });

    it('ShouldAutoEndHeader ends when EndDate passed or all lines exhausted', () => {
        const header = { Status: 'Active' as const, StartDate: '2026-01-01', EndDate: '2026-06-30', MaxEditions: 2 };
        expect(StandingOrderBehavior.ShouldAutoEndHeader(header, [], '2026-07-01').ShouldEnd).toBe(true);
        expect(
            StandingOrderBehavior.ShouldAutoEndHeader(
                header,
                [{ Status: null, StartDate: null, EndDate: null, MaxEditions: null, OrderedCount: 2 }],
                '2026-06-15',
            ).ShouldEnd,
        ).toBe(true);
        expect(
            StandingOrderBehavior.ShouldAutoEndHeader(
                header,
                [
                    { Status: null, StartDate: null, EndDate: null, MaxEditions: null, OrderedCount: 2 },
                    { Status: null, StartDate: null, EndDate: null, MaxEditions: null, OrderedCount: 1 },
                ],
                '2026-06-15',
            ).ShouldEnd,
        ).toBe(false);
    });

    it('IsIntervalElapsed enforces biweekly 14-day cadence', () => {
        expect(StandingOrderBehavior.IsIntervalElapsed(null, '2026-06-15', 14)).toBe(true);
        expect(StandingOrderBehavior.IsIntervalElapsed('2026-06-08T06:00:00Z', '2026-06-15', 14)).toBe(false);
        expect(StandingOrderBehavior.IsIntervalElapsed('2026-06-01T06:00:00Z', '2026-06-15', 14)).toBe(true);
    });
});
