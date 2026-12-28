import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
    schedules: [] as Array<Record<string, unknown>>,
    arAccountID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    badDebtAccountID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
    failBadDebtGL: false,
    jeDrafts: [] as unknown[],
    jeSuccess: true,
    jeID: 'cccccccc-cccc-4ccc-8ccc-cccccccccccc',
    writeOffRoles: ['Orders Finance', 'Finance', 'Administrator'] as string[],
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        LogError: vi.fn(),
        RunView: class {
            RunView = vi.fn().mockImplementation(() =>
                Promise.resolve({ Success: true, Results: mocks.schedules }),
            );
        },
    };
});

vi.mock('../AccountingBridge.js', () => ({
    BuildGLAccountResolver: vi.fn().mockResolvedValue({
        Resolve: vi.fn().mockImplementation(async (role: string) => {
            if (role === 'Accounts Receivable') return mocks.arAccountID;
            if (mocks.failBadDebtGL) throw new Error(`No GL account linked for role '${role}'`);
            return mocks.badDebtAccountID;
        }),
    }),
    EntityIDFor: vi.fn().mockReturnValue('eeeeeeee-eeee-4eee-8eee-eeeeeeeeeeee'),
    ResolveAccountingOperation: vi.fn().mockImplementation(() => ({
        Execute: vi.fn().mockImplementation(async (payload: { Drafts: unknown[] }) => {
            mocks.jeDrafts.push(...payload.Drafts);
            if (!mocks.jeSuccess) {
                return { Success: true, Output: { Success: false, Errors: [{ Code: 'CLOSED', Message: 'Period closed' }] } };
            }
            return { Success: true, Output: { Success: true, Results: [{ JournalEntryID: mocks.jeID }] } };
        }),
    })),
}));

vi.mock('../OrdersSettings.js', () => ({
    OrdersSettings: {
        get WriteOffRoles() {
            return mocks.writeOffRoles;
        },
        get BadDebtExpenseGLRole() {
            return 'Bad Debt Expense';
        },
    },
}));

vi.mock('../calendar-day.js', () => ({
    CalendarDayOrToday: vi.fn().mockResolvedValue(new Date('2026-12-28T00:00:00.000Z')),
}));

import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { OrdersWriteOffReceivableInput, OrdersWriteOffReceivableOutput } from '@mj-biz-apps/orders-entities';
import { WriteOffReceivableOperation } from '../WriteOffReceivableOperation.js';

const ORDER_ID = '11111111-1111-4111-8111-111111111111';
const SCHED_1 = '22222222-2222-4222-8222-222222222222';
const SCHED_2 = '33333333-3333-4333-8333-333333333333';
const COMPANY_ID = '44444444-4444-4444-8444-444444444444';

function makeUser(roles: string[] = ['Finance']): UserInfo {
    return {
        ID: 'user-1',
        UserRoles: roles.map((Role) => ({ Role })),
    } as unknown as UserInfo;
}

interface OrderState {
    ID: string;
    OrderNumber: string;
    Status: string;
    CompanyID: string;
    Balance: number;
    AmountPaid: number;
    Notes: string | null;
}

function makeWorld(orderOverrides?: Partial<OrderState>) {
    const orderState: OrderState = {
        ID: ORDER_ID,
        OrderNumber: 'ORD-004964',
        Status: 'Confirmed',
        CompanyID: COMPANY_ID,
        Balance: 1000,
        AmountPaid: 0,
        Notes: null,
        ...orderOverrides,
    };
    const sqlCalls: string[] = [];
    const savedOrders: OrderState[] = [];
    const scheduleEntities = new Map<string, Record<string, unknown>>();

    const makeScheduleEntity = (id: string, num: number, status: string, balance: number) => {
        const s = {
            ID: id,
            OrderHeaderID: ORDER_ID,
            InstallmentNumber: num,
            Status: status,
            Balance: balance,
            LatestResult: null,
            saved: false,
            async Load(targetID: string) {
                return targetID.toLowerCase() === id.toLowerCase();
            },
            async Save() {
                s.saved = true;
                return true;
            },
        };
        scheduleEntities.set(id, s);
        return s;
    };

    const s1 = makeScheduleEntity(SCHED_1, 1, 'Invoiced', 600);
    const s2 = makeScheduleEntity(SCHED_2, 2, 'Scheduled', 400);
    mocks.schedules = [s1, s2];

    const provider = {
        ExecuteSQL: vi.fn().mockImplementation(async (sql: string) => {
            sqlCalls.push(sql);
            return [];
        }),
        GetEntityObject: vi.fn().mockImplementation(async (entityName: string) => {
            if (entityName === 'MJ_BizApps_Orders: Order Headers') {
                const entity = {
                    ...orderState,
                    async Load(id: string) {
                        return id.toLowerCase() === orderState.ID.toLowerCase();
                    },
                    async Save() {
                        Object.assign(orderState, { Notes: entity.Notes });
                        savedOrders.push({ ...orderState });
                        return true;
                    },
                };
                return entity;
            }
            if (entityName === 'MJ_BizApps_Orders: Order Header Payment Schedules') {
                const entity = {
                    ID: '',
                    OrderHeaderID: '',
                    InstallmentNumber: 0,
                    Status: '',
                    Balance: 0,
                    async Load(id: string) {
                        const found = scheduleEntities.get(id);
                        if (!found) return false;
                        entity.ID = String(found.ID);
                        entity.OrderHeaderID = String(found.OrderHeaderID);
                        entity.InstallmentNumber = Number(found.InstallmentNumber);
                        entity.Status = String(found.Status);
                        entity.Balance = Number(found.Balance);
                        return true;
                    },
                    async Save() {
                        const found = scheduleEntities.get(entity.ID);
                        if (found) {
                            found.Status = entity.Status;
                            found.saved = true;
                        }
                        return true;
                    },
                };
                return entity;
            }
            throw new Error(`Unexpected entity ${entityName}`);
        }),
    } as unknown as IMetadataProvider;

    return { provider, orderState, sqlCalls, savedOrders, s1, s2 };
}

async function exec(
    input: OrdersWriteOffReceivableInput,
    provider: IMetadataProvider,
    user: UserInfo = makeUser(['Finance']),
): Promise<OrdersWriteOffReceivableOutput> {
    const op = new WriteOffReceivableOperation();
    return (
        op as unknown as {
            InternalExecute(i: OrdersWriteOffReceivableInput, p: IMetadataProvider, u: UserInfo): Promise<OrdersWriteOffReceivableOutput>;
        }
    ).InternalExecute(input, provider, user);
}

beforeEach(() => {
    mocks.schedules = [];
    mocks.failBadDebtGL = false;
    mocks.jeDrafts = [];
    mocks.jeSuccess = true;
    mocks.writeOffRoles = ['Orders Finance', 'Finance', 'Administrator'];
});

describe('Orders.WriteOffReceivable (bc-aidp-next-golive#496)', () => {
    it('rejects callers without a Finance write-off role', async () => {
        const { provider } = makeWorld();
        const out = await exec(
            { OrderHeaderID: ORDER_ID, Reason: 'Customer bankrupt' },
            provider,
            makeUser(['Account Director']),
        );
        expect(out.Success).toBe(false);
        expect(out.ResultCode).toBe('FORBIDDEN');
        expect(mocks.jeDrafts).toHaveLength(0);
    });

    it('supports Preview without posting a JE or mutating records', async () => {
        const { provider, s1, s2, sqlCalls } = makeWorld();
        const out = await exec(
            { OrderHeaderID: ORDER_ID, Reason: 'Uncollectible', Preview: true },
            provider,
        );
        expect(out).toMatchObject({
            Success: true,
            ResultCode: 'PREVIEWED',
            WrittenOffAmount: 1000,
            RemainingBalance: 0,
            BadDebtExpenseGLAccountID: mocks.badDebtAccountID,
            AccountsReceivableGLAccountID: mocks.arAccountID,
            WrittenOffScheduleIDs: [SCHED_1, SCHED_2],
        });
        expect(mocks.jeDrafts).toHaveLength(0);
        expect(s1.Status).toBe('Invoiced');
        expect(s2.Status).toBe('Scheduled');
        expect(sqlCalls).toHaveLength(0);
    });

    it('writes off full order balance, posts balanced JE, marks schedules WrittenOff, and zeros balance', async () => {
        const { provider, orderState, s1, s2, sqlCalls } = makeWorld();
        const out = await exec(
            { OrderHeaderID: ORDER_ID, Reason: 'Bankruptcy court discharge', WriteOffDate: '2026-12-28' },
            provider,
        );
        expect(out).toMatchObject({
            Success: true,
            ResultCode: 'WRITTEN_OFF',
            WrittenOffAmount: 1000,
            RemainingBalance: 0,
            JournalEntryID: mocks.jeID,
            WrittenOffScheduleIDs: [SCHED_1, SCHED_2],
        });
        expect(mocks.jeDrafts).toHaveLength(1);
        const draft = mocks.jeDrafts[0] as { Lines: Array<{ GLAccountID: string; DebitAmount?: number; CreditAmount?: number }> };
        expect(draft.Lines).toEqual([
            expect.objectContaining({ GLAccountID: mocks.badDebtAccountID, DebitAmount: 1000 }),
            expect.objectContaining({ GLAccountID: mocks.arAccountID, CreditAmount: 1000 }),
        ]);
        expect(s1.Status).toBe('WrittenOff');
        expect(s2.Status).toBe('WrittenOff');
        expect(orderState.Notes).toContain('[Write-Off 2026-12-28] 1000.00 — Bankruptcy court discharge');
        expect(sqlCalls[0]).toContain('Balance = 0');
    });

    it('supports partial write-off without marking remaining open installments WrittenOff', async () => {
        const { provider, s1, s2, sqlCalls } = makeWorld();
        const out = await exec(
            { OrderHeaderID: ORDER_ID, Amount: 250, Reason: 'Settlement discount' },
            provider,
        );
        expect(out).toMatchObject({
            Success: true,
            ResultCode: 'WRITTEN_OFF',
            WrittenOffAmount: 250,
            RemainingBalance: 750,
            WrittenOffScheduleIDs: [],
        });
        expect(s1.Status).toBe('Invoiced');
        expect(s2.Status).toBe('Scheduled');
        expect(sqlCalls[0]).toContain('Balance = 750');
    });

    it('supports writing off a single installment', async () => {
        const { provider, s1, s2 } = makeWorld();
        const out = await exec(
            { OrderHeaderID: ORDER_ID, OrderHeaderPaymentScheduleID: SCHED_1, Reason: 'Installment #1 uncollectible' },
            provider,
        );
        expect(out).toMatchObject({
            Success: true,
            ResultCode: 'WRITTEN_OFF',
            WrittenOffAmount: 600,
            RemainingBalance: 400,
            WrittenOffScheduleIDs: [SCHED_1],
        });
        expect(s1.Status).toBe('WrittenOff');
        expect(s2.Status).toBe('Scheduled');
    });

    it('refuses non-Confirmed orders and amounts exceeding balance', async () => {
        const { provider: draftProvider } = makeWorld({ Status: 'Draft' });
        const r1 = await exec({ OrderHeaderID: ORDER_ID, Reason: 'Bad' }, draftProvider);
        expect(r1.ResultCode).toBe('INVALID_STATUS');

        const { provider } = makeWorld({ Balance: 500 });
        const r2 = await exec({ OrderHeaderID: ORDER_ID, Amount: 600, Reason: 'Too much' }, provider);
        expect(r2.ResultCode).toBe('INVALID_AMOUNT');
    });

    it('returns GL_ACCOUNT_MISSING when Bad Debt Expense GL account is not linked', async () => {
        mocks.failBadDebtGL = true;
        const { provider } = makeWorld();
        const out = await exec({ OrderHeaderID: ORDER_ID, Reason: 'Uncollectible' }, provider);
        expect(out.Success).toBe(false);
        expect(out.ResultCode).toBe('GL_ACCOUNT_MISSING');
        expect(mocks.jeDrafts).toHaveLength(0);
    });
});
