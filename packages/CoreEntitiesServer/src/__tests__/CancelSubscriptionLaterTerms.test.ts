/**
 * Cancelling a subscription also cancels the terms that start after its coverage ends (#406).
 *
 * `resolveTerm` picks one term and only that term used to be stamped and reversed, so a renewal
 * booked ahead stayed Active, booked and billed on a subscription that had already ended. These
 * tests drive the real `InternalExecute` against a fake provider that records every write: the
 * reversal order's lines, each term's stamp, the lifecycle event, and the transaction calls.
 *
 * Only `RunView` and the three collaborators that reach the database on their own (the reversal
 * context, the grant revocation, the own-write mark) are replaced. The policy is the real
 * `SubscriptionBehavior`.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
    /** Rows `RunView` answers with, keyed by a fragment of the entity name. */
    rows: new Map<string, Record<string, unknown>[]>(),
    /** Instalments of the order behind each line billed by instalment; a line absent here has no schedule. */
    schedules: new Map<string, { Status: string; DocumentNumber: string | null }[]>(),
    /** The origin each unscheduled line reports, when a test needs its order (golive #384). */
    origins: new Map<string, Record<string, unknown>>(),
}));

// The finance gate (bc-aidp-next-golive#454) has its own tests; these drive what comes after it.
vi.mock('../ReversalAuthority.js', () => ({ ReversalGate: () => null, WithGatewayRecord: (fn: () => Promise<unknown>) => fn() }));
vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class {
            RunView = vi.fn().mockImplementation((params: { EntityName: string; ExtraFilter?: string }) => {
                for (const [fragment, rows] of mocks.rows) {
                    if (!params.EntityName.endsWith(fragment)) continue;
                    const id = /(?:^|[^a-zA-Z])ID='([^']+)'/.exec(params.ExtraFilter ?? '')?.[1];
                    return Promise.resolve({ Success: true, Results: id ? rows.filter((r) => r.ID === id) : rows });
                }
                return Promise.resolve({ Success: true, Results: [] });
            });
        },
    };
});

vi.mock('../ReversalResolver.js', () => ({
    LoadReversalContext: vi.fn().mockImplementation((lineID: string) =>
        Promise.resolve(
            mocks.schedules.has(lineID)
                ? { OriginScheduled: true, Origin: { OrderNumber: 'ORD-0002' }, ScheduleRows: mocks.schedules.get(lineID) }
                : { OriginScheduled: false, Origin: mocks.origins.get(lineID) ?? {}, ScheduleRows: [] },
        ),
    ),
}));
vi.mock('../EntitlementEngine.js', () => ({ RevokeGrantsForCanceledSubscription: vi.fn().mockResolvedValue(undefined) }));
vi.mock('../OrderLineEntityServer.js', () => ({ MarkAsOrdersOwnWrite: vi.fn() }));

import { BaseRemotableOperation, type IMetadataProvider, type RemoteOpResult, type UserInfo } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import { BusinessTimeZoneEngine } from '@mj-biz-apps/common-entities';
import { CancelSubscriptionOperation, type CancelSubscriptionOutput } from '../CancelSubscriptionOperation.js';
import { RevokeGrantsForCanceledSubscription } from '../EntitlementEngine.js';

const SUB = '3f2504e0-4f89-41d3-9a0c-0305e82c3301';
const T1 = 'b1b2c3d4-0001-4000-8000-000000000001';
const T2 = 'b1b2c3d4-0002-4000-8000-000000000002';
// UUIDs: the recognition read behind a cancel that keeps the money refuses anything else (golive #380).
const L1 = 'a1b2c3d4-0001-4000-8000-000000000001';
const L2 = 'a1b2c3d4-0002-4000-8000-000000000002';

/** Every call orders made to accounting's re-date, and how the next one answers (golive #380). */
const redates: { EffectiveDate: string; JournalEntryIDs: string[] }[] = [];
let redateRefusal: string | null = null;
type RedateOut = { EffectiveDate: string; Changed: unknown[]; UnchangedJournalEntryIDs: string[] };
@RegisterClass(BaseRemotableOperation, 'Accounting.RedatePendingJournalEntries')
class FakeRedate extends BaseRemotableOperation<{ EffectiveDate: string; JournalEntryIDs: string[] }, RedateOut> {
    public readonly OperationKey = 'Accounting.RedatePendingJournalEntries';
    public override Execute(input: { EffectiveDate: string; JournalEntryIDs: string[] }): Promise<RemoteOpResult<RedateOut>> {
        redates.push(input);
        if (redateRefusal) return Promise.resolve({ Success: false, ResultCode: 'REFUSED', ErrorMessage: redateRefusal });
        return Promise.resolve({ Success: true, ResultCode: 'SUCCESS', Output: { EffectiveDate: input.EffectiveDate, Changed: [], UnchangedJournalEntryIDs: [] } });
    }
}
void FakeRedate;

const day = (d: unknown) => (d instanceof Date ? d.toISOString().slice(0, 10) : String(d));

function seed(rules: Record<string, unknown>, terms = [T1, T2]): void {
    mocks.rows.set('Subscriptions', [
        {
            ID: SUB,
            CompanyID: 'co-1',
            SubscriptionTypeID: 'st-1',
            ProductID: 'p-1',
            Status: 'Active',
            HolderOrganizationID: 'org-1',
            BeneficiaryPersonID: null,
        },
    ]);
    mocks.rows.set('Subscription Types', [
        {
            ID: 'st-1',
            Code: 'Annual',
            DriverClass: null,
            BillingCadence: 'Annual',
            GracePeriodDays: 0,
            CancellationWindowDays: null,
            ...rules,
        },
    ]);
    const all = [
        // Latest first, as the operation asks for it. The renewal is Active: booking writes every
        // term Active, so a later term is found by its dates, not by a 'Scheduled' status.
        { ID: T2, SubscriptionID: SUB, TermNumber: 2, OrderLineID: L2, StartDate: '2027-01-01', EndDate: '2027-12-31', Amount: 1300, Status: 'Active' },
        { ID: T1, SubscriptionID: SUB, TermNumber: 1, OrderLineID: L1, StartDate: '2026-01-01', EndDate: '2026-12-31', Amount: 1200, Status: 'Active' },
    ];
    mocks.rows.set('Subscription Terms', all.filter((t) => terms.includes(t.ID)));
    mocks.rows.set('Order Lines', [
        { ID: L1, OrderHeaderID: 'oh-1', ProductID: 'p-1', Quantity: 1, UnitPrice: 1200, DiscountPct: 0 },
        { ID: L2, OrderHeaderID: 'oh-2', ProductID: 'p-1', Quantity: 1, UnitPrice: 1300, DiscountPct: 0 },
    ]);
}

interface Recorded {
    orders: { Lines: Record<string, unknown>[]; [k: string]: unknown }[];
    terms: Map<string, Record<string, unknown>>;
    events: Record<string, unknown>[];
    tx: string[];
}

function fakeProvider(): { provider: IMetadataProvider; rec: Recorded } {
    const rec: Recorded = { orders: [], terms: new Map(), events: [], tx: [] };
    const provider = {
        BeginTransaction: async () => void rec.tx.push('begin'),
        CommitTransaction: async () => void rec.tx.push('commit'),
        RollbackTransaction: async () => void rec.tx.push('rollback'),
        // The row lock taken first inside the transaction: answers the status the operation loaded.
        ExecuteSQL: async () => [{ Status: mocks.rows.get('Subscriptions')?.[0]?.Status ?? null }],
        // No tasks app here, so no gateway alert can be open (E2b reads them before cancelling).
        EntityByName: () => undefined,
        GetEntityObject: async (entityName: string, keyOrUser: unknown) => {
            const keyed = (keyOrUser as { KeyValuePairs?: { Value: string }[] })?.KeyValuePairs?.[0]?.Value;
            const entity: Record<string, unknown> = { NewRecord: () => true, LatestResult: null };
            if (entityName.endsWith('Order Headers')) {
                const lines: Record<string, unknown>[] = [];
                Object.assign(entity, {
                    Lines: { Add: (l: Record<string, unknown>) => lines.push(l) },
                    Save: async () => {
                        rec.orders.push({ ...entity, Lines: lines });
                        Object.assign(entity, { ID: 'oh-rev', OrderNumber: 'ORD-REV' });
                        return true;
                    },
                });
            } else if (entityName.endsWith('Subscription Terms')) {
                entity.Save = async () => (rec.terms.set(keyed!, { ...entity }), true);
            } else if (entityName.endsWith('Subscription Events')) {
                entity.Save = async () => (rec.events.push({ ...entity }), true);
            } else {
                entity.Save = async () => true;
            }
            return entity;
        },
    } as unknown as IMetadataProvider;
    return { provider, rec };
}

async function cancel(input: Record<string, unknown>) {
    const { provider, rec } = fakeProvider();
    const op = new CancelSubscriptionOperation() as unknown as {
        InternalExecute(i: unknown, p: IMetadataProvider, u: UserInfo): Promise<CancelSubscriptionOutput>;
    };
    const out = await op.InternalExecute({ SubscriptionID: SUB, ...input }, provider, { ID: 'user-1' } as unknown as UserInfo);
    return { out, rec };
}

const PRORATE_NOW = { CancellationMode: 'Immediate', CancellationRefundMode: 'ProrateUnused' };

describe('cancelling a subscription with a later term (#406)', () => {
    beforeEach(() => {
        mocks.rows.clear();
        mocks.schedules.clear();
    });

    it('cancels and reverses the later term in full, on the same reversal order', async () => {
        seed(PRORATE_NOW);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01' });

        expect(out.Success, out.Message).toBe(true);
        expect(out.SubscriptionTermID).toBe(T1);
        expect(rec.orders).toHaveLength(1);
        const [current, later] = rec.orders[0].Lines;
        expect(current.ReversesOrderLineID).toBe(L1);
        expect(Number(current.Quantity)).toBeCloseTo(-0.5, 2);
        expect(later.ReversesOrderLineID).toBe(L2);
        expect(later.Quantity).toBe(-1);
        expect(later.LineNumber).toBe(2);
        expect(day(later.ServicePeriodStart)).toBe('2027-01-01');
        expect(day(later.ServicePeriodEnd)).toBe('2027-12-31');

        expect(rec.terms.get(T1)?.Status).toBe('Canceled');
        expect(rec.terms.get(T2)?.Status).toBe('Canceled');
        expect(day(rec.terms.get(T2)?.CancellationEffectiveDate)).toBe('2027-01-01');

        expect(out.LaterTerms?.map((t) => [t.SubscriptionTermID, t.Decision.RefundAmount])).toEqual([[T2, 1300]]);
        expect(out.TotalRefundAmount).toBeCloseTo((out.Decision?.RefundAmount ?? 0) + 1300, 2);
        expect(out.ReversalOrderID).toBe('oh-rev');

        const data = JSON.parse(String(rec.events[0].EventData));
        expect(data.LaterTerms).toEqual([{ SubscriptionTermID: T2, TermNumber: 2, RefundAmount: 1300, ReversalFraction: 1 }]);
        expect(rec.events[0].RelatedOrderHeaderID).toBe('oh-rev');
        expect(rec.tx).toEqual(['begin', 'commit']);
    });

    it('keeps an invoiced later term when the type refunds nothing: canceled, nothing reversed (#560)', async () => {
        // An order with no schedule was invoiced in full at confirm.
        seed({ CancellationMode: 'EndOfTerm', CancellationRefundMode: 'NoRefund' });
        const { out, rec } = await cancel({ RequestDate: '2026-07-01' });

        expect(out.Success, out.Message).toBe(true);
        // The current term rides out and reverses nothing; the renewal never starts and keeps its money.
        expect(rec.terms.get(T1)?.Status).toBe('Completed');
        expect(rec.terms.get(T2)?.Status).toBe('Canceled');
        expect(rec.orders).toEqual([]);
        expect(out.ReversalOrderID).toBeUndefined();
        expect(out.TotalRefundAmount).toBe(0);
        expect(out.Message).toMatch(/does not refund, so what was invoiced for it is kept/);
    });

    it('an early cancellation acts on the next term to start, not the latest, and leaves neither booked', async () => {
        seed(PRORATE_NOW);
        const { out, rec } = await cancel({ RequestDate: '2025-12-01' });

        expect(out.Success, out.Message).toBe(true);
        expect(out.SubscriptionTermID).toBe(T1);
        expect(out.LaterTerms?.map((t) => t.SubscriptionTermID)).toEqual([T2]);
        expect(rec.terms.get(T1)?.Status).toBe('Canceled');
        expect(rec.terms.get(T2)?.Status).toBe('Canceled');
        const [first, second] = rec.orders[0].Lines;
        expect(first.ReversesOrderLineID).toBe(L1);
        expect(Number(first.Quantity)).toBeLessThan(0);
        expect([second.ReversesOrderLineID, second.Quantity]).toEqual([L2, -1]);
    });

    it('a preview lists the later terms and the whole refund, and writes nothing', async () => {
        seed(PRORATE_NOW);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01', Preview: true });

        expect(out.Success).toBe(true);
        expect(out.LaterTerms?.map((t) => t.SubscriptionTermID)).toEqual([T2]);
        expect(out.TotalRefundAmount).toBeGreaterThan(1300);
        expect(out.Message).toMatch(/Term 2 starts 2027-01-01/);
        expect(rec.tx).toEqual([]);
        expect(rec.orders).toEqual([]);
        expect(rec.terms.size).toBe(0);
    });

    it('a NoRefund renewal invoiced ahead keeps its money and reverses nothing (#560)', async () => {
        // Every automatic renewal carries a one-row payment schedule (#305), so this is the ordinary
        // renewal: booked and invoiced ahead, cancelled before it starts.
        seed({ CancellationMode: 'EndOfTerm', CancellationRefundMode: 'NoRefund' });
        mocks.schedules.set(L2, [{ Status: 'Invoiced', DocumentNumber: 'INV-1' }]);
        const { out, rec } = await cancel({ RequestDate: '2026-12-10' });

        expect(out.Success, out.Message).toBe(true);
        expect(rec.orders).toEqual([]);
        expect(rec.terms.get(T2)?.Status).toBe('Canceled');
        expect(out.TotalRefundAmount).toBe(0);
    });

    it('a NoRefund renewal not invoiced yet is reversed in full, as an order-line return is', async () => {
        // Nothing was invoiced, so there is nothing to keep; the reversal withdraws the instalment.
        seed({ CancellationMode: 'EndOfTerm', CancellationRefundMode: 'NoRefund' });
        mocks.schedules.set(L2, [{ Status: 'Scheduled', DocumentNumber: null }]);
        const { out, rec } = await cancel({ RequestDate: '2026-12-10' });

        expect(out.Success, out.Message).toBe(true);
        expect(rec.tx).toEqual(['begin', 'commit']);
        expect(rec.orders[0].Lines).toHaveLength(1);
        const [later] = rec.orders[0].Lines;
        expect([later.ReversesOrderLineID, later.Quantity]).toEqual([L2, -1]);
        expect(day(later.ServicePeriodStart)).toBe('2027-01-01');
        expect(day(later.ServicePeriodEnd)).toBe('2027-12-31');
        expect(rec.orders[0].ReversesOrderHeaderID).toBe('oh-2');
        expect(rec.terms.get(T2)?.Status).toBe('Canceled');
        expect(out.TotalRefundAmount).toBe(1300);
    });

    it('refuses a partly invoiced NoRefund later term before writing anything (#560)', async () => {
        seed({ CancellationMode: 'EndOfTerm', CancellationRefundMode: 'NoRefund' });
        mocks.schedules.set(L2, [
            { Status: 'Invoiced', DocumentNumber: 'INV-1' },
            { Status: 'Scheduled', DocumentNumber: null },
        ]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01', Preview: true });

        expect(out.Success).toBe(false);
        expect(out.Message).toMatch(/Term 2 has been partly invoiced/);
        expect(rec.tx).toEqual([]);
        expect(rec.orders).toEqual([]);
    });

    it('a later term the type refunds is reversed in full even when invoiced', async () => {
        seed(PRORATE_NOW);
        mocks.schedules.set(L2, [{ Status: 'Invoiced', DocumentNumber: 'INV-1' }]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01' });

        expect(out.Success, out.Message).toBe(true);
        expect(rec.orders[0].Lines.map((l) => [l.ReversesOrderLineID, l.Quantity])).toContainEqual([L2, -1]);
    });

    it('part of a term on an instalment-billed order still refuses the whole cancel and rolls back', async () => {
        seed(PRORATE_NOW);
        mocks.schedules.set(L1, [{ Status: 'Scheduled', DocumentNumber: null }]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01' });

        expect(out.Success).toBe(false);
        expect(out.Message).toMatch(/Term 1 was sold on order ORD-0002, which is billed by instalment/);
        expect(rec.tx).toEqual(['begin', 'rollback']);
        expect(rec.orders).toEqual([]);
        expect(rec.terms.size).toBe(0);
    });

    it('points the reversal order at the order that sold the first reversed term', async () => {
        seed(PRORATE_NOW);
        const { rec } = await cancel({ RequestDate: '2026-07-01' });

        expect(rec.orders[0].ReversesOrderHeaderID).toBe('oh-1');
    });

    it('with no later term, behaves as before: one line, one term stamped', async () => {
        seed(PRORATE_NOW, [T1]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01' });

        expect(out.Success, out.Message).toBe(true);
        expect(out.LaterTerms).toEqual([]);
        expect(rec.orders[0].Lines).toHaveLength(1);
        expect([...rec.terms.keys()]).toEqual([T1]);
    });
});

describe('a timing chosen at cancellation', () => {
    /** An annual rolling type: ride the term out, no refund, 30 days' grace. */
    const ROLLING = { CancellationMode: 'EndOfTerm', CancellationRefundMode: 'NoRefund', GracePeriodDays: 30 };

    beforeEach(() => {
        mocks.rows.clear();
        mocks.schedules.clear();
    });

    it('Immediate ends the subscription on the request day, with no grace and nothing reversed', async () => {
        seed(ROLLING, [T1]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate' });

        expect(out.Success, out.Message).toBe(true);
        expect(out.Decision?.EffectiveDate.slice(0, 10)).toBe('2026-07-01');
        expect(out.Decision?.AccessThroughDate.slice(0, 10)).toBe('2026-07-01');
        expect(rec.terms.get(T1)?.Status).toBe('Canceled');
        expect(rec.orders).toEqual([]);
        expect(JSON.parse(String(rec.events[0].EventData)).Timing).toBe('Immediate');
    });

    it('Immediate on a term not invoiced yet reverses what it has not delivered (golive #384)', async () => {
        seed(ROLLING, [T1]);
        mocks.schedules.set(L1, [{ Status: 'Scheduled', DocumentNumber: null }]);
        const { out, rec } = await cancel({ RequestDate: '2025-12-15', Timing: 'Immediate' });

        expect(out.Success, out.Message).toBe(true);
        expect(rec.orders[0].Lines).toHaveLength(1);
        const [line] = rec.orders[0].Lines;
        expect([line.ReversesOrderLineID, line.Quantity]).toEqual([L1, -1]);
        expect(out.TotalRefundAmount).toBe(1200);
        expect(rec.terms.get(T1)?.Status).toBe('Canceled');
    });

    it('Immediate on a partly invoiced term refuses before writing anything (golive #384)', async () => {
        seed(ROLLING, [T1]);
        mocks.schedules.set(L1, [
            { Status: 'Invoiced', DocumentNumber: 'INV-1' },
            { Status: 'Scheduled', DocumentNumber: null },
        ]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate' });

        expect(out.Success).toBe(false);
        expect(out.Message).toMatch(/Term 1 has been partly invoiced/);
        expect(rec.tx).toEqual([]);
        expect(rec.orders).toEqual([]);
    });

    describe('on an order with no payment schedule (golive #384, g384.4)', () => {
        const ORDER = '7c9e6679-7425-40de-944b-e07fc1f90ae7';
        const COMPANY = '9b2f1c4e-5a3d-4e8f-b6a7-1c2d3e4f5a6b';
        const RAIL_TYPE = '0f8fad5b-d9cb-469f-a165-70867728950e';
        const unscheduled = (opts: { paid?: number; sent?: boolean; rail?: boolean }) => {
            seed(ROLLING, [T1]);
            mocks.origins.set(L1, { OrderHeaderID: ORDER });
            mocks.rows.set('Order Headers', [{ ID: ORDER, CompanyID: COMPANY, AmountPaid: opts.paid ?? 0 }]);
            mocks.rows.set('External Invoices', opts.sent ? [{ ID: 'ei-1' }] : []);
            mocks.rows.set('Payment Provider Types', [{ ID: RAIL_TYPE, Code: 'BillCom' }]);
            mocks.rows.set('Payment Providers', opts.rail === false ? [] : [{ ID: 'pp-1' }]);
        };
        beforeEach(() => mocks.origins.clear());

        it('queued for the rail and not sent: an immediate cancel reverses the term', async () => {
            unscheduled({});
            const { out, rec } = await cancel({ RequestDate: '2025-12-15', Timing: 'Immediate' });
            expect(out.Success, out.Message).toBe(true);
            expect(rec.orders[0].Lines).toHaveLength(1);
            expect(out.TotalRefundAmount).toBe(1200);
        });

        it.each([
            ['sent on the rail', { sent: true }],
            ['paid', { paid: 100 }],
            ['on a company with no rail', { rail: false }],
        ])('%s: invoiced, so nothing is reversed', async (_, opts) => {
            unscheduled(opts);
            const { out, rec } = await cancel({ RequestDate: '2025-12-15', Timing: 'Immediate' });
            expect(out.Success, out.Message).toBe(true);
            expect(rec.orders).toEqual([]);
            expect(rec.terms.get(T1)?.Status).toBe('Canceled');
        });
    });

    describe('revenue kept on a term cut short is recognised when coverage ends (golive #380, g380.3)', () => {
        const TYPE = '5e1f0000-0000-4000-8000-0000000000a1';
        const entry = (id: string, date: string, extra: Record<string, unknown> = {}) => ({
            ID: id, EntryNumber: `JE-${date}`, EffectiveDate: date, Status: 'Pending', JournalEntryBatchID: null,
            ReversesJournalEntryID: null, ReversedByJournalEntryID: null, LinkedRecordID: L1, ...extra,
        });
        const JULY = '00000000-0000-4000-8000-000000000007';
        const AUG = '00000000-0000-4000-8000-000000000008';
        const SEP = '00000000-0000-4000-8000-000000000009';
        const seedRecognition = (sepExtra: Record<string, unknown> = {}) => {
            seed(ROLLING, [T1]);
            mocks.rows.set('Journal Entry Types', [{ ID: TYPE }]);
            mocks.rows.set('Journal Entries', [entry(JULY, '2026-06-30'), entry(AUG, '2026-08-31'), entry(SEP, '2026-09-30', sepExtra)]);
            mocks.rows.set('Journal Entry Lines', []);
        };
        beforeEach(() => {
            redates.length = 0;
            redateRefusal = null;
        });

        it('moves the pending entries after the cancellation date to it, and says so', async () => {
            seedRecognition();
            const { out, rec } = await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate' });
            expect(out.Success, out.Message).toBe(true);
            expect(rec.orders).toEqual([]);
            expect(redates).toEqual([{ EffectiveDate: '2026-07-01', JournalEntryIDs: [AUG, SEP] }]);
            expect(out.Message).toMatch(/2 recognition entries still to come move to 2026-07-01/);
        });

        it('leaves an entry already batched where it is, and names it', async () => {
            seedRecognition({ Status: 'Batched', JournalEntryBatchID: 'b-1' });
            const { out } = await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate' });
            expect(redates).toEqual([{ EffectiveDate: '2026-07-01', JournalEntryIDs: [AUG] }]);
            expect(out.Message).toMatch(/1 later recognition entry has already been batched or posted/);
        });

        it('a preview describes the move and moves nothing', async () => {
            seedRecognition();
            const { out } = await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate', Preview: true });
            expect(out.Message).toMatch(/move to 2026-07-01/);
            expect(redates).toEqual([]);
        });

        it('a refusal from accounting keeps the cancel and says the entries stay', async () => {
            seedRecognition();
            redateRefusal = 'The books are closed through 2026-07-31.';
            const { out, rec } = await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate' });
            expect(out.Success, out.Message).toBe(true);
            expect(rec.tx).toEqual(['begin', 'commit']);
            expect(out.Message).toMatch(/could not be moved \(The books are closed through 2026-07-31\.\); they stay on their dates/);
        });

        it('a term whose money is reversed moves nothing', async () => {
            seedRecognition();
            mocks.rows.set('Subscription Types', [{ ...mocks.rows.get('Subscription Types')![0], CancellationRefundMode: 'ProrateUnused' }]);
            await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate' });
            expect(redates).toEqual([]);
        });
    });

    it('EndOfTerm ends access on the term\'s last day without the type\'s grace, and the event records the choice', async () => {
        seed({ ...ROLLING, CancellationMode: 'Immediate' }, [T1]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01', Timing: 'EndOfTerm' });

        expect(out.Success, out.Message).toBe(true);
        expect(out.Decision?.EffectiveDate.slice(0, 10)).toBe('2026-12-31');
        expect(out.Decision?.AccessThroughDate.slice(0, 10)).toBe('2026-12-31');
        expect(rec.terms.get(T1)?.Status).toBe('Completed');
        expect(JSON.parse(String(rec.events[0].EventData)).Timing).toBe('EndOfTerm');
    });

    it('Immediate with a renewal booked behind it cancels both and reverses the renewal in full', async () => {
        seed(ROLLING);
        mocks.schedules.set(L2, [{ Status: 'Scheduled', DocumentNumber: null }]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate' });

        expect(out.Success, out.Message).toBe(true);
        expect(out.Decision?.AccessThroughDate.slice(0, 10)).toBe('2026-07-01');
        expect(rec.terms.get(T1)?.Status).toBe('Canceled');
        expect(rec.terms.get(T2)?.Status).toBe('Canceled');
        expect(rec.orders[0].Lines.map((l) => [l.ReversesOrderLineID, l.Quantity])).toEqual([[L2, -1]]);
    });

    it('EndOfTerm with a renewal booked behind it completes the term and cancels the renewal', async () => {
        seed(ROLLING);
        mocks.schedules.set(L2, [{ Status: 'Scheduled', DocumentNumber: null }]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01', Timing: 'EndOfTerm' });

        expect(out.Success, out.Message).toBe(true);
        expect(out.Decision?.AccessThroughDate.slice(0, 10)).toBe('2026-12-31');
        expect(rec.terms.get(T1)?.Status).toBe('Completed');
        expect(rec.terms.get(T2)?.Status).toBe('Canceled');
        expect(rec.orders[0].Lines.map((l) => [l.ReversesOrderLineID, l.Quantity])).toEqual([[L2, -1]]);
    });

    it('without a timing, the type decides and the event says so', async () => {
        seed(ROLLING, [T1]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01' });

        expect(out.Decision?.EffectiveDate.slice(0, 10)).toBe('2026-12-31');
        expect(JSON.parse(String(rec.events[0].EventData)).Timing).toBeNull();
    });

    it('refuses a timing the contract does not name, before writing anything', async () => {
        seed(ROLLING, [T1]);
        const { out, rec } = await cancel({ RequestDate: '2026-07-01', Timing: 'Tomorrow' });

        expect(out.Success).toBe(false);
        expect(out.Message).toMatch(/Timing must be one of Immediate, EndOfTerm/);
        expect(rec.tx).toEqual([]);
    });
});

/**
 * Whether the cancel ends access at once (#987). The operation alone knows the mode it applied, so it decides
 * `EndsNow` and hands it to the grant revocation; "today" is the business day now, not the request day.
 */
describe('the operation tells the grant revocation whether access ends now (#987)', () => {
    const NOW = new Date('2026-07-01T15:00:00Z');
    beforeEach(() => {
        mocks.rows.clear();
        mocks.schedules.clear();
        vi.useFakeTimers({ toFake: ['Date'] });
        vi.setSystemTime(NOW);
        vi.spyOn(BusinessTimeZoneEngine.Instance, 'Config').mockResolvedValue(undefined);
        vi.spyOn(BusinessTimeZoneEngine.Instance, 'Zone', 'get').mockReturnValue('UTC');
        vi.mocked(RevokeGrantsForCanceledSubscription).mockClear();
    });
    afterEach(() => {
        vi.useRealTimers();
        vi.restoreAllMocks();
    });
    const endOf = () => vi.mocked(RevokeGrantsForCanceledSubscription).mock.calls[0][1] as { AccessThroughDate: Date; EndsNow: boolean };

    it('Immediate requested for today: ends now', async () => {
        seed(PRORATE_NOW, [T1]);
        const { out } = await cancel({ RequestDate: '2026-07-01', Timing: 'Immediate' });
        expect(out.Success, out.Message).toBe(true);
        expect(endOf().EndsNow).toBe(true);
    });

    it('Immediate requested for two days from now: NOT now; access runs through that day', async () => {
        seed(PRORATE_NOW, [T1]);
        const { out } = await cancel({ RequestDate: '2026-07-03', Timing: 'Immediate' });
        expect(out.Success, out.Message).toBe(true);
        expect(day(endOf().AccessThroughDate)).toBe('2026-07-03');
        expect(endOf().EndsNow).toBe(false);
    });

    it('no RequestDate: today is the request day, and an Immediate cancel ends now', async () => {
        seed(PRORATE_NOW, [T1]);
        const { out } = await cancel({ Timing: 'Immediate' });
        expect(out.Success, out.Message).toBe(true);
        expect(endOf().EndsNow).toBe(true);
    });

    it('End of term requested for today: not now', async () => {
        seed(PRORATE_NOW, [T1]);
        const { out } = await cancel({ RequestDate: '2026-07-01', Timing: 'EndOfTerm' });
        expect(out.Success, out.Message).toBe(true);
        expect(endOf().EndsNow).toBe(false);
    });
});
