import { describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { ClearExpectedPaymentDatesWhenPaid } from '../ExpectedPaymentDateClearing.js';
import { SelectedRenewalRefusal } from '../SpawnRenewalsOperation.js';
import { SubscriptionEntityServer } from '../SubscriptionEntityServer.js';

const USER = { ID: 'u-1' } as unknown as UserInfo;
const ORDER_PAID = '11111111-1111-4111-8111-111111111111';
const ORDER_OPEN = '22222222-2222-4222-8222-222222222222';
const SCHED_PAID = '33333333-3333-4333-8333-333333333333';

describe('ExpectedPaymentDateClearing (#565)', () => {
    it('clears ExpectedPaymentDate columns only on orders and installments whose balance is <= 0', async () => {
        const executeSql = vi.fn().mockResolvedValue([]);
        const provider = {
            EntityByName: (name: string) => ({
                Name: name,
                Fields: [{ Name: 'ExpectedPaymentDate' }],
            }),
            RunView: vi.fn().mockImplementation(async (params: { EntityName: string }) => {
                if (params.EntityName === 'MJ_BizApps_Orders: Order Headers') {
                    return {
                        Success: true,
                        Results: [
                            { ID: ORDER_PAID, Balance: 0, ExpectedPaymentDate: '2026-12-28' },
                            { ID: ORDER_OPEN, Balance: 500, ExpectedPaymentDate: '2026-12-30' },
                        ],
                    };
                }
                return {
                    Success: true,
                    Results: [
                        { ID: SCHED_PAID, Balance: 0, ExpectedPaymentDate: '2026-12-28' },
                    ],
                };
            }),
            ExecuteSQL: executeSql,
        } as unknown as IMetadataProvider;

        const result = await ClearExpectedPaymentDatesWhenPaid(
            { OrderHeaderIDs: [ORDER_PAID, ORDER_OPEN], PaymentScheduleIDs: [SCHED_PAID] },
            provider,
            USER,
        );

        expect(result).toEqual({ ClearedOrders: 1, ClearedInstallments: 1 });
        expect(executeSql).toHaveBeenCalledTimes(2);
        expect(String(executeSql.mock.calls[0][0])).toContain(ORDER_PAID);
        expect(String(executeSql.mock.calls[0][0])).not.toContain(ORDER_OPEN);
        expect(String(executeSql.mock.calls[1][0])).toContain(SCHED_PAID);
    });

    it('clears FIFO-settled installments on unnamed payments via OrderHeaderIDs and quotes PostgreSQL identifiers', async () => {
        const executeSql = vi.fn().mockResolvedValue([]);
        const provider = {
            PlatformKey: 'postgresql',
            EntityByName: (name: string) => ({
                Name: name,
                Fields: [{ Name: 'ExpectedPaymentDate' }],
            }),
            RunView: vi.fn().mockImplementation(async (params: { EntityName: string; ExtraFilter: string }) => {
                if (params.EntityName === 'MJ_BizApps_Orders: Order Header Payment Schedules') {
                    expect(params.ExtraFilter).toContain(`OrderHeaderID IN ('${ORDER_PAID}')`);
                    return {
                        Success: true,
                        Results: [{ ID: SCHED_PAID, Balance: 0, ExpectedPaymentDate: '2026-12-28' }],
                    };
                }
                return { Success: true, Results: [] };
            }),
            ExecuteSQL: executeSql,
        } as unknown as IMetadataProvider;

        const result = await ClearExpectedPaymentDatesWhenPaid(
            { OrderHeaderIDs: [ORDER_PAID], PaymentScheduleIDs: [] },
            provider,
            USER,
        );

        expect(result).toEqual({ ClearedOrders: 0, ClearedInstallments: 1 });
        expect(executeSql).toHaveBeenCalledTimes(1);
        expect(String(executeSql.mock.calls[0][0])).toContain('UPDATE __mj_BizAppsOrders."OrderHeaderPaymentSchedule"');
    });

    it('no-ops cleanly when ExpectedPaymentDate column is not present in entity metadata', async () => {
        const executeSql = vi.fn();
        const provider = {
            EntityByName: (name: string) => ({ Name: name, Fields: [{ Name: 'ID' }] }),
            RunView: vi.fn(),
            ExecuteSQL: executeSql,
        } as unknown as IMetadataProvider;

        const result = await ClearExpectedPaymentDatesWhenPaid(
            { OrderHeaderIDs: [ORDER_PAID], PaymentScheduleIDs: [SCHED_PAID] },
            provider,
            USER,
        );

        expect(result).toEqual({ ClearedOrders: 0, ClearedInstallments: 0 });
        expect(executeSql).not.toHaveBeenCalled();
    });

    it('refuses invalid UUID inputs before constructing SQL', async () => {
        const provider = {
            EntityByName: (name: string) => ({ Name: name, Fields: [{ Name: 'ExpectedPaymentDate' }] }),
            RunView: vi.fn(),
            ExecuteSQL: vi.fn(),
        } as unknown as IMetadataProvider;

        await expect(
            ClearExpectedPaymentDatesWhenPaid(
                { OrderHeaderIDs: ["not-a-uuid' OR 1=1 --"], PaymentScheduleIDs: [] },
                provider,
                USER,
            ),
        ).rejects.toThrow();
    });
});

describe('SelectedRenewalRefusal with CancelAtPeriodEnd (#547)', () => {
    it('refuses to place a renewal when CancelAtPeriodEnd is set', () => {
        const refusal = SelectedRenewalRefusal({
            SubscriptionStatus: 'Active',
            TermID: 't-1',
            TermStatus: 'Active',
            CancelAtPeriodEnd: true,
        });
        expect(refusal).toContain('cancel at period end');
    });

    it('allows renewal when CancelAtPeriodEnd is false or absent', () => {
        expect(
            SelectedRenewalRefusal({
                SubscriptionStatus: 'Active',
                TermID: 't-1',
                TermStatus: 'Active',
                CancelAtPeriodEnd: false,
            }),
        ).toBeNull();
    });
});

describe('SubscriptionEntityServer RetainPaymentScheduleOnRenewal default (#554)', () => {
    const CO = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

    function makeSubHost(fieldState: { Value: unknown; NeverSet: boolean }, policyDefault: boolean) {
        const setSpy = vi.fn();
        const provider = {
            EntityByName: () => ({ Fields: [{ Name: 'DefaultRetainPaymentScheduleOnRenewal' }] }),
            RunView: vi.fn().mockResolvedValue({
                Success: true,
                Results: [{ DefaultRetainPaymentScheduleOnRenewal: policyDefault }],
            }),
        };
        const fakeSub = {
            IsSaved: false,
            CompanyID: CO,
            ProviderToUse: provider,
            ContextCurrentUser: USER,
            GetFieldByName: (name: string) => (name === 'RetainPaymentScheduleOnRenewal' ? fieldState : null),
            Set: setSpy,
        };
        return { fakeSub, setSpy };
    }

    it('defaults RetainPaymentScheduleOnRenewal to true when company policy enables it and caller left field unset', async () => {
        const { fakeSub, setSpy } = makeSubHost({ Value: false, NeverSet: true }, true);
        await (SubscriptionEntityServer.prototype as unknown as {
            applyDefaultRetainPaymentScheduleOnCreate: () => Promise<void>;
        }).applyDefaultRetainPaymentScheduleOnCreate.call(fakeSub);
        expect(setSpy).toHaveBeenCalledWith('RetainPaymentScheduleOnRenewal', true);
    });

    it('does not overwrite an explicit false opt-out when caller set RetainPaymentScheduleOnRenewal = false', async () => {
        const { fakeSub, setSpy } = makeSubHost({ Value: false, NeverSet: false }, true);
        await (SubscriptionEntityServer.prototype as unknown as {
            applyDefaultRetainPaymentScheduleOnCreate: () => Promise<void>;
        }).applyDefaultRetainPaymentScheduleOnCreate.call(fakeSub);
        expect(setSpy).not.toHaveBeenCalled();
    });
});
