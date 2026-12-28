/**
 * @fileoverview `BillCom` invoice rail — our facts in, Bill.com's wire shapes out, and back.
 *
 * WHAT THIS FILE KNOWS THAT NOTHING ELSE SHOULD:
 *
 *   · An invoice is created with `customer: { id }` and MUST NOT carry `customerId`. BILL's read and
 *     write DTOs disagree here, and the connector's live write verification found that sending the
 *     read-side name fails every create with HTTP 400 (Integrations `Finance/BillCom/docs/SUPPORT.md`).
 *   · Totals are `totalAmount`, `dueAmount`, `scheduledAmount`, `creditAmount`. There is no
 *     `paidAmount`; paid is derived, and `dueAmount === 0` with `scheduledAmount > 0` means promised,
 *     not banked.
 *   · Cancellation is the `archived` flag, never a status. The v3 archive endpoint is not exposed by
 *     the connector (upstream ask U1); until it is, this rail asks for `archived: true` through the
 *     generic update and READS BACK to confirm. If BILL ignores the flag the cancel is refused,
 *     permanently, with the reason — never reported as done.
 *   · A receivable payment fans out across invoices in `invoicePayments[]`; `status` is an object
 *     whose vocabulary is classified by `ExternalPaymentBehavior`, not here.
 *   · The connector does not yet apply the `updatedTime` watermark filter (upstream ask U2), so
 *     `FetchPaymentsSince` narrows locally after the fetch. Correct, and slower than it should be.
 *
 * LIVE-MODE MISMATCH IS REFUSED BEFORE THE FIRST CALL. A live provider row pointed at a sandbox
 * credential would send a real customer a sandbox invoice, or record sandbox money as cash.
 *
 * @module @mj-biz-apps/orders-core-entities-server
 */
import { RegisterClass } from '@memberjunction/global';
import {
    BaseInvoiceRail,
    type RailCustomerFacts,
    type RailInvoiceFacts,
    type RailInvoiceSnapshot,
    type RailPaymentRecord,
    type RailResult,
} from './BaseInvoiceRail.js';
import { BillComGateway, type BillComGatewaySeams } from './BillComGateway.js';
import { OrdersSettings } from './OrdersSettings.js';
import type { MJCompanyIntegrationEntity } from '@memberjunction/core-entities';
import type { ExternalFieldTarget } from '@mj-biz-apps/common-entities';

/** What a retry could plausibly change. Anything else is a fact about the data, and retrying it is noise. */
// HTTP status codes count only when they stand alone: `500.00` (money) and `INV-500` (a document
// number) must not read as a server error, or a permanent refusal is retried forever.
export const BILLCOM_TRANSIENT = /timeout|timed out|ECONN|ETIMEDOUT|EAI_AGAIN|socket|rate limit|too many|session|(?<![\d.\-])(?:5\d\d|401|429)(?![\d.])/i;

/** BILL's customer name and invoice number, as the connector's integration metadata names them. */
const BILLCOM_CUSTOMER_NAME: ExternalFieldTarget = { Integration: 'Bill.com', Object: 'customers', Field: 'name' };
const BILLCOM_INVOICE_NUMBER: ExternalFieldTarget = { Integration: 'Bill.com', Object: 'invoices', Field: 'invoiceNumber' };

const num = (v: unknown): number => (v == null || v === '' ? 0 : Number(v));

/** A rail timestamp → canonical ISO-8601 UTC (`…Z`), or null when it cannot be read. Never compare rail strings raw. */
export function CanonicalInstant(v: unknown): string | null {
    if (v == null || v === '') return null;
    const ms = typeof v === 'number' ? v : Date.parse(String(v));
    return Number.isFinite(ms) ? new Date(ms).toISOString() : null;
}

/** BILL returns several fields as objects; flatten to the string a decision table can read. */
const str = (v: unknown): string | null => {
    if (v == null) return null;
    if (typeof v === 'object') {
        const o = v as Record<string, unknown>;
        const inner = o.value ?? o.name ?? o.status ?? o.id;
        return inner == null ? JSON.stringify(v) : String(inner);
    }
    return String(v);
};

@RegisterClass(BaseInvoiceRail, 'BillCom')
export class BillComInvoiceRail extends BaseInvoiceRail {
    private fail<T>(reason: string): RailResult<T> {
        return { Success: false, Reason: reason, Transient: BILLCOM_TRANSIENT.test(reason) };
    }

    /** The Company Integration and gateway, with the live-mode check done once per call. */
    private async session(): Promise<{ gw: BillComGatewaySeams; ci: MJCompanyIntegrationEntity }> {
        if (!this.Provider || !this.User) throw new Error('BillComInvoiceRail needs Provider and User; resolve it through ResolveInvoiceRail.');
        if (!this.Config.CompanyIntegrationID) {
            throw new Error(
                `Payment provider '${this.Config.Name}' has no CompanyIntegrationID. Bill.com cannot be reached without the ` +
                    `MJ Company Integration that holds its credential; set it on the provider row.`,
            );
        }
        const gw = BillComGateway(this.Provider);
        const ci = await gw.loadCompanyIntegration(this.Config.CompanyIntegrationID, this.Provider, this.User);
        const env = await gw.loadCredentialEnvironment(ci, this.Provider, this.User);
        if (env.Known === false) {
            // REFUSING, NOT SKIPPING. This check previously treated "could not tell" as "carry on",
            // which meant a connection configured any way the reader did not expect — no credential row,
            // a credential that would not parse, an encrypted value that arrived encrypted — ran with no
            // environment check at all. The whole point of the check is the case where we are unsure.
            throw new Error(
                `Payment provider '${this.Config.Name}' cannot be used: this app cannot tell whether its Bill.com ` +
                    `connection points at sandbox or production, because ${env.Reason}. Refusing rather than risking a real ` +
                    `customer receiving a sandbox invoice, or sandbox money being recorded as cash.`,
            );
        }
        if ((env.Environment === 'production') !== this.Config.IsLiveMode) {
            throw new Error(
                `Payment provider '${this.Config.Name}' is ${this.Config.IsLiveMode ? 'LIVE' : 'not live'} but its Bill.com connection is ` +
                    `'${env.Environment}'. Refusing rather than sending a real customer a sandbox invoice, or recording sandbox money as cash.`,
            );
        }
        return { gw, ci };
    }

    public override async CheckConfiguration(): Promise<RailResult<true>> {
        try {
            await this.session();
            return { Success: true, Value: true };
        } catch (e) {
            return { Success: false, Transient: false, Reason: e instanceof Error ? e.message : String(e) };
        }
    }

    /** BILL's customer name. Business Central holds no customer data, so BILL's limit is the only one. */
    public override CustomerNameTargets(): ExternalFieldTarget[] {
        return [BILLCOM_CUSTOMER_NAME];
    }

    public override InvoiceNumberTargets(): ExternalFieldTarget[] {
        return [BILLCOM_INVOICE_NUMBER];
    }

    /** BILL creates no customer without an email; the invoice is emailed to it. */
    public override CheckCustomer(f: RailCustomerFacts): { Code: 'NO_CUSTOMER_EMAIL'; Reason: string } | null {
        if (f.Email?.trim()) return null;
        return {
            Code: 'NO_CUSTOMER_EMAIL',
            Reason: `Bill.com requires a customer email and ${f.Name} has none. Add a billing email to the ${f.PartyKind.toLowerCase()} and send again.`,
        };
    }

    public override async EnsureCustomer(f: RailCustomerFacts): Promise<RailResult<{ ExternalCustomerRef: string }>> {
        try {
            const { gw, ci } = await this.session();
            const candidateKeys = [f.AccountNumber, f.PartyID].filter((k): k is string => !!k?.trim());
            if (typeof gw.findCustomersByAccountNumber === 'function' && candidateKeys.length > 0) {
                const matches = await gw.findCustomersByAccountNumber(ci, candidateKeys, this.User!);
                if (matches.length === 1) {
                    return { Success: true, Value: { ExternalCustomerRef: matches[0].ExternalID } };
                }
                if (matches.length > 1) {
                    const list = matches.map((m) => `${m.ExternalID}${m.Name ? ` (${m.Name})` : ''}`).join(', ');
                    return {
                        Success: false,
                        Transient: false,
                        Reason:
                            `Bill.com holds ${matches.length} active customers with accountNumber matching ${f.Name} (${candidateKeys.join(' / ')}): ${list}. ` +
                            `Record the intended ExternalCustomer mapping row or archive the duplicate in Bill.com before sending.`,
                    };
                }
            }
            if (!OrdersSettings.BillComCreateCustomerOnSend) {
                return {
                    Success: false,
                    Transient: false,
                    Reason:
                        `No ExternalCustomer mapping or matching Bill.com customer was found for ${f.Name} (${f.PartyID}), ` +
                        `and BillComCreateCustomerOnSend is disabled. Load the Bill.com customer mapping (scripts/load-billcom-customer-map.mjs) ` +
                        `or set BillComCreateCustomerOnSend to true to allow creating new customers on send.`,
                };
            }
            const missing = this.CheckCustomer(f);
            if (missing) return this.fail(missing.Reason);
            const attrs: Record<string, unknown> = {
                name: f.Name,
                email: f.Email,
                // Our party id (or explicit account number), so the link survives even if our mapping row is lost.
                accountNumber: f.AccountNumber?.trim() || f.PartyID,
            };
            if (f.AddressLines.length || f.City || f.PostalCode) {
                attrs.billingAddress = {
                    line1: f.AddressLines[0] ?? null,
                    line2: f.AddressLines[1] ?? null,
                    city: f.City,
                    stateOrProvince: f.State,
                    zipOrPostalCode: f.PostalCode,
                    country: f.Country,
                };
            }
            const r = await gw.createRecord(ci, 'customers', attrs, this.User!);
            if (!r.Success || !r.ExternalID) return this.fail(r.ErrorMessage ?? `Bill.com refused the customer (HTTP ${r.StatusCode}).`);
            return { Success: true, Value: { ExternalCustomerRef: r.ExternalID } };
        } catch (e) {
            return this.fail(e instanceof Error ? e.message : String(e));
        }
    }

    public override async IssueInvoice(f: RailInvoiceFacts): Promise<RailResult<{ ExternalInvoiceRef: string }>> {
        try {
            if (!f.Lines.length) return this.fail(`${f.DocumentNumber} has no lines; Bill.com will not accept an empty invoice.`);
            const { gw, ci } = await this.session();
            const attrs: Record<string, unknown> = {
                invoiceNumber: f.DocumentNumber,
                invoiceDate: f.InvoiceDate,
                // Write shape: an InvoiceCustomer object. NOT `customerId` — see the file header.
                customer: { id: f.ExternalCustomerRef },
                invoiceLineItems: f.Lines.map((l) => ({ description: l.Description, quantity: l.Quantity, price: l.UnitPrice })),
            };
            if (f.DueDate) attrs.dueDate = f.DueDate;
            if (f.Memo) attrs.description = f.Memo;
            const r = await gw.createRecord(ci, 'invoices', attrs, this.User!);
            if (!r.Success || !r.ExternalID) return this.fail(r.ErrorMessage ?? `Bill.com refused the invoice (HTTP ${r.StatusCode}).`);
            return { Success: true, Value: { ExternalInvoiceRef: r.ExternalID } };
        } catch (e) {
            return this.fail(e instanceof Error ? e.message : String(e));
        }
    }

    public override async GetInvoice(ref: string): Promise<RailResult<RailInvoiceSnapshot | null>> {
        try {
            const { gw, ci } = await this.session();
            const rec = await gw.getRecord(ci, 'invoices', ref, this.User!);
            if (!rec) return { Success: true, Value: null };
            const x = rec.Fields;
            const sentAt = CanonicalInstant(x.sentTime ?? x.lastSentTime ?? x.emailSentTime ?? x.sentAt);
            const rawSentFlag = x.sentToCustomer ?? x.isSent ?? x.emailed;
            const sentToCustomer: boolean | null =
                typeof rawSentFlag === 'boolean'
                    ? rawSentFlag
                    : sentAt != null
                        ? true
                        : null;
            return {
                Success: true,
                Value: {
                    ExternalInvoiceRef: ref,
                    InvoiceNumber: str(x.invoiceNumber),
                    Total: num(x.totalAmount),
                    DueAmount: num(x.dueAmount),
                    ScheduledAmount: num(x.scheduledAmount),
                    Status: str(x.status),
                    Archived: x.archived === true,
                    ...(sentToCustomer !== null ? { SentToCustomer: sentToCustomer } : {}),
                    ...(sentAt !== null ? { SentToCustomerAt: sentAt } : {}),
                },
            };
        } catch (e) {
            return this.fail(e instanceof Error ? e.message : String(e));
        }
    }

    public override async CancelInvoice(ref: string): Promise<RailResult<{ Archived: true }>> {
        try {
            const { gw, ci } = await this.session();
            // POST /invoices/{id}/archive — the only verb BILL honours (spike S1: PUT {archived:true} is a
            // 400, "customer: must not be null"). Idempotent, so a retry after a lost response is safe.
            const r = await gw.archiveInvoice(ci, ref, this.User!);
            if (!r.Success) return this.fail(r.ErrorMessage ?? `Bill.com refused the archive (HTTP ${r.StatusCode}).`);
            const back = await this.GetInvoice(ref);
            if (!back.Success) return back as RailResult<{ Archived: true }>;
            if (!back.Value?.Archived) {
                return {
                    Success: false,
                    Transient: false,
                    Reason: `Bill.com answered the archive with HTTP ${r.StatusCode} but ${ref} still reads archived: false. Archive it in Bill.com and record the cancel here.`,
                };
            }
            return { Success: true, Value: { Archived: true } };
        } catch (e) {
            return this.fail(e instanceof Error ? e.message : String(e));
        }
    }

    public override async FetchPaymentsSince(
        watermark: string | null,
    ): Promise<RailResult<{ Payments: RailPaymentRecord[]; NewWatermark: string | null }>> {
        try {
            const { gw, ci } = await this.session();
            const batch = await gw.fetchChanges(ci, 'receivable-payments', watermark, this.User!);
            // Compare INSTANTS, never strings: BILL may write `+0000` where we wrote `Z`, and a
            // non-UTC offset compares wrong by hours lexically. UpdatedAt is canonical ISO-Z after
            // NormalizeReceivablePayment, so ISO-Z strings do order lexically — but the watermark the
            // caller hands us may be anything, so it is parsed here too.
            const sinceMs = watermark ? Date.parse(watermark) : NaN;
            const payments = batch.Records.map((r) => NormalizeReceivablePayment(r.ExternalID, r.Fields)).filter(
                // Local narrowing until the connector applies the filter (U2). A record with no readable
                // updatedTime is kept — dropping it would hide a payment.
                (p) => !Number.isFinite(sinceMs) || !p.UpdatedAt || Date.parse(p.UpdatedAt) >= sinceMs,
            );
            const newWatermark = payments.reduce<string | null>(
                (max, p) => (p.UpdatedAt && (!max || p.UpdatedAt > max) ? p.UpdatedAt : max),
                CanonicalInstant(batch.NewWatermarkValue),
            );
            return { Success: true, Value: { Payments: payments, NewWatermark: newWatermark } };
        } catch (e) {
            return this.fail(e instanceof Error ? e.message : String(e));
        }
    }

    /** The stored `receivable-payments` payload is BILL's own record, so it normalizes as on fetch (#814). */
    public override RestorePaymentRecord(externalPaymentRef: string, payload: Record<string, unknown>): RailPaymentRecord | null {
        return NormalizeReceivablePayment(externalPaymentRef, payload);
    }
}

/** One `receivable-payments` record as BILL returns it → the rail-neutral shape. Exported for tests. */
export function NormalizeReceivablePayment(externalID: string, x: Record<string, unknown>): RailPaymentRecord {
    const ip = Array.isArray(x.invoicePayments) ? (x.invoicePayments as Array<Record<string, unknown>>) : [];
    return {
        ExternalPaymentRef: externalID,
        ExternalCustomerRef: str(x.customerId),
        Amount: num(x.amount),
        UnappliedAmount: num(x.unappliedAmount),
        PaymentDate: str(x.paymentDate)?.slice(0, 10) ?? null,
        Status: str(x.status),
        OnlinePayment: typeof x.onlinePayment === 'boolean' ? x.onlinePayment : null,
        CurrencyCode: str(x.currency ?? x.currencyCode ?? x.Currency)?.trim().toUpperCase() || null,
        ReceivablesType: str(x.receivablesType),
        UpdatedAt: CanonicalInstant(x.updatedTime),
        InvoicePayments: ip.map((p) => ({ ExternalInvoiceRef: String(p.invoiceId ?? ''), Amount: num(p.amount), PaymentDate: str(p.paymentDate) })),
        Raw: x,
    };
}

/** Tree-shaking anchor — call from the server bootstrap. */
export function LoadBillComInvoiceRail(): void {
    void BillComInvoiceRail;
}
