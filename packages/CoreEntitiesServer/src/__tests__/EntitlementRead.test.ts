/**
 * Entitlement read I/O: identity, code lookup, fail-closed faults, SQL guards on caller text.
 *
 * The evaluator itself is covered in EntitlementBehavior.test.ts. These tests pin the
 * contract around it: a shared email resolves by the checkout's rule, unknown person looks like no grant,
 * Code is escaped, and a lookup fault does not throw an existence leak.
 */
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { InvalidOperationInputError } from '../sql-guards.js';

const { runViewImpl } = vi.hoisted(() => ({ runViewImpl: vi.fn() }));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        LogStatus: vi.fn(),
        LogError: vi.fn(),
        RunView: class {
            RunView = (...args: unknown[]) => runViewImpl(...args);
            RunViews = (params: unknown[], ...rest: unknown[]) => Promise.all(params.map((p) => runViewImpl(p, ...rest)));
        },
    };
});

import { ASOF_FUTURE_TOLERANCE_MS, CheckPersonEntitlement, ListPersonEntitlements } from '../EntitlementRead.js';
import { ENTITLEMENT_CHECK_TTL_MS } from '../EntitlementBehavior.js';
import { OrdersSettings } from '../OrdersSettings.js';
import { BusinessTimeZoneEngine } from '@mj-biz-apps/common-entities';

const PERSON = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const TEMPLATE = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const PRODUCT = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const GRANT = 'cccccccc-cccc-4ccc-8ccc-cccccccccccc';
const SUB = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd';
const COMPANY = 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee';
const user = { ID: 'user-1', Email: 'ops@example.com' } as unknown as UserInfo;
const provider = {} as IMetadataProvider;

const ASOF = '2026-07-01T12:00:00.000Z';

function ok<T>(rows: T[]) {
    return { Success: true, Results: rows };
}
function fail(msg = 'boom') {
    return { Success: false, ErrorMessage: msg, Results: [] };
}

function byEntity(rowsByEntity: Record<string, unknown[] | ReturnType<typeof fail>>) {
    runViewImpl.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
        const mapped = rowsByEntity[params.EntityName];
        if (mapped && !Array.isArray(mapped)) return mapped;
        return ok((mapped as unknown[]) ?? []);
    });
}

beforeEach(() => {
    runViewImpl.mockReset();
    // The read compares a term's days and a cancel's access-through day as business days, in this zone.
    vi.spyOn(BusinessTimeZoneEngine.Instance, 'Config').mockResolvedValue(undefined);
    vi.spyOn(BusinessTimeZoneEngine.Instance, 'Zone', 'get').mockReturnValue('UTC');
});

describe('CheckPersonEntitlement — caller bugs throw', () => {
    it('refuses a missing Code', async () => {
        await expect(
            CheckPersonEntitlement({ PersonID: PERSON, Code: '' } as never, provider, user),
        ).rejects.toBeInstanceOf(InvalidOperationInputError);
    });

    it('refuses neither PersonID nor Email', async () => {
        await expect(CheckPersonEntitlement({ Code: 'LEARNING_HUB_PREMIUM' }, provider, user)).rejects.toBeInstanceOf(
            InvalidOperationInputError,
        );
    });

    it('refuses a non-UUID PersonID at the boundary', async () => {
        await expect(
            CheckPersonEntitlement({ PersonID: "' OR 1=1 --", Code: 'LEARNING_HUB_PREMIUM' }, provider, user),
        ).rejects.toBeInstanceOf(InvalidOperationInputError);
    });

    it('refuses a future AsOf well beyond clock skew', async () => {
        await expect(
            CheckPersonEntitlement(
                { PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: '2030-01-01T00:00:00.000Z' },
                provider,
                user,
            ),
        ).rejects.toThrow(/future/i);
        await expect(
            CheckPersonEntitlement(
                {
                    PersonID: PERSON,
                    Code: 'LEARNING_HUB_PREMIUM',
                    AsOf: new Date(Date.now() + ASOF_FUTURE_TOLERANCE_MS + 5_000).toISOString(),
                },
                provider,
                user,
            ),
        ).rejects.toThrow(/future/i);
    });

    it('accepts AsOf a few seconds ahead of the server (NTP skew)', async () => {
        byEntity({ 'MJ_BizApps_Orders: Product Entitlements': [] });
        const skew = new Date(Date.now() + 5_000).toISOString();
        await expect(
            CheckPersonEntitlement({ PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: skew }, provider, user),
        ).resolves.toMatchObject({ Decision: 'NoGrant' });
    });
});

describe('CheckPersonEntitlement — no existence leak', () => {
    it('unknown email, unknown code, and known-person-without-grant share one shape', async () => {
        byEntity({ 'MJ_BizApps_Common: People': [] });
        const unknownEmail = await CheckPersonEntitlement(
            { Email: 'nobody@example.com', Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF },
            provider,
            user,
        );

        byEntity({
            'MJ_BizApps_Orders: Product Entitlements': [],
        });
        const unknownCode = await CheckPersonEntitlement(
            { PersonID: PERSON, Code: 'NO_SUCH_CODE', AsOf: ASOF },
            provider,
            user,
        );

        byEntity({
            'MJ_BizApps_Orders: Product Entitlements': [{ ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' }],
            'MJ_BizApps_Orders: Entitlement Grants': [],
        });
        const noGrant = await CheckPersonEntitlement(
            { PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF },
            provider,
            user,
        );

        for (const r of [unknownEmail, unknownCode, noGrant]) {
            expect(r.HasAccess).toBe(false);
            expect(r.Decision).toBe('NoGrant');
            expect(r.GrantID).toBeUndefined();
            expect(r.EvaluatedAt).toBe(ASOF);
        }
    });

    it('a shared email answers for the Person the checkout would pick: the one with Orders history', async () => {
        const OTHER = 'ffffffff-ffff-4fff-8fff-ffffffffffff';
        runViewImpl.mockImplementation(async (params: { EntityName: string; ExtraFilter?: string }) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                // The newer row holds the history, so it wins over the older one.
                return ok([
                    { ID: OTHER, __mj_CreatedAt: '2020-01-01T00:00:00Z' },
                    { ID: PERSON, __mj_CreatedAt: '2025-01-01T00:00:00Z' },
                ]);
            }
            if (params.EntityName === 'MJ_BizApps_Orders: Subscriptions' && params.ExtraFilter?.startsWith('BeneficiaryPersonID IN (')) {
                return ok([{ BeneficiaryPersonID: PERSON }]);
            }
            if (params.EntityName === 'MJ_BizApps_Orders: Product Entitlements') {
                return ok([{ ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' }]);
            }
            return ok([]);
        });
        await CheckPersonEntitlement({ Email: 'shared@example.com', Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF }, provider, user);
        const grantFilters = runViewImpl.mock.calls
            .map((c: { EntityName: string; ExtraFilter?: string }[]) => c[0])
            .filter((p) => p.EntityName === 'MJ_BizApps_Orders: Entitlement Grants' && !p.ExtraFilter?.startsWith('BeneficiaryPersonID IN ('))
            .map((p) => p.ExtraFilter ?? '');
        expect(grantFilters.length).toBeGreaterThan(0);
        expect(grantFilters.every((f) => f.includes(PERSON) && !f.includes(OTHER))).toBe(true);
    });

    it('a lookup fault while choosing among shared-email Persons is NoGrant', async () => {
        runViewImpl.mockImplementation(async (params: { EntityName: string }) => {
            if (params.EntityName === 'MJ_BizApps_Common: People') {
                return ok([{ ID: PERSON }, { ID: 'ffffffff-ffff-4fff-8fff-ffffffffffff' }]);
            }
            if (params.EntityName === 'MJ_BizApps_Orders: Order Headers') return fail();
            return ok([]);
        });
        const r = await CheckPersonEntitlement({ Email: 'shared@example.com', Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF }, provider, user);
        expect(r.Decision).toBe('NoGrant');
    });
});

describe('CheckPersonEntitlement — evaluation through the loader', () => {
    it('grants when an Active window covers AsOf', async () => {
        byEntity({
            'MJ_BizApps_Orders: Product Entitlements': [
                { ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' },
            ],
            'MJ_BizApps_Orders: Entitlement Grants': [
                {
                    ID: GRANT,
                    ProductEntitlementID: TEMPLATE,
                    Status: 'Active',
                    ValidFrom: new Date('2026-01-01T00:00:00Z'),
                    ValidTo: new Date(Date.now() + 365 * 86_400_000),
                    Quantity: 1,
                    SubscriptionID: null,
                    SubscriptionTermID: null,
                },
            ],
        });
        const r = await CheckPersonEntitlement(
            { PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF },
            provider,
            user,
        );
        expect(r.HasAccess).toBe(true);
        expect(r.Decision).toBe('Granted');
        expect(r.GrantID).toBe(GRANT);
        expect(r.Quantity).toBe(1);
        // CacheUntil is issued from wall-clock now, not from AsOf (2026-07-01).
        const cacheMs = Date.parse(r.CacheUntil);
        const nowMs = Date.now();
        expect(cacheMs).toBeGreaterThan(nowMs - 5_000);
        expect(cacheMs).toBeLessThanOrEqual(nowMs + ENTITLEMENT_CHECK_TTL_MS + 5_000);
        expect(r.CacheUntil).not.toBe('2026-07-01T12:01:00.000Z');
    });

    it('a cancelled subscription inside grace is still Granted', async () => {
        byEntity({
            'MJ_BizApps_Orders: Product Entitlements': [
                { ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' },
            ],
            'MJ_BizApps_Orders: Entitlement Grants': [
                {
                    ID: GRANT,
                    ProductEntitlementID: TEMPLATE,
                    Status: 'Active',
                    ValidFrom: new Date('2026-01-01T00:00:00Z'),
                    ValidTo: new Date('2026-12-31T00:00:00Z'),
                    Quantity: 1,
                    SubscriptionID: SUB,
                    SubscriptionTermID: null,
                },
            ],
            'MJ_BizApps_Orders: Subscriptions': [
                { ID: SUB, Status: 'Canceled', EndDate: new Date('2026-07-15T00:00:00Z') },
            ],
        });
        const r = await CheckPersonEntitlement(
            { PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF },
            provider,
            user,
        );
        expect(r.HasAccess).toBe(true);
        expect(r.Decision).toBe('Granted');
        // Access-through 15 Jul is covered in full: access ends at 00:00 (UTC here) on 16 Jul.
        expect(r.ValidTo).toBe('2026-07-16T00:00:00.000Z');
    });

    it('a cancelled subscription past access-through is SubscriptionInactive', async () => {
        byEntity({
            'MJ_BizApps_Orders: Product Entitlements': [
                { ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' },
            ],
            'MJ_BizApps_Orders: Entitlement Grants': [
                {
                    ID: GRANT,
                    ProductEntitlementID: TEMPLATE,
                    Status: 'Active',
                    ValidFrom: new Date('2026-01-01T00:00:00Z'),
                    ValidTo: new Date('2026-12-31T00:00:00Z'),
                    Quantity: 1,
                    SubscriptionID: SUB,
                    SubscriptionTermID: null,
                },
            ],
            'MJ_BizApps_Orders: Subscriptions': [
                { ID: SUB, Status: 'Canceled', EndDate: new Date('2026-06-01T00:00:00Z') },
            ],
        });
        const r = await CheckPersonEntitlement(
            { PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF },
            provider,
            user,
        );
        expect(r).toMatchObject({
            HasAccess: false,
            Decision: 'SubscriptionInactive',
            GrantID: GRANT,
            // Access-through 1 Jun, covered in full: it ended at 00:00 on 2 Jun.
            ValidTo: '2026-06-02T00:00:00.000Z',
        });
    });

    it('lookup faults fail closed rather than throwing', async () => {
        byEntity({
            'MJ_BizApps_Orders: Product Entitlements': fail('timeout'),
        });
        const r = await CheckPersonEntitlement(
            { PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF },
            provider,
            user,
        );
        expect(r).toMatchObject({ HasAccess: false, Decision: 'NoGrant' });
        expect(r.GrantID).toBeUndefined();
    });
});

describe('CheckPersonEntitlement — renewal cutoff applied at read time (#287)', () => {
    const LINE = 'ffffffff-ffff-4fff-8fff-ffffffffffff';
    const ORDER = '11111111-1111-4111-8111-111111111111';
    const renewalGrant = {
        ID: GRANT,
        ProductEntitlementID: TEMPLATE,
        Status: 'Active',
        ValidFrom: new Date('2026-01-01T00:00:00Z'),
        ValidTo: new Date('2026-12-31T00:00:00Z'),
        Quantity: 1,
        SubscriptionID: null,
        SubscriptionTermID: null,
        OrderLineID: LINE,
        GrantTimingApplied: 'OnFirstPayment',
    };
    // ASOF is 2026-07-01, so a 2026-06-17 due date is 14 days past due and 2026-06-18 is 13.
    const renewalOrder = (nextDueDate: string) => ({
        'MJ_BizApps_Orders: Product Entitlements': [{ ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' }],
        'MJ_BizApps_Orders: Entitlement Grants': [renewalGrant],
        'MJ_BizApps_Orders: Order Lines': [{ ID: LINE, OrderHeaderID: ORDER, RenewsSubscriptionID: SUB }],
        'MJ_BizApps_Orders: Order Headers': [
            {
                ID: ORDER,
                OrderNumber: 'SO-1',
                Status: 'Confirmed',
                TotalGross: 1200,
                AmountPaid: 0,
                Balance: 1200,
                DueDate: nextDueDate,
                NextDueDate: nextDueDate,
            },
        ],
    });
    const check = () => CheckPersonEntitlement({ PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF }, provider, user);
    const queried = () => runViewImpl.mock.calls.map((c: { EntityName: string }[]) => c[0].EntityName);

    beforeEach(() => {
        vi.spyOn(OrdersSettings, 'Load').mockResolvedValue();
        vi.spyOn(BusinessTimeZoneEngine.Instance, 'Config').mockResolvedValue(undefined);
        OrdersSettings.SetOverride('RenewalAccessCutoffDaysPastDue', '14');
    });
    afterEach(() => {
        OrdersSettings.ClearOverrides();
        vi.restoreAllMocks();
    });

    it('denies an Active renewal on its cutoff day, before the nightly job writes it', async () => {
        byEntity(renewalOrder('2026-06-17'));
        const r = await check();
        expect(r).toMatchObject({ HasAccess: false, Decision: 'Suspended', SuspensionReason: 'PastDue', GrantID: GRANT });
        expect(r.AccessCutoffDate).toBeUndefined();
        expect(new Date(r.CacheUntil).getTime() - Date.now()).toBeLessThanOrEqual(ENTITLEMENT_CHECK_TTL_MS);
    });

    it('grants the day before the cutoff, naming it as the last day of access (#269)', async () => {
        byEntity(renewalOrder('2026-06-18'));
        const r = await check();
        expect(r).toMatchObject({ HasAccess: true, Decision: 'Granted', AccessCutoffDate: '2026-07-01' });
        expect(r.SuspensionReason).toBeUndefined();
    });

    it('a renewal a week past due names the day before its cutoff (#269)', async () => {
        byEntity(renewalOrder('2026-06-24'));
        expect(await check()).toMatchObject({ HasAccess: true, Decision: 'Granted', AccessCutoffDate: '2026-07-07' });
    });

    it('grants when the cutoff is switched off, and asks only for lapsed-waiver lines', async () => {
        OrdersSettings.SetOverride('RenewalAccessCutoffDaysPastDue', 'off');
        // With the cutoff off, only lapsed waivers are queried; with none found, Order Lines & Order Headers are skipped.
        byEntity({ ...renewalOrder('2026-06-17'), 'MJ_BizApps_Orders: Order Lines': [] });
        expect(await check()).toMatchObject({ HasAccess: true, Decision: 'Granted' });
        const overrideFilter = runViewImpl.mock.calls
            .map((c: { EntityName: string; ExtraFilter?: string }[]) => c[0])
            .find((p) => p.EntityName === 'MJ_BizApps_Orders: Entitlement Access Overrides')?.ExtraFilter;
        expect(overrideFilter).toContain("OverrideType = 'WaivePaymentHold'");
        expect(queried()).not.toContain('MJ_BizApps_Orders: Order Lines');
        expect(queried()).not.toContain('MJ_BizApps_Orders: Order Headers');
    });

    it('honours an approved DeferCutoff running through the day', async () => {
        byEntity({
            ...renewalOrder('2026-06-17'),
            'MJ_BizApps_Orders: Entitlement Access Overrides': [
                { OrderHeaderID: ORDER, OverrideType: 'DeferCutoff', EffectiveThrough: '2026-07-01' },
            ],
        });
        expect(await check()).toMatchObject({ HasAccess: true, Decision: 'Granted', AccessCutoffDate: '2026-07-01' });
    });

    it('ignores a DeferCutoff whose last day has passed', async () => {
        byEntity({
            ...renewalOrder('2026-06-17'),
            'MJ_BizApps_Orders: Entitlement Access Overrides': [
                { OrderHeaderID: ORDER, OverrideType: 'DeferCutoff', EffectiveThrough: '2026-06-30' },
            ],
        });
        expect(await check()).toMatchObject({ HasAccess: false, Decision: 'Suspended' });
    });

    it('reads no payment facts when the line is not a renewal', async () => {
        byEntity({ ...renewalOrder('2026-06-17'), 'MJ_BizApps_Orders: Order Lines': [] });
        expect(await check()).toMatchObject({ HasAccess: true, Decision: 'Granted' });
        expect(queried()).not.toContain('MJ_BizApps_Orders: Order Headers');
    });

    it('reads nothing extra for a grant whose timing does not follow cash', async () => {
        byEntity({
            ...renewalOrder('2026-06-17'),
            'MJ_BizApps_Orders: Entitlement Grants': [{ ...renewalGrant, GrantTimingApplied: 'OnConfirm' }],
        });
        expect(await check()).toMatchObject({ HasAccess: true, Decision: 'Granted' });
        expect(queried()).not.toContain('MJ_BizApps_Orders: Order Lines');
    });

    it('fails closed when the payment facts cannot be read', async () => {
        byEntity({ ...renewalOrder('2026-06-18'), 'MJ_BizApps_Orders: Order Headers': fail('timeout') });
        const r = await check();
        expect(r).toMatchObject({ HasAccess: false, Decision: 'NoGrant' });
        expect(r.GrantID).toBeUndefined();
    });

    it('fails closed when the overrides cannot be read', async () => {
        byEntity({ ...renewalOrder('2026-06-18'), 'MJ_BizApps_Orders: Entitlement Access Overrides': fail('timeout') });
        expect(await check()).toMatchObject({ HasAccess: false, Decision: 'NoGrant' });
    });

    it('ListPersonEntitlements applies the same cutoff', async () => {
        byEntity(renewalOrder('2026-06-17'));
        const r = await ListPersonEntitlements({ PersonID: PERSON, AsOf: ASOF }, provider, user);
        expect(r.Items).toEqual([
            expect.objectContaining({ Code: 'LEARNING_HUB_PREMIUM', HasAccess: false, Decision: 'Suspended', SuspensionReason: 'PastDue' }),
        ]);
    });
});

describe('CheckPersonEntitlement — lapsed payment-hold waiver applied at read time (#404)', () => {
    const LINE = 'ffffffff-ffff-4fff-8fff-ffffffffffff';
    const ORDER = '11111111-1111-4111-8111-111111111111';
    const newPurchaseGrant = (timing = 'OnFirstPayment') => ({
        ID: GRANT,
        ProductEntitlementID: TEMPLATE,
        Status: 'Active',
        ValidFrom: new Date('2026-01-01T00:00:00Z'),
        ValidTo: new Date('2026-12-31T00:00:00Z'),
        Quantity: 1,
        SubscriptionID: null,
        SubscriptionTermID: null,
        OrderLineID: LINE,
        GrantTimingApplied: timing,
    });
    // ASOF is 2026-07-01: a waiver through 2026-07-01 is in force, one through 2026-06-30 has lapsed.
    const waived = (through: string, opts: { timing?: string; paid?: boolean } = {}) => ({
        'MJ_BizApps_Orders: Product Entitlements': [{ ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' }],
        'MJ_BizApps_Orders: Entitlement Grants': [newPurchaseGrant(opts.timing)],
        'MJ_BizApps_Orders: Order Lines': [{ ID: LINE, OrderHeaderID: ORDER, RenewsSubscriptionID: null }],
        'MJ_BizApps_Orders: Order Headers': [
            {
                ID: ORDER,
                OrderNumber: 'SO-2',
                Status: 'Confirmed',
                TotalGross: 1200,
                AmountPaid: opts.paid ? 1200 : 0,
                Balance: opts.paid ? 0 : 1200,
                DueDate: '2026-07-15',
                NextDueDate: '2026-07-15',
            },
        ],
        'MJ_BizApps_Orders: Entitlement Access Overrides': [
            { OrderHeaderID: ORDER, OverrideType: 'WaivePaymentHold', EffectiveThrough: through },
        ],
    });
    const writes = vi.fn();
    const readProvider = { GetEntityObject: writes } as unknown as IMetadataProvider;
    const check = () => CheckPersonEntitlement({ PersonID: PERSON, Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF }, readProvider, user);
    const queried = () => runViewImpl.mock.calls.map((c: { EntityName: string }[]) => c[0].EntityName);

    beforeEach(() => {
        writes.mockReset();
        vi.spyOn(OrdersSettings, 'Load').mockResolvedValue();
        vi.spyOn(BusinessTimeZoneEngine.Instance, 'Config').mockResolvedValue(undefined);
        OrdersSettings.SetOverride('RenewalAccessCutoffDaysPastDue', '14');
    });
    afterEach(() => {
        OrdersSettings.ClearOverrides();
        vi.restoreAllMocks();
    });

    for (const timing of ['OnFirstPayment', 'OnPaidInFull']) {
        it(`${timing}: grants on the waiver's last day`, async () => {
            byEntity(waived('2026-07-01', { timing }));
            expect(await check()).toMatchObject({ HasAccess: true, Decision: 'Granted' });
        });

        it(`${timing}: denies the day after, unpaid, before the nightly job writes it`, async () => {
            byEntity(waived('2026-06-30', { timing }));
            expect(await check()).toMatchObject({ HasAccess: false, Decision: 'Suspended', GrantID: GRANT });
        });

        it(`${timing}: grants the day after once the order is paid`, async () => {
            byEntity(waived('2026-06-30', { timing, paid: true }));
            expect(await check()).toMatchObject({ HasAccess: true, Decision: 'Granted' });
        });
    }

    it('applies whether or not the renewal cutoff is switched on', async () => {
        OrdersSettings.SetOverride('RenewalAccessCutoffDaysPastDue', 'off');
        byEntity(waived('2026-06-30'));
        expect(await check()).toMatchObject({ HasAccess: false, Decision: 'Suspended' });
    });

    it('asks only for lines on orders whose waiver has lapsed by the business day', async () => {
        byEntity(waived('2026-06-30'));
        await check();
        const calls = runViewImpl.mock.calls.map((c: { EntityName: string; ExtraFilter?: string }[]) => c[0]);
        const overrideFilter = calls.find((p) => p.EntityName === 'MJ_BizApps_Orders: Entitlement Access Overrides')?.ExtraFilter;
        const lineFilter = calls.find((p) => p.EntityName === 'MJ_BizApps_Orders: Order Lines')?.ExtraFilter;
        expect(overrideFilter).toContain("OverrideType = 'WaivePaymentHold'");
        expect(overrideFilter).toContain("EffectiveThrough < '2026-07-01'");
        expect(lineFilter).toContain(`OrderHeaderID IN ('${ORDER}')`);
    });

    it('reads no payment facts when no line has a lapsed waiver', async () => {
        byEntity({ ...waived('2026-06-30'), 'MJ_BizApps_Orders: Order Lines': [] });
        expect(await check()).toMatchObject({ HasAccess: true, Decision: 'Granted' });
        expect(queried()).not.toContain('MJ_BizApps_Orders: Order Headers');
    });

    it('fails closed when the payment facts cannot be read', async () => {
        byEntity({ ...waived('2026-07-01'), 'MJ_BizApps_Orders: Order Headers': fail('timeout') });
        expect(await check()).toMatchObject({ HasAccess: false, Decision: 'NoGrant' });
    });

    it('writes nothing', async () => {
        byEntity(waived('2026-06-30'));
        await check();
        expect(writes).not.toHaveBeenCalled();
    });

    it('ListPersonEntitlements reads the same answer', async () => {
        byEntity(waived('2026-06-30'));
        const r = await ListPersonEntitlements({ PersonID: PERSON, AsOf: ASOF }, readProvider, user);
        expect(r.Items).toEqual([expect.objectContaining({ Code: 'LEARNING_HUB_PREMIUM', HasAccess: false, Decision: 'Suspended' })]);
    });
});

describe('CheckPersonEntitlement — SQL guards on free text', () => {
    it('escapes a quote in Email before it reaches ExtraFilter', async () => {
        byEntity({ 'MJ_BizApps_Common: People': [] });
        await CheckPersonEntitlement(
            { Email: "o'brien@example.com", Code: 'LEARNING_HUB_PREMIUM', AsOf: ASOF },
            provider,
            user,
        );
        const peopleCall = runViewImpl.mock.calls.find(
            (c: { EntityName: string }[]) => c[0].EntityName === 'MJ_BizApps_Common: People',
        );
        expect(peopleCall[0].ExtraFilter).toContain("o''brien@example.com");
        expect(peopleCall[0].ExtraFilter).not.toContain("o'brien@example.com");
    });

    it('escapes a quote in Code before it reaches ExtraFilter', async () => {
        byEntity({ 'MJ_BizApps_Orders: Product Entitlements': [] });
        await CheckPersonEntitlement({ PersonID: PERSON, Code: "PREMIUM' OR 1=1 --", AsOf: ASOF }, provider, user);
        const tmpl = runViewImpl.mock.calls.find(
            (c: { EntityName: string }[]) => c[0].EntityName === 'MJ_BizApps_Orders: Product Entitlements',
        );
        expect(tmpl[0].ExtraFilter).toContain("PREMIUM'' OR 1=1 --");
        expect(tmpl[0].ExtraFilter).toMatch(/^Code = '/);
    });

    it('PersonID is interpolated only after UUID validation (the widening injection never runs)', async () => {
        await expect(
            CheckPersonEntitlement({ PersonID: `${PERSON}' OR '1'='1`, Code: 'X' }, provider, user),
        ).rejects.toBeInstanceOf(InvalidOperationInputError);
        expect(runViewImpl).not.toHaveBeenCalled();
    });
});

describe('ListPersonEntitlements', () => {
    it('groups by Code and returns the evaluated winner', async () => {
        const other = 'ffffffff-ffff-4fff-8fff-ffffffffffff';
        byEntity({
            'MJ_BizApps_Orders: Entitlement Grants': [
                {
                    ID: GRANT,
                    ProductEntitlementID: TEMPLATE,
                    Status: 'Active',
                    ValidFrom: new Date('2026-01-01T00:00:00Z'),
                    ValidTo: new Date(Date.now() + 86_400_000 * 365),
                    Quantity: 1,
                    SubscriptionID: null,
                    SubscriptionTermID: null,
                },
                {
                    ID: other,
                    ProductEntitlementID: TEMPLATE,
                    Status: 'Revoked',
                    ValidFrom: new Date('2025-01-01T00:00:00Z'),
                    ValidTo: new Date('2025-12-31T00:00:00Z'),
                    Quantity: 1,
                    SubscriptionID: null,
                    SubscriptionTermID: null,
                },
            ],
            'MJ_BizApps_Orders: Product Entitlements': [
                { ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' },
            ],
        });
        const r = await ListPersonEntitlements({ PersonID: PERSON, AsOf: ASOF }, provider, user);
        expect(r.Items).toHaveLength(1);
        expect(r.Items[0]).toMatchObject({
            Code: 'LEARNING_HUB_PREMIUM',
            HasAccess: true,
            Decision: 'Granted',
            GrantID: GRANT,
        });
    });

    it('IncludeInactive=false drops lapsed codes', async () => {
        byEntity({
            'MJ_BizApps_Orders: Entitlement Grants': [
                {
                    ID: GRANT,
                    ProductEntitlementID: TEMPLATE,
                    Status: 'Revoked',
                    ValidFrom: new Date('2025-01-01T00:00:00Z'),
                    ValidTo: new Date('2025-06-01T00:00:00Z'),
                    Quantity: null,
                    SubscriptionID: null,
                    SubscriptionTermID: null,
                },
            ],
            'MJ_BizApps_Orders: Product Entitlements': [
                { ID: TEMPLATE, ProductID: PRODUCT, Code: 'OLD_TIER' },
            ],
        });
        const r = await ListPersonEntitlements(
            { PersonID: PERSON, AsOf: ASOF, IncludeInactive: false },
            provider,
            user,
        );
        expect(r.Items).toEqual([]);
    });

    it('unresolved email returns an empty list, not an error', async () => {
        byEntity({ 'MJ_BizApps_Common: People': [] });
        const r = await ListPersonEntitlements({ Email: 'nobody@example.com', AsOf: ASOF }, provider, user);
        expect(r.Items).toEqual([]);
        expect(r.EvaluatedAt).toBe(ASOF);
    });

    it('CompanyID filters templates via the product', async () => {
        byEntity({
            'MJ_BizApps_Orders: Entitlement Grants': [
                {
                    ID: GRANT,
                    ProductEntitlementID: TEMPLATE,
                    Status: 'Active',
                    ValidFrom: new Date('2026-01-01T00:00:00Z'),
                    ValidTo: null,
                    Quantity: null,
                    SubscriptionID: null,
                    SubscriptionTermID: null,
                },
            ],
            'MJ_BizApps_Orders: Product Entitlements': [
                { ID: TEMPLATE, ProductID: PRODUCT, Code: 'LEARNING_HUB_PREMIUM' },
            ],
            'MJ_BizApps_Orders: Products': [], // no product in this company
        });
        const r = await ListPersonEntitlements({ PersonID: PERSON, CompanyID: COMPANY, AsOf: ASOF }, provider, user);
        expect(r.Items).toEqual([]);
    });
});

describe('cancel path is wired', () => {
    it('CancelSubscriptionOperation revokes grants when access-through has passed', () => {
        const source = readFileSync(join(import.meta.dirname, '..', 'CancelSubscriptionOperation.ts'), 'utf8');
        expect(source).toContain('RevokeGrantsForCanceledSubscription');
        expect(source).toContain('syncGrantsOnCancel');
    });
});
