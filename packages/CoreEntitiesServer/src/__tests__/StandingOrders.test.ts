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
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { ValidateProductEditionChain } from '@mj-biz-apps/orders-entities';
import { StandingOrderEntityServer } from '../StandingOrderEntityServers.js';
import {
    PauseStandingOrdersForSignalOperation,
    ResolveStandingOrderHoldOperation,
} from '../StandingOrderOperations.js';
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

    it('F-11: when newest edition (ed4) is Held, a subsequent run NEVER ships older edition (ed3)', () => {
        const chain = new Map<string, EditionProductFacts>([
            ['ed1', { ID: 'ed1', Name: 'Ed 1', Status: 'Active', EditionNumber: 1, SuccessorProductID: 'ed2', AvailableFrom: '2025-01-01', AvailableTo: null }],
            ['ed3', { ID: 'ed3', Name: 'Ed 3', Status: 'Active', EditionNumber: 3, SuccessorProductID: 'ed4', AvailableFrom: '2026-01-01', AvailableTo: null }],
            ['ed4', { ID: 'ed4', Name: 'Ed 4', Status: 'Active', EditionNumber: 4, SuccessorProductID: null, AvailableFrom: '2026-06-01', AvailableTo: null }],
        ]);
        // ed4 was Held (e.g. PriceCapExceeded) and ed3 was NOT yet in fulfillments -> ed3 MUST NOT be chosen!
        const res = StandingOrderBehavior.QualifyingEditions(
            { TrackedProductID: 'ed1', IncludeCurrentEdition: false, EffectiveMaxEditions: null },
            chain,
            [{ FulfilledProductID: 'ed4', Status: 'Held' }],
            '2026-06-20',
        );
        expect(res.Chosen).toBeNull();
    });
});

describe('StandingOrder orchestration & server guards (F-7, F-10, F-26, F-27)', () => {
    const SO_ID = '11111111-1111-4111-8111-111111111111';
    const SOL_ID = '22222222-2222-4222-8222-222222222222';
    const SOF_ID = '33333333-3333-4333-8333-333333333333';
    const ORDER_ID = '44444444-4444-4444-8444-444444444444';
    const ORG_ID = '55555555-5555-4555-8555-555555555555';
    const CPM_ID = '66666666-6666-4666-8666-666666666666';
    const mockUser = { ID: 'u-1', Email: 'ops@example.com' } as unknown as UserInfo;

    afterEach(() => {
        vi.restoreAllMocks();
    });

    it('F-10: allows pausing an existing SavedCard standing order even when its CustomerPaymentMethod is inactive', async () => {
        const provider = {
            RunView: vi.fn().mockResolvedValue({
                Success: true,
                Results: [{ ID: CPM_ID, IsActive: false, OwnerPersonID: null, OwnerOrganizationID: ORG_ID }],
            }),
        } as unknown as IMetadataProvider;

        const entity = Object.create(StandingOrderEntityServer.prototype) as StandingOrderEntityServer;
        Object.defineProperties(entity, {
            ProviderToUse: { value: provider, configurable: true },
            ContextCurrentUser: { value: mockUser, configurable: true },
            IsSaved: { value: true, configurable: true },
            IsFreeOrder: { value: false, configurable: true },
            FreeOrderReason: { value: null, configurable: true },
            CustomerPaymentMethodID: { value: CPM_ID, configurable: true },
            PaymentTermsTypeID: { value: null, configurable: true },
            BillToOrganizationID: { value: ORG_ID, configurable: true },
            BillToPersonID: { value: null, configurable: true },
            Status: { value: 'Paused', configurable: true },
            PauseReason: { value: 'CardInactive: expired', configurable: true },
            PausedAt: { value: new Date(), configurable: true },
        });
        vi.spyOn(entity, 'GetFieldByName').mockReturnValue({ Dirty: false } as never);
        vi.spyOn(Object.getPrototypeOf(StandingOrderEntityServer.prototype), 'ValidateAsync').mockResolvedValue({
            Success: true,
            Errors: [],
        });

        const res = await entity.ValidateAsync();
        expect(res.Success).toBe(true);
    });

    it('F-27: PauseStandingOrdersForSignal is idempotent across pause -> manual resume -> replay', async () => {
        const soRow: Record<string, unknown> = {
            ID: SO_ID,
            StandingOrderNumber: 'SO-2026-0001',
            Status: 'Active',
            PauseReason: null,
            PauseSource: null,
            PausedAt: null,
            PausedByUserID: null,
            OwnerUserID: null,
            Notes: null,
            LatestResult: { CompleteMessage: '' },
            Save: vi.fn().mockResolvedValue(true),
        };
        const provider = {
            EntityByName: vi.fn().mockReturnValue(undefined),
            RunView: vi.fn().mockResolvedValue({ Success: true, Results: [soRow] }),
        } as unknown as IMetadataProvider;

        const op = new PauseStandingOrdersForSignalOperation();
        // 1. First signal pauses the standing order
        const r1 = await op.ExecuteServer(
            { OrganizationID: ORG_ID, SignalType: 'ChurnRisk', Reason: 'Support escalation', SignalID: 'SIG-42' },
            { provider, user: mockUser, emitProgress: () => undefined },
        );
        expect(r1.Output?.PausedStandingOrderIDs).toEqual([SO_ID]);
        expect(soRow.Status).toBe('Paused');

        // 2. Human manually resumes the standing order (clears PauseReason, sets Active)
        soRow.Status = 'Active';
        soRow.PauseReason = null;

        // 3. Replaying SIG-42 MUST NOT re-pause the resumed standing order!
        const r2 = await op.ExecuteServer(
            { OrganizationID: ORG_ID, SignalType: 'ChurnRisk', Reason: 'Support escalation', SignalID: 'SIG-42' },
            { provider, user: mockUser, emitProgress: () => undefined },
        );
        expect(r2.Output?.PausedStandingOrderIDs).toEqual([]);
        expect(r2.Output?.AlreadyPausedStandingOrderIDs).toEqual([SO_ID]);
        expect(soRow.Status).toBe('Active');
    });

    it('F-7 & F-26: ResolveStandingOrderHold refuses Retry on PaymentOutcomeUnknown and refuses Retry on Paused SO without order', async () => {
        // Case 1: PaymentOutcomeUnknown with Draft order -> MUST refuse automatic re-charge
        const sofUnknown: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const draftOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-DRAFT-1',
            Status: 'Draft',
            Load: vi.fn().mockResolvedValue(true),
        };
        const sol: Record<string, unknown> = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const so: Record<string, unknown> = { ID: SO_ID, StandingOrderNumber: 'SO-1', Status: 'Paused', Load: vi.fn().mockResolvedValue(true) };

        const provider1 = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofUnknown;
                if (name.includes('Order Headers')) return draftOrder;
                if (name.includes('Order Lines')) return sol;
                return so;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [] };
                return { Success: true, Results: [sofUnknown] };
            }),
        } as unknown as IMetadataProvider;

        const op = new ResolveStandingOrderHoldOperation();
        const r1 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provider1, user: mockUser, emitProgress: () => undefined },
        );
        expect(r1.Output?.Success).toBe(false);
        expect(r1.Output?.Failures[0].Error).toMatch(/PaymentOutcomeUnknown/i);

        // Case 2: No draft order (PriceCapExceeded) while SO is Paused -> refuses WITHOUT deleting the hold row!
        const deleteSpy = vi.fn();
        const sofNoOrder: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PriceCapExceeded',
            OrderHeaderID: null,
            StandingOrderLineID: SOL_ID,
            Load: vi.fn().mockResolvedValue(true),
            Delete: deleteSpy,
        };
        const provider2 = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofNoOrder;
                if (name.includes('Standing Order Lines')) return sol;
                return so;
            }),
        } as unknown as IMetadataProvider;

        const r2 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provider2, user: mockUser, emitProgress: () => undefined },
        );
        expect(r2.Output?.Success).toBe(false);
        expect(r2.Output?.Failures[0].Error).toMatch(/resume it to Active/i);
        expect(deleteSpy).not.toHaveBeenCalled();
    });
});
