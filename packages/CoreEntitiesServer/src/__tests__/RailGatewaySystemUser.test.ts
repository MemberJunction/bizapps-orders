/**
 * External-rail gateways (`DefaultBillComGateway`, `DefaultHubSpotPaymentsGateway`,
 * `ConnectorForCompanyIntegration`) must read MJ integration/credential records and invoke
 * connectors as the server's system user, not the signed-in caller.
 *
 * Non-admin Finance users intentionally lack Read permission on `MJ: Credentials` (which stores
 * secrets across the entire MJ instance), yet must be able to run authorized Orders operations
 * ("Check for payments", send/cancel/adopt external invoices) from the UI.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';
import type { IMetadataProvider, UserInfo } from '@memberjunction/core';
import type { MJCompanyIntegrationEntity } from '@memberjunction/core-entities';

const state = vi.hoisted(() => ({
    systemUser: { ID: 'system-user-id', Email: 'system@internal' } as UserInfo | null,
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
                return { ExternalID: 'ext-1', ObjectType: 'invoices', Fields: {} };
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

const SYSTEM: UserInfo = { ID: 'system-user-id', Email: 'system@internal' } as UserInfo;
const FINANCE: UserInfo = { ID: 'finance-user-id', Email: 'tyler.dresh@bluecypress.io' } as UserInfo;

function makeProvider() {
    const entityReads: Array<{ entityName: string; user: UserInfo }> = [];
    const provider = {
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
