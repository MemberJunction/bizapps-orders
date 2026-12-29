/**
 * RevisedInvoiceNotice — accounting is told to send the revised invoice when the original already went out
 * (golive #221, g221.2).
 *
 * A free extension, a moved or shortened term, or new payment terms changes what the order's invoice says
 * but not what is owed. The invoice is the order rendered, so a reprint already carries the change under the
 * same number, marked revised (`InvoiceBehavior.DescribeRevisions`). What nothing does is send it: an invoice
 * already delivered through the invoicing rail (Bill.com) stays as it went, and resending to a customer is
 * a person's decision. So the acknowledgment task accounting already gets for the approval says so, naming
 * what was sent.
 *
 * A read that fails does not refuse the approval: the note then asks accounting to check instead.
 *
 * CONNECTS TO:
 *   CALLERS: ConcessionAcknowledgment.RaiseConcessionAcknowledgment · TermExtension.RaiseRecutAcknowledgment
 */
import { RunView, type IRunViewProvider } from '@memberjunction/core';
import { EXTERNAL_INVOICE_ENTITY } from './entity-names.js';
import { RequireUUID } from './sql-guards.js';
import type { ApprovalTaskContext } from './ConcessionApprovalTask.js';

/** The concession forms that revise an invoice without changing the amount due. */
export const REVISION_DELIVERY_FORMS: readonly string[] = ['Duration', 'Shift', 'Shorten', 'Terms'];

/** An invoice that went out on the rail, as the note names it. */
export interface SentInvoice {
    DocumentNumber: string;
    PaymentProvider: string | null;
}

const RESEND = 'Send the customer the revised invoice: the same number, marked revised; the amount due has not changed.';

/** The sentence for the task, or null when nothing went out. Pure. */
export function RevisedInvoiceNoteText(sent: readonly SentInvoice[]): string | null {
    if (sent.length === 0) return null;
    const rails = [...new Set(sent.map((s) => s.PaymentProvider).filter((p): p is string => !!p))];
    const via = rails.length ? ` through ${rails.join(' and ')}` : '';
    const numbers = sent.map((s) => s.DocumentNumber).join(', ');
    return `This order's invoice already went out${via} (${numbers}). ${RESEND}`;
}

/** The note for the order's acknowledgment task, or null when no invoice for it went out on the rail. */
export async function RevisedInvoiceNote(orderHeaderID: string, ctx: ApprovalTaskContext): Promise<string | null> {
    try {
        const result = await new RunView(ctx.Provider as unknown as IRunViewProvider).RunView<SentInvoice>(
            {
                EntityName: EXTERNAL_INVOICE_ENTITY,
                ExtraFilter: `OrderHeaderID = '${RequireUUID(orderHeaderID, 'OrderHeaderID')}' AND Status IN ('Sending','Sent')`,
                Fields: ['DocumentNumber', 'PaymentProvider'],
                OrderBy: 'DocumentNumber',
                ResultType: 'simple',
                BypassCache: true,
            },
            ctx.User,
        );
        if (!result.Success) throw new Error(result.ErrorMessage ?? 'unknown error');
        return RevisedInvoiceNoteText(result.Results ?? []);
    } catch {
        return `Check whether this order's invoice already went out through the invoicing rail; if it did, ${RESEND.charAt(0).toLowerCase()}${RESEND.slice(1)}`;
    }
}

/** `description`, with the note appended when there is one. */
export async function WithRevisedInvoiceNote(description: string, orderHeaderID: string, ctx: ApprovalTaskContext): Promise<string> {
    const note = await RevisedInvoiceNote(orderHeaderID, ctx);
    return note ? `${description} ${note}` : description;
}
