import { describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { WithPaymentIntentRowLock } from '../paymentIntentRowLock.js';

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
});
