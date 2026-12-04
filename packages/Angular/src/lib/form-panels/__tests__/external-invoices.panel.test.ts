import '@angular/compiler';
import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
    /** Answers handed out in call order: each RunView call takes the next one. */
    answers: [] as Array<{ gate: Promise<void> | null; rows: Array<Record<string, unknown>> }>,
    /** What the customer read in the same batch returns, and the filters each batch asked with. */
    customers: [] as Array<{ ExternalCustomerRef: string | null }>,
    customersFail: false,
    batches: [] as Array<Array<{ EntityName: string; ExtraFilter?: string }>>,
}));

vi.mock('@memberjunction/core', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core')>();
    class RunView {
        async RunView() {
            const next = mocks.answers.shift()!;
            if (next.gate) await next.gate;
            return { Success: true, Results: next.rows };
        }
        /** The panel's load: the invoices first, then the customer when there is one to look up. */
        async RunViews(params: Array<{ EntityName: string; ExtraFilter?: string }>) {
            mocks.batches.push(params);
            const invoices = await this.RunView();
            return params.length > 1 ? [invoices, mocks.customersFail ? { Success: false, Results: [] } : { Success: true, Results: mocks.customers }] : [invoices];
        }
    }
    return { ...actual, RunView };
});

import { ExternalInvoicesPanel } from '../external-invoices.panel';

const ORDER = '3f0c1d9e-6b2a-4c71-9d55-0a1b2c3d4e5f';

/** A panel with `Record` set and its other reads stubbed, without standing up Angular DI. */
function panel(): ExternalInvoicesPanel {
    const p = Object.create(ExternalInvoicesPanel.prototype) as ExternalInvoicesPanel;
    // Field initialisers do not run under Object.create; set the ones load() reads.
    Object.assign(p, {
        loadSeq: 0,
        Rows: [],
        Selected: null,
        Visible: false,
        LoadError: null,
        SendBlocked: null,
        BilledOnSchedule: false,
        ProviderName: 'Bill.com',
        cdr: { detectChanges: vi.fn() },
        loadRail: vi.fn(async () => ({ Present: true, Name: 'Bill.com' })),
        hasPaymentSchedule: vi.fn(async () => false),
        loadReferenceLinker: vi.fn(async () => () => null),
        previewBlock: vi.fn(async () => null),
    });
    (p as unknown as { Record: unknown }).Record = { IsSaved: true, ID: ORDER, Status: 'Confirmed', CompanyID: ORDER };
    return p;
}

const load = (p: ExternalInvoicesPanel) => (p as unknown as { load(): Promise<void> }).load();

beforeEach(() => {
    mocks.answers.length = 0;
    mocks.customers = [];
    mocks.customersFail = false;
    mocks.batches = [];
});

describe('External invoices panel — links to the provider (golive #514)', () => {
    const PROVIDER = '7a1b2c3d-4e5f-4a6b-8c7d-9e0f1a2b3c4d';
    const ORG = '1b2c3d4e-5f6a-4b7c-8d9e-0f1a2b3c4d5e';
    /** A panel on an order with a bill-to organization, whose rail provider is known and whose links resolve. */
    const linked = (): ExternalInvoicesPanel => {
        const p = panel();
        Object.assign(p, {
            loadRail: vi.fn(async () => ({ Present: true, Name: 'Bill.com', ProviderID: PROVIDER })),
            loadReferenceLinker: vi.fn(async () => (providerID: string | null, kind: string, ref: string | null) => (providerID && ref ? `https://provider.example/${kind}/${ref}` : null)),
        });
        Object.assign((p as unknown as { Record: object }).Record, { BillToOrganizationID: ORG, BillToPersonID: null });
        return p;
    };

    it('puts the link on each row that has a reference and reads the customer in the same request', async () => {
        mocks.answers.push({
            gate: null,
            rows: [
                { ID: 'sent', Status: 'Sent', PaymentProviderID: PROVIDER, ExternalInvoiceRef: '00e02ABC' },
                { ID: 'failed', Status: 'Failed', PaymentProviderID: PROVIDER, ExternalInvoiceRef: null },
            ],
        });
        mocks.customers = [{ ExternalCustomerRef: '0cu02ABC' }];

        const p = linked();
        await load(p);

        expect(p.Rows.map((r) => r.ReferenceUrl)).toEqual(['https://provider.example/Invoice/00e02ABC', null]);
        expect(p.Customer).toEqual({ Ref: '0cu02ABC', Url: 'https://provider.example/Customer/0cu02ABC' });
        expect(mocks.batches).toHaveLength(1);
        expect(mocks.batches[0][1].ExtraFilter).toBe(`PaymentProviderID = '${PROVIDER}' AND BillToOrganizationID = '${ORG}'`);
    });

    it('shows the invoices and no customer line when the customer read fails or finds nothing', async () => {
        mocks.answers.push({ gate: null, rows: [{ ID: 'sent', Status: 'Sent', PaymentProviderID: PROVIDER, ExternalInvoiceRef: '00e02ABC' }] });
        mocks.customersFail = true;
        const p = linked();
        await load(p);
        expect(p.Rows).toHaveLength(1);
        expect(p.LoadError).toBeNull();
        expect(p.Customer).toBeNull();
    });

    it('does not look for a customer on an order with no bill-to party', async () => {
        mocks.answers.push({ gate: null, rows: [] });
        const p = panel();
        await load(p);
        expect(mocks.batches[0]).toHaveLength(1);
        expect(p.Customer).toBeNull();
    });
});

describe('External invoices panel — overlapping loads', () => {
    it('keeps the newer rows when an older load finishes last', async () => {
        let release!: () => void;
        const slow = new Promise<void>((r) => (release = r));
        mocks.answers.push({ gate: slow, rows: [{ ID: 'old', Status: 'Failed' }] });
        mocks.answers.push({ gate: null, rows: [{ ID: 'new', Status: 'Sent' }] });

        const p = panel();
        const older = load(p);
        // Start the second load once the first is waiting on its invoice read.
        await vi.waitFor(() => expect(mocks.answers).toHaveLength(1));
        await load(p);
        expect(p.Rows.map((r) => r.ID)).toEqual(['new']);

        release();
        await older;
        expect(p.Rows.map((r) => r.ID)).toEqual(['new']);
    });
});

describe('External invoices panel — Send on an order with nothing to bill (#457)', () => {
    const shown = (p: ExternalInvoicesPanel, balance: number | null) => {
        Object.assign(p, { Visible: true });
        (p as unknown as { Record: { Balance: number | null } }).Record.Balance = balance;
        return p.SendShown;
    };

    it('hides Send once the order is paid in full or was free', () => {
        expect(shown(panel(), 0)).toBe(false);
    });

    it('keeps Send on an order that still owes, on a credit, and when the balance is not loaded', () => {
        expect(shown(panel(), 350)).toBe(true);
        expect(shown(panel(), -20)).toBe(true);
        expect(shown(panel(), null)).toBe(true);
    });
});
