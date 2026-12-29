/**
 * Clears `ExpectedPaymentDate` metadata on OrderHeader and OrderHeaderPaymentSchedule rows
 * once their balance reaches zero on payment capture (golive #565).
 *
 * Runs inside the PaymentHeader capture transaction right after the database rollup triggers
 * update `AmountPaid` and `Balance`. Covers both explicitly linked schedule lines and unnamed
 * payment lines that settle installments FIFO via `spRecalcOrderHeaderPaymentSchedule`.
 * Safely no-ops if the columns have not yet been migrated into the entity metadata.
 */
import {
    type IMetadataProvider,
    type IRunViewProvider,
    RunView,
    type UserInfo,
} from '@memberjunction/core';
import { ORDER_HEADER_ENTITY } from './entity-names.js';
import { RequireUUIDs } from './sql-guards.js';

const PAYMENT_SCHEDULE_ENTITY = 'MJ_BizApps_Orders: Order Header Payment Schedules';
const EXPECTED_DATE_FIELD = 'ExpectedPaymentDate';

function entityHasExpectedPaymentDate(provider: IMetadataProvider, entityName: string): boolean {
    const entity = typeof provider.EntityByName === 'function'
        ? provider.EntityByName(entityName)
        : (provider.Entities ?? []).find((e) => e.Name === entityName);
    if (!entity) return false;
    return (entity.Fields ?? []).some((f) => f.Name === EXPECTED_DATE_FIELD);
}

function isPostgres(provider: IMetadataProvider): boolean {
    const key = String((provider as unknown as { PlatformKey?: string })?.PlatformKey ?? '').toLowerCase();
    return key === 'postgresql' || key === 'postgres';
}

function buildClearSql(table: 'OrderHeader' | 'OrderHeaderPaymentSchedule', safeIds: string, pg: boolean): string {
    if (pg) {
        return `
            UPDATE __mj_BizAppsOrders."${table}"
            SET "ExpectedPaymentDate" = NULL,
                "ExpectedPaymentSource" = NULL,
                "ExpectedPaymentNote" = NULL
            WHERE "ID" IN (${safeIds})
              AND "Balance" <= 0
        `;
    }
    return `
        UPDATE [__mj_BizAppsOrders].[${table}]
        SET [ExpectedPaymentDate] = NULL,
            [ExpectedPaymentSource] = NULL,
            [ExpectedPaymentNote] = NULL
        WHERE [ID] IN (${safeIds})
          AND [Balance] <= 0
    `;
}

/**
 * Clears `ExpectedPaymentDate*` columns on any touched OrderHeader or OrderHeaderPaymentSchedule
 * whose remaining `Balance` is `<= 0` (including installments settled FIFO by unnamed payments).
 */
export async function ClearExpectedPaymentDatesWhenPaid(
    input: {
        OrderHeaderIDs: ReadonlyArray<string>;
        PaymentScheduleIDs: ReadonlyArray<string>;
    },
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<{ ClearedOrders: number; ClearedInstallments: number }> {
    const db = provider as unknown as { ExecuteSQL?: (sql: string) => Promise<unknown> };
    if (typeof db.ExecuteSQL !== 'function') {
        return { ClearedOrders: 0, ClearedInstallments: 0 };
    }

    const orderIds = input.OrderHeaderIDs.length > 0
        ? [...new Set(RequireUUIDs([...input.OrderHeaderIDs], 'OrderHeaderIDs').map((id) => id.toLowerCase()))]
        : [];
    const scheduleIds = input.PaymentScheduleIDs.length > 0
        ? [...new Set(RequireUUIDs([...input.PaymentScheduleIDs], 'PaymentScheduleIDs').map((id) => id.toLowerCase()))]
        : [];

    let clearedOrders = 0;
    let clearedInstallments = 0;
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const pg = isPostgres(provider);

    if (orderIds.length > 0 && entityHasExpectedPaymentDate(provider, ORDER_HEADER_ENTITY)) {
        const inList = orderIds.map((id) => `'${id}'`).join(',');
        const res = await rv.RunView<{
            ID: string;
            Balance: number | null;
            ExpectedPaymentDate: Date | string | null;
            ExpectedPaymentSource?: string | null;
            ExpectedPaymentNote?: string | null;
        }>(
            {
                EntityName: ORDER_HEADER_ENTITY,
                ExtraFilter: `ID IN (${inList}) AND Balance <= 0 AND (ExpectedPaymentDate IS NOT NULL OR ExpectedPaymentSource IS NOT NULL OR ExpectedPaymentNote IS NOT NULL)`,
                Fields: ['ID', 'Balance', 'ExpectedPaymentDate', 'ExpectedPaymentSource', 'ExpectedPaymentNote'],
                ResultType: 'simple',
                IgnoreMaxRows: true,
                BypassCache: true,
            },
            user,
        );
        if (!res.Success) {
            throw new Error(`ClearExpectedPaymentDatesWhenPaid: OrderHeader lookup failed: ${res.ErrorMessage ?? 'unknown error'}`);
        }
        const toClear = (res.Results ?? [])
            .filter((r) => Number(r.Balance ?? 0) <= 0 && (r.ExpectedPaymentDate != null || r.ExpectedPaymentSource != null || r.ExpectedPaymentNote != null))
            .map((r) => r.ID.toLowerCase());
        if (toClear.length > 0) {
            const safeIds = RequireUUIDs(toClear, 'ClearedOrderHeaderIDs').map((id) => `'${id}'`).join(',');
            await db.ExecuteSQL(buildClearSql('OrderHeader', safeIds, pg));
            clearedOrders = toClear.length;
        }
    }

    // Check installments by both explicit PaymentScheduleIDs AND touched OrderHeaderIDs so unnamed
    // payments that settle installments FIFO also clear their ExpectedPaymentDate (#565).
    if ((scheduleIds.length > 0 || orderIds.length > 0) && entityHasExpectedPaymentDate(provider, PAYMENT_SCHEDULE_ENTITY)) {
        const clauses: string[] = [];
        if (scheduleIds.length > 0) {
            clauses.push(`ID IN (${scheduleIds.map((id) => `'${id}'`).join(',')})`);
        }
        if (orderIds.length > 0) {
            clauses.push(`OrderHeaderID IN (${orderIds.map((id) => `'${id}'`).join(',')})`);
        }
        const res = await rv.RunView<{
            ID: string;
            Balance: number | null;
            ExpectedPaymentDate: Date | string | null;
            ExpectedPaymentSource?: string | null;
            ExpectedPaymentNote?: string | null;
        }>(
            {
                EntityName: PAYMENT_SCHEDULE_ENTITY,
                ExtraFilter: `(${clauses.join(' OR ')}) AND Balance <= 0 AND (ExpectedPaymentDate IS NOT NULL OR ExpectedPaymentSource IS NOT NULL OR ExpectedPaymentNote IS NOT NULL)`,
                Fields: ['ID', 'Balance', 'ExpectedPaymentDate', 'ExpectedPaymentSource', 'ExpectedPaymentNote'],
                ResultType: 'simple',
                IgnoreMaxRows: true,
                BypassCache: true,
            },
            user,
        );
        if (!res.Success) {
            throw new Error(`ClearExpectedPaymentDatesWhenPaid: OrderHeaderPaymentSchedule lookup failed: ${res.ErrorMessage ?? 'unknown error'}`);
        }
        const toClear = [
            ...new Set(
                (res.Results ?? [])
                    .filter((r) => Number(r.Balance ?? 0) <= 0 && (r.ExpectedPaymentDate != null || r.ExpectedPaymentSource != null || r.ExpectedPaymentNote != null))
                    .map((r) => r.ID.toLowerCase()),
            ),
        ];
        if (toClear.length > 0) {
            const safeIds = RequireUUIDs(toClear, 'ClearedPaymentScheduleIDs').map((id) => `'${id}'`).join(',');
            await db.ExecuteSQL(buildClearSql('OrderHeaderPaymentSchedule', safeIds, pg));
            clearedInstallments = toClear.length;
        }
    }

    return { ClearedOrders: clearedOrders, ClearedInstallments: clearedInstallments };
}
