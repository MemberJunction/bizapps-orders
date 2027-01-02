/**
 * The saved queries this app ships and the entities its migrations register, read from the repo, for
 * the tests that check those queries against MemberJunction's own rules
 * (`saved-query-relation-gate.test.ts`, `saved-query-record-access.test.ts`).
 */
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { EntityInfo } from '@memberjunction/core';
import { QueryParameterProcessor, type QueryParameterDefinition } from '@memberjunction/query-processor';
import { PostgreSQLDialect, SQLServerDialect, type SQLDialect } from '@memberjunction/sql-dialect';

const REPO = fileURLToPath(new URL('../../../../', import.meta.url));
const QUERIES = join(REPO, 'metadata', 'queries');
const MIGRATIONS = join(REPO, 'migrations');
const ORDERS_SCHEMA = '__mj_BizAppsOrders';
const ROLE_LOOKUP = '@lookup:MJ: Roles.Name=';

/** One value per template parameter, so each query renders as it would on a real run. */
const SAMPLE_VALUES: Record<string, string> = {
    PartyID: '00000000-0000-0000-0000-000000000001',
    CompanyID: '00000000-0000-0000-0000-000000000002',
    PeriodStart: '2026-01-01',
    PeriodEnd: '2026-12-31',
};
/** Parameters that pick a template branch: the query renders once per value. */
const BRANCH_VALUES: Record<string, readonly string[]> = {
    PartyKind: ['person', 'organization'],
};

export interface SavedQuery {
    Name: string;
    SQL: string;
    Dialect: SQLDialect;
    UsesTemplate: boolean;
    /** Role names of the query's `MJ: Query Permissions` rows; empty when it has none. */
    PermittedRoles: string[];
}

interface QueryRecord {
    fields: { Name: string; SQL: string; UsesTemplate: boolean };
    relatedEntities?: {
        'MJ: Query Permissions'?: Array<{ fields: { QueryID: string; RoleID: string } }>;
        'MJ: Query SQLs'?: Array<{ fields: { SQLDialectID: string; SQL: string } }>;
    };
}

/** Read both dialects from the metadata references that MJ actually loads. */
export function ReadSavedQueries(): SavedQuery[] {
    const files = readdirSync(QUERIES).filter((f) => f.startsWith('.') && f.endsWith('.json') && f !== '.mj-sync.json');
    return files.flatMap((file) => {
        const records = JSON.parse(readFileSync(join(QUERIES, file), 'utf8')) as QueryRecord[];
        return records.flatMap(({ fields, relatedEntities }) => {
            const pg = relatedEntities?.['MJ: Query SQLs']?.find(
                (row) => row.fields.SQLDialectID === '@lookup:MJ: SQL Dialects.PlatformKey=postgresql',
            );
            if (!pg) throw new Error(`${file}: missing PostgreSQL query`);
            const roles = (relatedEntities?.['MJ: Query Permissions'] ?? []).map(({ fields: permission }) => {
                if (permission.QueryID !== '@parent:ID') throw new Error(`${file}: permission must reference the parent query`);
                return roleName(file, permission.RoleID);
            });
            const query = { Name: fields.Name, UsesTemplate: fields.UsesTemplate, PermittedRoles: roles };
            return [
                { ...query, Dialect: new SQLServerDialect(), SQL: readSQL(fields.SQL) },
                { ...query, Dialect: new PostgreSQLDialect(), SQL: readSQL(pg.fields.SQL) },
            ];
        });
    });
}

function readSQL(ref: string): string {
    if (!ref.startsWith('@file:')) throw new Error(`Expected SQL file reference, got '${ref.slice(0, 40)}'`);
    return readFileSync(join(QUERIES, ref.slice('@file:'.length)), 'utf8');
}

function roleName(file: string, ref: string): string {
    if (!ref.startsWith(ROLE_LOOKUP)) {
        throw new Error(`${file}: a Query Permission must name its role as '${ROLE_LOOKUP}<Name>', got '${ref}'`);
    }
    return ref.slice(ROLE_LOOKUP.length);
}

function readMigrations(): string[] {
    return readdirSync(MIGRATIONS)
        .filter((f) => f.endsWith('.sql'))
        .sort()
        .map((f) => readFileSync(join(MIGRATIONS, f), 'utf8'));
}

/**
 * The entities this app registers. CodeGen's `[Entity]` inserts carry BaseTable, BaseView, schema in
 * that order; where the insert's VALUES also start with ID, Name, DisplayName, Description and the
 * parent ID, the entity gets its real ID and Name, which the record-access test matches on.
 */
export function ReadRegisteredEntities(): EntityInfo[] {
    const views = new Map<string, string>();
    const identities = new Map<string, { ID: string; Name: string }>();
    const registration = /'(\w+)',\s*'(vw\w+)',\s*'\$\{flyway:defaultSchema\}'/g;
    const quoted = "'(?:[^']|'')*'";
    const fullRegistration = new RegExp(
        `'([0-9a-fA-F-]{36})',\\s*'((?:[^']|'')*)',\\s*${quoted},\\s*(?:${quoted}|NULL),\\s*(?:${quoted}|NULL),\\s*'(\\w+)',\\s*'(vw\\w+)',\\s*'\\$\\{flyway:defaultSchema\\}'`,
        'g',
    );
    for (const sql of readMigrations()) {
        for (const m of sql.matchAll(registration)) views.set(m[1], m[2]);
        for (const m of sql.matchAll(fullRegistration)) identities.set(m[3], { ID: m[1].toUpperCase(), Name: m[2].replace(/''/g, "'") });
    }
    return [...views].map(([baseTable, baseView]) => {
        const identity = identities.get(baseTable);
        return new EntityInfo({
            ID: identity?.ID ?? `${ORDERS_SCHEMA}.${baseTable}`,
            Name: identity?.Name ?? baseTable,
            SchemaName: ORDERS_SCHEMA,
            BaseTable: baseTable,
            BaseView: baseView,
        });
    });
}

/**
 * Entity ID → the roles whose read stays unfiltered, for every entity whose read permissions carry a
 * Record Access filter. The migrations bind the filter to every Allow permission except these roles
 * (`UPDATE [EntityPermission] SET [ReadRLSFilterID] = … WHERE [EntityID] = … AND [RoleID] NOT IN
 * (… [Name] IN (…))`); a later migration's binding replaces an earlier one.
 */
export function ReadRecordAccessReadExemptions(): Map<string, Set<string>> {
    const binding =
        /SET \[ReadRLSFilterID\] = '[^']+'\s*WHERE \[EntityID\] = '([0-9a-fA-F-]{36})'\s*AND \[RoleID\] NOT IN \(\s*SELECT \[ID\] FROM \[\$\{mjSchema\}\]\.\[Role\]\s*WHERE \[Name\] IN \(([^)]*)\)/g;
    const exemptions = new Map<string, Set<string>>();
    for (const sql of readMigrations()) {
        for (const m of sql.matchAll(binding)) {
            exemptions.set(m[1].toUpperCase(), new Set([...m[2].matchAll(/N'([^']+)'/g)].map((n) => n[1])));
        }
    }
    return exemptions;
}

/** The template's parameter names, from `{{ Name ...}}` and `{% if Name ...%}`. */
function templateParameters(sql: string): string[] {
    const names = new Set<string>();
    for (const m of sql.matchAll(/\{\{\s*(\w+)|\{%\s*(?:if|elif)\s+(\w+)/g)) names.add(m[1] ?? m[2]);
    return [...names];
}

/** Every SQL text the query renders to: one per branch value, plus one with no parameters given. */
export function Renderings(query: SavedQuery): Array<{ Label: string; SQL: string }> {
    if (!query.UsesTemplate) return [{ Label: query.Name, SQL: query.SQL }];
    const names = templateParameters(query.SQL);
    const unknown = names.filter((n) => !(n in SAMPLE_VALUES) && !(n in BRANCH_VALUES));
    if (unknown.length > 0) {
        throw new Error(`query '${query.Name}' uses parameter(s) ${unknown.join(', ')}: add a sample value to SAMPLE_VALUES or BRANCH_VALUES`);
    }
    const definitions: QueryParameterDefinition[] = names.map((Name) => ({
        Name,
        Type: 'string',
        IsRequired: false,
        IsServerSet: false,
        ValidationFilters: null,
    }));
    const branch = names.find((n) => n in BRANCH_VALUES);
    const given = Object.fromEntries(names.filter((n) => n in SAMPLE_VALUES).map((n) => [n, SAMPLE_VALUES[n]]));
    const sets: Array<{ Label: string; Params: Record<string, string> }> = branch
        ? BRANCH_VALUES[branch].map((v) => ({ Label: `${query.Name} (${branch}=${v})`, Params: { ...given, [branch]: v } }))
        : [{ Label: `${query.Name} (all parameters)`, Params: given }];
    sets.push({ Label: `${query.Name} (no parameters)`, Params: {} });

    return sets.map(({ Label, Params }) => {
        const result = QueryParameterProcessor.ProcessQueryTemplate(
            { SQL: query.SQL, UsesTemplate: true, Parameters: definitions },
            Params,
            undefined,
            false,
            undefined,
            { DialectKey: query.Dialect.PlatformKey },
        );
        if (!result.success || !result.processedSQL) {
            throw new Error(`${Label}: MJ could not render the template: ${result.error ?? 'no SQL produced'}`);
        }
        return { Label, SQL: result.processedSQL };
    });
}
