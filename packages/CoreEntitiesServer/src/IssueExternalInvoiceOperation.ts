/**
 * `Orders.IssueExternalInvoice` — one billing unit, one invoice on the company's AR rail, once.
 *
 * WHAT A BILLING UNIT IS (design §4.1). An order billed as a whole is one unit, sent through the
 * ORDER company's rail whatever company owns each product (golive #311), and is invoiceable at
 * Confirmed; an order billed on a schedule has one unit per row and is invoiceable once
 * `Orders.IssueInstalmentInvoice` has frozen the row's number. For an order with no schedule "locked"
 * and "invoiceable" are the same moment — which is what golive #242 requires.
 *
 * THE SEND IS DECOUPLED FROM BOTH EVENTS (D-B1). Nothing in the confirm transaction or the instalment
 * issue calls this; the sweep and the order form do, and both may call it twice. Idempotency is a
 * unique filtered index on the live unit (`UQ_ExternalInvoice_LiveUnit`), claimed by a `Sending` row
 * BEFORE the rail is called — so a double click fails here, not at Bill.com, and a crash between the
 * rail's create and our commit leaves a visible `Sending` claim rather than an orphaned invoice.
 *
 * WHAT THIS NEVER DOES. It does not move `Balance` or `PaymentStatus`, and it books no journal entry
 * (#146 AC3). Payment is a separate event, captured by the poller.
 *
 * SCHEDULE SUPPORT IS CONDITIONAL. PR #220's `OrderHeaderPaymentSchedule` may not exist on the
 * database yet; when the entity is absent every order is treated as billed as a whole, and naming an
 * instalment is refused with a clear message.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { BaseEntity, BaseRemotableOperation, CompositeKey, LogError, RunView, type IMetadataProvider, type IRunViewProvider, type UserInfo } from '@memberjunction/core';
import { RegisterClass, UUIDsEqual } from '@memberjunction/global';
import { BusinessTimeZoneEngine } from '@mj-biz-apps/common-entities';
import {
    OrdersIssueExternalInvoiceOperation as OrdersIssueExternalInvoiceOperationBase,
    type OrdersIssueExternalInvoiceInput,
    type OrdersIssueExternalInvoiceOutput,
    type OrdersIssueExternalInvoiceResultCode,
    BuildExternalReferenceUrl,
    ParseAddressSnapshot,
    type OrderAddressSnapshot,
} from '@mj-biz-apps/orders-entities';

import type { BaseInvoiceRail, RailCustomerFacts } from './BaseInvoiceRail.js';
import {
    ActiveRoleHolderIDs,
    CreateTaskAssignment,
    CreateTaskLink,
    PERSON_ENTITY as TASK_PERSON_ENTITY,
    requireSubclass,
    TASK_ENTITY,
    TASK_TYPE_ENTITY,
} from './ConcessionApprovalTask.js';
import {
    ADDRESS_ENTITY,
    EXTERNAL_CUSTOMER_ENTITY,
    EXTERNAL_INVOICE_ENTITY,
    INSTALMENT_LINE_ALLOCATION_ENTITY,
    ORDER_HEADER_ENTITY,
    ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY,
    ORGANIZATION_ENTITY,
    PAYMENT_LINE_ENTITY,
    PERSON_ENTITY,
} from './entity-names.js';
import { OrdersSettings } from './OrdersSettings.js';
import { ResolvePersonIDsForUsers } from './person-user-link.js';
import type { mjBizAppsTasksTaskEntity, mjBizAppsTasksTaskTypeEntity } from '@mj-biz-apps/tasks-entities';
import {
    BuildExternalInvoicePayload,
    DecideInvoiceable,
    ExternalInvoiceDate,
    money,
    type BillingUnitKey,
    type ExternalInvoiceStatus,
    type ExternalInvoiceUnitFacts,
} from './ExternalInvoiceBehavior.js';
import { FindInvoiceRailForCompany } from './InvoiceRailResolver.js';
import { CheckRailCallerPermissions, type RailEntityRequirement } from './RailCallerPermission.js';

/** Entity write permissions required before an external invoice send or sweep touches the rail. */
export const ISSUE_EXTERNAL_INVOICE_PERMISSIONS: readonly RailEntityRequirement[] = Object.freeze([
    { EntityName: EXTERNAL_INVOICE_ENTITY, Action: 'Create' },
    { EntityName: EXTERNAL_INVOICE_ENTITY, Action: 'Update' },
    { EntityName: EXTERNAL_CUSTOMER_ENTITY, Action: 'Create' },
]);
import { MAX_DOCUMENT_NUMBER_LENGTH, ReissueDocumentNumber } from './InvoiceBehavior.js';
import { BuildInvoiceDocuments } from './InvoiceBuilder.js';
import { EscapeText, RequireUUID } from './sql-guards.js';
import { CheckRailCustomerName, CheckRailInvoiceNumber, OrganizationCustomerName, PersonCustomerName } from './RailCustomerNameLimit.js';

// ── Rows as RunView returns them ─────────────────────────────────────────────────────────────────

interface OrderRow extends Record<string, unknown> {
    ID: string;
    OrderNumber: string;
    Status: string;
    CompanyID: string;
    BillToOrganizationID: string | null;
    BillToPersonID: string | null;
    BillToOrganization: string | null;
    BillToPerson: string | null;
    BillToAddressID?: string | null;
    BillToAddressSnapshot?: string | null;
    ConfirmedAt: string | Date | null;
    DueDate: string | Date | null;
    ExternalDocumentNumber: string | null;
}

interface ScheduleRow extends Record<string, unknown> {
    ID: string;
    OrderHeaderID: string;
    CompanyID: string;
    InstallmentNumber: number;
    DueDate: string | Date | null;
    Amount: number;
    Status: string;
    DocumentNumber: string | null;
    InvoicedAt: string | Date | null;
    InvoiceText?: string | null;
}

/** An `ExternalInvoice` row, as the operations read it. */
export interface ExternalInvoiceRow extends Record<string, unknown> {
    ID: string;
    PaymentProviderID: string;
    OrderHeaderID: string;
    CompanyID: string;
    OrderHeaderPaymentScheduleID: string | null;
    DocumentNumber: string;
    Amount: number;
    DueDate: string | Date | null;
    Status: ExternalInvoiceStatus;
    ExternalCustomerRef: string | null;
    ExternalInvoiceRef: string | null;
    ExternalTotal: number | null;
    ExternalDueAmount: number | null;
    ExternalStatus: string | null;
    SentAt: string | Date | null;
    LastError: string | null;
}

const iso = (v: string | Date | null | undefined): string | null => (v == null ? null : new Date(v).toISOString());
const isoDate = (v: string | Date | null | undefined): string | null => (v == null ? null : new Date(v).toISOString().slice(0, 10));

/** Whether PR #220's schedule entity exists on this database. */
export function ScheduleSupported(provider: IMetadataProvider): boolean {
    return provider.EntityByName(ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY) !== undefined;
}

// ── The operation ────────────────────────────────────────────────────────────────────────────────

@RegisterClass(BaseRemotableOperation, 'Orders.IssueExternalInvoice')
export class IssueExternalInvoiceOperation extends OrdersIssueExternalInvoiceOperationBase {
    protected async InternalExecute(
        input: OrdersIssueExternalInvoiceInput,
        provider: IMetadataProvider,
        user: UserInfo,
    ): Promise<OrdersIssueExternalInvoiceOutput> {
        try {
            const unit = {
                OrderHeaderID: RequireUUID(input?.OrderHeaderID, 'OrderHeaderID'),
                CompanyID: input?.CompanyID ? RequireUUID(input.CompanyID, 'CompanyID') : null,
                OrderHeaderPaymentScheduleID: input?.OrderHeaderPaymentScheduleID
                    ? RequireUUID(input.OrderHeaderPaymentScheduleID, 'OrderHeaderPaymentScheduleID')
                    : null,
            };
            return await IssueOneUnit(unit, { Preview: !!input?.Preview, AllowReissue: !!input?.AllowReissue }, provider, user);
        } catch (err) {
            LogError(`Orders.IssueExternalInvoice failed: ${err}`);
            return { Success: false, ResultCode: 'ERROR', Message: err instanceof Error ? err.message : String(err) };
        }
    }
}

/**
 * Money actually captured against one billing unit.
 *
 * WHY THE ISSUE PATH NEEDS THIS AND NOT `doc.AmountPaid`. On a multi-company order the document builder
 * spreads an order-level payment across companies pro rata by gross — a reasonable way to PRINT a
 * split document, and the wrong basis for deciding whether a unit may be invoiced. Company A's invoice
 * being paid gave company B's document a non-zero `AmountPaid`, so B's unit was refused as part-paid
 * and never billed at all. PaymentLine rows carry the unit, so this answers the question directly.
 */
export async function PaidOnBillingUnit(
    orderHeaderID: string,
    orderHeaderPaymentScheduleID: string | null,
    provider: IMetadataProvider,
    user: UserInfo,
    /** Leave out credit applied from this order's own returns (golive #379); cancel asks this way. */
    leaveOutOwnReturnCredit = false,
): Promise<number> {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const orderID = RequireUUID(orderHeaderID, 'OrderHeaderID');
    const filters = [`OrderHeaderID = '${orderID}'`];
    if (orderHeaderPaymentScheduleID) {
        filters.push(`OrderHeaderPaymentScheduleID = '${RequireUUID(orderHeaderPaymentScheduleID, 'OrderHeaderPaymentScheduleID')}'`);
    }
    // Only money that is actually captured counts; a Pending or Failed header is not cash.
    filters.push(`PaymentHeaderID IN (SELECT ID FROM [__mj_BizAppsOrders].[PaymentHeader] WHERE Status IN ('Captured','Refunded','Disputed'))`);
    if (leaveOutOwnReturnCredit) {
        filters.push(
            `PaymentHeaderID NOT IN (SELECT ph.ID FROM [__mj_BizAppsOrders].[PaymentHeader] ph ` +
                `JOIN [__mj_BizAppsOrders].[PaymentDetail] pd ON pd.ID = ph.PaymentDetailID ` +
                `JOIN [__mj_BizAppsOrders].[OrderHeader] r ON r.ID = pd.SourceOrderHeaderID ` +
                `WHERE r.ReversesOrderHeaderID = '${orderID}' ` +
                `OR EXISTS (SELECT 1 FROM [__mj_BizAppsOrders].[OrderLine] rl ` +
                `JOIN [__mj_BizAppsOrders].[OrderLine] ol ON ol.ID = rl.ReversesOrderLineID ` +
                `WHERE rl.OrderHeaderID = r.ID AND ol.OrderHeaderID = '${orderID}'))`,
        );
    }
    const r = await rv.RunView<{ Amount: number }>({ EntityName: PAYMENT_LINE_ENTITY, ExtraFilter: filters.join(' AND '), Fields: ['Amount'], ResultType: 'simple' }, user);
    // Read as "nothing paid", a failure would invoice a part-paid unit in full (#901).
    if (!r.Success) {
        throw new Error(`Could not read the payments on order ${orderHeaderID}, so nothing was sent: ${r.ErrorMessage}`);
    }
    return money((r.Results ?? []).reduce((s, l) => s + Number(l.Amount), 0));
}

/** Registers {@link IssueExternalInvoiceOperation}. Called from the server bootstrap. */
export function LoadIssueExternalInvoiceOperation(): void {
    void IssueExternalInvoiceOperation;
}

// ── The work, shared with the sweep ──────────────────────────────────────────────────────────────

export interface IssueUnitOptions {
    Preview: boolean;
    AllowReissue: boolean;
}

/**
 * Issue one unit. `unit.CompanyID` may be null, and is then the order's company or the named
 * instalment's. Exported so `Orders.SendExternalInvoices` can call it per worklist row without going
 * back through the provider.
 */
export async function IssueOneUnit(
    unit: { OrderHeaderID: string; CompanyID: string | null; OrderHeaderPaymentScheduleID: string | null },
    opts: IssueUnitOptions,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<OrdersIssueExternalInvoiceOutput> {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const refuse = (code: OrdersIssueExternalInvoiceResultCode, message: string, extra: Partial<OrdersIssueExternalInvoiceOutput> = {}): OrdersIssueExternalInvoiceOutput => ({
        Success: false,
        ResultCode: code,
        Message: message,
        ...extra,
    });

    // 1. The order and (when the table exists) its schedule.
    const orderResult = await rv.RunView<OrderRow>(
        { EntityName: ORDER_HEADER_ENTITY, ExtraFilter: `ID = '${unit.OrderHeaderID}'`, ResultType: 'simple' },
        user,
    );
    // A failed read is not "no such order" (#901).
    if (!orderResult.Success) {
        throw new Error(`Could not read order ${unit.OrderHeaderID}, so nothing was sent: ${orderResult.ErrorMessage}`);
    }
    const order = orderResult.Results?.[0];
    if (!order) return refuse('ERROR', `No order with ID ${unit.OrderHeaderID}.`);

    const scheduleSupported = ScheduleSupported(provider);
    let scheduleRows: ScheduleRow[] = [];
    if (scheduleSupported) {
        const s = await rv.RunView<ScheduleRow>(
            { EntityName: ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, ExtraFilter: `OrderHeaderID = '${unit.OrderHeaderID}'`, ResultType: 'simple' },
            user,
        );
        // Read as "no instalments", a failure would invoice a scheduled order as one whole-order document (#901).
        if (!s.Success) {
            throw new Error(`Could not read the payment schedule of order ${order.OrderNumber}, so nothing was sent: ${s.ErrorMessage}`);
        }
        scheduleRows = (s.Results ?? []).filter((r) => r.Status !== 'Canceled');
    } else if (unit.OrderHeaderPaymentScheduleID) {
        return refuse('ERROR', 'This database has no payment-schedule table yet (PR #220); an installment cannot be named.');
    }
    const row = unit.OrderHeaderPaymentScheduleID
        ? scheduleRows.find((r) => String(r.ID).toLowerCase() === unit.OrderHeaderPaymentScheduleID!.toLowerCase())
        : undefined;
    if (unit.OrderHeaderPaymentScheduleID && !row) {
        return refuse('ERROR', `Installment ${unit.OrderHeaderPaymentScheduleID} is not a live installment of order ${order.OrderNumber}.`);
    }

    // 2. Whose rail bills this unit: the ORDER's company (golive #311), so the customer pays the
    // company that sold the order and the intercompany legs move the product companies' shares. An
    // instalment carries its own company, which is the order's for every row since golive #311; a product
    // company's own row left from a per-company schedule goes through that company's rail. The
    // database's casing is kept: the id is compared against the document's company downstream.
    if (!row && unit.CompanyID && !UUIDsEqual(unit.CompanyID, String(order.CompanyID))) {
        return refuse(
            'ERROR',
            `Order ${order.OrderNumber} is invoiced by its own company (${companyNameOr(order, String(order.CompanyID))}), ` +
                `not by company ${unit.CompanyID}: an order is one invoice, whatever company owns each product.`,
        );
    }
    const companyID = RequireUUID(row ? String(row.CompanyID) : String(order.CompanyID), 'CompanyID');
    if (!row) {
        const split = await LoadLegacySplitInvoice(order.ID, companyID, provider, user);
        if (split) {
            return refuse(
                'ERROR',
                `Order ${order.OrderNumber} already has ${split.DocumentNumber} on a rail for company ${split.CompanyID}, sent ` +
                    `when an order was invoiced once per product company. Sending the order's own invoice now would bill ` +
                    `those lines twice. Cancel ${split.DocumentNumber} (Orders.CancelExternalInvoice) first, then send.`,
            );
        }
    }

    // 3. The rail. None is the ordinary answer for a company that invoices natively.
    const rail = await FindInvoiceRailForCompany(companyID, provider, user);
    if (!rail) {
        return refuse('NO_RAIL', `${companyNameOr(order, companyID)} has no external invoice rail configured; this order is invoiced natively.`);
    }
    const denied = CheckRailCallerPermissions(provider, user, ISSUE_EXTERNAL_INVOICE_PERMISSIONS);
    if (denied) return refuse('ERROR', denied);
    // A mis-configured rail is an ERROR for the operation, not a Failed row for the unit: one bad
    // provider row must not poison every unit in a sweep, and a preview must surface it (finding 7).
    const ready = await rail.CheckConfiguration();
    if (ready.Success === false) throw new Error(`Rail '${rail.Config.Name}' is not configured: ${ready.Reason}`);

    // 4. History and the decision.
    const unitKey: BillingUnitKey = { OrderHeaderID: order.ID, CompanyID: companyID, OrderHeaderPaymentScheduleID: row ? String(row.ID) : null };
    const existing = await LoadExternalInvoiceForUnit(rail.Config.PaymentProviderID, unitKey, provider, user);
    const railNumbersSpent = await CountRailNumbersSpent(rail.Config.PaymentProviderID, unitKey, provider, user);
    const decision = DecideInvoiceable({
        OrderStatus: String(order.Status),
        HasSchedule: scheduleRows.length > 0,
        ScheduleRowNamed: !!row,
        ScheduleRowStatus: row ? String(row.Status) : null,
        ExistingStatus: existing?.Status ?? null,
        UnitReachedRail: railNumbersSpent > 0,
        AllowReissue: opts.AllowReissue,
    });
    if (decision.Verdict === 'AlreadySent' && existing) {
        return {
            Success: true,
            ResultCode: 'ALREADY_SENT',
            Message: `${existing.DocumentNumber} is already on ${rail.Config.Name} as ${existing.ExternalInvoiceRef}.`,
            ...echoOf(existing),
        };
    }
    if (decision.Verdict === 'Refuse') {
        return refuse(decision.Code as OrdersIssueExternalInvoiceResultCode, decision.Reason, existing ? echoOf(existing) : {});
    }

    // 5. The document and the payload.
    const built = await BuildInvoiceDocuments(order.ID, provider, user, { OnlyCompanyID: companyID, PaymentScheduleID: row ? String(row.ID) : null });
    if (!built.Success || !built.Documents.length) {
        return refuse('ERROR', built.Message ?? `Order ${order.OrderNumber} produced no document for company ${companyID}.`);
    }
    const doc = built.Documents[0];
    // A WHOLE-ORDER RE-ISSUE IS RENUMBERED (Craig, golive #242). Not because the rail forces it — probed
    // 2026-09-29, Bill.com ACCEPTS a number whose only other holder is archived — but because it does
    // not: reusing it would put a second, different ORD-1234 in front of a customer who already holds
    // the first, and neither side would say a word.
    const wholeOrderNumber = row
        ? null
        : ReissueDocumentNumber(order.OrderNumber, railNumbersSpent);
    if (wholeOrderNumber && wholeOrderNumber.length > MAX_DOCUMENT_NUMBER_LENGTH) {
        // Refused rather than truncated: a truncated number is either a duplicate the rail rejects or a
        // different document's number, and both are worse than saying so.
        return refuse(
            'ERROR',
            `The document number for this re-issue would be '${wholeOrderNumber}' (${wholeOrderNumber.length} characters), longer than the ${MAX_DOCUMENT_NUMBER_LENGTH} this app stores. ` +
                `Shorten the order number or invoice this unit outside the rail.`,
        );
    }

    let rowAllocations: Array<{ OrderLineID: string; Amount: number; InvoiceText: string | null }> = [];
    if (row && (!provider.Entities || provider.Entities.some((e) => e.Name === INSTALMENT_LINE_ALLOCATION_ENTITY))) {
        const allocResult = await rv.RunView<{ OrderLineID: string; Amount: number; InvoiceText?: string | null }>(
            {
                EntityName: INSTALMENT_LINE_ALLOCATION_ENTITY,
                ExtraFilter: `OrderHeaderPaymentScheduleID = '${RequireUUID(String(row.ID), 'OrderHeaderPaymentScheduleID')}'`,
                Fields: ['OrderLineID', 'Amount', 'InvoiceText'],
                ResultType: 'simple',
                BypassCache: true,
            },
            user,
        );
        // A failed read is not "no allocations": falling back to a single summary line would hide the error.
        if (!allocResult.Success) {
            throw new Error(`Could not read the line allocations of installment ${row.InstallmentNumber} on order ${order.OrderNumber}, so nothing was sent: ${allocResult.ErrorMessage}`);
        }
        rowAllocations = (allocResult.Results ?? []).map((a) => ({
            OrderLineID: String(a.OrderLineID),
            Amount: Number(a.Amount),
            InvoiceText: a.InvoiceText ?? null,
        }));
    }

    const unitFacts: ExternalInvoiceUnitFacts = row
        ? {
              CompanyID: companyID,
              InstallmentNumber: Number(row.InstallmentNumber),
              InstallmentCount: scheduleRows.filter((r) => String(r.CompanyID).toLowerCase() === companyID.toLowerCase()).length,
              DueDate: isoDate(row.DueDate),
              Amount: Number(row.Amount),
              DocumentNumber: row.DocumentNumber,
              InvoiceText: row.InvoiceText ?? null,
              ...(rowAllocations.length > 0 ? { Allocations: rowAllocations } : {}),
          }
        : {
              CompanyID: companyID,
              InstallmentNumber: 1,
              InstallmentCount: 1,
              DueDate: doc.DueDate,
              Amount: doc.Gross,
              DocumentNumber: wholeOrderNumber!,
          };
    // The business zone has to be loaded before an instant is read as a business day: unloaded, the
    // engine answers in UTC and the evening's invoices go out dated tomorrow (bc-aidp-next-golive#517).
    await BusinessTimeZoneEngine.Instance.Config(false, user, provider);
    const invoiceDate = ExternalInvoiceDate(row?.InvoicedAt ?? order.ConfirmedAt);
    const payload = BuildExternalInvoicePayload(
        doc,
        unitFacts,
        invoiceDate,
        // The money really applied to THIS unit, not the document's pro-rata share of the order's.
        await PaidOnBillingUnit(order.ID, row ? String(row.ID) : null, provider, user),
    );
    if (payload.OK === false) {
        // Three refusals are permanent facts about the unit's MONEY (part-paid, does not tie, allocates
        // a line that is not on the document): record them once as Failed so the sweep skips them and
        // the queue shows them. The others (nothing owed, a credit memo, an instalment not yet issued)
        // are states that resolve on their own and are simply refused.
        const partPaid = /already has .* applied/.test(payload.Reason);
        const tie = /does not tie|not on the document/.test(payload.Reason);
        const code: OrdersIssueExternalInvoiceResultCode = partPaid ? 'PART_PAID' : tie ? 'TIE_FAILED' : 'NOT_INVOICEABLE';
        const failedID =
            opts.Preview || !(partPaid || tie)
                ? null
                : await writeExternalInvoice(
                      provider,
                      user,
                      { ...unitKey, PaymentProviderID: rail.Config.PaymentProviderID, DocumentNumber: unitFacts.DocumentNumber ?? doc.DocumentNumber, Amount: money(unitFacts.Amount), DueDate: unitFacts.DueDate ?? doc.DueDate },
                      { Status: 'Failed', LastError: payload.Reason },
                  );
        return refuse(code, payload.Reason, { ExternalInvoiceID: failedID, DocumentNumber: unitFacts.DocumentNumber ?? doc.DocumentNumber, Amount: money(unitFacts.Amount) });
    }

    if (opts.Preview) {
        // A preview answers what a send would answer, short of calling the rail: a bill-to party the
        // rail would refuse as a customer is reported here, so the order form can say so before
        // anyone presses Send and the sweep's preview lists it.
        const party = await checkCustomerForRail(rail, order, provider, user);
        if (party.OK === false) {
            return refuse(party.Code, party.Reason, { DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount });
        }
        return {
            Success: true,
            ResultCode: 'PREVIEWED',
            Message: `Would send ${payload.Payload.DocumentNumber} for ${payload.Payload.Amount.toFixed(2)} to ${rail.Config.Name}.`,
            DocumentNumber: payload.Payload.DocumentNumber,
            Amount: payload.Payload.Amount,
            DueDate: payload.Payload.DueDate,
            Payload: payload.Payload,
        };
    }

    // 5b. The invoice number must fit the rail's field (bc-aidp-next-golive#280). Refused before the
    // customer is created, so nothing reaches the rail for an invoice that cannot be sent.
    const numberTooLong = await CheckRailInvoiceNumber(rail, payload.Payload.DocumentNumber, provider, user);
    if (numberTooLong) {
        const failed = await writeExternalInvoice(
            provider,
            user,
            { ...unitKey, PaymentProviderID: rail.Config.PaymentProviderID, DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount, DueDate: payload.Payload.DueDate },
            { Status: 'Failed', LastError: numberTooLong },
        );
        return refuse('RAIL_REFUSED', `Not sent to ${rail.Config.Name}: ${numberTooLong}`, { ExternalInvoiceID: failed, DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount });
    }

    // 6. The customer on the rail.
    const customer = await ensureCustomer(rail, order, provider, user);
    if (customer.OK === false) {
        const failed = await writeExternalInvoice(
            provider,
            user,
            { ...unitKey, PaymentProviderID: rail.Config.PaymentProviderID, DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount, DueDate: payload.Payload.DueDate },
            { Status: 'Failed', LastError: customer.Reason },
        );
        return refuse(customer.Code, customer.Reason, { ExternalInvoiceID: failed, DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount });
    }

    // 7. Claim the unit (Sending) BEFORE the rail is called.
    //
    // A DELIBERATE RE-ISSUE MUST FIRST RETIRE THE CLAIM IT IS REPLACING. `Sending` means a send that
    // was never confirmed, and `DecideInvoiceable` lets a person past it with AllowReissue once they
    // have checked the rail. Without this the claim below hits UQ_ExternalInvoice_LiveUnit against the
    // OLD row and answers "already in flight" — forever, because cancel refuses anything not Sent, the
    // sweep skips in-flight units, and the order form hides the button. The only escape was editing
    // the row by hand.
    if (opts.AllowReissue && existing?.Status === 'Sending' && existing.ID) {
        await updateExternalInvoice(provider, user, String(existing.ID), {
            Status: 'Failed',
            LastError: `Superseded by a deliberate re-issue at ${new Date().toISOString()}. The person re-issuing confirmed the rail holds no invoice for this unit.`,
        });
    }

    let externalInvoiceID: string;
    try {
        externalInvoiceID = await writeExternalInvoice(
            provider,
            user,
            { ...unitKey, PaymentProviderID: rail.Config.PaymentProviderID, DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount, DueDate: payload.Payload.DueDate },
            { Status: 'Sending', ExternalCustomerRef: customer.ExternalCustomerRef },
        );
    } catch (err) {
        const message = err instanceof Error ? err.message : String(err);
        if (/UQ_ExternalInvoice_LiveUnit|duplicate key/i.test(message)) {
            return refuse('IN_FLIGHT', `Another send for ${payload.Payload.DocumentNumber} is already in flight.`);
        }
        throw err;
    }

    // 8. The rail.
    const issued = await rail.IssueInvoice({ ...payload.Payload, ExternalCustomerRef: customer.ExternalCustomerRef });
    if (issued.Success === false) {
        // A TRANSIENT FAILURE MEANS WE DO NOT KNOW WHETHER THE INVOICE EXISTS. A timeout or a dropped
        // socket is the ordinary case where Bill.com committed the invoice and we never saw the reply.
        // Writing `Failed` here put the unit back outside `UQ_ExternalInvoice_LiveUnit` (which covers
        // only Sending and Sent) AND classified the reason as retryable — so the half-hourly sweep sent
        // the same invoice number again and the customer received two invoices for one billing unit.
        //
        // The claim therefore STAYS, and a person decides. `AllowReissue` is how they say "I checked
        // Bill.com and there is no invoice"; re-issuing is already a deliberate act on this rail (D-B7).
        if (issued.Transient) {
            await updateExternalInvoice(provider, user, externalInvoiceID, {
                LastError: `Uncertain: ${issued.Reason}. The invoice may or may not exist on the rail — check Bill.com for ${payload.Payload.DocumentNumber} before re-issuing.`,
            });
            return refuse(
                'UNCERTAIN',
                `${payload.Payload.DocumentNumber} could not be confirmed with ${rail.Config.Name}: ${issued.Reason}. ` +
                    `The invoice may already exist there, so this unit is left claimed rather than sent again automatically. ` +
                    `Check Bill.com: if the invoice is there, record it against this unit; if it is not, send again with AllowReissue.`,
                { ExternalInvoiceID: externalInvoiceID, DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount },
            );
        }
        // A refusal is a fact about the data: Bill.com answered, and it said no. Nothing was created.
        await updateExternalInvoice(provider, user, externalInvoiceID, { Status: 'Failed', LastError: issued.Reason });
        return refuse('RAIL_REFUSED', issued.Reason, { ExternalInvoiceID: externalInvoiceID, DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount });
    }
    const ref = issued.Value.ExternalInvoiceRef;

    // Read back to prove the total. One retry: a transient read failure must not leave a Sent row
    // whose amount was never verified (finding 8); if it still fails the row says so in LastError.
    let back = await rail.GetInvoice(ref);
    if (back.Success === false && back.Transient) back = await rail.GetInvoice(ref);
    const snapshot = back.Success === true ? back.Value : null;
    const readBackError = back.Success === false ? `Total not verified after send: ${back.Reason}` : snapshot ? null : 'Total not verified after send: the rail returned no invoice for the id it issued.';
    if (snapshot && Math.abs(money(snapshot.Total) - payload.Payload.Amount) > 0.005) {
        // A document for the wrong figure must not reach a customer: withdraw it and fail loudly.
        const undo = await rail.CancelInvoice(ref);
        const reason =
            `${rail.Config.Name} totalled ${payload.Payload.DocumentNumber} at ${money(snapshot.Total).toFixed(2)} but the unit is ${payload.Payload.Amount.toFixed(2)}. ` +
            (undo.Success === true ? 'The rail invoice was archived.' : `The rail invoice ${ref} could NOT be archived (${undo.Success === false ? undo.Reason : 'unknown'}); archive it by hand.`);
        await updateExternalInvoice(provider, user, externalInvoiceID, { Status: 'Failed', ExternalInvoiceRef: ref, ExternalTotal: money(snapshot.Total), LastError: reason });
        return refuse('TIE_FAILED', reason, { ExternalInvoiceID: externalInvoiceID, ExternalInvoiceRef: ref, DocumentNumber: payload.Payload.DocumentNumber, Amount: payload.Payload.Amount });
    }

    const sentAt = new Date();
    await updateExternalInvoice(provider, user, externalInvoiceID, {
        Status: 'Sent',
        ExternalInvoiceRef: ref,
        SentAt: sentAt,
        ExternalTotal: snapshot ? money(snapshot.Total) : null,
        ExternalDueAmount: snapshot ? money(snapshot.DueAmount) : null,
        ExternalStatus: snapshot?.Status ?? null,
        LastSyncedAt: snapshot ? sentAt : null,
        LastError: readBackError,
    });

    // 9. Denormalise onto the instalment row (the #239/#242 contract) and, best effort, the header.
    if (row) await stampScheduleRow(provider, user, String(row.ID), { ExternalSystem: rail.Config.TypeCode, ExternalInvoiceRef: ref, SentAt: sentAt });
    await stampHeaderDocumentNumber(provider, user, order, rail.Config.PaymentProviderID, payload.Payload.DocumentNumber);
    // The notice and its settings are Bill.com's ("review and send in Bill.com"); another rail sends
    // its own invoices, so it raises none.
    if (rail.Config.TypeCode === BILLCOM_RAIL_TYPE_CODE) {
        await notifyInvoiceReadyOnRail(
            provider,
            user,
            {
                OrderHeaderID: order.ID,
                OrderNumber: order.OrderNumber,
                CustomerName: String(order.BillToOrganization ?? order.BillToPerson ?? ''),
                ExternalInvoiceID: externalInvoiceID,
                ExternalInvoiceRef: ref,
                ExternalInvoiceUrl: BuildExternalReferenceUrl(OrdersSettings.ExternalReferenceUrlPattern(rail.Config.TypeCode, 'Invoice'), ref, rail.Config.IsLiveMode),
                DocumentNumber: payload.Payload.DocumentNumber,
                Amount: payload.Payload.Amount,
                DueDate: payload.Payload.DueDate,
                RailName: rail.Config.Name,
                SentAt: sentAt.toISOString(),
            },
        );
    }

    return {
        Success: true,
        ResultCode: 'SENT',
        Message: `${payload.Payload.DocumentNumber} sent to ${rail.Config.Name} as ${ref} for ${payload.Payload.Amount.toFixed(2)}.`,
        ExternalInvoiceID: externalInvoiceID,
        ExternalInvoiceRef: ref,
        ExternalCustomerRef: customer.ExternalCustomerRef,
        DocumentNumber: payload.Payload.DocumentNumber,
        Amount: payload.Payload.Amount,
        DueDate: payload.Payload.DueDate,
        SentAt: sentAt.toISOString(),
    };
}

// ── Helpers shared with the other external-invoice operations ────────────────────────────────────

function companyNameOr(order: OrderRow, companyID: string): string {
    const name = order.Company as string | undefined;
    return name && String(order.CompanyID).toLowerCase() === companyID.toLowerCase() ? name : `Company ${companyID}`;
}

function echoOf(row: ExternalInvoiceRow): Partial<OrdersIssueExternalInvoiceOutput> {
    return {
        ExternalInvoiceID: row.ID,
        ExternalInvoiceRef: row.ExternalInvoiceRef,
        ExternalCustomerRef: row.ExternalCustomerRef,
        DocumentNumber: row.DocumentNumber,
        Amount: Number(row.Amount),
        DueDate: isoDate(row.DueDate),
        SentAt: iso(row.SentAt),
    };
}

/** One external-invoice row by its own id. Used where a person names the row rather than the unit. */
export async function LoadExternalInvoiceByID(id: string, provider: IMetadataProvider, user: UserInfo): Promise<ExternalInvoiceRow | null> {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const r = await rv.RunView<ExternalInvoiceRow>(
        { EntityName: EXTERNAL_INVOICE_ENTITY, ExtraFilter: `ID = '${RequireUUID(id, 'ExternalInvoiceID')}'`, ResultType: 'simple' },
        user,
    );
    if (!r.Success) throw new Error(`Could not read external invoice ${id}: ${r.ErrorMessage}`);
    return r.Results?.[0] ?? null;
}

/**
 * The unit's most relevant row: a live one if any, else the most recent of any status.
 *
 * Throws when the read fails. Read as "no row", a failure means "never sent", and the sweep would
 * send the unit again: a second invoice for one order on the rail.
 */
export async function LoadExternalInvoiceForUnit(
    paymentProviderID: string,
    unit: BillingUnitKey,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<ExternalInvoiceRow | null> {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const sched = unit.OrderHeaderPaymentScheduleID
        ? `OrderHeaderPaymentScheduleID = '${RequireUUID(unit.OrderHeaderPaymentScheduleID, 'OrderHeaderPaymentScheduleID')}'`
        : 'OrderHeaderPaymentScheduleID IS NULL';
    const r = await rv.RunView<ExternalInvoiceRow>(
        {
            EntityName: EXTERNAL_INVOICE_ENTITY,
            ExtraFilter:
                `PaymentProviderID = '${RequireUUID(paymentProviderID, 'PaymentProviderID')}' AND OrderHeaderID = '${RequireUUID(unit.OrderHeaderID, 'OrderHeaderID')}' ` +
                `AND CompanyID = '${RequireUUID(unit.CompanyID, 'CompanyID')}' AND ${sched}`,
            OrderBy: '__mj_CreatedAt DESC',
            ResultType: 'simple',
        },
        user,
    );
    if (!r.Success) {
        throw new Error(`Could not read the external invoice history for order ${unit.OrderHeaderID}, so it was not sent: ${r.ErrorMessage}`);
    }
    const rows = r.Results ?? [];
    return rows.find((x) => x.Status === 'Sent' || x.Status === 'Sending') ?? rows[0] ?? null;
}

/**
 * A live whole-order invoice this order already holds on a rail for a company OTHER than the order's,
 * sent when an order was invoiced once per product company (before golive #311), or null.
 *
 * Its lines are already billed; the order company's invoice covers every line, so sending it beside
 * this one bills them twice. The caller refuses and names the invoice to cancel.
 */
export async function LoadLegacySplitInvoice(
    orderHeaderID: string,
    orderCompanyID: string,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<ExternalInvoiceRow | null> {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const r = await rv.RunView<ExternalInvoiceRow>(
        {
            EntityName: EXTERNAL_INVOICE_ENTITY,
            ExtraFilter:
                `OrderHeaderID = '${RequireUUID(orderHeaderID, 'OrderHeaderID')}' AND OrderHeaderPaymentScheduleID IS NULL ` +
                `AND CompanyID <> '${RequireUUID(orderCompanyID, 'CompanyID')}' AND Status IN ('Sent', 'Sending')`,
            ResultType: 'simple',
        },
        user,
    );
    // Read as "none", a failure would send the order company's invoice beside a live split one (#901).
    if (!r.Success) {
        throw new Error(`Could not read the earlier invoices of order ${orderHeaderID}, so nothing was sent: ${r.ErrorMessage}`);
    }
    // Re-checked here as well as in the filter, so the answer does not rest on how a provider compares ids.
    return (r.Results ?? []).find((x) => !UUIDsEqual(String(x.CompanyID), orderCompanyID)) ?? null;
}

/**
 * How many rail invoice numbers this unit has already SPENT — rows that reached the rail and were
 * given an `ExternalInvoiceRef`, whatever became of them afterwards.
 *
 * A row that never reached the rail (a refusal, a claim that was superseded) carries no reference and
 * is deliberately not counted: nobody has ever seen that number, so re-issuing reuses it rather than
 * skipping to `-R1` for a document that does not exist. A row that DID reach the rail was seen —
 * possibly by the customer — so its number is spent whatever became of it afterwards. Note this is our
 * rule, not the rail's: Bill.com would accept the old number once the invoice holding it is archived.
 */
export async function CountRailNumbersSpent(
    paymentProviderID: string,
    unit: BillingUnitKey,
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<number> {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const sched = unit.OrderHeaderPaymentScheduleID
        ? `OrderHeaderPaymentScheduleID = '${RequireUUID(unit.OrderHeaderPaymentScheduleID, 'OrderHeaderPaymentScheduleID')}'`
        : 'OrderHeaderPaymentScheduleID IS NULL';
    const r = await rv.RunView<{ ID: string }>(
        {
            EntityName: EXTERNAL_INVOICE_ENTITY,
            ExtraFilter:
                `PaymentProviderID = '${RequireUUID(paymentProviderID, 'PaymentProviderID')}' AND OrderHeaderID = '${RequireUUID(unit.OrderHeaderID, 'OrderHeaderID')}' ` +
                `AND CompanyID = '${RequireUUID(unit.CompanyID, 'CompanyID')}' AND ${sched} AND ExternalInvoiceRef IS NOT NULL`,
            Fields: ['ID'],
            ResultType: 'simple',
        },
        user,
    );
    // Read as zero, a failure would reissue the original document number instead of the next -R one (#901).
    if (!r.Success) {
        throw new Error(`Could not read the rail numbers already used for order ${unit.OrderHeaderID}, so nothing was sent: ${r.ErrorMessage}`);
    }
    return (r.Results ?? []).length;
}

/** `ExternalInvoice` rows by the rail's invoice ids, for the poller's matching. */
export async function LoadExternalInvoicesByRef(
    paymentProviderID: string,
    refs: readonly string[],
    provider: IMetadataProvider,
    user: UserInfo,
): Promise<ExternalInvoiceRow[]> {
    if (!refs.length) return [];
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const list = refs.map((x) => `'${EscapeText(x)}'`).join(',');
    const r = await rv.RunView<ExternalInvoiceRow>(
        {
            EntityName: EXTERNAL_INVOICE_ENTITY,
            ExtraFilter: `PaymentProviderID = '${RequireUUID(paymentProviderID, 'PaymentProviderID')}' AND Status = 'Sent' AND ExternalInvoiceRef IN (${list})`,
            ResultType: 'simple',
        },
        user,
    );
    return r.Results ?? [];
}

async function writeExternalInvoice(
    provider: IMetadataProvider,
    user: UserInfo,
    unit: BillingUnitKey & { PaymentProviderID: string; DocumentNumber: string; Amount: number; DueDate: string | null },
    fields: Partial<Record<keyof ExternalInvoiceRow | 'IssuedByUserID' | 'LastSyncedAt', unknown>>,
): Promise<string> {
    const entity = await provider.GetEntityObject<BaseEntity>(EXTERNAL_INVOICE_ENTITY, user);
    entity.NewRecord();
    entity.SetMany(
        {
            PaymentProviderID: unit.PaymentProviderID,
            OrderHeaderID: unit.OrderHeaderID,
            CompanyID: unit.CompanyID,
            OrderHeaderPaymentScheduleID: unit.OrderHeaderPaymentScheduleID,
            DocumentNumber: unit.DocumentNumber,
            Amount: unit.Amount,
            DueDate: unit.DueDate ? new Date(unit.DueDate) : null,
            IssuedByUserID: user.ID,
            ...fields,
        },
        true,
    );
    if (!(await entity.Save())) {
        throw new Error(entity.LatestResult?.CompleteMessage ?? 'The external invoice row could not be written.');
    }
    return String(entity.Get('ID'));
}

export async function updateExternalInvoice(
    provider: IMetadataProvider,
    user: UserInfo,
    id: string,
    fields: Record<string, unknown>,
): Promise<void> {
    const entity = await provider.GetEntityObject<BaseEntity>(EXTERNAL_INVOICE_ENTITY, user);
    if (!(await entity.InnerLoad(CompositeKey.FromID(id)))) throw new Error(`External invoice ${id} could not be loaded.`);
    entity.SetMany(fields, true);
    if (!(await entity.Save())) {
        throw new Error(entity.LatestResult?.CompleteMessage ?? `External invoice ${id} could not be updated.`);
    }
}

/** Write the rail facts onto the instalment row (PR #220). The immutability trigger permits exactly these columns. */
export async function stampScheduleRow(
    provider: IMetadataProvider,
    user: UserInfo,
    scheduleID: string,
    fields: { ExternalSystem: string | null; ExternalInvoiceRef: string | null; SentAt: Date | null },
): Promise<void> {
    if (!ScheduleSupported(provider)) return;
    const entity = await provider.GetEntityObject<BaseEntity>(ORDER_HEADER_PAYMENT_SCHEDULE_ENTITY, user);
    if (!(await entity.InnerLoad(CompositeKey.FromID(scheduleID)))) return;
    entity.SetMany(fields, true);
    if (!(await entity.Save())) {
        LogError(`Installment ${scheduleID} could not be stamped with the rail reference: ${entity.LatestResult?.CompleteMessage ?? 'unknown'}`);
    }
}

/**
 * D-B3: `OrderHeader.ExternalDocumentNumber` gets the rail's invoice number when the order has exactly
 * one live external invoice. Display only, best effort — a refusal here is logged, never fatal.
 */
export type HeaderStampTarget = Pick<OrderRow, 'ID' | 'OrderNumber' | 'ExternalDocumentNumber'>;

export async function stampHeaderDocumentNumber(
    provider: IMetadataProvider,
    user: UserInfo,
    order: HeaderStampTarget,
    paymentProviderID: string,
    documentNumber: string | null,
): Promise<void> {
    try {
        const rv = new RunView(provider as unknown as IRunViewProvider);
        const live = await rv.RunView<{ ID: string; DocumentNumber: string }>(
            {
                EntityName: EXTERNAL_INVOICE_ENTITY,
                ExtraFilter: `PaymentProviderID = '${RequireUUID(paymentProviderID, 'PaymentProviderID')}' AND OrderHeaderID = '${RequireUUID(order.ID, 'OrderHeaderID')}' AND Status = 'Sent'`,
                Fields: ['ID', 'DocumentNumber'],
                ResultType: 'simple',
            },
            user,
        );
        const rows = live.Results ?? [];
        const target = rows.length === 1 ? rows[0].DocumentNumber : null;
        if (rows.length > 1 && order.ExternalDocumentNumber !== documentNumber) return; // several live invoices: leave whatever is there
        if ((order.ExternalDocumentNumber ?? null) === target) return;
        const header = await provider.GetEntityObject<BaseEntity>(ORDER_HEADER_ENTITY, user);
        if (!(await header.InnerLoad(CompositeKey.FromID(order.ID)))) return;
        header.Set('ExternalDocumentNumber', target);
        if (!(await header.Save())) {
            LogError(`Order ${order.OrderNumber}: ExternalDocumentNumber could not be stamped (${header.LatestResult?.CompleteMessage ?? 'unknown'}). Display only; the ExternalInvoice row is authoritative.`);
        }
    } catch (err) {
        LogError(`Order ${order.OrderNumber}: ExternalDocumentNumber stamp skipped: ${err}`);
    }
}

// ── The customer on the rail ─────────────────────────────────────────────────────────────────────

type CustomerOutcome =
    | { OK: true; ExternalCustomerRef: string }
    | { OK: false; Code: 'NO_CUSTOMER_EMAIL' | 'RAIL_REFUSED' | 'ERROR'; Reason: string };

/**
 * The bill-to party, as the rail would see it, checked without calling the rail.
 *
 * `Known` is the party's existing customer on the rail: the rail already accepted it, so nothing is
 * checked again. Otherwise `Facts` is what `EnsureCustomer` will send, already past the checks this
 * app can make itself — the name's length and the rail's own `CheckCustomer` (Bill.com: an email).
 */
type CustomerCheck =
    | { OK: true; Known: string; Facts: null; OrgID: string | null; PersonID: string | null }
    | { OK: true; Known: null; Facts: RailCustomerFacts; OrgID: string | null; PersonID: string | null }
    | { OK: false; Code: 'NO_CUSTOMER_EMAIL' | 'RAIL_REFUSED' | 'ERROR'; Reason: string };

async function checkCustomerForRail(rail: BaseInvoiceRail, order: OrderRow, provider: IMetadataProvider, user: UserInfo): Promise<CustomerCheck> {
    const orgID = order.BillToOrganizationID ? RequireUUID(order.BillToOrganizationID, 'BillToOrganizationID') : null;
    const personID = !orgID && order.BillToPersonID ? RequireUUID(order.BillToPersonID, 'BillToPersonID') : null;
    if (!orgID && !personID) return { OK: false, Code: 'ERROR', Reason: `Order ${order.OrderNumber} has no bill-to party; there is nobody to invoice.` };

    const rv = new RunView(provider as unknown as IRunViewProvider);
    const existing = await rv.RunView<{ ExternalCustomerRef: string }>(
        {
            EntityName: EXTERNAL_CUSTOMER_ENTITY,
            ExtraFilter: `PaymentProviderID = '${rail.Config.PaymentProviderID}' AND ${orgID ? `BillToOrganizationID = '${orgID}'` : `BillToPersonID = '${personID}'`}`,
            Fields: ['ExternalCustomerRef'],
            ResultType: 'simple',
        },
        user,
    );
    const known = existing.Results?.[0]?.ExternalCustomerRef;
    if (known) return { OK: true, Known: known, Facts: null, OrgID: orgID, PersonID: personID };

    const party = await loadPartyFacts(orgID, personID, provider, user);
    if (!party) return { OK: false, Code: 'ERROR', Reason: `The bill-to party on order ${order.OrderNumber} could not be read.` };
    const facts: RailCustomerFacts = { ...party, ...RailCustomerAddress(await orderBillToAddress(order, provider, user), party) };
    // Refused here rather than by the rail: the rail would refuse the same name, days after entry,
    // with an error that does not say which field or limit (bc-aidp-next-golive#280).
    const tooLong = await CheckRailCustomerName(rail, facts.PartyKind, facts.Name, provider, user);
    if (tooLong) return { OK: false, Code: 'RAIL_REFUSED', Reason: `Not sent to ${rail.Config.Name}: ${tooLong}` };
    const missing = rail.CheckCustomer(facts);
    if (missing) return { OK: false, Code: missing.Code, Reason: missing.Reason };
    return { OK: true, Known: null, Facts: facts, OrgID: orgID, PersonID: personID };
}

async function ensureCustomer(rail: BaseInvoiceRail, order: OrderRow, provider: IMetadataProvider, user: UserInfo): Promise<CustomerOutcome> {
    const check = await checkCustomerForRail(rail, order, provider, user);
    if (check.OK === false) return check;
    if (check.Known) return { OK: true, ExternalCustomerRef: check.Known };
    const { Facts: facts, OrgID: orgID, PersonID: personID } = check;
    const rv = new RunView(provider as unknown as IRunViewProvider);

    const created = await rail.EnsureCustomer(facts);
    if (created.Success === false) {
        return { OK: false, Code: /email/i.test(created.Reason) ? 'NO_CUSTOMER_EMAIL' : 'RAIL_REFUSED', Reason: created.Reason };
    }
    const entity = await provider.GetEntityObject<BaseEntity>(EXTERNAL_CUSTOMER_ENTITY, user);
    entity.NewRecord();
    entity.SetMany(
        { PaymentProviderID: rail.Config.PaymentProviderID, BillToOrganizationID: orgID, BillToPersonID: personID, ExternalCustomerRef: created.Value.ExternalCustomerRef, LastSyncedAt: new Date() },
        true,
    );
    if (!(await entity.Save())) {
        // Two sends for the same party raced: the other one's mapping row won (UQ_ExternalCustomer_*).
        // Use ITS rail customer so both invoices sit under one Bill.com customer; the duplicate we just
        // created stays unused on the rail and is named in the log for a person to archive.
        const winner = await rv.RunView<{ ExternalCustomerRef: string }>(
            {
                EntityName: EXTERNAL_CUSTOMER_ENTITY,
                ExtraFilter: `PaymentProviderID = '${rail.Config.PaymentProviderID}' AND ${orgID ? `BillToOrganizationID = '${orgID}'` : `BillToPersonID = '${personID}'`}`,
                Fields: ['ExternalCustomerRef'],
                ResultType: 'simple',
            },
            user,
        );
        const adopted = winner.Results?.[0]?.ExternalCustomerRef;
        LogError(
            `ExternalCustomer for ${created.Value.ExternalCustomerRef} could not be saved (${entity.LatestResult?.CompleteMessage ?? 'unknown'}); ` +
                (adopted ? `using the existing mapping ${adopted}. The duplicate rail customer ${created.Value.ExternalCustomerRef} should be archived on the rail.` : 'no existing mapping found either.'),
        );
        if (adopted) return { OK: true, ExternalCustomerRef: adopted };
    }
    return { OK: true, ExternalCustomerRef: created.Value.ExternalCustomerRef };
}

/** The postal part of the customer a rail is asked to create. */
export type RailCustomerAddressFacts = Pick<RailCustomerFacts, 'AddressLines' | 'City' | 'State' | 'PostalCode' | 'Country'>;

/**
 * The address a new rail customer is created with: the order's bill-to address, else the party's
 * primary address (#754).
 *
 * The order's bill-to address is the one its invoice is addressed to, so the rail customer matches the
 * document. The party's primary address is read from bizapps-common's view and is empty for a party
 * with no address marked primary, even when the order names a billing address; a customer created from
 * it alone had no address at all.
 */
export function RailCustomerAddress(orderAddress: OrderAddressSnapshot | null, party: RailCustomerAddressFacts): RailCustomerAddressFacts {
    if (!orderAddress || !(orderAddress.Line1 || orderAddress.City || orderAddress.PostalCode)) return party;
    return {
        AddressLines: [orderAddress.Line1, orderAddress.Line2, orderAddress.Line3].filter((l): l is string => !!l),
        City: orderAddress.City,
        State: orderAddress.StateProvince,
        PostalCode: orderAddress.PostalCode,
        Country: orderAddress.Country,
    };
}

/**
 * The order's bill-to address: the snapshot taken at confirm, else the live Address row it names, the
 * same order the invoice document reads them in (InvoiceBuilder). Null when the order names none.
 */
async function orderBillToAddress(order: OrderRow, provider: IMetadataProvider, user: UserInfo): Promise<OrderAddressSnapshot | null> {
    try {
        const snapshot = ParseAddressSnapshot((order.BillToAddressSnapshot as string | null | undefined) ?? null);
        if (snapshot) return snapshot;
    } catch (err) {
        LogError(`Order ${order.OrderNumber}: bill-to address snapshot unreadable, reading the address row instead: ${err}`);
    }
    const addressID = order.BillToAddressID as string | null | undefined;
    if (!addressID) return null;
    const rv = new RunView(provider as unknown as IRunViewProvider);
    const r = await rv.RunView<Record<string, unknown>>(
        {
            EntityName: ADDRESS_ENTITY,
            ExtraFilter: `ID = '${RequireUUID(addressID, 'BillToAddressID')}'`,
            Fields: ['ID', 'Line1', 'Line2', 'Line3', 'City', 'StateProvince', 'PostalCode', 'Country'],
            ResultType: 'simple',
        },
        user,
    );
    const a = r.Results?.[0];
    if (!a) return null;
    const text = (v: unknown): string | null => (v == null || String(v).trim() === '' ? null : String(v).trim());
    return {
        AddressID: String(a.ID),
        Line1: text(a.Line1),
        Line2: text(a.Line2),
        Line3: text(a.Line3),
        City: text(a.City),
        StateProvince: text(a.StateProvince),
        PostalCode: text(a.PostalCode),
        Country: text(a.Country),
    };
}

async function loadPartyFacts(orgID: string | null, personID: string | null, provider: IMetadataProvider, user: UserInfo): Promise<RailCustomerFacts | null> {
    const rv = new RunView(provider as unknown as IRunViewProvider);
    let party: Record<string, unknown> | undefined;
    if (orgID) {
        const r = await rv.RunView<Record<string, unknown>>({ EntityName: ORGANIZATION_ENTITY, ExtraFilter: `ID = '${orgID}'`, ResultType: 'simple' }, user);
        party = r.Results?.[0];
    } else {
        const r = await rv.RunView<Record<string, unknown>>({ EntityName: PERSON_ENTITY, ExtraFilter: `ID = '${personID}'`, ResultType: 'simple' }, user);
        party = r.Results?.[0];
    }
    if (!party) return null;

    const rawAccountNumber = party.AccountNumber ?? party.Code ?? null;
    const accountNumber = rawAccountNumber != null && String(rawAccountNumber).trim() ? String(rawAccountNumber).trim() : null;

    return {
        PartyKind: orgID ? 'Organization' : 'Person',
        PartyID: orgID ?? personID!,
        ...(accountNumber ? { AccountNumber: accountNumber } : {}),
        Name: orgID ? OrganizationCustomerName(party) : PersonCustomerName(party),
        Email: (party.Email as string | null) ?? (party.PrimaryEmail as string | null) ?? null,
        AddressLines: [party.PrimaryAddressLine1, party.PrimaryAddressLine2].filter(Boolean).map(String),
        City: (party.PrimaryAddressCity as string | null) ?? null,
        State: (party.PrimaryAddressState as string | null) ?? null,
        PostalCode: (party.PrimaryAddressPostalCode as string | null) ?? null,
        Country: (party.PrimaryAddressCountry as string | null) ?? null,
    };
}

export interface InvoiceReadyNoticeFacts {
    OrderHeaderID: string;
    OrderNumber: string;
    CustomerName: string;
    ExternalInvoiceID: string;
    ExternalInvoiceRef: string;
    /** The invoice's page in the provider's site, or `null` when the provider type has no address pattern. */
    ExternalInvoiceUrl: string | null;
    DocumentNumber: string;
    Amount: number;
    DueDate: string | null;
    RailName: string;
    SentAt: string;
}

/** The provider type the Bill.com rail registers under (`@RegisterClass(BaseInvoiceRail, 'BillCom')`). */
const BILLCOM_RAIL_TYPE_CODE = 'BillCom';

/** How long the invoice-ready webhook may take before it is abandoned and logged. */
const INVOICE_READY_WEBHOOK_TIMEOUT_MS = 10_000;

/** What the invoice-ready task says. Ends with the invoice's address in the provider's site when there is one. */
export function InvoiceReadyTaskDescription(facts: InvoiceReadyNoticeFacts): string {
    return (
        `Invoice ${facts.DocumentNumber} for order ${facts.OrderNumber}` +
        (facts.CustomerName ? ` (${facts.CustomerName})` : '') +
        ` was created in ${facts.RailName} as ${facts.ExternalInvoiceRef} for ${facts.Amount.toFixed(2)}. ` +
        `Review and send the invoice to the customer in ${facts.RailName}.` +
        (facts.ExternalInvoiceUrl ? ` ${facts.ExternalInvoiceUrl}` : '')
    );
}

/** The JSON the invoice-ready webhook receives. `ExternalInvoiceUrl` is `null` when the invoice has no address. */
export function InvoiceReadyWebhookBody(facts: InvoiceReadyNoticeFacts): Record<string, string | number | null> {
    return {
        Event: 'ExternalInvoiceReady',
        OrderHeaderID: facts.OrderHeaderID,
        OrderNumber: facts.OrderNumber,
        CustomerName: facts.CustomerName,
        ExternalInvoiceID: facts.ExternalInvoiceID,
        ExternalInvoiceRef: facts.ExternalInvoiceRef,
        ExternalInvoiceUrl: facts.ExternalInvoiceUrl,
        DocumentNumber: facts.DocumentNumber,
        Amount: facts.Amount,
        DueDate: facts.DueDate,
        Rail: facts.RailName,
        SentAt: facts.SentAt,
    };
}

/**
 * Notify finance when an invoice has been created on the external rail so they know it is ready to
 * review/send in Bill.com. Best effort: a notification failure is logged and never rolls back a sent invoice.
 */
async function notifyInvoiceReadyOnRail(
    provider: IMetadataProvider,
    user: UserInfo,
    facts: InvoiceReadyNoticeFacts,
): Promise<void> {
    const roleName = OrdersSettings.BillComInvoiceReadyNotifyRole;
    if (roleName) {
        try {
            const rv = new RunView(provider as unknown as IRunViewProvider);
            const [typeRes, roleRes] = await Promise.all([
                rv.RunView<mjBizAppsTasksTaskTypeEntity>(
                    { EntityName: TASK_TYPE_ENTITY, ExtraFilter: `Code = 'ACTION_ITEM'`, ResultType: 'entity_object' },
                    user,
                ),
                rv.RunView<{ ID: string }>(
                    { EntityName: 'MJ: Roles', ExtraFilter: `Name = '${EscapeText(roleName)}'`, Fields: ['ID'], ResultType: 'simple' },
                    user,
                ),
            ]);
            const taskTypeID = typeRes.Results?.[0]?.ID;
            const roleID = roleRes.Results?.[0]?.ID;
            if (taskTypeID && roleID) {
                const ctx = { Provider: provider, User: user };
                const holderUserIDs = await ActiveRoleHolderIDs(roleID, ctx);
                const personByUser = await ResolvePersonIDsForUsers(holderUserIDs, provider, user, { ActiveOnly: true });
                const personIDs = [...new Set(personByUser.values())];
                const task = await provider.GetEntityObject<mjBizAppsTasksTaskEntity>(TASK_ENTITY, user);
                requireSubclass(task, TASK_ENTITY);
                task.NewRecord();
                task.Name = `${facts.DocumentNumber}: created in ${facts.RailName} (${facts.Amount.toFixed(2)}) — review and send`;
                task.Description = InvoiceReadyTaskDescription(facts);
                task.TypeID = taskTypeID;
                task.Priority = 'Medium';
                task.Status = 'Open';
                if (await task.Save()) {
                    const orderEntityID = provider.EntityByName(ORDER_HEADER_ENTITY)?.ID;
                    const invoiceEntityID = provider.EntityByName(EXTERNAL_INVOICE_ENTITY)?.ID;
                    const personEntityID = provider.EntityByName(TASK_PERSON_ENTITY)?.ID;
                    if (orderEntityID) {
                        await CreateTaskLink(task.ID, orderEntityID, facts.OrderHeaderID, `Order ${facts.OrderNumber}`, ctx);
                    }
                    if (invoiceEntityID) {
                        await CreateTaskLink(task.ID, invoiceEntityID, facts.ExternalInvoiceID, `Invoice ${facts.DocumentNumber}`, ctx);
                    }
                    if (personEntityID) {
                        for (const personID of personIDs) {
                            await CreateTaskAssignment(task.ID, personEntityID, personID, ctx);
                        }
                    }
                }
            }
        } catch (err) {
            LogError(`Order ${facts.OrderNumber}: BillComInvoiceReadyNotifyRole task could not be created: ${err}`);
        }
    }

    const webhookUrl = OrdersSettings.BillComInvoiceReadyWebhookURL;
    if (webhookUrl && typeof fetch === 'function') {
        try {
            const resp = await fetch(webhookUrl, {
                method: 'POST',
                // Awaited inline after the invoice is stamped, so a slow endpoint must not hold the send.
                signal: AbortSignal.timeout(INVOICE_READY_WEBHOOK_TIMEOUT_MS),
                headers: { 'content-type': 'application/json' },
                body: JSON.stringify(InvoiceReadyWebhookBody(facts)),
            });
            if (!resp.ok) {
                LogError(`Order ${facts.OrderNumber}: BillComInvoiceReadyWebhookURL returned HTTP ${resp.status}.`);
            }
        } catch (err) {
            LogError(`Order ${facts.OrderNumber}: BillComInvoiceReadyWebhookURL notification failed: ${err}`);
        }
    }
}
