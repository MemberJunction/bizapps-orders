/**
 * @fileoverview Client-safe remote operation contract for `Orders.WriteOffReceivable` (bc-aidp-next-golive#496).
 *
 * Writes off an uncollectible receivable on a confirmed order (or one installment of its payment
 * schedule): debits the configurable Bad Debt Expense GL account, credits Accounts Receivable,
 * posts the balancing journal entry, marks affected schedule rows `WrittenOff`, and reduces the
 * order's open balance so it drops off the overdue worklist.
 *
 * @module @mj-biz-apps/orders-entities
 */
import { BaseRemotableOperation } from '@memberjunction/core';

export interface OrdersWriteOffReceivableInput {
    /** The confirmed order whose open receivable is being written off. */
    OrderHeaderID: string;
    /** Optional specific payment schedule installment to write off. When omitted, applies to the order's open balance. */
    OrderHeaderPaymentScheduleID?: string | null;
    /**
     * Optional partial write-off amount (> 0 and <= open balance). When omitted, writes off the full
     * remaining open balance of the order (or of the named installment).
     */
    Amount?: number | null;
    /** Required business reason recorded on the journal entry and order audit notes. */
    Reason: string;
    /** Optional accounting date (`YYYY-MM-DD`); defaults to the business day (`Today`). */
    WriteOffDate?: string | null;
    /**
     * Optional explicit Bad Debt Expense GL account UUID. When omitted, resolves via
     * `GLAccountResolver` using `OrdersSettings.BadDebtExpenseGLRole` (default `'Bad Debt Expense'`).
     */
    BadDebtExpenseGLAccountID?: string | null;
    /** When true, validates permissions, amounts, and GL accounts without posting or mutating. */
    Preview?: boolean;
}

export type OrdersWriteOffReceivableResultCode =
    | 'WRITTEN_OFF'
    | 'PREVIEWED'
    | 'NOT_FOUND'
    | 'INVALID_STATUS'
    | 'NO_OPEN_BALANCE'
    | 'INVALID_AMOUNT'
    | 'FORBIDDEN'
    | 'GL_ACCOUNT_MISSING'
    | 'JE_FAILED'
    | 'ERROR';

export interface OrdersWriteOffReceivableOutput {
    Success: boolean;
    ResultCode: OrdersWriteOffReceivableResultCode;
    Message: string;
    OrderHeaderID?: string | null;
    OrderNumber?: string | null;
    WrittenOffAmount?: number;
    RemainingBalance?: number;
    WriteOffDate?: string | null;
    JournalEntryID?: string | null;
    BadDebtExpenseGLAccountID?: string | null;
    AccountsReceivableGLAccountID?: string | null;
    WrittenOffScheduleIDs?: string[];
}

/**
 * `Orders.WriteOffReceivable` — write off an uncollectible receivable (full or partial, order or installment).
 */
export class OrdersWriteOffReceivableOperation extends BaseRemotableOperation<
    OrdersWriteOffReceivableInput,
    OrdersWriteOffReceivableOutput
> {
    public readonly OperationKey = 'Orders.WriteOffReceivable';
    public readonly ExecutionMode = 'Sync' as const;
    public readonly RequiredScope = 'orders:write';
    public readonly RequiresSystemUser = false;
}
