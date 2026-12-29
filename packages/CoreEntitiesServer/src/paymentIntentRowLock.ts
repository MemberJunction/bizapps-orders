/**
 * Row-level serialization for concurrent `PaymentIntent` writers (#943).
 *
 * Both the checkout page (`CheckoutSessionService.refreshIntentFromGateway` and
 * `CheckoutSessionService.applySettledPaymentToOrder`) and the payment webhook
 * (`PaymentWebhookHandler.applyEvent`) read-modify-write the same `PaymentIntent` row.
 * MJ's `Save()` writes every updatable column, so an unlocked re-read still loses concurrent
 * updates. Wrapping the short DB read-modify-write (never the network call) in a transaction that
 * takes a row lock (`UPDLOCK, ROWLOCK` on SQL Server; `FOR UPDATE` on PostgreSQL) serializes both
 * writers cleanly.
 */
import type { DatabaseProviderBase, IMetadataProvider, UserInfo } from '@memberjunction/core';
import { RequireUUID } from './sql-guards.js';

type SqlCapableProvider = DatabaseProviderBase & {
    PlatformKey?: string;
    ExecuteSQL?: <T = unknown>(sql: string, params?: unknown[], options?: unknown, user?: UserInfo) => Promise<T[]>;
};

/**
 * Run `work` inside a transaction holding an exclusive row lock on `PaymentIntent(paymentIntentID)`.
 * Falls back to calling `work()` directly when `provider` is a test double without SQL/transaction support.
 */
export async function WithPaymentIntentRowLock<T>(
    paymentIntentID: string,
    provider: IMetadataProvider,
    user: UserInfo | undefined,
    work: () => Promise<T>,
): Promise<T> {
    const db = provider as unknown as SqlCapableProvider;
    const canTransact =
        typeof db.BeginTransaction === 'function' &&
        typeof db.CommitTransaction === 'function' &&
        typeof db.RollbackTransaction === 'function' &&
        typeof db.ExecuteSQL === 'function';

    if (!canTransact) {
        return work();
    }

    const id = RequireUUID(paymentIntentID, 'PaymentIntentID');

    const isPg = db.PlatformKey === 'postgresql';
    const lockSql = isPg
        ? `SELECT "ID" FROM "__mj_BizAppsOrders"."PaymentIntent" WHERE "ID" = $1 FOR UPDATE`
        : `SELECT [ID] FROM [__mj_BizAppsOrders].[PaymentIntent] WITH (UPDLOCK, ROWLOCK) WHERE [ID] = @p0`;

    await db.BeginTransaction();
    try {
        await db.ExecuteSQL!(lockSql, [id], undefined, user);
        const result = await work();
        await db.CommitTransaction();
        return result;
    } catch (err) {
        try {
            await db.RollbackTransaction();
        } catch {
            // Preserve the original error if rollback also fails.
        }
        throw err;
    }
}
