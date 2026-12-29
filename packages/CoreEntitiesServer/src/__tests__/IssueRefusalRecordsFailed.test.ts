/**
 * Which payload refusals `IssueOneUnit` records as a `Failed` External Invoice row (golive #510).
 *
 * WHY IT MATTERS. A refusal that is a permanent fact about the unit must be written once as `Failed`:
 * that row is what makes the send sweep skip the unit and what puts it in front of a person on the
 * queue. A permanent refusal that is NOT written leaves the unit `Unsent`, so every sweep builds the
 * payload again, is refused again, and nobody is told. #510 added such a refusal (an allocation that
 * names a line the document does not carry) and listed it in `PERMANENT_REFUSAL`, but `IssueOneUnit`
 * matched only "does not tie", so the row was never written. These cases pin the write itself.
 *
 * The payload builder is replaced so each case can choose the refusal; everything up to it is the same
 * harness as IssueSupersedeClaim.test.ts.
 */
import { describe, expect, it, vi, beforeEach } from 'vitest';

const mocks = vi.hoisted(() => ({
    writes: [] as Array<{ id: string | null; fields: Record<string, unknown> }>,
    refusal: '' as string,
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    return {
        ...actual,
        RunView: class FakeRunView {
            static FromMetadataProvider() {
                return new FakeRunView();
            }
            async RunView(params: { EntityName: string }) {
                const e = params.EntityName;
                if (e.includes('Order Headers')) {
                    return { Success: true, Results: [{ ID: ORDER, OrderNumber: 'ORD-1234', Status: 'Confirmed', CompanyID: COMPANY, BillToOrganizationID: ORG, BillToPersonID: null, ConfirmedAt: '2026-09-01', ExternalDocumentNumber: null, Balance: 600 }] };
                }
                if (e.includes('Order Lines')) return { Success: true, Results: [{ ID: LINE, OrderHeaderID: ORDER, CompanyID: COMPANY }] };
                if (e.includes('External Customers')) return { Success: true, Results: [{ ExternalCustomerRef: 'cus-1' }] };
                return { Success: true, Results: [] };
            }
            async RunViews(specs: Array<{ EntityName: string }>) {
                return specs.map((spec) =>
                    spec.EntityName.includes('Organizations')
                        ? { Success: true, Results: [{ ID: ORG, Email: 'ap@example.test', Name: 'Acme' }] }
                        : { Success: true, Results: [] },
                );
            }
        },
    };
});

vi.mock('../InvoiceRailResolver.js', () => ({
    FindInvoiceRailForCompany: async () => ({
        Config: { PaymentProviderID: PROVIDER, Name: 'Bill.com Sandbox', TypeCode: 'BillCom', CompanyID: COMPANY },
        CheckConfiguration: async () => ({ Success: true }),
        CustomerNameTargets: () => [],
        InvoiceNumberTargets: () => [],
        IssueInvoice: async () => ({ Success: true, Value: { ExternalInvoiceRef: '00e0NEW' } }),
        GetInvoice: async () => ({ Success: true, Value: { ExternalInvoiceRef: '00e0NEW', InvoiceNumber: 'ORD-1234', Total: 600, DueAmount: 600, ScheduledAmount: 0, Status: 'OPEN', Archived: false } }),
    }),
    ResolveInvoiceRail: async () => undefined,
}));

vi.mock('../InvoiceBuilder.js', () => ({
    BuildInvoiceDocuments: async () => ({
        Success: true,
        Documents: [
            {
                Kind: 'Invoice',
                DocumentNumber: 'ORD-1234',
                OrderNumber: 'ORD-1234',
                OrderHeaderID: ORDER,
                CompanyID: COMPANY,
                DueDate: '2026-10-01',
                Gross: 600,
                AmountPaid: 0,
                ChargeTotal: 0,
                TaxTotal: 0,
                Description: 'Order ORD-1234',
                Rows: [{ ProductName: 'Widget', Description: null, Quantity: 1, Amount: 600, IncludedInParent: false }],
            },
        ],
    }),
}));

vi.mock('../ExternalInvoiceBehavior.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../ExternalInvoiceBehavior.js')>()),
    BuildExternalInvoicePayload: () => ({ OK: false, Reason: mocks.refusal }),
}));

import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { IssueOneUnit } from '../IssueExternalInvoiceOperation.js';

const PROVIDER = '11111111-2222-4333-8444-555555555555';
const ORDER = 'aaaaaaaa-2222-4333-8444-555555555555';
const COMPANY = 'bbbbbbbb-2222-4333-8444-555555555555';
const ORG = 'eeeeeeee-2222-4333-8444-555555555555';
const LINE = 'ffffffff-2222-4333-8444-555555555555';

let loadedID: string | null = null;
const fakeProvider = {
    EntityByName: (name: string) => (name.includes('Payment Schedules') ? undefined : { Name: name, GetUserPermisions: () => ({ CanRead: true, CanCreate: true, CanUpdate: true, CanDelete: false }) }),
    RunView: async () => ({ Success: true, Results: [] }),
    RunViews: async (specs: Array<{ EntityName: string }>) =>
        specs.map((spec) =>
            spec.EntityName.includes('Organizations')
                ? { Success: true, Results: [{ ID: ORG, Email: 'ap@example.test', Name: 'Acme' }] }
                : { Success: true, Results: [] },
        ),
    GetEntityObject: async () => ({
        InnerLoad: async (key: { KeyValuePairs?: Array<{ Value: string }> }) => {
            loadedID = key?.KeyValuePairs?.[0]?.Value ?? null;
            return true;
        },
        NewRecord: () => {
            loadedID = null;
        },
        Set: () => undefined,
        SetMany: (fields: Record<string, unknown>) => mocks.writes.push({ id: loadedID, fields }),
        Save: async () => true,
        Get: () => 'new-row-id',
        LatestResult: undefined,
    }),
} as unknown as IMetadataProvider;

const unit = { OrderHeaderID: ORDER, CompanyID: COMPANY, OrderHeaderPaymentScheduleID: null };
const run = (opts: { Preview?: boolean } = {}) => IssueOneUnit(unit, { Preview: false, AllowReissue: false, ...opts }, fakeProvider, {} as UserInfo);
const failedWrites = () => mocks.writes.filter((w) => w.fields.Status === 'Failed');

const NOT_ON_DOCUMENT = `ORD-1234 allocates order line ${LINE}, which is not on the document; refusing rather than sending an incomplete invoice.`;

beforeEach(() => {
    mocks.writes = [];
    mocks.refusal = '';
    loadedID = null;
});

describe('payload refusals that are permanent are recorded once as Failed', () => {
    it('an allocation naming a line that is not on the document', async () => {
        mocks.refusal = NOT_ON_DOCUMENT;
        const out = await run();
        expect(out.ResultCode).toBe('TIE_FAILED');
        expect(failedWrites()).toHaveLength(1);
        expect(String(failedWrites()[0].fields.LastError)).toMatch(/not on the document/);
    });

    it('a payload that does not tie (the case that already worked)', async () => {
        mocks.refusal = 'ORD-1234 does not tie: rows add to 590.00, the unit is 600.00.';
        const out = await run();
        expect(out.ResultCode).toBe('TIE_FAILED');
        expect(failedWrites()).toHaveLength(1);
    });

    it('writes nothing on a preview, even for a permanent refusal', async () => {
        mocks.refusal = NOT_ON_DOCUMENT;
        const out = await run({ Preview: true });
        expect(out.ResultCode).toBe('TIE_FAILED');
        expect(mocks.writes).toHaveLength(0);
    });

    it('a refusal that resolves on its own is refused without a Failed row', async () => {
        mocks.refusal = 'ORD-1234 has nothing owed.';
        const out = await run();
        expect(out.ResultCode).toBe('NOT_INVOICEABLE');
        expect(failedWrites()).toHaveLength(0);
    });
});
