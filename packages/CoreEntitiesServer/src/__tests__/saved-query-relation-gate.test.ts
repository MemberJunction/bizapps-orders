/**
 * Every saved query this app ships passes MemberJunction's saved-query relation gate (#1225).
 *
 * From MJ 6.3, a non-Owner, non-System user runs a saved query only when every relation in its FROM
 * and JOIN clauses is a registered entity's base view or base table
 * (`ClientClauseScreen.ResolveStatementEntities`, called by GenericDatabaseProvider's
 * `findUnrecognizedRelationError`). A table function such as `[__mj_BizAppsCommon].[fnBusinessToday]()`
 * is refused before any SQL runs. The form then shows zeros and no error, so nothing at runtime
 * points at the query: `Party Orders Overview` and `Party Order Lifetime` read the business day that
 * way and every non-admin saw 0 orders on Person and Organization forms.
 *
 * This test runs MJ's own gate, not a copy of its rules, over each query in metadata/queries/ as
 * MJ renders it (`QueryParameterProcessor`). The entities it may read are the ones this repo's
 * migrations register (`INSERT INTO [${mjSchema}].[Entity]`: BaseTable, BaseView, schema).
 * Reading another app's entity is legitimate and would need that app's entities added here.
 */
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { EntityInfo } from '@memberjunction/core';
import { ClientClauseScreen } from '@memberjunction/generic-database-provider';
import { QueryParameterProcessor, type QueryParameterDefinition } from '@memberjunction/query-processor';
import { SQLServerDialect } from '@memberjunction/sql-dialect';

const REPO = fileURLToPath(new URL('../../../../', import.meta.url));
const QUERIES = join(REPO, 'metadata', 'queries');
const MIGRATIONS = join(REPO, 'migrations');
const ORDERS_SCHEMA = '__mj_BizAppsOrders';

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

interface SavedQuery {
    Name: string;
    SQL: string;
    UsesTemplate: boolean;
}

/** The queries metadata/queries/ pushes, with the SQL Server text each `@file:` points at. */
function readSavedQueries(): SavedQuery[] {
    const files = readdirSync(QUERIES).filter((f) => f.startsWith('.') && f.endsWith('.json') && f !== '.mj-sync.json');
    return files.flatMap((file) => {
        const records = JSON.parse(readFileSync(join(QUERIES, file), 'utf8')) as Array<{ fields: Record<string, unknown> }>;
        return records.map(({ fields }) => {
            const sqlRef = String(fields.SQL);
            if (!sqlRef.startsWith('@file:')) {
                throw new Error(`${file}: expected SQL to be an @file: reference, got '${sqlRef.slice(0, 40)}'`);
            }
            return {
                Name: String(fields.Name),
                SQL: readFileSync(join(QUERIES, sqlRef.slice('@file:'.length)), 'utf8'),
                UsesTemplate: fields.UsesTemplate === true,
            };
        });
    });
}

/** The entities this app registers: CodeGen's `[Entity]` inserts carry BaseTable, BaseView, schema in that order. */
function readRegisteredEntities(): EntityInfo[] {
    const pairs = new Map<string, string>();
    const registration = /'(\w+)',\s*'(vw\w+)',\s*'\$\{flyway:defaultSchema\}'/g;
    for (const file of readdirSync(MIGRATIONS).filter((f) => f.endsWith('.sql'))) {
        for (const match of readFileSync(join(MIGRATIONS, file), 'utf8').matchAll(registration)) {
            pairs.set(match[1], match[2]);
        }
    }
    return [...pairs].map(
        ([baseTable, baseView]) =>
            new EntityInfo({ ID: `${ORDERS_SCHEMA}.${baseTable}`, Name: baseTable, SchemaName: ORDERS_SCHEMA, BaseTable: baseTable, BaseView: baseView }),
    );
}

/** The template's parameter names, from `{{ Name ...}}` and `{% if Name ...%}`. */
function templateParameters(sql: string): string[] {
    const names = new Set<string>();
    for (const m of sql.matchAll(/\{\{\s*(\w+)|\{%\s*(?:if|elif)\s+(\w+)/g)) names.add(m[1] ?? m[2]);
    return [...names];
}

/** Every SQL text the query renders to: one per branch value, plus one with no parameters given. */
function renderings(query: SavedQuery): Array<{ Label: string; SQL: string }> {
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
    const sets: Array<{ Label: string; Params: Record<string, unknown> }> = branch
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
            { DialectKey: 'sqlserver' },
        );
        if (!result.success || !result.processedSQL) {
            throw new Error(`${Label}: MJ could not render the template: ${result.error ?? 'no SQL produced'}`);
        }
        return { Label, SQL: result.processedSQL };
    });
}

describe('saved queries pass the MJ 6.3 relation gate (#1225)', () => {
    const queries = readSavedQueries();
    const entities = readRegisteredEntities();
    const dialect = new SQLServerDialect();

    it('finds the queries and the entities it checks against', () => {
        // Anti-vacuity: an empty list would pass every check below.
        expect(queries.map((q) => q.Name)).toEqual(
            expect.arrayContaining(['Party Orders Overview', 'Party Order Lifetime', 'Party Customer Roster', 'Overlapping Subscriptions']),
        );
        expect(entities.map((e) => e.BaseView)).toEqual(expect.arrayContaining(['vwOrderHeaders', 'vwSubscriptions']));
    });

    it.each(queries.flatMap(renderings).map((r) => [r.Label, r.SQL] as const))('%s reads only registered entities', (label, sql) => {
        expect(() => ClientClauseScreen.ResolveStatementEntities(sql.trim(), entities, dialect, `query '${label}'`)).not.toThrow();
    });
});
