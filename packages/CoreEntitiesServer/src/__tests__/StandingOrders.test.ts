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
import { CapturePaymentOperation } from '../CapturePaymentOperation.js';
import { IsSystemFreeOrderWrite } from '../FreeOrderAuthority.js';
import * as PaymentService from '../PaymentIntentService.js';
import {
    PauseStandingOrdersForSignalOperation,
    ResolveStandingOrderHoldOperation,
    RunStandingOrdersOperation,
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

    it('F-5: Skip/Cancel clears OrderLineID BEFORE removing Draft line, deletes empty Draft order, and refuses on Succeeded/Processing intent', async () => {
        const LINE1_ID = '77777777-7777-4777-8777-777777777771';
        const LINE2_ID = '77777777-7777-4777-8777-777777777772';
        const events: string[] = [];

        // 1. Combined 2-line Draft order: Skip clears OrderLineID and saves SOF BEFORE removing line from Draft order!
        const sofCombined: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentDeclined',
            OrderHeaderID: ORDER_ID,
            OrderLineID: LINE1_ID,
            StandingOrderLineID: SOL_ID,
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockImplementation(async () => {
                events.push(`sof.Save:OrderLineID=${String(sofCombined.OrderLineID)}`);
                return true;
            }),
        };
        const line1 = { ID: LINE1_ID };
        const line2 = { ID: LINE2_ID };
        const draftOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-COMB-1',
            Status: 'Draft',
            Lines: {
                IsLoaded: true,
                Items: [line1, line2],
                Remove: vi.fn().mockImplementation((l: { ID: string }) => {
                    events.push(`order.Lines.Remove:${l.ID}`);
                    draftOrder.Lines = { ...(draftOrder.Lines as object), Items: [line2] };
                }),
            },
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockImplementation(async () => {
                events.push('order.Save');
                return true;
            }),
            Delete: vi.fn().mockResolvedValue(true),
        };
        const provCombined = {
            BeginTransaction: vi.fn().mockResolvedValue(undefined),
            CommitTransaction: vi.fn().mockResolvedValue(undefined),
            RollbackTransaction: vi.fn().mockResolvedValue(undefined),
            GetEntityObject: vi.fn().mockImplementation(async (name: string) =>
                name.includes('Fulfillments') ? sofCombined : draftOrder,
            ),
            RunView: vi.fn().mockResolvedValue({ Success: true, Results: [] }),
        } as unknown as IMetadataProvider;

        const op = new ResolveStandingOrderHoldOperation();
        const rComb = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Skip' },
            { provider: provCombined, user: mockUser, emitProgress: () => undefined },
        );
        expect(rComb.Output?.Success).toBe(true);
        expect(events).toEqual([
            'sof.Save:OrderLineID=null',
            `order.Lines.Remove:${LINE1_ID}`,
            'order.Save',
        ]);

        // 2. Single-line Draft order: Cancel clears BOTH OrderLineID & OrderHeaderID and deletes the empty Draft order!
        const sofSingle: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentDeclined',
            OrderHeaderID: ORDER_ID,
            OrderLineID: LINE1_ID,
            StandingOrderLineID: SOL_ID,
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const singleOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-SINGLE-1',
            Status: 'Draft',
            Lines: { IsLoaded: true, Items: [line1], Remove: vi.fn() },
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Delete: vi.fn().mockResolvedValue(true),
        };
        const provSingle = {
            BeginTransaction: vi.fn().mockResolvedValue(undefined),
            CommitTransaction: vi.fn().mockResolvedValue(undefined),
            RollbackTransaction: vi.fn().mockResolvedValue(undefined),
            GetEntityObject: vi.fn().mockImplementation(async (name: string) =>
                name.includes('Fulfillments') ? sofSingle : singleOrder,
            ),
            RunView: vi.fn().mockResolvedValue({ Success: true, Results: [] }),
        } as unknown as IMetadataProvider;
        const rSingle = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Cancel' },
            { provider: provSingle, user: mockUser, emitProgress: () => undefined },
        );
        expect(rSingle.Output?.Success).toBe(true);
        expect(sofSingle.OrderHeaderID).toBeNull();
        expect(sofSingle.OrderLineID).toBeNull();
        expect(singleOrder.Delete).toHaveBeenCalledTimes(1);

        // 3. Refuse Skip when a Succeeded PaymentIntent exists!
        const sofPaid: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            OrderLineID: LINE1_ID,
            Load: vi.fn().mockResolvedValue(true),
        };
        const provPaid = {
            GetEntityObject: vi.fn().mockResolvedValue(sofPaid),
            RunView: vi.fn().mockResolvedValue({ Success: true, Results: [{ ID: 'pi-1', Status: 'Succeeded' }] }),
        } as unknown as IMetadataProvider;
        const rPaid = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Skip' },
            { provider: provPaid, user: mockUser, emitProgress: () => undefined },
        );
        expect(rPaid.Output?.Success).toBe(false);
        expect(rPaid.Output?.Failures[0].Error).toMatch(/Succeeded/);
    });

    it('F-6 & F-8: Retry resolves OrderConfirmFailed (confirm-only), Confirmed+Succeeded intent (capture-only), and Processing->Failed intent (re-charge)', async () => {
        const op = new ResolveStandingOrderHoldOperation();

        // 1. OrderConfirmFailed on Free order -> re-confirms without charging!
        const sofConfirm: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'OrderConfirmFailed',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const freeOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-FREE-RETRY',
            Status: 'Draft',
            TotalGross: 0,
            CompanyID: 'c-1',
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const sol = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const freeSo = { ID: SO_ID, IsFreeOrder: true, CustomerPaymentMethodID: null, Load: vi.fn().mockResolvedValue(true) };
        const provConfirm = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofConfirm;
                if (name.includes('Order Headers')) return freeOrder;
                if (name.includes('Standing Order Lines')) return sol;
                return freeSo;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [] };
                return { Success: true, Results: [sofConfirm] };
            }),
        } as unknown as IMetadataProvider;

        const r1 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provConfirm, user: mockUser, emitProgress: () => undefined },
        );
        expect(r1.Output?.Success).toBe(true);
        expect(freeOrder.Status).toBe('Confirmed');
        expect(sofConfirm.Status).toBe('Ordered');

        // 2. Confirmed order with Succeeded intent (capture failed earlier) -> runs ONLY capture, marks Ordered!
        const sofCap: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const confirmedOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-CAP-ONLY',
            Status: 'Confirmed',
            TotalGross: 75,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const paidSo = { ID: SO_ID, IsFreeOrder: false, CustomerPaymentMethodID: CPM_ID, Load: vi.fn().mockResolvedValue(true) };
        const capSpy = vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValue({
            Success: true,
            Output: { Success: true },
        } as never);
        const intentSpy = vi.spyOn(PaymentService, 'OpenPaymentIntent');

        const provCap = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofCap;
                if (name.includes('Order Headers')) return confirmedOrder;
                if (name.includes('Standing Order Lines')) return sol;
                return paidSo;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [{ ID: 'pi-ok', Status: 'Succeeded', PaymentProviderID: 'pp-1' }] };
                if (p.EntityName.includes('Customer Payment Methods')) return { Success: true, Results: [{ ID: CPM_ID, IsActive: true, PaymentDetailID: '88888888-8888-4888-8888-888888888888' }] };
                if (p.EntityName.includes('Payment Details')) return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_1' }] };
                return { Success: true, Results: [sofCap] };
            }),
        } as unknown as IMetadataProvider;

        const r2 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provCap, user: mockUser, emitProgress: () => undefined },
        );
        expect(r2.Output?.Success).toBe(true);
        expect(intentSpy).not.toHaveBeenCalled();
        expect(capSpy).toHaveBeenCalledTimes(1);
        expect(confirmedOrder.Save).not.toHaveBeenCalled();
        expect(sofCap.Status).toBe('Ordered');

        // 3. F-3 (Cycle 5): PaymentOutcomeUnknown waiting on a known `[PendingPaymentIntent:<id>]` (e.g., ACH Processing)
        // whose intent has now settled `Failed` IS a known decline -> allowed to retry with a new charge!
        const sofFailedAch: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Notes: 'PaymentIntent pi-old-ach is Processing at gateway [PendingPaymentIntent:pi-old-ach]',
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const draftAchOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-ACH-FAILED',
            Status: 'Draft',
            TotalGross: 50,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        intentSpy.mockClear();
        intentSpy.mockResolvedValue({ Success: true, Status: 'Succeeded', PaymentIntentID: 'pi-retry-2' } as never);
        const provAch = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofFailedAch;
                if (name.includes('Order Headers')) return draftAchOrder;
                if (name.includes('Standing Order Lines')) return sol;
                return paidSo;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [{ ID: 'pi-old-ach', Status: 'Failed' }] };
                if (p.EntityName.includes('Customer Payment Methods')) return { Success: true, Results: [{ ID: CPM_ID, IsActive: true, PaymentDetailID: '88888888-8888-4888-8888-888888888888' }] };
                if (p.EntityName.includes('Payment Details')) return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_1' }] };
                return { Success: true, Results: [sofFailedAch] };
            }),
        } as unknown as IMetadataProvider;

        const r3 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provAch, user: mockUser, emitProgress: () => undefined },
        );
        expect(r3.Output?.Success).toBe(true);
        expect(intentSpy).toHaveBeenCalledTimes(1);
        expect(draftAchOrder.Status).toBe('Confirmed');
        expect(sofFailedAch.Status).toBe('Ordered');
    });

    it('F-8: RunStandingOrdersOperation handles ACH Processing (keeps SO Active) and CapturePayment failure (never reports Charged=true)', async () => {
        const op = new RunStandingOrdersOperation();
        const placeGroupOrder = (op as unknown as {
            placeGroupOrder: (
                g: Record<string, unknown>,
                items: Array<Record<string, unknown>>,
                asOfDay: string,
                provider: IMetadataProvider,
                user: UserInfo,
            ) => Promise<{ Placed?: unknown; Held?: Array<{ Reason: string }>; Failures?: Array<{ Error: string }> }>;
        }).placeGroupOrder.bind(op);

        const group = {
            CompanyID: 'c-1',
            BillToPersonID: null,
            BillToOrganizationID: ORG_ID,
            ShipToPersonID: null,
            ShipToOrganizationID: ORG_ID,
            ShipToAddressID: '99999999-9999-4999-8999-999999999991',
            BillToAddressID: null,
            PaymentMode: 'SavedCard',
            IsFreeOrder: false,
            FreeOrderReason: null,
            CustomerPaymentMethodID: CPM_ID,
            PaymentTermsTypeID: null,
            SalesRepUserID: null,
        };

        const makeEnv = () => {
            const so: Record<string, unknown> = { ID: SO_ID, StandingOrderNumber: 'SO-RUN-1', Status: 'Active', Save: vi.fn().mockResolvedValue(true) };
            const sol: Record<string, unknown> = { ID: SOL_ID, Quantity: 1 };
            const sofObj: Record<string, unknown> = { ID: SOF_ID, NewRecord: vi.fn(), Save: vi.fn().mockResolvedValue(true), LatestResult: { CompleteMessage: '' } };
            const orderObj: Record<string, unknown> = {
                ID: ORDER_ID,
                OrderNumber: 'ORD-RUN-1',
                Status: 'Draft',
                TotalGross: 95,
                NewRecord: vi.fn(),
                Lines: {
                    Items: [{ ID: '77777777-7777-4777-8777-777777777779' }],
                    Create: vi.fn().mockResolvedValue({}),
                },
                Save: vi.fn().mockResolvedValue(true),
                LatestResult: { CompleteMessage: '' },
            };
            const prov = {
                EntityByName: vi.fn().mockReturnValue(undefined),
                GetEntityObject: vi.fn().mockImplementation(async (name: string) =>
                    name.includes('Order Headers') ? orderObj : sofObj,
                ),
                RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                    if (p.EntityName.includes('Customer Payment Methods')) {
                        return { Success: true, Results: [{ ID: CPM_ID, IsActive: true, PaymentDetailID: '88888888-8888-4888-8888-888888888888' }] };
                    }
                    if (p.EntityName.includes('Payment Details')) {
                        return { Success: true, Results: [{ ID: '88888888-8888-4888-8888-888888888888', PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_1' }] };
                    }
                    return { Success: true, Results: [] };
                }),
            } as unknown as IMetadataProvider;
            const items = [{ Item: { StandingOrder: so, Line: sol, Product: { ID: 'p-2', Name: 'Ed 2', EditionNumber: 2 }, Superseded: [] }, UnitPrice: 95 }];
            return { so, sofObj, orderObj, prov, items };
        };

        // 1. ACH Processing -> keeps SO Active, holds Draft order as PaymentOutcomeUnknown
        const env1 = makeEnv();
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockResolvedValueOnce({
            Success: true,
            Status: 'Processing',
            PaymentIntentID: 'pi-ach-1',
        } as never);
        const rAch = await placeGroupOrder(group, env1.items, '2026-06-15', env1.prov, mockUser);
        expect(rAch.Placed).toBeUndefined();
        expect(rAch.Held?.[0]?.Reason).toBe('PaymentOutcomeUnknown');
        expect(env1.so.Status).toBe('Active');

        // 2. Succeeded intent + CapturePayment failure -> NEVER reports Placed/Charged=true, records Failure + Held!
        const env2 = makeEnv();
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockResolvedValueOnce({
            Success: true,
            Status: 'Succeeded',
            PaymentIntentID: 'pi-ok-cap-fail',
        } as never);
        vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValueOnce({
            Success: false,
            ErrorMessage: 'GL account missing',
        } as never);
        const rCapFail = await placeGroupOrder(group, env2.items, '2026-06-15', env2.prov, mockUser);
        expect(rCapFail.Placed).toBeUndefined();
        expect(rCapFail.Failures?.[0]?.Error).toMatch(/GL account missing/);
        expect(rCapFail.Held?.[0]?.Reason).toBe('PaymentOutcomeUnknown');
    });

    it('F-16: StandingOrderEntityServer clears pause metadata on resume and re-stamps fresh values on a second pause', async () => {
        const entity = Object.create(StandingOrderEntityServer.prototype) as StandingOrderEntityServer;
        const dirtyFields = new Set<string>();
        const oldDate = new Date('2025-01-01T00:00:00Z');
        Object.defineProperties(entity, {
            IsSaved: { value: true, configurable: true },
            ContextCurrentUser: { value: mockUser, configurable: true },
            StandingOrderNumber: { value: 'SO-1', writable: true, configurable: true },
            Status: { value: 'Paused', writable: true, configurable: true },
            PausedAt: { value: oldDate, writable: true, configurable: true },
            PauseSource: { value: 'PaymentFailure', writable: true, configurable: true },
            PausedByUserID: { value: 'system-user', writable: true, configurable: true },
            PauseReason: { value: 'Declined', writable: true, configurable: true },
        });
        vi.spyOn(entity, 'GetFieldByName').mockImplementation((name: string) => ({ Dirty: dirtyFields.has(name) }) as never);
        vi.spyOn(Object.getPrototypeOf(StandingOrderEntityServer.prototype), 'Save').mockResolvedValue(true);

        // Resume to Active -> clears stale PaymentFailure pause metadata
        entity.Status = 'Active';
        dirtyFields.add('Status');
        await entity.Save();
        expect(entity.PausedAt).toBeNull();
        expect(entity.PauseSource).toBeNull();
        expect(entity.PausedByUserID).toBeNull();
        expect(entity.PauseReason).toBeNull();

        // Pause again manually -> stamps fresh Manual source + current user + new timestamp!
        entity.Status = 'Paused';
        entity.PauseReason = 'Customer vacation';
        await entity.Save();
        expect(entity.PauseSource).toBe('Manual');
        expect(entity.PausedByUserID).toBe('u-1');
        expect(entity.PausedAt).toBeInstanceOf(Date);
        expect((entity.PausedAt as Date).getTime()).toBeGreaterThan(oldDate.getTime());
    });

    it('F-2: Skip on single-line Draft order with Failed PaymentIntent voids Draft instead of calling Delete()', async () => {
        const LINE1_ID = '77777777-7777-4777-8777-777777777771';
        const sofDeclined: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentDeclined',
            OrderHeaderID: ORDER_ID,
            OrderLineID: LINE1_ID,
            StandingOrderLineID: SOL_ID,
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const draftOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-DECLINED-SINGLE',
            Status: 'Draft',
            Lines: { IsLoaded: true, Items: [{ ID: LINE1_ID }], Remove: vi.fn() },
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
            Delete: vi.fn().mockRejectedValue(new Error('FK_PaymentIntent_OrderHeader violation')),
        };
        const prov = {
            BeginTransaction: vi.fn().mockResolvedValue(undefined),
            CommitTransaction: vi.fn().mockResolvedValue(undefined),
            RollbackTransaction: vi.fn().mockResolvedValue(undefined),
            GetEntityObject: vi.fn().mockImplementation(async (name: string) =>
                name.includes('Fulfillments') ? sofDeclined : draftOrder,
            ),
            RunView: vi.fn().mockResolvedValue({
                Success: true,
                Results: [{ ID: 'pi-failed-1', Status: 'Failed' }],
            }),
        } as unknown as IMetadataProvider;

        const op = new ResolveStandingOrderHoldOperation();
        const res = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Skip' },
            { provider: prov, user: mockUser, emitProgress: () => undefined },
        );
        expect(res.Output?.Success).toBe(true);
        expect(draftOrder.Delete).not.toHaveBeenCalled();
        expect(draftOrder.Status).toBe('Voided');
        expect(draftOrder.Save).toHaveBeenCalledTimes(1);
        expect(sofDeclined.OrderLineID).toBeNull();
        expect(sofDeclined.Status).toBe('Skipped');
    });

    it('F-5 & F-10: Retry STILL captures Succeeded intent even if SO switched to Free, and Free confirm runs inside WithSystemFreeOrder', async () => {
        const op = new ResolveStandingOrderHoldOperation();

        // 1. F-5: Charge succeeded on card, then SO was switched to Free (CustomerPaymentMethodID = null) -> Retry MUST still capture!
        const sofCharged: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const confirmedOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-SWITCHED-FREE',
            Status: 'Confirmed',
            TotalGross: 88,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const sol = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const switchedFreeSo = { ID: SO_ID, IsFreeOrder: true, CustomerPaymentMethodID: null, Load: vi.fn().mockResolvedValue(true) };
        const capSpy = vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValue({
            Success: true,
            Output: { Success: true },
        } as never);
        const provSwitched = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofCharged;
                if (name.includes('Order Headers')) return confirmedOrder;
                if (name.includes('Standing Order Lines')) return sol;
                return switchedFreeSo;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) {
                    return { Success: true, Results: [{ ID: 'pi-already-paid', Status: 'Succeeded', PaymentProviderID: 'pp-orig' }] };
                }
                return { Success: true, Results: [sofCharged] };
            }),
        } as unknown as IMetadataProvider;

        const rSwitched = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provSwitched, user: mockUser, emitProgress: () => undefined },
        );
        expect(rSwitched.Output?.Success).toBe(true);
        expect(capSpy).toHaveBeenCalledTimes(1);
        expect(capSpy.mock.calls[0]?.[0]).toMatchObject({
            PaymentIntentID: 'pi-already-paid',
            PaymentDetail: { PaymentProviderID: 'pp-orig' },
        });

        // 2. F-10: Retrying OrderConfirmFailed on Free SO confirms inside WithSystemFreeOrder!
        let insideSystemFreeScope = false;
        const sofFree: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'OrderConfirmFailed',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const freeOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-FREE-SYS',
            Status: 'Draft',
            IsFreeOrder: true,
            FreeOrderReason: 'Complimentary',
            TotalGross: 0,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockImplementation(async () => {
                insideSystemFreeScope = IsSystemFreeOrderWrite(freeOrder);
                return true;
            }),
        };
        const provFree = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofFree;
                if (name.includes('Order Headers')) return freeOrder;
                if (name.includes('Standing Order Lines')) return sol;
                return switchedFreeSo;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [] };
                return { Success: true, Results: [sofFree] };
            }),
        } as unknown as IMetadataProvider;

        const rFree = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provFree, user: mockUser, emitProgress: () => undefined },
        );
        expect(rFree.Output?.Success).toBe(true);
        expect(insideSystemFreeScope).toBe(true);
    });

    it('F-7: RunStandingOrdersOperation full run-path matrix (Free/Invoice/SavedCard success, Declined, Gateway throw, Confirm fail, Capture fail on Retry)', async () => {
        const op = new RunStandingOrdersOperation();
        const placeGroupOrder = (op as unknown as {
            placeGroupOrder: (
                g: Record<string, unknown>,
                items: Array<Record<string, unknown>>,
                asOfDay: string,
                provider: IMetadataProvider,
                user: UserInfo,
            ) => Promise<{ Placed?: { Status: string; Charged: boolean }; Held?: Array<{ Reason: string }>; Failures?: Array<{ Error: string }> }>;
        }).placeGroupOrder.bind(op);

        const baseGroup = {
            CompanyID: 'c-1',
            BillToPersonID: null,
            BillToOrganizationID: ORG_ID,
            ShipToPersonID: null,
            ShipToOrganizationID: ORG_ID,
            ShipToAddressID: '99999999-9999-4999-8999-999999999991',
            BillToAddressID: null,
            PaymentMode: 'SavedCard',
            IsFreeOrder: false,
            FreeOrderReason: null,
            CustomerPaymentMethodID: CPM_ID,
            PaymentTermsTypeID: null,
            SalesRepUserID: null,
        };

        const makeEnv = (opts: { confirmSucceeds?: boolean } = {}) => {
            const confirmSucceeds = opts.confirmSucceeds !== false;
            const so: Record<string, unknown> = {
                ID: SO_ID,
                StandingOrderNumber: 'SO-MATRIX-1',
                Status: 'Active',
                PauseSource: null,
                PauseReason: null,
                Save: vi.fn().mockResolvedValue(true),
            };
            const sol: Record<string, unknown> = { ID: SOL_ID, Quantity: 1 };
            const sofObj: Record<string, unknown> = { ID: SOF_ID, Status: 'Ordered', NewRecord: vi.fn(), Save: vi.fn().mockResolvedValue(true), LatestResult: { CompleteMessage: '' } };
            let saveCalls = 0;
            const orderObj: Record<string, unknown> = {
                ID: ORDER_ID,
                OrderNumber: 'ORD-MATRIX-1',
                Status: 'Draft',
                TotalGross: 95,
                NewRecord: vi.fn(),
                Lines: { Items: [{ ID: '77777777-7777-4777-8777-777777777779' }], Create: vi.fn().mockResolvedValue({}) },
                Save: vi.fn().mockImplementation(async () => {
                    saveCalls++;
                    return saveCalls === 1 ? true : confirmSucceeds;
                }),
                LatestResult: { CompleteMessage: confirmSucceeds ? '' : 'Confirm refused by policy' },
            };
            const prov = {
                EntityByName: vi.fn().mockReturnValue(undefined),
                GetEntityObject: vi.fn().mockImplementation(async (name: string) =>
                    name.includes('Order Headers') ? orderObj : sofObj,
                ),
                RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                    if (p.EntityName.includes('Customer Payment Methods')) {
                        return { Success: true, Results: [{ ID: CPM_ID, IsActive: true, PaymentDetailID: '88888888-8888-4888-8888-888888888888' }] };
                    }
                    if (p.EntityName.includes('Payment Details')) {
                        return { Success: true, Results: [{ ID: '88888888-8888-4888-8888-888888888888', PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_1' }] };
                    }
                    return { Success: true, Results: [] };
                }),
            } as unknown as IMetadataProvider;
            const items = [{ Item: { StandingOrder: so, Line: sol, Product: { ID: 'p-2', Name: 'Ed 2', EditionNumber: 2 }, Superseded: [] }, UnitPrice: 95 }];
            return { so, sofObj, orderObj, prov, items };
        };

        // 1. Successful SavedCard placement (charge + confirm + capture -> Charged: true)
        const eOk = makeEnv();
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockResolvedValueOnce({
            Success: true,
            Status: 'Succeeded',
            PaymentIntentID: 'pi-ok-1',
        } as never);
        vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValueOnce({
            Success: true,
            Output: { Success: true },
        } as never);
        const rOk = await placeGroupOrder(baseGroup, eOk.items, '2026-06-15', eOk.prov, mockUser);
        expect(rOk.Placed?.Status).toBe('Confirmed');
        expect(rOk.Placed?.Charged).toBe(true);

        // 2. Declined card -> Draft kept, SO paused (PaymentFailure), Held=PaymentDeclined
        const eDec = makeEnv();
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockResolvedValueOnce({
            Success: false,
            Status: 'Failed',
            Reason: 'Insufficient funds',
        } as never);
        const rDec = await placeGroupOrder(baseGroup, eDec.items, '2026-06-15', eDec.prov, mockUser);
        expect(rDec.Placed).toBeUndefined();
        expect(rDec.Held?.[0]?.Reason).toBe('PaymentDeclined');
        expect(eDec.orderObj.Status).toBe('Draft');
        expect(eDec.so.Status).toBe('Paused');
        expect(eDec.so.PauseSource).toBe('PaymentFailure');

        // 3. Gateway exception -> Held=PaymentOutcomeUnknown, SO paused until reconciled
        const eThrow = makeEnv();
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockRejectedValueOnce(new Error('Stripe ETIMEDOUT'));
        const rThrow = await placeGroupOrder(baseGroup, eThrow.items, '2026-06-15', eThrow.prov, mockUser);
        expect(rThrow.Held?.[0]?.Reason).toBe('PaymentOutcomeUnknown');
        expect(eThrow.so.Status).toBe('Paused');
        expect(eThrow.so.PauseSource).toBe('PaymentFailure');

        // 4. Confirm failure on Free & InvoiceTerms -> Held=OrderConfirmFailed
        const eFreeFail = makeEnv({ confirmSucceeds: false });
        const rFreeFail = await placeGroupOrder(
            { ...baseGroup, PaymentMode: 'Free', IsFreeOrder: true, FreeOrderReason: 'Comp', CustomerPaymentMethodID: null },
            eFreeFail.items,
            '2026-06-15',
            eFreeFail.prov,
            mockUser,
        );
        expect(rFreeFail.Held?.[0]?.Reason).toBe('OrderConfirmFailed');

        const eInvFail = makeEnv({ confirmSucceeds: false });
        const rInvFail = await placeGroupOrder(
            { ...baseGroup, PaymentMode: 'InvoiceTerms', PaymentTermsTypeID: 'net30', CustomerPaymentMethodID: null },
            eInvFail.items,
            '2026-06-15',
            eInvFail.prov,
            mockUser,
        );
        expect(rInvFail.Held?.[0]?.Reason).toBe('OrderConfirmFailed');

        // 5. Confirm failure AFTER successful charge -> Held=PaymentOutcomeUnknown + Failures reported
        const eConfirmAfterCharge = makeEnv({ confirmSucceeds: false });
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockResolvedValueOnce({
            Success: true,
            Status: 'Succeeded',
            PaymentIntentID: 'pi-charged-confirm-fail',
        } as never);
        const rConfirmAfterCharge = await placeGroupOrder(baseGroup, eConfirmAfterCharge.items, '2026-06-15', eConfirmAfterCharge.prov, mockUser);
        expect(rConfirmAfterCharge.Placed).toBeUndefined();
        expect(rConfirmAfterCharge.Held?.[0]?.Reason).toBe('PaymentOutcomeUnknown');
        expect(rConfirmAfterCharge.Failures?.[0]?.Error).toMatch(/Confirm refused/);

        // 6. Capture failure during Retry -> returns Failure and does NOT mark fulfillment Ordered!
        const sofRetry = { ID: SOF_ID, Status: 'Held', HoldReason: 'PaymentDeclined', OrderHeaderID: ORDER_ID, StandingOrderLineID: SOL_ID, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        const ordRetry = { ID: ORDER_ID, OrderNumber: 'ORD-CAP-FAIL-RETRY', Status: 'Draft', TotalGross: 50, CompanyID: 'c-1', BillToOrganizationID: ORG_ID, BillToPersonID: null, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        const solRetry = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const soRetry = { ID: SO_ID, IsFreeOrder: false, CustomerPaymentMethodID: CPM_ID, Load: vi.fn().mockResolvedValue(true) };
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockResolvedValueOnce({ Success: true, Status: 'Succeeded', PaymentIntentID: 'pi-retry-capfail' } as never);
        vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValueOnce({ Success: false, ErrorMessage: 'Capture rejected' } as never);
        const provRetryCapFail = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofRetry;
                if (name.includes('Order Headers')) return ordRetry;
                if (name.includes('Standing Order Lines')) return solRetry;
                return soRetry;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [] };
                if (p.EntityName.includes('Customer Payment Methods')) return { Success: true, Results: [{ ID: CPM_ID, IsActive: true, PaymentDetailID: '88888888-8888-4888-8888-888888888888' }] };
                if (p.EntityName.includes('Payment Details')) return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_1' }] };
                return { Success: true, Results: [sofRetry] };
            }),
        } as unknown as IMetadataProvider;
        const resolveOp = new ResolveStandingOrderHoldOperation();
        const rRetryCapFail = await resolveOp.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provRetryCapFail, user: mockUser, emitProgress: () => undefined },
        );
        expect(rRetryCapFail.Output?.Success).toBe(false);
        expect(rRetryCapFail.Output?.Failures[0]?.Error).toMatch(/Capture rejected/);
        expect(sofRetry.Status).toBe('Held');
    });

    it('F-1 (Cycle 4): Retry gateway timeout records PaymentOutcomeUnknown + idempotency key + Task, and second Retry with another card makes ZERO gateway calls', async () => {
        const CPM_B = '88888888-8888-4888-8888-888888888802';
        const CPM_C = '88888888-8888-4888-8888-888888888803';
        const sof: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentDeclined',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Notes: 'Initial card A declined',
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const order: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-RETRY-TIMEOUT',
            Status: 'Draft',
            TotalGross: 88,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const sol = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const so: Record<string, unknown> = {
            ID: SO_ID,
            StandingOrderNumber: 'SO-TIMEOUT',
            IsFreeOrder: false,
            CustomerPaymentMethodID: CPM_ID,
            PaymentTermsTypeID: null,
            OwnerUserID: mockUser.ID,
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const taskSaves: Array<Record<string, unknown>> = [];
        const prov = {
            EntityByName: vi.fn().mockImplementation((name: string) => ({
                ID: '99999999-9999-4999-8999-999999999900',
                Name: name,
            })),
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sof;
                if (name.includes('Order Headers')) return order;
                if (name.includes('Standing Order Lines')) return sol;
                if (name.includes('Standing Orders')) return so;
                const t: Record<string, unknown> = {
                    ID: '99999999-9999-4999-8999-999999999911',
                    NewRecord: vi.fn(),
                    Save: vi.fn().mockImplementation(async () => {
                        taskSaves.push(t);
                        return true;
                    }),
                };
                return t;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                // Prior attempt left a Failed intent on the order — `allExistingIntentsFailed` is TRUE!
                if (p.EntityName.includes('Payment Intents')) {
                    return { Success: true, Results: [{ ID: 'pi-old-failed', Status: 'Failed', PaymentProviderID: 'pp-1' }] };
                }
                if (p.EntityName.includes('Customer Payment Methods')) {
                    return { Success: true, Results: [{ ID: CPM_B, IsActive: true, PaymentDetailID: '88888888-8888-4888-8888-888888888888' }] };
                }
                if (p.EntityName.includes('Payment Details')) {
                    return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_b' }] };
                }
                if (p.EntityName.includes('Task Types')) {
                    return { Success: true, Results: [{ ID: 'tt-review' }] };
                }
                if (p.EntityName.includes('Tasks')) {
                    return { Success: true, Results: [] };
                }
                return { Success: true, Results: [sof] };
            }),
        } as unknown as IMetadataProvider;

        const openSpy = vi.spyOn(PaymentService, 'OpenPaymentIntent').mockRejectedValueOnce(new Error('Stripe 504 Gateway Timeout'));
        const op = new ResolveStandingOrderHoldOperation();

        // First Retry with card B times out
        const r1 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry', NewCustomerPaymentMethodID: CPM_B },
            { provider: prov, user: mockUser, emitProgress: () => undefined },
        );
        expect(r1.Output?.Success).toBe(false);
        expect(sof.HoldReason).toBe('PaymentOutcomeUnknown');
        expect(String(sof.Notes)).toContain(`so-retry:${ORDER_ID}:${CPM_B}:2`);
        expect(taskSaves.length).toBeGreaterThanOrEqual(1);

        // Second Retry with card C MUST make ZERO gateway calls even though the only PaymentIntent row is Failed!
        openSpy.mockClear();
        const r2 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry', NewCustomerPaymentMethodID: CPM_C },
            { provider: prov, user: mockUser, emitProgress: () => undefined },
        );
        expect(r2.Output?.Success).toBe(false);
        expect(r2.Output?.Failures[0]?.Error).toMatch(/PaymentOutcomeUnknown/);
        expect(openSpy).not.toHaveBeenCalled();
    });

    it('F-2 (Cycle 4): Skip/Cancel on PaymentOutcomeUnknown with empty intents refuses without confirmation and voids instead of deleting when confirmed', async () => {
        const LINE1_ID = '77777777-7777-4777-8777-777777777771';
        const sofUnknown: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            OrderLineID: LINE1_ID,
            StandingOrderLineID: SOL_ID,
            Notes: 'Gateway timed out',
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const draftOrder: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-UNKNOWN-EMPTY-PI',
            Status: 'Draft',
            Lines: { IsLoaded: true, Items: [{ ID: LINE1_ID }], Remove: vi.fn() },
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
            Delete: vi.fn().mockResolvedValue(true),
        };
        const prov = {
            BeginTransaction: vi.fn().mockResolvedValue(undefined),
            CommitTransaction: vi.fn().mockResolvedValue(undefined),
            RollbackTransaction: vi.fn().mockResolvedValue(undefined),
            GetEntityObject: vi.fn().mockImplementation(async (name: string) =>
                name.includes('Fulfillments') ? sofUnknown : draftOrder,
            ),
            // Empty PaymentIntent list (gateway threw before PaymentIntent row was written)
            RunView: vi.fn().mockResolvedValue({ Success: true, Results: [] }),
        } as unknown as IMetadataProvider;

        const op = new ResolveStandingOrderHoldOperation();

        // 1. Without ConfirmNoExistingCharge -> REFUSED, order untouched!
        const refused = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Skip' },
            { provider: prov, user: mockUser, emitProgress: () => undefined },
        );
        expect(refused.Output?.Success).toBe(false);
        expect(refused.Output?.Failures[0]?.Error).toMatch(/ConfirmNoExistingCharge/);
        expect(draftOrder.Delete).not.toHaveBeenCalled();
        expect(draftOrder.Status).toBe('Draft');

        // 2. With ConfirmNoExistingCharge: true -> VOIDS order (never deletes!) and records attestation in Notes
        const confirmed = await op.ExecuteServer(
            {
                StandingOrderFulfillmentIDs: [SOF_ID],
                Action: 'Skip',
                ConfirmNoExistingCharge: true,
                OperatorConfirmationNote: 'Verified Stripe dashboard: no charge',
            },
            { provider: prov, user: mockUser, emitProgress: () => undefined },
        );
        expect(confirmed.Output?.Success).toBe(true);
        expect(draftOrder.Delete).not.toHaveBeenCalled();
        expect(draftOrder.Status).toBe('Voided');
        expect(sofUnknown.OrderHeaderID).toBe(ORDER_ID);
        expect(String(sofUnknown.Notes)).toContain('Verified Stripe dashboard: no charge');
    });

    it('F-3 (Cycle 4): Retry synchronizes Draft order when StandingOrder switched from Card to Free or InvoiceTerms after decline', async () => {
        const op = new ResolveStandingOrderHoldOperation();

        // 1. Card declined -> SO switched to Free -> Retry converts Draft to IsFreeOrder=true, DiscountPct=1, TotalGross=0 before confirm!
        const sofFree: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentDeclined',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const line1: Record<string, unknown> = {
            ID: '77777777-7777-4777-8777-777777777771',
            UnitPrice: 88,
            DiscountPct: 0,
            DiscountAmount: 0,
            LineTotalNet: 88,
            LineTax: 0,
            LineTotalGross: 88,
        };
        const draftToFree: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-SW-FREE',
            Status: 'Draft',
            IsFreeOrder: false,
            FreeOrderReason: null,
            PaymentTermsTypeID: null,
            TotalGross: 88,
            Lines: { IsLoaded: true, Items: [line1] },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const sol = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const soNowFree = {
            ID: SO_ID,
            IsFreeOrder: true,
            FreeOrderReason: 'Complimentary override',
            CustomerPaymentMethodID: null,
            PaymentTermsTypeID: null,
            Load: vi.fn().mockResolvedValue(true),
        };
        const provFree = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofFree;
                if (name.includes('Order Headers')) return draftToFree;
                if (name.includes('Standing Order Lines')) return sol;
                return soNowFree;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [{ ID: 'pi-dec', Status: 'Failed' }] };
                return { Success: true, Results: [sofFree] };
            }),
        } as unknown as IMetadataProvider;

        const rFree = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provFree, user: mockUser, emitProgress: () => undefined },
        );
        expect(rFree.Output?.Success).toBe(true);
        expect(draftToFree.IsFreeOrder).toBe(true);
        expect(draftToFree.FreeOrderReason).toBe('Complimentary override');
        expect(draftToFree.TotalGross).toBe(0);
        expect(line1.DiscountPct).toBe(1);
        expect(draftToFree.Status).toBe('Confirmed');

        // 2. Card declined -> SO switched to InvoiceTerms -> Retry stamps PaymentTermsTypeID on Draft before confirm!
        const NET30_ID = '55555555-5555-4555-8555-555555555530';
        const sofInv: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentDeclined',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const draftToInv: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-SW-INV',
            Status: 'Draft',
            IsFreeOrder: false,
            PaymentTermsTypeID: null,
            TotalGross: 88,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const soNowInv = {
            ID: SO_ID,
            IsFreeOrder: false,
            CustomerPaymentMethodID: null,
            PaymentTermsTypeID: NET30_ID,
            Load: vi.fn().mockResolvedValue(true),
        };
        const provInv = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofInv;
                if (name.includes('Order Headers')) return draftToInv;
                if (name.includes('Standing Order Lines')) return sol;
                return soNowInv;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [{ ID: 'pi-dec', Status: 'Failed' }] };
                return { Success: true, Results: [sofInv] };
            }),
        } as unknown as IMetadataProvider;

        const rInv = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provInv, user: mockUser, emitProgress: () => undefined },
        );
        expect(rInv.Output?.Success).toBe(true);
        expect(draftToInv.PaymentTermsTypeID).toBe(NET30_ID);
        expect(draftToInv.Status).toBe('Confirmed');
    });

    it('F-7 (Cycle 4): Capture recovery uses recorded [ChargedCPM] card (or omits instrument fields) when SO was edited to Card B', async () => {
        const CPM_A = '88888888-8888-4888-8888-888888888801';
        const CPM_B = '88888888-8888-4888-8888-888888888802';
        const PD_A = '88888888-8888-4888-8888-888888888811';
        const PD_B = '88888888-8888-4888-8888-888888888812';
        const op = new ResolveStandingOrderHoldOperation();

        // 1. Fulfillment recorded [ChargedCPM:CPM_A], SO was later edited to CPM_B -> CapturePayment MUST record CPM_A (NOT CPM_B)!
        const sofWithTag: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Notes: `CRITICAL: Money taken [ChargedCPM:${CPM_A}], capture failed`,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const order: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-EDIT-CARD',
            Status: 'Confirmed',
            TotalGross: 88,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const sol = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const soEditedToB = { ID: SO_ID, IsFreeOrder: false, CustomerPaymentMethodID: CPM_B, Load: vi.fn().mockResolvedValue(true) };
        const capSpy = vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValue({
            Success: true,
            Output: { Success: true },
        } as never);
        capSpy.mockClear();

        const provEdited = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofWithTag;
                if (name.includes('Order Headers')) return order;
                if (name.includes('Standing Order Lines')) return sol;
                return soEditedToB;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string; ExtraFilter?: string }) => {
                if (p.EntityName.includes('Payment Intents')) {
                    return { Success: true, Results: [{ ID: 'pi-card-a', Status: 'Succeeded', PaymentProviderID: 'pp-orig' }] };
                }
                if (p.EntityName.includes('Customer Payment Methods')) {
                    const isA = p.ExtraFilter?.includes(CPM_A);
                    return { Success: true, Results: [{ ID: isA ? CPM_A : CPM_B, PaymentDetailID: isA ? PD_A : PD_B }] };
                }
                if (p.EntityName.includes('Payment Details')) {
                    const isA = p.ExtraFilter?.includes(PD_A);
                    return {
                        Success: true,
                        Results: [{ PaymentProviderID: 'pp-orig', ProviderInstrumentRef: isA ? 'pm_card_A' : 'pm_card_B' }],
                    };
                }
                return { Success: true, Results: [sofWithTag] };
            }),
        } as unknown as IMetadataProvider;

        const rWithTag = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provEdited, user: mockUser, emitProgress: () => undefined },
        );
        expect(rWithTag.Output?.Success).toBe(true);
        expect(capSpy.mock.calls[0]?.[0]?.PaymentDetail).toEqual({
            PaymentProviderID: 'pp-orig',
            ProviderInstrumentRef: 'pm_card_A',
            SourceCustomerPaymentMethodID: CPM_A,
        });

        // 2. When NO [ChargedCPM] tag is present -> omit instrument fields instead of wrongly attributing to current card B!
        capSpy.mockClear();
        sofWithTag.Status = 'Held';
        sofWithTag.Notes = 'Legacy capture failure without tag';
        const rNoTag = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provEdited, user: mockUser, emitProgress: () => undefined },
        );
        expect(rNoTag.Output?.Success).toBe(true);
        expect(capSpy.mock.calls[0]?.[0]?.PaymentDetail).toEqual({
            PaymentProviderID: 'pp-orig',
        });
    });

    it('F-1 (Cycle 5): Retry refuses combined Draft order when sibling standing orders now have conflicting payment modes (Free or InvoiceTerms vs SavedCard)', async () => {
        const SO_A = '11111111-1111-4111-8111-111111111101';
        const SO_B = '11111111-1111-4111-8111-111111111102';
        const SOL_A = '22222222-2222-4222-8222-222222222201';
        const SOL_B = '22222222-2222-4222-8222-222222222202';
        const SOF_A = '33333333-3333-4333-8333-333333333301';
        const SOF_B = '33333333-3333-4333-8333-333333333302';
        const NET30 = '55555555-5555-4555-8555-555555555530';
        const op = new ResolveStandingOrderHoldOperation();

        const runConflictCase = async (soAMode: Record<string, unknown>) => {
            const sofA: Record<string, unknown> = { ID: SOF_A, Status: 'Held', HoldReason: 'PaymentDeclined', OrderHeaderID: ORDER_ID, StandingOrderLineID: SOL_A, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
            const sofB: Record<string, unknown> = { ID: SOF_B, Status: 'Held', HoldReason: 'PaymentDeclined', OrderHeaderID: ORDER_ID, StandingOrderLineID: SOL_B, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
            const draftOrder: Record<string, unknown> = {
                ID: ORDER_ID,
                OrderNumber: 'ORD-COMBINED-CONFLICT',
                Status: 'Draft',
                IsFreeOrder: false,
                PaymentTermsTypeID: null,
                TotalGross: 208,
                Load: vi.fn().mockResolvedValue(true),
                Save: vi.fn().mockResolvedValue(true),
            };
            const soA = { ID: SO_A, ...soAMode, Load: vi.fn().mockResolvedValue(true) };
            const soB = { ID: SO_B, IsFreeOrder: false, PaymentTermsTypeID: null, CustomerPaymentMethodID: CPM_ID, Load: vi.fn().mockResolvedValue(true) };
            const solMap: Record<string, unknown> = {
                [SOL_A]: { ID: SOL_A, StandingOrderID: SO_A },
                [SOL_B]: { ID: SOL_B, StandingOrderID: SO_B },
            };
            const soMap: Record<string, unknown> = { [SO_A]: soA, [SO_B]: soB };
            const prov = {
                GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                    if (name.includes('Fulfillments')) return sofA;
                    if (name.includes('Order Headers')) return draftOrder;
                    if (name.includes('Standing Order Lines')) {
                        const holder: Record<string, unknown> = {};
                        holder.Load = vi.fn().mockImplementation(async (lid: string) => {
                            Object.assign(holder, solMap[lid]);
                            return true;
                        });
                        return holder;
                    }
                    const holder: Record<string, unknown> = {};
                    holder.Load = vi.fn().mockImplementation(async (sid: string) => {
                        Object.assign(holder, soMap[sid]);
                        return true;
                    });
                    return holder;
                }),
                RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                    if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [{ ID: 'pi-fail', Status: 'Failed' }] };
                    return { Success: true, Results: [sofA, sofB] };
                }),
            } as unknown as IMetadataProvider;

            const res = await op.ExecuteServer(
                { StandingOrderFulfillmentIDs: [SOF_A], Action: 'Retry' },
                { provider: prov, user: mockUser, emitProgress: () => undefined },
            );
            expect(res.Output?.Success).toBe(false);
            expect(res.Output?.Failures[0]?.Error).toMatch(/conflicting payment modes/i);
            expect(draftOrder.Save).not.toHaveBeenCalled();
            expect(draftOrder.Status).toBe('Draft');
            expect(sofB.Status).toBe('Held');
        };

        await runConflictCase({ IsFreeOrder: true, FreeOrderReason: 'VIP comp', PaymentTermsTypeID: null, CustomerPaymentMethodID: null });
        await runConflictCase({ IsFreeOrder: false, PaymentTermsTypeID: NET30, CustomerPaymentMethodID: null });
    });

    it('F-2 (Cycle 5): Retry handles switching Free -> SavedCard and InvoiceTerms -> SavedCard cleanly (clears mode, restores price, charges & captures)', async () => {
        const op = new ResolveStandingOrderHoldOperation();

        // 1. Free -> SavedCard (was OrderConfirmFailed with IsFreeOrder=true, TotalGross=0)
        const line1: Record<string, unknown> = { ID: 'l-1', UnitPrice: 88, Quantity: 1, DiscountPct: 1, DiscountAmount: 0, LineTotalNet: 0, LineTax: 0, LineTotalGross: 0 };
        const freeDraft: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-FREE-TO-CARD',
            Status: 'Draft',
            IsFreeOrder: true,
            FreeOrderReason: 'Old free reason',
            PaymentTermsTypeID: null,
            TotalGross: 0,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Lines: { IsLoaded: true, Items: [line1] },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const sofFreeToCard: Record<string, unknown> = { ID: SOF_ID, Status: 'Held', HoldReason: 'OrderConfirmFailed', OrderHeaderID: ORDER_ID, StandingOrderLineID: SOL_ID, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        const sol = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const soNowCard = { ID: SO_ID, IsFreeOrder: false, FreeOrderReason: null, PaymentTermsTypeID: null, CustomerPaymentMethodID: CPM_ID, Load: vi.fn().mockResolvedValue(true) };

        const openSpy = vi.spyOn(PaymentService, 'OpenPaymentIntent').mockResolvedValue({ Success: true, Status: 'Succeeded', PaymentIntentID: 'pi-switched-card' } as never);
        const capSpy = vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValue({ Success: true, Output: { Success: true } } as never);
        openSpy.mockClear();
        capSpy.mockClear();

        const makeProv = (ord: Record<string, unknown>, sof: Record<string, unknown>) =>
            ({
                GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                    if (name.includes('Fulfillments')) return sof;
                    if (name.includes('Order Headers')) return ord;
                    if (name.includes('Standing Order Lines')) return sol;
                    return soNowCard;
                }),
                RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                    if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [] };
                    if (p.EntityName.includes('Customer Payment Methods')) return { Success: true, Results: [{ ID: CPM_ID, IsActive: true, PaymentDetailID: '88888888-8888-4888-8888-888888888888' }] };
                    if (p.EntityName.includes('Payment Details')) return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_1' }] };
                    return { Success: true, Results: [sof] };
                }),
            }) as unknown as IMetadataProvider;

        const r1 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: makeProv(freeDraft, sofFreeToCard), user: mockUser, emitProgress: () => undefined },
        );
        expect(r1.Output?.Success).toBe(true);
        expect(freeDraft.IsFreeOrder).toBe(false);
        expect(freeDraft.TotalGross).toBe(88);
        expect(line1.DiscountPct).toBe(0);
        expect(openSpy).toHaveBeenCalledTimes(1);
        expect(capSpy).toHaveBeenCalledTimes(1);
        expect(freeDraft.Status).toBe('Confirmed');

        // 2. InvoiceTerms -> SavedCard
        openSpy.mockClear();
        capSpy.mockClear();
        const invDraft: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-INV-TO-CARD',
            Status: 'Draft',
            IsFreeOrder: false,
            PaymentTermsTypeID: '55555555-5555-4555-8555-555555555530',
            TotalGross: 120,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const sofInvToCard: Record<string, unknown> = { ID: SOF_ID, Status: 'Held', HoldReason: 'OrderConfirmFailed', OrderHeaderID: ORDER_ID, StandingOrderLineID: SOL_ID, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        const r2 = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: makeProv(invDraft, sofInvToCard), user: mockUser, emitProgress: () => undefined },
        );
        expect(r2.Output?.Success).toBe(true);
        expect(invDraft.PaymentTermsTypeID).toBeNull();
        expect(openSpy).toHaveBeenCalledTimes(1);
        expect(capSpy).toHaveBeenCalledTimes(1);
        expect(invDraft.Status).toBe('Confirmed');
    });

    it('F-3 & F-5 (Cycle 5): ConfirmNoExistingCharge allows Retry after gateway timeout; Decline(A) -> Retry(B) confirm-fail -> Retry captures Card B', async () => {
        const CPM_A = '88888888-8888-4888-8888-888888888801';
        const CPM_B = '88888888-8888-4888-8888-888888888802';
        const PD_A = '88888888-8888-4888-8888-888888888811';
        const PD_B = '88888888-8888-4888-8888-888888888812';
        const op = new ResolveStandingOrderHoldOperation();

        // 1. F-3: Gateway timeout held with [UnrecordedGatewayAttempt:...] -> Retry with ConfirmNoExistingCharge: true succeeds!
        const sofTimeout: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Notes: 'Gateway error [UnrecordedGatewayAttempt:so:ord:2026-06-15]',
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const ordTimeout: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-TIMEOUT-CONFIRM',
            Status: 'Draft',
            TotalGross: 88,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const sol = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const so = { ID: SO_ID, IsFreeOrder: false, CustomerPaymentMethodID: CPM_B, PaymentTermsTypeID: null, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockResolvedValueOnce({ Success: true, Status: 'Succeeded', PaymentIntentID: 'pi-after-confirm' } as never);
        const capSpy = vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValue({ Success: true, Output: { Success: true } } as never);
        capSpy.mockClear();

        const provTimeout = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofTimeout;
                if (name.includes('Order Headers')) return ordTimeout;
                if (name.includes('Standing Order Lines')) return sol;
                return so;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [] };
                if (p.EntityName.includes('Customer Payment Methods')) return { Success: true, Results: [{ ID: CPM_B, IsActive: true, PaymentDetailID: PD_B }] };
                if (p.EntityName.includes('Payment Details')) return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_card_B' }] };
                return { Success: true, Results: [sofTimeout] };
            }),
        } as unknown as IMetadataProvider;

        const rConfirmedRetry = await op.ExecuteServer(
            {
                StandingOrderFulfillmentIDs: [SOF_ID],
                Action: 'Retry',
                ConfirmNoExistingCharge: true,
                OperatorConfirmationNote: 'Checked Stripe: zero charges',
            },
            { provider: provTimeout, user: mockUser, emitProgress: () => undefined },
        );
        expect(rConfirmedRetry.Output?.Success).toBe(true);
        expect(String(sofTimeout.Notes)).toContain('Checked Stripe: zero charges');
        expect(sofTimeout.Status).toBe('Ordered');

        // 2. F-5: Decline Card A (even if old note had tag for A) -> Retry charges Card B (pi-card-b) -> confirm fails -> next Retry captures Card B!
        let allowConfirm = false;
        const sofDeclineThenB: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentDeclined',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Notes: `Card A declined [ChargedCPM:${CPM_A}]`,
            LatestResult: { CompleteMessage: '' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const ordDeclineThenB: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-A-THEN-B',
            Status: 'Draft',
            TotalGross: 88,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            LatestResult: { CompleteMessage: 'Temp confirm lock' },
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockImplementation(async () => allowConfirm),
        };
        const soA = { ID: SO_ID, IsFreeOrder: false, CustomerPaymentMethodID: CPM_A, PaymentTermsTypeID: null, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        let intentsList: Array<Record<string, unknown>> = [{ ID: 'pi-declined-a', Status: 'Failed', PaymentProviderID: 'pp-1' }];
        vi.spyOn(PaymentService, 'OpenPaymentIntent').mockImplementationOnce(async () => {
            intentsList = [...intentsList, { ID: 'pi-card-b', Status: 'Succeeded', PaymentProviderID: 'pp-1' }];
            return { Success: true, Status: 'Succeeded', PaymentIntentID: 'pi-card-b' } as never;
        });

        const provAB = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofDeclineThenB;
                if (name.includes('Order Headers')) return ordDeclineThenB;
                if (name.includes('Standing Order Lines')) return sol;
                return soA;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string; ExtraFilter?: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: intentsList };
                if (p.EntityName.includes('Customer Payment Methods')) {
                    const isB = p.ExtraFilter?.includes(CPM_B);
                    return { Success: true, Results: [{ ID: isB ? CPM_B : CPM_A, IsActive: true, PaymentDetailID: isB ? PD_B : PD_A }] };
                }
                if (p.EntityName.includes('Payment Details')) {
                    const isB = p.ExtraFilter?.includes(PD_B);
                    return {
                        Success: true,
                        Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: isB ? 'pm_card_B' : 'pm_card_A' }],
                    };
                }
                return { Success: true, Results: [sofDeclineThenB] };
            }),
        } as unknown as IMetadataProvider;

        // First Retry with Card B: charge succeeds, confirm fails -> tags [ChargedCPM:CPM_B:pi-card-b]
        const rChargeBConfirmFail = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry', NewCustomerPaymentMethodID: CPM_B },
            { provider: provAB, user: mockUser, emitProgress: () => undefined },
        );
        expect(rChargeBConfirmFail.Output?.Success).toBe(false);
        expect(String(sofDeclineThenB.Notes)).toContain(`[ChargedCPM:${CPM_B}:pi-card-b]`);

        // Second Retry: confirm succeeds & capture MUST record Card B (NEVER Card A!)
        allowConfirm = true;
        ordDeclineThenB.Status = 'Draft';
        capSpy.mockClear();
        const rRecoverB = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provAB, user: mockUser, emitProgress: () => undefined },
        );
        expect(rRecoverB.Output?.Success).toBe(true);
        expect(capSpy.mock.calls[0]?.[0]?.PaymentDetail).toEqual({
            PaymentProviderID: 'pp-1',
            ProviderInstrumentRef: 'pm_card_B',
            SourceCustomerPaymentMethodID: CPM_B,
        });
    });

    it('F-1, F-4 & F-5 (Cycle 6): Succeeded intent recovers combined Draft/Confirmed even with divergent SO modes; ACH A->B Processing->Succeeded captures B; multi-ID declined Retry charges once', async () => {
        const SO_A = '11111111-1111-4111-8111-111111111101';
        const SO_B = '11111111-1111-4111-8111-111111111102';
        const SOL_A = '22222222-2222-4222-8222-222222222201';
        const SOL_B = '22222222-2222-4222-8222-222222222202';
        const SOF_A = '33333333-3333-4333-8333-333333333301';
        const SOF_B = '33333333-3333-4333-8333-333333333302';
        const CPM_X = '88888888-8888-4888-8888-888888888801';
        const CPM_Y = '88888888-8888-4888-8888-888888888802';
        const PD_X = '88888888-8888-4888-8888-888888888811';
        const PD_Y = '88888888-8888-4888-8888-888888888812';
        const op = new ResolveStandingOrderHoldOperation();

        const openSpy = vi.spyOn(PaymentService, 'OpenPaymentIntent');
        const capSpy = vi.spyOn(CapturePaymentOperation.prototype, 'ExecuteServer').mockResolvedValue({
            Success: true,
            Output: { Success: true },
        } as never);

        // 1. F-1: Combined order with Succeeded intent + SO-A switched to Card Y (or Free) while SO-B stays Card X ->
        // MUST confirm & capture (both Draft AND Confirmed) with ZERO new gateway charge!
        for (const orderStatus of ['Draft', 'Confirmed'] as const) {
            openSpy.mockClear();
            capSpy.mockClear();
            const sofA: Record<string, unknown> = {
                ID: SOF_A,
                Status: 'Held',
                HoldReason: 'PaymentOutcomeUnknown',
                OrderHeaderID: ORDER_ID,
                StandingOrderLineID: SOL_A,
                Notes: `[ChargedCPM:${CPM_X}:pi-paid-comb]`,
                Load: vi.fn().mockResolvedValue(true),
                Save: vi.fn().mockResolvedValue(true),
            };
            const sofB: Record<string, unknown> = {
                ID: SOF_B,
                Status: 'Held',
                HoldReason: 'PaymentOutcomeUnknown',
                OrderHeaderID: ORDER_ID,
                StandingOrderLineID: SOL_B,
                Notes: `[ChargedCPM:${CPM_X}:pi-paid-comb]`,
                Load: vi.fn().mockResolvedValue(true),
                Save: vi.fn().mockResolvedValue(true),
            };
            const combOrder: Record<string, unknown> = {
                ID: ORDER_ID,
                OrderNumber: `ORD-PAID-${orderStatus}`,
                Status: orderStatus,
                IsFreeOrder: false,
                TotalGross: 208,
                CompanyID: 'c-1',
                BillToOrganizationID: ORG_ID,
                BillToPersonID: null,
                Load: vi.fn().mockResolvedValue(true),
                Save: vi.fn().mockResolvedValue(true),
            };
            const solMap: Record<string, unknown> = {
                [SOL_A]: { ID: SOL_A, StandingOrderID: SO_A },
                [SOL_B]: { ID: SOL_B, StandingOrderID: SO_B },
            };
            const soMap: Record<string, unknown> = {
                [SO_A]: { ID: SO_A, StandingOrderNumber: 'SO-A', IsFreeOrder: false, CustomerPaymentMethodID: CPM_Y, PaymentTermsTypeID: null },
                [SO_B]: { ID: SO_B, StandingOrderNumber: 'SO-B', IsFreeOrder: false, CustomerPaymentMethodID: CPM_X, PaymentTermsTypeID: null },
            };
            const provPaidComb = {
                GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                    if (name.includes('Fulfillments')) return sofA;
                    if (name.includes('Order Headers')) return combOrder;
                    if (name.includes('Standing Order Lines')) {
                        const h: Record<string, unknown> = {};
                        h.Load = vi.fn().mockImplementation(async (lid: string) => { Object.assign(h, solMap[lid]); return true; });
                        return h;
                    }
                    const h: Record<string, unknown> = {};
                    h.Load = vi.fn().mockImplementation(async (sid: string) => { Object.assign(h, soMap[sid]); return true; });
                    return h;
                }),
                RunView: vi.fn().mockImplementation(async (p: { EntityName: string; ExtraFilter?: string }) => {
                    if (p.EntityName.includes('Payment Intents')) {
                        return { Success: true, Results: [{ ID: 'pi-paid-comb', Status: 'Succeeded', PaymentProviderID: 'pp-1' }] };
                    }
                    if (p.EntityName.includes('Customer Payment Methods')) {
                        return { Success: true, Results: [{ ID: CPM_X, IsActive: true, PaymentDetailID: PD_X }] };
                    }
                    if (p.EntityName.includes('Payment Details')) {
                        return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderInstrumentRef: 'pm_card_X' }] };
                    }
                    return { Success: true, Results: [sofA, sofB] };
                }),
            } as unknown as IMetadataProvider;

            const rComb = await op.ExecuteServer(
                { StandingOrderFulfillmentIDs: [SOF_A], Action: 'Retry' },
                { provider: provPaidComb, user: mockUser, emitProgress: () => undefined },
            );
            expect(rComb.Output?.Success).toBe(true);
            expect(openSpy).not.toHaveBeenCalled();
            expect(capSpy).toHaveBeenCalledTimes(1);
            expect(combOrder.Status).toBe('Confirmed');
            expect(sofA.Status).toBe('Ordered');
            expect(sofB.Status).toBe('Ordered');
        }

        // 2. F-4: ACH A returned (Failed), Retry with ACH B goes Processing -> later B Succeeded -> next Retry captures B (NOT A!)
        const sofAch: Record<string, unknown> = {
            ID: SOF_ID,
            Status: 'Held',
            HoldReason: 'PaymentOutcomeUnknown',
            OrderHeaderID: ORDER_ID,
            StandingOrderLineID: SOL_ID,
            Notes: `PaymentIntent pi-ach-A is Processing [PendingPaymentIntent:pi-ach-A] [ChargedCPM:${CPM_X}:pi-ach-A]`,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const ordAch: Record<string, unknown> = {
            ID: ORDER_ID,
            OrderNumber: 'ORD-ACH-AB',
            Status: 'Draft',
            TotalGross: 88,
            CompanyID: 'c-1',
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        const solSingle = { ID: SOL_ID, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
        const soAch: Record<string, unknown> = {
            ID: SO_ID,
            StandingOrderNumber: 'SO-ACH',
            IsFreeOrder: false,
            CustomerPaymentMethodID: CPM_X,
            PaymentTermsTypeID: null,
            Load: vi.fn().mockResolvedValue(true),
            Save: vi.fn().mockResolvedValue(true),
        };
        let achIntents: Array<Record<string, unknown>> = [{ ID: 'pi-ach-A', Status: 'Failed', PaymentProviderID: 'pp-1' }];
        openSpy.mockImplementationOnce(async () => {
            achIntents = [...achIntents, { ID: 'pi-ach-B', Status: 'Processing', PaymentProviderID: 'pp-1' }];
            return { Success: true, Status: 'Processing', PaymentIntentID: 'pi-ach-B' } as never;
        });
        const provAchAB = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) return sofAch;
                if (name.includes('Order Headers')) return ordAch;
                if (name.includes('Standing Order Lines')) return solSingle;
                return soAch;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string; ExtraFilter?: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: achIntents };
                if (p.EntityName.includes('Customer Payment Methods')) {
                    const isY = p.ExtraFilter?.includes(CPM_Y);
                    return { Success: true, Results: [{ ID: isY ? CPM_Y : CPM_X, IsActive: true, PaymentDetailID: isY ? PD_Y : PD_X }] };
                }
                if (p.EntityName.includes('Payment Details')) {
                    const isY = p.ExtraFilter?.includes(PD_Y);
                    return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: isY ? 'pm_ach_B' : 'pm_ach_A' }] };
                }
                return { Success: true, Results: [sofAch] };
            }),
        } as unknown as IMetadataProvider;

        // Retry with ACH B returns Processing -> tags [PendingPaymentIntent:pi-ach-B] + [ChargedCPM:CPM_Y:pi-ach-B]
        const rProcB = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry', NewCustomerPaymentMethodID: CPM_Y },
            { provider: provAchAB, user: mockUser, emitProgress: () => undefined },
        );
        expect(rProcB.Output?.Success).toBe(false);
        expect(String(sofAch.Notes)).toContain(`[ChargedCPM:${CPM_Y}:pi-ach-B]`);

        // B settles Succeeded -> next Retry captures with ACH B (NEVER ACH A!)
        achIntents = [
            { ID: 'pi-ach-A', Status: 'Failed', PaymentProviderID: 'pp-1' },
            { ID: 'pi-ach-B', Status: 'Succeeded', PaymentProviderID: 'pp-1' },
        ];
        capSpy.mockClear();
        const rSettledB = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_ID], Action: 'Retry' },
            { provider: provAchAB, user: mockUser, emitProgress: () => undefined },
        );
        expect(rSettledB.Output?.Success).toBe(true);
        expect(capSpy.mock.calls[0]?.[0]?.PaymentDetail).toEqual({
            PaymentProviderID: 'pp-1',
            ProviderInstrumentRef: 'pm_ach_B',
            SourceCustomerPaymentMethodID: CPM_Y,
        });

        // 3. F-5: Passing BOTH fulfillment IDs from one combined Draft with a declined card calls OpenPaymentIntent ONCE!
        const sofD1: Record<string, unknown> = { ID: SOF_A, Status: 'Held', HoldReason: 'PaymentDeclined', OrderHeaderID: ORDER_ID, StandingOrderLineID: SOL_A, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        const sofD2: Record<string, unknown> = { ID: SOF_B, Status: 'Held', HoldReason: 'PaymentDeclined', OrderHeaderID: ORDER_ID, StandingOrderLineID: SOL_B, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        const ordDecl: Record<string, unknown> = { ID: ORDER_ID, OrderNumber: 'ORD-MULTI-DECL', Status: 'Draft', TotalGross: 208, CompanyID: 'c-1', BillToOrganizationID: ORG_ID, BillToPersonID: null, Load: vi.fn().mockResolvedValue(true), Save: vi.fn().mockResolvedValue(true) };
        const soDecl = { ID: SO_ID, StandingOrderNumber: 'SO-DECL', IsFreeOrder: false, CustomerPaymentMethodID: CPM_X, PaymentTermsTypeID: null, Load: vi.fn().mockResolvedValue(true) };
        const sofById: Record<string, Record<string, unknown>> = { [SOF_A]: sofD1, [SOF_B]: sofD2 };
        const provMultiDecl = {
            GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                if (name.includes('Fulfillments')) {
                    const h: Record<string, unknown> = {};
                    h.Load = vi.fn().mockImplementation(async (fid: string) => { Object.assign(h, sofById[fid]); return true; });
                    return h;
                }
                if (name.includes('Order Headers')) return ordDecl;
                if (name.includes('Standing Order Lines')) return { ID: SOL_A, StandingOrderID: SO_ID, Load: vi.fn().mockResolvedValue(true) };
                return soDecl;
            }),
            RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                if (p.EntityName.includes('Payment Intents')) return { Success: true, Results: [{ ID: 'pi-old', Status: 'Failed' }] };
                if (p.EntityName.includes('Customer Payment Methods')) return { Success: true, Results: [{ ID: CPM_X, IsActive: true, PaymentDetailID: PD_X }] };
                if (p.EntityName.includes('Payment Details')) return { Success: true, Results: [{ PaymentProviderID: 'pp-1', ProviderCustomerRef: 'cus_1', ProviderInstrumentRef: 'pm_card_X' }] };
                return { Success: true, Results: [sofD1, sofD2] };
            }),
        } as unknown as IMetadataProvider;

        openSpy.mockClear();
        openSpy.mockResolvedValue({ Success: false, Status: 'Failed', Reason: 'Card declined' } as never);
        const rMultiDecl = await op.ExecuteServer(
            { StandingOrderFulfillmentIDs: [SOF_A, SOF_B], Action: 'Retry' },
            { provider: provMultiDecl, user: mockUser, emitProgress: () => undefined },
        );
        expect(rMultiDecl.Output?.Success).toBe(false);
        expect(openSpy).toHaveBeenCalledTimes(1);
        expect(rMultiDecl.Output?.Failures).toHaveLength(2);
    });

    it('propagates StandingOrder and StandingOrderLine GiftMessage & GiftCardSignature to generated OrderHeader and OrderLines', async () => {
        const { OrderPricingService, OrdersEngine } = await import('@mj-biz-apps/orders-entities');
        const SO_1 = '11111111-1111-4111-8111-111111111181';
        const SO_2 = '11111111-1111-4111-8111-111111111182';
        const SOL_1 = '22222222-2222-4222-8222-222222222281';
        const SOL_2 = '22222222-2222-4222-8222-222222222282';
        const PROD_ED1 = '33333333-3333-4333-8333-333333333381';
        const PROD_ED2 = '33333333-3333-4333-8333-333333333382';
        const PROD_B1 = '33333333-3333-4333-8333-333333333383';
        const PROD_B2 = '33333333-3333-4333-8333-333333333384';
        const ADDR_ID = '44444444-4444-4444-8444-444444444481';
        const COMP_ID = '55555555-5555-4555-8555-555555555581';
        const ORG_ID = '66666666-6666-4666-8666-666666666681';
        const ORDER_ID = '77777777-7777-4777-8777-777777777781';

        vi.spyOn(OrdersEngine.Instance, 'Config').mockResolvedValue(true as never);
        vi.spyOn(OrdersEngine.Instance, 'Products', 'get').mockReturnValue([
            { ID: PROD_ED1, Name: 'Guide 1e', Status: 'Active', EditionNumber: 1, SuccessorProductID: PROD_ED2, AvailableFrom: null, AvailableTo: null, IsSellableNew: true },
            { ID: PROD_ED2, Name: 'Guide 2e', Status: 'Active', EditionNumber: 2, SuccessorProductID: null, AvailableFrom: null, AvailableTo: null, IsSellableNew: true },
            { ID: PROD_B1, Name: 'Atlas 1e', Status: 'Active', EditionNumber: 1, SuccessorProductID: PROD_B2, AvailableFrom: null, AvailableTo: null, IsSellableNew: true },
            { ID: PROD_B2, Name: 'Atlas 2e', Status: 'Active', EditionNumber: 2, SuccessorProductID: null, AvailableFrom: null, AvailableTo: null, IsSellableNew: true },
        ] as never);
        vi.spyOn(OrderPricingService.prototype, 'Price').mockImplementation(async (ctx) => {
            for (const l of ctx.Lines) l.UnitPrice = 50;
            return {} as never;
        });

        const makeRunProvider = (sos: Array<Record<string, unknown>>, lines: Array<Record<string, unknown>>) => {
            const createdOrders: Array<{ Header: Record<string, unknown>; Lines: Array<Record<string, unknown>> }> = [];
            const provider = {
                EntityByName: () => undefined,
                GetEntityObject: vi.fn().mockImplementation(async (name: string) => {
                    if (name === 'MJ_BizApps_Orders: Order Headers') {
                        const lineItems: Array<Record<string, unknown>> = [];
                        const hdr: Record<string, unknown> = {
                            ID: ORDER_ID,
                            OrderNumber: 'ORD-SO-GIFT',
                            NewRecord: vi.fn(),
                            Save: vi.fn().mockResolvedValue(true),
                            Lines: {
                                Items: lineItems,
                                Create: vi.fn().mockImplementation(async () => {
                                    const row: Record<string, unknown> = { ID: `ol-${lineItems.length + 1}` };
                                    lineItems.push(row);
                                    return row;
                                }),
                            },
                        };
                        createdOrders.push({ Header: hdr, Lines: lineItems });
                        return hdr;
                    }
                    return { ID: 'stub-id', NewRecord: vi.fn(), Save: vi.fn().mockResolvedValue(true) };
                }),
                RunView: vi.fn().mockImplementation(async (p: { EntityName: string }) => {
                    if (p.EntityName === 'MJ_BizApps_Orders: Standing Orders') return { Success: true, Results: sos };
                    if (p.EntityName === 'MJ_BizApps_Orders: Standing Order Lines') return { Success: true, Results: lines };
                    if (p.EntityName === 'MJ_BizApps_Orders: Standing Order Fulfillments') return { Success: true, Results: [] };
                    return { Success: true, Results: [] };
                }),
            } as unknown as IMetadataProvider;
            return { provider, createdOrders };
        };

        const runOp = new RunStandingOrdersOperation();
        const mockUser = { ID: 'u-1', Name: 'Tester', Email: 't@example.com' } as UserInfo;

        // Case 1: Single standing order with header defaults + line 1 inheriting + line 2 overriding
        const soSingle = {
            ID: SO_1,
            StandingOrderNumber: 'SO-GIFT-1',
            CompanyID: COMP_ID,
            BillToOrganizationID: ORG_ID,
            BillToPersonID: null,
            ShipToAddressID: ADDR_ID,
            IsFreeOrder: true,
            FreeOrderReason: 'Complimentary leadership edition',
            CustomerPaymentMethodID: null,
            PaymentTermsTypeID: null,
            Status: 'Active',
            StartDate: '2025-01-01',
            EndDate: null,
            MaxEditions: null,
            GiftMessage: 'Welcome to the board!',
            GiftCardSignature: '— Association Leadership',
            Save: vi.fn().mockResolvedValue(true),
        };
        const singleLines = [
            { ID: SOL_1, StandingOrderID: SO_1, LineNumber: 1, TrackedProductID: PROD_ED1, Quantity: 1, IncludeCurrentEdition: false, GiftMessage: null, GiftCardSignature: null },
            { ID: SOL_2, StandingOrderID: SO_1, LineNumber: 2, TrackedProductID: PROD_B1, Quantity: 1, IncludeCurrentEdition: false, GiftMessage: 'Special atlas note!', GiftCardSignature: '— Research Desk' },
        ];
        const { provider: prov1, createdOrders: orders1 } = makeRunProvider([soSingle], singleLines);
        const res1 = await runOp.ExecuteServer(
            { StandingOrderIDs: [SO_1], AsOfDate: '2026-06-15', Preview: false },
            { provider: prov1, user: mockUser, emitProgress: () => undefined },
        );
        expect(res1.Output?.Success).toBe(true);
        expect(orders1).toHaveLength(1);
        expect(orders1[0].Header.GiftMessage).toBe('Welcome to the board!');
        expect(orders1[0].Header.GiftCardSignature).toBe('— Association Leadership');
        expect(orders1[0].Lines[0].GiftMessage).toBeNull();
        expect(orders1[0].Lines[0].GiftCardSignature).toBeNull();
        expect(orders1[0].Lines[1].GiftMessage).toBe('Special atlas note!');
        expect(orders1[0].Lines[1].GiftCardSignature).toBe('— Research Desk');

        // Case 2: Combined order across 2 standing orders with divergent header gift messages -> zero cross-leakage!
        const soA = { ...soSingle, ID: SO_1, GiftMessage: 'Welcome A', GiftCardSignature: '— Shared Team' };
        const soB = { ...soSingle, ID: SO_2, StandingOrderNumber: 'SO-GIFT-2', GiftMessage: null, GiftCardSignature: '— Shared Team' };
        const combinedLines = [
            { ID: SOL_1, StandingOrderID: SO_1, LineNumber: 1, TrackedProductID: PROD_ED1, Quantity: 1, IncludeCurrentEdition: false, GiftMessage: null, GiftCardSignature: null },
            { ID: SOL_2, StandingOrderID: SO_2, LineNumber: 1, TrackedProductID: PROD_B1, Quantity: 1, IncludeCurrentEdition: false, GiftMessage: null, GiftCardSignature: null },
        ];
        const { provider: prov2, createdOrders: orders2 } = makeRunProvider([soA, soB], combinedLines);
        const res2 = await runOp.ExecuteServer(
            { StandingOrderIDs: [SO_1, SO_2], AsOfDate: '2026-06-15', Preview: false },
            { provider: prov2, user: mockUser, emitProgress: () => undefined },
        );
        expect(res2.Output?.Success).toBe(true);
        expect(orders2).toHaveLength(1);
        expect(orders2[0].Header.GiftMessage).toBeNull();
        expect(orders2[0].Header.GiftCardSignature).toBe('— Shared Team');
        expect(orders2[0].Lines[0].GiftMessage).toBe('Welcome A');
        expect(orders2[0].Lines[1].GiftMessage).toBeNull();
    });
});
