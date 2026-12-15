/**
 * A saved query must not show a user rows that Record Access hides from them (PR 1227 review).
 *
 * Orders 7 filters Order Headers, Subscriptions and most other Orders entities by company for every
 * role except the few the migrations exempt (`[EntityPermission].[ReadRLSFilterID]`). RunView applies
 * that filter. A saved query does not: MJ authorizes a query with no `MJ: Query Permissions` rows on
 * entity `CanRead` alone and runs its SQL as written, so a UI-role user in one company would read
 * another company's orders through it. MJ 6.3's relation gate refused the party queries until #1225
 * made them pass it, which is how this surfaced.
 *
 * So a query that reads a Record-Access-filtered entity must carry `MJ: Query Permissions` rows, and
 * every role on them must be one the migrations exempt from that entity's read filter. MJ then runs
 * it only for those roles (definer's rights); everyone else is refused and the form falls back to
 * RunViews, which apply the filter.
 */
import { describe, expect, it } from 'vitest';
import { ClientClauseScreen } from '@memberjunction/generic-database-provider';
import { SQLServerDialect } from '@memberjunction/sql-dialect';
import { ReadRecordAccessReadExemptions, ReadRegisteredEntities, ReadSavedQueries, Renderings, type SavedQuery } from './savedQueries';

/**
 * Queries that read a filtered entity without the role list, each already shipped that way before
 * this check existed. They are tracked to be scoped in #1228, because restricting them changes who
 * can use the party pickers and the overlap review, which is not this fix's decision. Remove a name
 * when its query is scoped; the last test fails when a name here no longer reads a filtered entity.
 */
const KNOWN_UNSCOPED: ReadonlySet<string> = new Set(['Party Customer Roster', 'Overlapping Subscriptions']);

describe('saved queries respect Record Access read filters', () => {
    const queries = ReadSavedQueries();
    const entities = ReadRegisteredEntities();
    const exemptions = ReadRecordAccessReadExemptions();
    const dialect = new SQLServerDialect();

    /** The Record-Access-filtered entities any rendering of the query reads. */
    function filteredReads(query: SavedQuery): Array<{ Name: string; Exempt: Set<string> }> {
        const read = new Map<string, { Name: string; Exempt: Set<string> }>();
        for (const { SQL, Label } of Renderings(query)) {
            for (const entity of ClientClauseScreen.ResolveStatementEntities(SQL.trim(), entities, dialect, `query '${Label}'`)) {
                const exempt = exemptions.get(String(entity.ID).toUpperCase());
                if (exempt) read.set(entity.Name, { Name: entity.Name, Exempt: exempt });
            }
        }
        return [...read.values()];
    }

    it('finds the filters and the entities they apply to', () => {
        // Anti-vacuity: with no filters read, or entities without their real IDs, every query passes.
        const named = new Map(entities.map((e) => [e.Name, String(e.ID).toUpperCase()]));
        for (const name of ['MJ_BizApps_Orders: Order Headers', 'MJ_BizApps_Orders: Subscriptions']) {
            const id = named.get(name);
            expect(id, `${name} is registered with its ID`).toMatch(/^[0-9A-F-]{36}$/);
            expect([...(exemptions.get(id ?? '') ?? [])], `${name} has a Record Access read filter`).toEqual(
                expect.arrayContaining(['Developer', 'Integration']),
            );
        }
    });

    it.each(queries.filter((q) => !KNOWN_UNSCOPED.has(q.Name)).map((q) => [q.Name, q] as const))(
        '%s runs only for roles that read its entities unfiltered',
        (_name, query) => {
            const filtered = filteredReads(query);
            if (filtered.length === 0) return;
            expect(query.PermittedRoles, `reads ${filtered.map((f) => f.Name).join(', ')} but has no Query Permissions`).not.toHaveLength(0);
            for (const { Name, Exempt } of filtered) {
                const filteredRoles = query.PermittedRoles.filter((r) => !Exempt.has(r));
                expect(filteredRoles, `role(s) whose read of ${Name} is filtered`).toEqual([]);
            }
        },
    );

    it('lists as known only queries that read a filtered entity', () => {
        for (const name of KNOWN_UNSCOPED) {
            const query = queries.find((q) => q.Name === name);
            expect(query, `${name} is still shipped`).toBeDefined();
            expect(filteredReads(query as SavedQuery), `${name} still reads a filtered entity`).not.toHaveLength(0);
        }
    });
});
