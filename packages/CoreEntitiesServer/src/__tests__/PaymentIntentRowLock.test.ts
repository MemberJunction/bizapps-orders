import { describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { mjBizAppsOrdersPaymentIntentEntity } from '@mj-biz-apps/orders-entities';
import { WithPaymentIntentRowLock } from '../paymentIntentRowLock.js';
import { CheckoutSessionService } from '../CheckoutSessionService.js';

const INTENT_ID = '11111111-1111-4111-8111-111111111111';
const USER = { ID: '22222222-2222-4222-8222-222222222222' } as UserInfo;

describe('WithPaymentIntentRowLock (#943)', () => {
    it('acquires UPDLOCK, ROWLOCK inside a transaction on SQL Server and commits', async () => {
        const calls: string[] = [];
        const provider = {
            PlatformKey: 'sqlserver',
            BeginTransaction: vi.fn(async () => void calls.push('begin')),
            ExecuteSQL: vi.fn(async (sql: string) => {
                calls.push(`sql:${sql}`);
                return [];
            }),
            CommitTransaction: vi.fn(async () => void calls.push('commit')),
            RollbackTransaction: vi.fn(async () => void calls.push('rollback')),
        } as unknown as IMetadataProvider;

        const out = await WithPaymentIntentRowLock(INTENT_ID, provider, USER, async () => {
            calls.push('work');
            return 'done';
        });

        expect(out).toBe('done');
        expect(calls[0]).toBe('begin');
        expect(calls[1]).toContain('WITH (UPDLOCK, ROWLOCK)');
        expect(calls[2]).toBe('work');
        expect(calls[3]).toBe('commit');
    });

    it('acquires FOR UPDATE inside a transaction on PostgreSQL and rolls back on failure', async () => {
        const calls: string[] = [];
        const provider = {
            PlatformKey: 'postgresql',
            BeginTransaction: vi.fn(async () => void calls.push('begin')),
            ExecuteSQL: vi.fn(async (sql: string) => {
                calls.push(`sql:${sql}`);
                return [];
            }),
            CommitTransaction: vi.fn(async () => void calls.push('commit')),
            RollbackTransaction: vi.fn(async () => void calls.push('rollback')),
        } as unknown as IMetadataProvider;

        await expect(
            WithPaymentIntentRowLock(INTENT_ID, provider, USER, async () => {
                throw new Error('boom');
            }),
        ).rejects.toThrow('boom');

        expect(calls[0]).toBe('begin');
        expect(calls[1]).toContain('FOR UPDATE');
        expect(calls[2]).toBe('rollback');
    });

    it('falls back cleanly when the provider has no SQL transaction methods (test doubles)', async () => {
        const provider = {} as unknown as IMetadataProvider;
        const out = await WithPaymentIntentRowLock(INTENT_ID, provider, USER, async () => 42);
        expect(out).toBe(42);
    });

    it('CheckoutSessionService.withLockedIntent runs the row lock on an isolated provider, never the shared provider (#927, #943)', async () => {
        const calls: string[] = [];
        const isolatedEntity = { ID: INTENT_ID, _isolated: true } as unknown as mjBizAppsOrdersPaymentIntentEntity;
        const isolatedProvider = {
            PlatformKey: 'sqlserver',
            BeginTransaction: vi.fn(async () => void calls.push('isolated:begin')),
            ExecuteSQL: vi.fn(async (sql: string) => {
                calls.push(`isolated:sql:${sql}`);
                return [];
            }),
            CommitTransaction: vi.fn(async () => void calls.push('isolated:commit')),
            RollbackTransaction: vi.fn(async () => void calls.push('isolated:rollback')),
            GetEntityObject: vi.fn(async () => {
                calls.push('isolated:getEntity');
                return isolatedEntity;
            }),
            ReleaseIndependentInstance: vi.fn(async () => void calls.push('isolated:release')),
        };
        const sharedProvider = {
            PlatformKey: 'sqlserver',
            BeginTransaction: vi.fn(async () => void calls.push('shared:begin')),
            ExecuteSQL: vi.fn(async () => []),
            CommitTransaction: vi.fn(async () => {}),
            RollbackTransaction: vi.fn(async () => {}),
            CreateIndependentInstance: vi.fn(async () => {
                calls.push('shared:createIsolated');
                return isolatedProvider;
            }),
        } as unknown as IMetadataProvider;

        const sharedIntent = {
            ID: INTENT_ID,
            ProviderToUse: sharedProvider,
        } as unknown as mjBizAppsOrdersPaymentIntentEntity;

        const withLockedIntent = (
            CheckoutSessionService as unknown as {
                withLockedIntent: <T>(
                    intent: mjBizAppsOrdersPaymentIntentEntity,
                    user: UserInfo | undefined,
                    work: (locked: mjBizAppsOrdersPaymentIntentEntity) => Promise<T>,
                ) => Promise<T>;
            }
        ).withLockedIntent.bind(CheckoutSessionService);

        let receivedIntent: mjBizAppsOrdersPaymentIntentEntity | null = null;
        const result = await withLockedIntent(sharedIntent, USER, async (locked) => {
            receivedIntent = locked;
            calls.push('work');
            return 'ok';
        });

        expect(result).toBe('ok');
        expect(receivedIntent).toBe(isolatedEntity);
        expect(sharedProvider.BeginTransaction).not.toHaveBeenCalled();
        expect(calls).toEqual([
            'shared:createIsolated',
            'isolated:getEntity',
            'isolated:begin',
            expect.stringContaining('WITH (UPDLOCK, ROWLOCK)'),
            'work',
            'isolated:commit',
            'isolated:release',
        ]);
    });
});
