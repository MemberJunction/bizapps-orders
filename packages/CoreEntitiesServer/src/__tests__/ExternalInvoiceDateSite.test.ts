/**
 * The SITE that dates an invoice sent through a rail: `IssueOneUnit` (bc-aidp-next-golive#517).
 *
 * The rule, that an issue instant is read as a BUSINESS day, is `ExternalInvoiceDate`, proven in
 * `ExternalInvoiceBehavior.test.ts`. This file proves the send reaches that rule: the date handed to
 * the rail is the business day, and the business zone is loaded before the date is read. An unloaded
 * engine answers in UTC, which is the original fault with nothing failing.
 *
 * `EVENING` is 02:32 UTC on the 8th, which is 21:32 EST on the 7th. The order below was confirmed at
 * that instant and has no payment schedule, so its `ConfirmedAt` is the issue instant.
 */
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
    sentInvoiceDates: [] as string[],
    calls: [] as string[],
}));

const EVENING = '2026-12-08T02:32:47.088Z';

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
                    return { Success: true, Results: [{ ID: ORDER, OrderNumber: 'ORD-0001', Status: 'Confirmed', CompanyID: COMPANY, BillToOrganizationID: ORG, BillToPersonID: null, ConfirmedAt: EVENING, ExternalDocumentNumber: null, Balance: 600 }] };
                }
                if (e.includes('Order Lines')) return { Success: true, Results: [{ ID: LINE, OrderHeaderID: ORDER, CompanyID: COMPANY }] };
                if (e.includes('External Customers')) return { Success: true, Results: [{ ExternalCustomerRef: 'cus-1' }] };
                if (e.includes('Organizations')) return { Success: true, Results: [{ ID: ORG, Name: 'Placeholder Co', Email: 'ap@placeholder.test', PrimaryEmail: null }] };
                return { Success: true, Results: [] };
            }
        },
    };
});

vi.mock('../RailCustomerNameLimit.js', async (importOriginal) => ({
    ...(await importOriginal<typeof import('../RailCustomerNameLimit.js')>()),
    CheckRailCustomerName: async () => null,
    CheckRailInvoiceNumber: async () => null,
}));

vi.mock('../InvoiceRailResolver.js', () => ({
    FindInvoiceRailForCompany: async () => ({
        Config: { PaymentProviderID: PROVIDER, Name: 'Bill.com Sandbox', TypeCode: 'BillCom', CompanyID: COMPANY },
        CheckConfiguration: async () => ({ Success: true }),
        CustomerNameTargets: () => [],
        InvoiceNumberTargets: () => [],
        CheckCustomer: () => null,
        EnsureCustomer: async () => ({ Success: true, Value: { ExternalCustomerRef: 'cus-1' } }),
        IssueInvoice: async (facts: { InvoiceDate: string }) => {
            mocks.calls.push('issue');
            mocks.sentInvoiceDates.push(facts.InvoiceDate);
            return { Success: true, Value: { ExternalInvoiceRef: '00e0NEW' } };
        },
        GetInvoice: async () => ({ Success: true, Value: { ExternalInvoiceRef: '00e0NEW', InvoiceNumber: 'ORD-0001', Total: 600, DueAmount: 600, ScheduledAmount: 0, Status: 'OPEN', Archived: false } }),
    }),
    ResolveInvoiceRail: async () => undefined,
}));

vi.mock('../InvoiceBuilder.js', () => ({
    BuildInvoiceDocuments: async () => ({
        Success: true,
        Documents: [
            {
                Kind: 'Invoice',
                DocumentNumber: 'ORD-0001',
                OrderNumber: 'ORD-0001',
                OrderHeaderID: ORDER,
                CompanyID: COMPANY,
                DueDate: '2026-12-31',
                Gross: 600,
                AmountPaid: 0,
                ChargeTotal: 0,
                TaxTotal: 0,
                Description: 'Order ORD-0001',
                Rows: [{ ProductName: 'Widget', Description: null, Quantity: 1, Amount: 600, IncludedInParent: false }],
            },
        ],
    }),
}));

import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import { BusinessTimeZoneEngine, type InstanceConfigurationRow } from '@mj-biz-apps/common-entities';
import { IssueOneUnit } from '../IssueExternalInvoiceOperation.js';

const PROVIDER = '11111111-2222-4333-8444-555555555555';
const ORDER = 'aaaaaaaa-2222-4333-8444-555555555555';
const COMPANY = 'bbbbbbbb-2222-4333-8444-555555555555';
const ORG = 'eeeeeeee-2222-4333-8444-555555555555';
const LINE = 'ffffffff-2222-4333-8444-555555555555';

const fakeProvider = {
    EntityByName: (name: string) => (name.includes('Payment Schedules') ? undefined : { Name: name, GetUserPermisions: () => ({ CanRead: true, CanCreate: true, CanUpdate: true, CanDelete: false }) }),
    GetEntityObject: async () => ({
        InnerLoad: async () => true,
        NewRecord: () => undefined,
        Set: () => undefined,
        SetMany: () => undefined,
        Save: async () => true,
        Get: () => 'new-row-id',
        LatestResult: undefined,
    }),
} as unknown as IMetadataProvider;

const engine = BusinessTimeZoneEngine.Instance as unknown as { _configurations: InstanceConfigurationRow[]; _loaded: boolean };
const saved = { rows: engine._configurations, loaded: engine._loaded, tz: process.env.TZ };

const send = () =>
    IssueOneUnit({ OrderHeaderID: ORDER, CompanyID: COMPANY, OrderHeaderPaymentScheduleID: null }, { Preview: false, AllowReissue: false }, fakeProvider, {} as UserInfo);

describe('the invoice date IssueOneUnit sends to the rail', () => {
    beforeEach(() => {
        mocks.sentInvoiceDates = [];
        mocks.calls = [];
        engine._configurations = [
            {
                FeatureKey: 'BizApps.BusinessTimeZone',
                Value: '{"iana":"America/New_York","sql":"Eastern Standard Time"}',
                DefaultValue: '{"iana":"UTC","sql":"UTC"}',
            } as InstanceConfigurationRow,
        ];
        engine._loaded = true;
        process.env.TZ = 'Asia/Kolkata';
    });

    afterEach(() => {
        engine._configurations = saved.rows;
        engine._loaded = saved.loaded;
        if (saved.tz === undefined) delete process.env.TZ;
        else process.env.TZ = saved.tz;
        vi.restoreAllMocks();
    });

    it('is the business day of the issue instant, not its UTC day', async () => {
        const out = await send();
        expect(out.ResultCode).toBe('SENT');
        expect(mocks.sentInvoiceDates).toEqual(['2026-12-07']);
    });

    it('loads the business zone before the date is read', async () => {
        const config = vi.spyOn(BusinessTimeZoneEngine.Instance, 'Config').mockImplementation(() => {
            mocks.calls.push('config');
            return Promise.resolve(undefined);
        });
        await send();
        expect(config).toHaveBeenCalledWith(false, expect.anything(), fakeProvider);
        expect(mocks.calls).toEqual(['config', 'issue']);
    });
});
