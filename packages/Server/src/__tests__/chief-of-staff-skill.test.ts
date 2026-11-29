import { existsSync, readFileSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import type { RunViewParams, RunViewResult, UserInfo } from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';

const __filename = fileURLToPath(import.meta.url);
const __dirname = dirname(__filename);
const REPO_ROOT = resolve(__dirname, '../../../..');

const UUID_V4_UPPER = /^[0-9A-F]{8}-[0-9A-F]{4}-4[0-9A-F]{3}-[89AB][0-9A-F]{3}-[0-9A-F]{12}$/;

const USER_A_ID = '11111111-1111-4111-8111-111111111111';
const USER_B_ID = '22222222-2222-4222-8222-222222222222';
const COMPANY_ALPHA_ID = 'A0000001-0001-4001-8001-000000000001';
const COMPANY_BETA_ID = 'B0000002-0002-4002-8002-000000000002';
const CHIEF_OF_STAFF_AGENT_ID = '33333333-3333-4333-8333-333333333333';
const PEPPER_AGENT_A_ID = '44444444-4444-4444-8444-444444444444';
const PEPPER_AGENT_B_ID = '55555555-5555-4555-8555-555555555555';

interface SkillMetadataRecord {
    fields: {
        Name: string;
        Description: string;
        Instructions: string;
        Status: string;
        ActivationMode: string;
        Category?: string;
        IconClass?: string;
        CreatedByUserID: string;
    };
    relatedEntities: {
        'MJ: AI Agent Skills': Array<{
            fields: { AgentID: string; SkillID: string; Status: string };
            primaryKey: { ID: string };
        }>;
        'MJ: AI Skill Actions'?: Array<{
            fields: { SkillID: string; ActionID: string; Role: string; ExposeToModel: boolean };
            primaryKey: { ID: string };
        }>;
    };
    primaryKey: { ID: string };
}

interface ActionMetadataRecord {
    fields: { Name: string; DriverClass: string; Status: string };
}

interface OrderHeaderSummaryRow {
    ID: string;
    OrderNumber: string;
    CompanyID: string;
    SalesRepUserID: string | null;
    Status: 'Draft' | 'Quoted' | 'Confirmed' | 'Voided';
    Balance: number;
}

interface SubscriptionSummaryRow {
    ID: string;
    SubscriptionNumber: string;
    CompanyID: string;
    Status: 'Trialing' | 'Active' | 'Paused' | 'Canceled' | 'Migrated';
    AutoRenew: boolean;
}

interface PersonalAgentInstance {
    ID: string;
    Name: string;
    BaseAgentID: string;
    ForUserID: string;
}

function assertNoSyncBlocks(node: object | Array<object | string | number | boolean | null>, path = '$'): void {
    if (Array.isArray(node)) {
        node.forEach((item, index) => {
            if (item !== null && typeof item === 'object') {
                assertNoSyncBlocks(item, `${path}[${index}]`);
            }
        });
        return;
    }
    expect(Object.prototype.hasOwnProperty.call(node, 'sync'), `Unexpected "sync" block at ${path}`).toBe(false);
    for (const [key, value] of Object.entries(node)) {
        if (value !== null && typeof value === 'object') {
            assertNoSyncBlocks(value, `${path}.${key}`);
        }
    }
}

function makeUser(id: string, name: string, email: string): UserInfo {
    return { ID: id, Name: name, Email: email } as UserInfo;
}

function resolveInheritedSkills(
    personalAgent: PersonalAgentInstance,
    templateAgentId: string,
    templateSkills: string[],
): string[] {
    return UUIDsEqual(personalAgent.BaseAgentID, templateAgentId) ? [...templateSkills] : [];
}

/**
 * Typed RunView harness modeling company-scoped RLS on BizApps Orders receivables and
 * subscriptions. Every read runs through RunView with caller ContextUser — zero raw SQL.
 */
class RlsScopedOrdersRunView {
    private readonly orders: OrderHeaderSummaryRow[];
    private readonly subscriptions: SubscriptionSummaryRow[];
    private readonly userCompanies: Map<string, string[]>;

    constructor(
        orders: OrderHeaderSummaryRow[],
        subscriptions: SubscriptionSummaryRow[],
        userCompanies: Map<string, string[]>,
    ) {
        this.orders = orders;
        this.subscriptions = subscriptions;
        this.userCompanies = userCompanies;
    }

    private isCompanyAuthorized(userId: string, companyId: string): boolean {
        const allowed = this.userCompanies.get(userId) ?? [];
        return allowed.some((id) => UUIDsEqual(id, companyId));
    }

    public async RunView<T>(params: RunViewParams, contextUser?: UserInfo): Promise<RunViewResult<T>> {
        if (!contextUser?.ID) {
            return {
                Success: false,
                Results: [],
                UserViewRunID: '',
                RowCount: 0,
                TotalRowCount: 0,
                ExecutionTime: 0,
                ErrorMessage: 'ContextUser is required for RLS evaluation.',
            };
        }

        if (params.EntityName === 'MJ_BizApps_Orders: Order Headers') {
            const rows = this.orders.filter((row) => this.isCompanyAuthorized(contextUser.ID, row.CompanyID));
            return this.ok(rows as T[]);
        }
        if (params.EntityName === 'MJ_BizApps_Orders: Subscriptions') {
            const rows = this.subscriptions.filter((row) => this.isCompanyAuthorized(contextUser.ID, row.CompanyID));
            return this.ok(rows as T[]);
        }

        return {
            Success: false,
            Results: [],
            UserViewRunID: '',
            RowCount: 0,
            TotalRowCount: 0,
            ExecutionTime: 0,
            ErrorMessage: `Unsupported entity: ${params.EntityName}`,
        };
    }

    private ok<T>(rows: T[]): RunViewResult<T> {
        return {
            Success: true,
            Results: rows,
            UserViewRunID: '',
            RowCount: rows.length,
            TotalRowCount: rows.length,
            ExecutionTime: 1,
            ErrorMessage: '',
        };
    }
}

interface OrdersReceivablesAnswer {
    openOrderNumbers: string[];
    totalOpenBalance: number;
    activeSubscriptionNumbers: string[];
}

async function buildOrdersReceivablesAnswer(
    rv: RlsScopedOrdersRunView,
    contextUser: UserInfo,
): Promise<OrdersReceivablesAnswer> {
    const [ordersRes, subsRes] = await Promise.all([
        rv.RunView<OrderHeaderSummaryRow>({ EntityName: 'MJ_BizApps_Orders: Order Headers' }, contextUser),
        rv.RunView<SubscriptionSummaryRow>({ EntityName: 'MJ_BizApps_Orders: Subscriptions' }, contextUser),
    ]);

    if (!ordersRes.Success || !subsRes.Success) {
        throw new Error('Failed to load orders receivables view.');
    }

    const openConfirmed = ordersRes.Results.filter((o) => o.Status === 'Confirmed' && o.Balance > 0);
    return {
        openOrderNumbers: openConfirmed.map((o) => o.OrderNumber),
        totalOpenBalance: openConfirmed.reduce((sum, o) => sum + o.Balance, 0),
        activeSubscriptionNumbers: subsRes.Results.filter((s) => s.Status === 'Active').map(
            (s) => s.SubscriptionNumber,
        ),
    };
}

describe('BizApps Orders Chief of Staff skill', () => {
    describe('metadata & auto-install integrity', () => {
        it('wires metadata/chief-of-staff-skills into mj-app.json and metadata/.mj-sync.json', () => {
            const manifest = JSON.parse(readFileSync(resolve(REPO_ROOT, 'mj-app.json'), 'utf8')) as {
                metadata?: { directory?: string };
            };
            expect(manifest.metadata?.directory).toBe('metadata');

            const rootSync = JSON.parse(readFileSync(resolve(REPO_ROOT, 'metadata/.mj-sync.json'), 'utf8')) as {
                directoryOrder: string[];
            };
            expect(rootSync.directoryOrder).toContain('chief-of-staff-skills');
            expect(rootSync.directoryOrder.indexOf('chief-of-staff-skills')).toBeGreaterThan(
                rootSync.directoryOrder.indexOf('actions'),
            );

            const folderSync = JSON.parse(
                readFileSync(resolve(REPO_ROOT, 'metadata/chief-of-staff-skills/.mj-sync.json'), 'utf8'),
            ) as { entity: string; pull: { filter: string; relatedEntities: Record<string, object> } };
            expect(folderSync.entity).toBe('MJ: AI Skills');
            expect(folderSync.pull.filter).toContain('Orders, Billing & Subscriptions');
            expect(folderSync.pull.relatedEntities['MJ: AI Agent Skills']).toBeDefined();
            expect(folderSync.pull.relatedEntities['MJ: AI Skill Actions']).toBeDefined();
        });

        it('defines valid UUIDv4 primary keys, zero sync blocks, Chief of Staff grant, real entities, and zero raw SQL in bound actions', () => {
            const skillPath = resolve(REPO_ROOT, 'metadata/chief-of-staff-skills/.chief-of-staff-orders-skill.json');
            const records = JSON.parse(readFileSync(skillPath, 'utf8')) as SkillMetadataRecord[];
            expect(records).toHaveLength(1);

            const skill = records[0];
            assertNoSyncBlocks(records);
            expect(skill.primaryKey.ID).toMatch(UUID_V4_UPPER);
            expect(skill.fields.Name).toBe('Orders, Billing & Subscriptions');
            expect(skill.fields.Status).toBe('Active');
            expect(skill.fields.ActivationMode).toBe('Auto');
            expect(skill.fields.CreatedByUserID).toBe('@lookup:MJ: Users.Name=System');

            const grants = skill.relatedEntities['MJ: AI Agent Skills'];
            expect(grants).toHaveLength(1);
            expect(grants[0].primaryKey.ID).toMatch(UUID_V4_UPPER);
            expect(grants[0].fields.AgentID).toBe('@lookup:MJ: AI Agents.Name=Chief of Staff');
            expect(grants[0].fields.SkillID).toBe('@parent:ID');
            expect(grants[0].fields.Status).toBe('Active');

            const pepperA: PersonalAgentInstance = {
                ID: PEPPER_AGENT_A_ID,
                Name: 'Pepper',
                BaseAgentID: CHIEF_OF_STAFF_AGENT_ID,
                ForUserID: USER_A_ID,
            };
            expect(resolveInheritedSkills(pepperA, CHIEF_OF_STAFF_AGENT_ID, [skill.fields.Name])).toEqual([
                'Orders, Billing & Subscriptions',
            ]);

            expect(skill.fields.Instructions.startsWith('@file:')).toBe(true);
            const relTemplate = skill.fields.Instructions.slice('@file:'.length);
            const templatePath = resolve(REPO_ROOT, 'metadata/chief-of-staff-skills', relTemplate);
            expect(existsSync(templatePath)).toBe(true);
            const markdown = readFileSync(templatePath, 'utf8');
            for (const entityName of [
                'MJ_BizApps_Orders: Order Headers',
                'MJ_BizApps_Orders: Order Lines',
                'MJ_BizApps_Orders: Payment Headers',
                'MJ_BizApps_Orders: Payment Intents',
                'MJ_BizApps_Orders: External Invoices',
                'MJ_BizApps_Orders: External Payments',
                'MJ_BizApps_Orders: Subscriptions',
                'MJ_BizApps_Orders: Subscription Terms',
                'MJ_BizApps_Orders: Entitlement Grants',
                'MJ_BizApps_Orders: Entitlement Access Overrides',
                'MJ_BizApps_Orders: Order Concessions',
                'MJ_BizApps_Orders: Products',
            ]) {
                expect(markdown).toContain(entityName);
            }
            expect(markdown).toContain('RunView');
            expect(markdown).toMatch(/never raw SQL/i);

            // Verify bound Generate Invoice action exists in metadata/actions and contains zero raw SQL
            const actionsMeta = JSON.parse(
                readFileSync(resolve(REPO_ROOT, 'metadata/actions/.orders-actions.json'), 'utf8'),
            ) as ActionMetadataRecord[];
            const activeActionNames = new Set(actionsMeta.map((a) => a.fields.Name));

            const skillActions = skill.relatedEntities['MJ: AI Skill Actions'] ?? [];
            expect(skillActions).toHaveLength(3);
            for (const sa of skillActions) {
                expect(sa.primaryKey.ID).toMatch(UUID_V4_UPPER);
                expect(sa.fields.SkillID).toBe('@parent:ID');
            }
            const boundActionNames = skillActions.map((sa) => sa.fields.ActionID.replace('@lookup:MJ: Actions.Name=', ''));
            expect(boundActionNames).toEqual(expect.arrayContaining(['Generate Invoice', 'Get Records', 'Get Record']));
            expect(activeActionNames.has('Generate Invoice')).toBe(true);

            const invoiceActionSource = readFileSync(
                resolve(REPO_ROOT, 'packages/Server/src/custom/generate-invoice.action.ts'),
                'utf8',
            );
            expect(invoiceActionSource).not.toMatch(/\bExecuteSQL\b|\bRawSQL\b/);
            expect(invoiceActionSource).toContain('params.ContextUser');
        });
    });

    describe('two-user RLS isolation', () => {
        it('returns strictly company-scoped receivables and subscriptions for User A vs User B', async () => {
            const userA = makeUser(USER_A_ID, 'Alpha AR Lead', 'ar@alpha.example');
            const userB = makeUser(USER_B_ID, 'Beta AR Lead', 'ar@beta.example');

            const pepperA: PersonalAgentInstance = {
                ID: PEPPER_AGENT_A_ID,
                Name: 'Pepper (Alpha)',
                BaseAgentID: CHIEF_OF_STAFF_AGENT_ID,
                ForUserID: USER_A_ID,
            };
            const pepperB: PersonalAgentInstance = {
                ID: PEPPER_AGENT_B_ID,
                Name: 'Pepper (Beta)',
                BaseAgentID: CHIEF_OF_STAFF_AGENT_ID,
                ForUserID: USER_B_ID,
            };
            expect(
                resolveInheritedSkills(pepperA, CHIEF_OF_STAFF_AGENT_ID, ['Orders, Billing & Subscriptions']),
            ).toEqual(
                resolveInheritedSkills(pepperB, CHIEF_OF_STAFF_AGENT_ID, ['Orders, Billing & Subscriptions']),
            );

            const rv = new RlsScopedOrdersRunView(
                [
                    {
                        ID: 'O1111111-1111-4111-8111-111111111111',
                        OrderNumber: 'ORD-ALPHA-1001',
                        CompanyID: COMPANY_ALPHA_ID,
                        SalesRepUserID: USER_A_ID,
                        Status: 'Confirmed',
                        Balance: 4500,
                    },
                    {
                        ID: 'O2222222-2222-4222-8222-222222222222',
                        OrderNumber: 'ORD-BETA-2002',
                        CompanyID: COMPANY_BETA_ID,
                        SalesRepUserID: USER_B_ID,
                        Status: 'Confirmed',
                        Balance: 29800,
                    },
                ],
                [
                    {
                        ID: 'S1111111-1111-4111-8111-111111111111',
                        SubscriptionNumber: 'SUB-ALPHA-01',
                        CompanyID: COMPANY_ALPHA_ID,
                        Status: 'Active',
                        AutoRenew: true,
                    },
                    {
                        ID: 'S2222222-2222-4222-8222-222222222222',
                        SubscriptionNumber: 'SUB-BETA-09',
                        CompanyID: COMPANY_BETA_ID,
                        Status: 'Active',
                        AutoRenew: false,
                    },
                ],
                new Map<string, string[]>([
                    [USER_A_ID, [COMPANY_ALPHA_ID]],
                    [USER_B_ID, [COMPANY_BETA_ID]],
                ]),
            );

            const [answerA, answerB] = await Promise.all([
                buildOrdersReceivablesAnswer(rv, userA),
                buildOrdersReceivablesAnswer(rv, userB),
            ]);

            expect(answerA).toEqual({
                openOrderNumbers: ['ORD-ALPHA-1001'],
                totalOpenBalance: 4500,
                activeSubscriptionNumbers: ['SUB-ALPHA-01'],
            });
            expect(answerB).toEqual({
                openOrderNumbers: ['ORD-BETA-2002'],
                totalOpenBalance: 29800,
                activeSubscriptionNumbers: ['SUB-BETA-09'],
            });

            // Missing ContextUser fails closed
            const unauth = await rv.RunView<OrderHeaderSummaryRow>(
                { EntityName: 'MJ_BizApps_Orders: Order Headers' },
                undefined,
            );
            expect(unauth.Success).toBe(false);
            expect(unauth.Results).toEqual([]);
        });
    });
});
