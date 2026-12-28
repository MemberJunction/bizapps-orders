/**
 * External-rail gateways (`DefaultBillComGateway`, `DefaultHubSpotPaymentsGateway`,
 * `ConnectorForCompanyIntegration`) must read MJ integration/credential records and invoke
 * connectors as the server's system user, not the signed-in caller — and every external-rail
 * operation must check the signed-in caller's Orders entity write permissions BEFORE touching
 * the rail so a read-only caller can never trigger a connector call as the system user.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { MJCompanyIntegrationEntity } from '@memberjunction/core-entities';

const state = vi.hoisted(() => ({
    systemUser: { ID: 'system-user-id', Email: 'system@example.test' } as UserInfo | null,
    configCalls: [] as Array<{ user: UserInfo }>,
    connectorCalls: [] as Array<{ verb: string; contextUser: UserInfo }>,
}));

vi.mock('@memberjunction/generic-database-provider', () => ({
    UserCache: { Instance: { GetSystemUser: () => state.systemUser } },
}));

vi.mock('@memberjunction/integration-engine-base', () => ({
    IntegrationEngineBase: {
        Instance: {
            Config: async (_force: boolean, user: UserInfo) => {
                state.configCalls.push({ user });
            },
        },
    },
}));

vi.mock('@memberjunction/integration-engine', () => ({
    ConnectorFactory: {
        Resolve: () => ({
            CreateRecord: async (ctx: { ContextUser: UserInfo }) => {
                state.connectorCalls.push({ verb: 'CreateRecord', contextUser: ctx.ContextUser });
                return { Success: true, ExternalID: 'ext-1', StatusCode: 201 };
            },
            UpdateRecord: async (ctx: { ContextUser: UserInfo }) => {
                state.connectorCalls.push({ verb: 'UpdateRecord', contextUser: ctx.ContextUser });
                return { Success: true, ExternalID: 'ext-1', StatusCode: 200 };
            },
            GetRecord: async (ctx: { ContextUser: UserInfo }) => {
                state.connectorCalls.push({ verb: 'GetRecord', contextUser: ctx.ContextUser });
                return {
                    ExternalID: 'ext-1',
                    ObjectType: 'invoices',
                    Fields: { id: 'ext-1', invoiceNumber: 'ORD-100', totalAmount: 100, dueAmount: 100, archived: false },
                };
            },
            ArchiveInvoice: async (ctx: { ContextUser: UserInfo }) => {
                state.connectorCalls.push({ verb: 'ArchiveInvoice', contextUser: ctx.ContextUser });
                return { Success: true, ExternalID: 'ext-1', StatusCode: 200 };
            },
            FetchChanges: async (ctx: { ContextUser: UserInfo }) => {
                state.connectorCalls.push({ verb: 'FetchChanges', contextUser: ctx.ContextUser });
                return { Records: [], HasMore: false };
            },
        }),
    },
}));

import { ConnectorForCompanyIntegration, DefaultBillComGateway, IntegrationSystemUser } from '../BillComGateway.js';
import { DefaultHubSpotPaymentsGateway } from '../HubSpotPaymentsGateway.js';
import { CancelExternalInvoiceOperation } from '../CancelExternalInvoiceOperation.js';
import { AdoptExternalInvoiceOperation } from '../AdoptExternalInvoiceOperation.js';
import { IssueOneUnit } from '../IssueExternalInvoiceOperation.js';
import { SendExternalInvoicesOperation } from '../SendExternalInvoicesOperation.js';
import { PollExternalPaymentsOperation } from '../PollExternalPaymentsOperation.js';
import { CheckRailCallerPermissions } from '../RailCallerPermission.js';
import {
    EXTERNAL_CUSTOMER_ENTITY,
    EXTERNAL_INVOICE_ENTITY,
    EXTERNAL_PAYMENT_ENTITY,
    ORDER_HEADER_ENTITY,
    PAYMENT_PROVIDER_ENTITY,
    PAYMENT_PROVIDER_TYPE_ENTITY,
} from '../entity-names.js';

const SYSTEM: UserInfo = { ID: 'system-user-id', Email: 'system@example.test' } as UserInfo;
const FINANCE: UserInfo = { ID: 'finance-user-id', Email: 'finance@example.test' } as UserInfo;
const READ_ONLY: UserInfo = { ID: 'readonly-user-id', Email: 'reader@example.test' } as UserInfo;

const INVOICE_ID = '11111111-1111-4111-8111-111111111111';
const ORDER_ID = '22222222-2222-4222-8222-222222222222';
const PROVIDER_ID = '33333333-3333-4333-8333-333333333333';
const PROVIDER_TYPE_ID = '44444444-4444-4444-8444-444444444444';
const COMPANY_ID = '55555555-5555-4555-8555-555555555555';

interface EntityPermMap {
    CanRead?: boolean;
    CanCreate?: boolean;
    CanUpdate?: boolean;
    CanDelete?: boolean;
}

function makeProvider(permsByEntity: Record<string, EntityPermMap> = {}, viewRows: Record<string, unknown[]> = {}) {
    const entityReads: Array<{ entityName: string; user: UserInfo }> = [];
    const provider = {
        EntityByName: (name: string) => {
            if (name.includes('Payment Schedules')) return undefined;
            const p = permsByEntity[name] ?? { CanRead: true, CanCreate: false, CanUpdate: false, CanDelete: false };
            return {
                Name: name,
                GetUserPermisions: () => ({
                    CanRead: !!p.CanRead,
                    CanCreate: !!p.CanCreate,
                    CanUpdate: !!p.CanUpdate,
                    CanDelete: !!p.CanDelete,
                }),
            };
        },
        RunView: async (params: { EntityName: string }) => ({
            Success: true,
            Results: viewRows[params.EntityName] ?? [],
        }),
        RunViews: async (specs: Array<{ EntityName: string }>) =>
            specs.map((s) => ({ Success: true, Results: viewRows[s.EntityName] ?? [] })),
        GetEntityObject: async (entityName: string, user: UserInfo) => {
            entityReads.push({ entityName, user });
            if (entityName === 'MJ: Credentials' && user.ID !== SYSTEM.ID) {
                throw new Error(`User: ${user.Email} Does NOT have permission to Read MJ: Credentials records.`);
            }
            if (entityName === 'MJ: Credentials') {
                return {
                    Values: JSON.stringify({ environment: 'production' }),
                    Load: async () => true,
                };
            }
            if (entityName === 'MJ: Company Integrations') {
                return {
                    ID: 'ci-1',
                    IntegrationID: 'int-1',
                    CredentialID: 'cred-1',
                    Configuration: null,
                    Load: async () => true,
                };
            }
            if (entityName === 'MJ: Integrations') {
                return { ID: 'int-1', Name: 'Bill.com', Load: async () => true };
            }
            throw new Error(`Unexpected entity ${entityName}`);
        },
    } as unknown as IMetadataProvider;
    return { provider, entityReads };
}

const CI = { ID: 'ci-1', IntegrationID: 'int-1', CredentialID: 'cred-1', Configuration: null } as unknown as MJCompanyIntegrationEntity;

beforeEach(() => {
    state.systemUser = SYSTEM;
    state.configCalls.length = 0;
    state.connectorCalls.length = 0;
});

describe('External-rail gateway system-user elevation', () => {
    it('DefaultBillComGateway reads Company Integrations and Credentials as the system user', async () => {
        const { provider, entityReads } = makeProvider();
        const gw = DefaultBillComGateway(provider);

        const ci = await gw.loadCompanyIntegration('ci-1', provider, FINANCE);
        const env = await gw.loadCredentialEnvironment(ci, provider, FINANCE);

        expect(env).toEqual({ Known: true, Environment: 'production' });
        expect(entityReads).toEqual([
            { entityName: 'MJ: Company Integrations', user: SYSTEM },
            { entityName: 'MJ: Credentials', user: SYSTEM },
        ]);
    });

    it('DefaultBillComGateway invokes every Bill.com connector verb with the system user', async () => {
        const { provider, entityReads } = makeProvider();
        const gw = DefaultBillComGateway(provider);

        await gw.createRecord(CI, 'invoices', {}, FINANCE);
        await gw.updateRecord(CI, 'invoices', 'ext-1', {}, FINANCE);
        await gw.getRecord(CI, 'invoices', 'ext-1', FINANCE);
        await gw.archiveInvoice(CI, 'ext-1', FINANCE);
        await gw.fetchChanges(CI, 'receivable-payments', null, FINANCE);
        await gw.findCustomersByAccountNumber!(CI, ['acct-1'], FINANCE);

        expect(state.connectorCalls.map((c) => c.verb)).toEqual([
            'CreateRecord',
            'UpdateRecord',
            'GetRecord',
            'ArchiveInvoice',
            'FetchChanges',
            'FetchChanges',
        ]);
        for (const call of state.connectorCalls) {
            expect(call.contextUser).toBe(SYSTEM);
        }
        for (const cfg of state.configCalls) {
            expect(cfg.user).toBe(SYSTEM);
        }
        for (const read of entityReads) {
            expect(read.entityName).toBe('MJ: Integrations');
            expect(read.user).toBe(SYSTEM);
        }
    });

    it('DefaultHubSpotPaymentsGateway reads Company Integrations and polls HubSpot as the system user', async () => {
        const { provider, entityReads } = makeProvider();
        const gw = DefaultHubSpotPaymentsGateway(provider);

        const ci = await gw.loadCompanyIntegration('ci-1', provider, FINANCE);
        await gw.fetchChanges(ci, 'commerce_payments', '1970-01-01T00:00:00.000Z', ['hs_initial_amount'], FINANCE);

        expect(entityReads).toEqual([
            { entityName: 'MJ: Company Integrations', user: SYSTEM },
            { entityName: 'MJ: Integrations', user: SYSTEM },
        ]);
        expect(state.configCalls).toEqual([{ user: SYSTEM }]);
        expect(state.connectorCalls).toEqual([{ verb: 'FetchChanges', contextUser: SYSTEM }]);
    });

    it('falls back to the caller when UserCache has no system user', async () => {
        state.systemUser = null;
        expect(IntegrationSystemUser(FINANCE)).toBe(FINANCE);

        const { provider, entityReads } = makeProvider();
        await ConnectorForCompanyIntegration(CI, provider, FINANCE);
        expect(state.configCalls).toEqual([{ user: FINANCE }]);
        expect(entityReads).toEqual([{ entityName: 'MJ: Integrations', user: FINANCE }]);
    });
});

describe('Caller permission gate before rail elevation', () => {
    it('fails closed when user or entity metadata is missing', () => {
        const { provider } = makeProvider({ [EXTERNAL_INVOICE_ENTITY]: { CanUpdate: true } });
        expect(CheckRailCallerPermissions(provider, null, [{ EntityName: EXTERNAL_INVOICE_ENTITY, Action: 'Update' }])).toMatch(/Permission denied/);
        expect(CheckRailCallerPermissions({} as IMetadataProvider, FINANCE, [{ EntityName: EXTERNAL_INVOICE_ENTITY, Action: 'Update' }])).toMatch(/Permission denied/);
        expect(CheckRailCallerPermissions(provider, FINANCE, [{ EntityName: EXTERNAL_INVOICE_ENTITY, Action: 'Update' }])).toBeNull();
    });

    it('CancelExternalInvoiceOperation refuses a read-only caller before any connector or credential call', async () => {
        const { provider, entityReads } = makeProvider(
            { [EXTERNAL_INVOICE_ENTITY]: { CanRead: true, CanUpdate: false } },
            {
                [EXTERNAL_INVOICE_ENTITY]: [
                    {
                        ID: INVOICE_ID,
                        OrderHeaderID: ORDER_ID,
                        PaymentProviderID: PROVIDER_ID,
                        OrderHeaderPaymentScheduleID: null,
                        DocumentNumber: 'ORD-100',
                        ExternalInvoiceRef: 'ext-1',
                        Status: 'Sent',
                    },
                ],
                [PAYMENT_PROVIDER_ENTITY]: [{ ID: PROVIDER_ID, CompanyID: COMPANY_ID, Name: 'Bill.com', IsActive: true, IsLiveMode: true, CompanyIntegrationID: 'ci-1', PaymentProviderTypeID: PROVIDER_TYPE_ID }],
                [PAYMENT_PROVIDER_TYPE_ENTITY]: [{ ID: PROVIDER_TYPE_ID, Code: 'BillCom' }],
            },
        );

        const op = new CancelExternalInvoiceOperation() as unknown as {
            InternalExecute(i: { ExternalInvoiceID: string; Reason: string }, p: IMetadataProvider, u: UserInfo): Promise<{ Success: boolean; ResultCode: string; Message?: string }>;
        };
        const out = await op.InternalExecute({ ExternalInvoiceID: INVOICE_ID, Reason: 'duplicate' }, provider, READ_ONLY);

        expect(out.Success).toBe(false);
        expect(out.ResultCode).toBe('ERROR');
        expect(out.Message).toMatch(/permission to Update/i);
        expect(state.connectorCalls).toHaveLength(0);
        expect(entityReads).toHaveLength(0);
    });

    it('AdoptExternalInvoiceOperation refuses a read-only caller (live and preview) before any connector call', async () => {
        const { provider, entityReads } = makeProvider(
            { [EXTERNAL_INVOICE_ENTITY]: { CanRead: true, CanUpdate: false } },
            {
                [EXTERNAL_INVOICE_ENTITY]: [
                    {
                        ID: INVOICE_ID,
                        OrderHeaderID: ORDER_ID,
                        PaymentProviderID: PROVIDER_ID,
                        OrderHeaderPaymentScheduleID: null,
                        DocumentNumber: 'ORD-100',
                        ExternalInvoiceRef: null,
                        Status: 'Sending',
                        Amount: 100,
                    },
                ],
            },
        );

        const op = new AdoptExternalInvoiceOperation() as unknown as {
            InternalExecute(i: { ExternalInvoiceID: string; ExternalInvoiceRef: string; Preview?: boolean }, p: IMetadataProvider, u: UserInfo): Promise<{ Success: boolean; ResultCode: string; Message?: string }>;
        };
        for (const preview of [false, true]) {
            const out = await op.InternalExecute({ ExternalInvoiceID: INVOICE_ID, ExternalInvoiceRef: 'ext-1', Preview: preview }, provider, READ_ONLY);
            expect(out.Success).toBe(false);
            expect(out.ResultCode).toBe('ERROR');
            expect(out.Message).toMatch(/permission to Update/i);
        }
        expect(state.connectorCalls).toHaveLength(0);
        expect(entityReads).toHaveLength(0);
    });

    it('IssueOneUnit and SendExternalInvoicesOperation refuse a read-only caller before any connector call', async () => {
        const { provider, entityReads } = makeProvider(
            {
                [EXTERNAL_INVOICE_ENTITY]: { CanRead: true, CanCreate: false, CanUpdate: false },
                [EXTERNAL_CUSTOMER_ENTITY]: { CanRead: true, CanCreate: false },
            },
            {
                [ORDER_HEADER_ENTITY]: [{ ID: ORDER_ID, OrderNumber: 'ORD-100', Status: 'Confirmed', CompanyID: COMPANY_ID, BillToOrganizationID: null, BillToPersonID: null }],
                [PAYMENT_PROVIDER_TYPE_ENTITY]: [{ ID: PROVIDER_TYPE_ID, Code: 'BillCom' }],
                [PAYMENT_PROVIDER_ENTITY]: [{ ID: PROVIDER_ID, CompanyID: COMPANY_ID, Name: 'Bill.com', IsActive: true, IsLiveMode: true, CompanyIntegrationID: 'ci-1', PaymentProviderTypeID: PROVIDER_TYPE_ID, ProviderTypeCode: 'BillCom' }],
            },
        );

        const issueOut = await IssueOneUnit(
            { OrderHeaderID: ORDER_ID, CompanyID: COMPANY_ID, OrderHeaderPaymentScheduleID: null },
            { Preview: false, AllowReissue: false },
            provider,
            READ_ONLY,
        );
        expect(issueOut.Success).toBe(false);
        expect(issueOut.ResultCode).toBe('ERROR');
        expect(issueOut.Message).toMatch(/permission to Create/i);

        const sweep = new SendExternalInvoicesOperation() as unknown as {
            InternalExecute(i: { Preview?: boolean }, p: IMetadataProvider, u: UserInfo): Promise<{ Success: boolean; Message?: string }>;
        };
        const sweepOut = await sweep.InternalExecute({ Preview: false }, provider, READ_ONLY);
        expect(sweepOut.Success).toBe(false);
        expect(sweepOut.Message).toMatch(/permission to Create/i);

        expect(state.connectorCalls).toHaveLength(0);
        expect(entityReads).toHaveLength(0);
    });

    it('PollExternalPaymentsOperation refuses a read-only caller (live and preview) before any connector call', async () => {
        const { provider, entityReads } = makeProvider({
            [EXTERNAL_PAYMENT_ENTITY]: { CanRead: true, CanCreate: false, CanUpdate: false },
        });

        const op = new PollExternalPaymentsOperation() as unknown as {
            InternalExecute(i: { Preview?: boolean; PaymentProviderID?: string }, p: IMetadataProvider, u: UserInfo): Promise<{ Success: boolean; ResultCode: string; Message?: string }>;
        };
        for (const preview of [false, true]) {
            const out = await op.InternalExecute({ Preview: preview, PaymentProviderID: PROVIDER_ID }, provider, READ_ONLY);
            expect(out.Success).toBe(false);
            expect(out.ResultCode).toBe('ERROR');
            expect(out.Message).toMatch(/permission to Create/i);
        }
        expect(state.connectorCalls).toHaveLength(0);
        expect(entityReads).toHaveLength(0);
    });
});
