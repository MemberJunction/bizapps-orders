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
import { describe, expect, it } from 'vitest';
import { ClientClauseScreen } from '@memberjunction/generic-database-provider';
import { SQLServerDialect } from '@memberjunction/sql-dialect';
import { ReadRegisteredEntities, ReadSavedQueries, Renderings } from './savedQueries';

describe('saved queries pass the MJ 6.3 relation gate (#1225)', () => {
    const queries = ReadSavedQueries();
    const entities = ReadRegisteredEntities();
    const dialect = new SQLServerDialect();

    it('finds the queries and the entities it checks against', () => {
        // Anti-vacuity: an empty list would pass every check below.
        expect(queries.map((q) => q.Name)).toEqual(
            expect.arrayContaining(['Party Orders Overview', 'Party Order Lifetime', 'Party Customer Roster', 'Overlapping Subscriptions']),
        );
        expect(entities.map((e) => e.BaseView)).toEqual(expect.arrayContaining(['vwOrderHeaders', 'vwSubscriptions']));
    });

    it.each(queries.flatMap(Renderings).map((r) => [r.Label, r.SQL] as const))('%s reads only registered entities', (label, sql) => {
        expect(() => ClientClauseScreen.ResolveStatementEntities(sql.trim(), entities, dialect, `query '${label}'`)).not.toThrow();
    });
});
