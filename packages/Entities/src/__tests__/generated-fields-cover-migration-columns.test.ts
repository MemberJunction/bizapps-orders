/**
 * @fileoverview Every column the migrations leave on an app table has a field in the generated entity.
 *
 * WHY. MJ saves a record with a positional `INSERT INTO @ResultTable EXEC spCreate<X>/spUpdate<X>`.
 * `@ResultTable` is declared from the entity's fields; the procedure ends with `SELECT * FROM <view>`,
 * and the CodeGen base view projects every table column. A column that a migration adds without a
 * CodeGen run afterwards has no `__mj.EntityField` row and no generated field, so the two column lists
 * differ and EVERY save of that entity fails with "Column name or number of supplied values does not
 * match table definition". Nothing else in CI notices: the DDL is correct, the build is green, and the
 * failure only appears on a database at save time.
 *
 * That is #1226: the v7 Record Access migration added the persisted computed `SourceRecordUUID` to
 * `OrderLinePriceComponent` and `OrderLineProgressMeasurement`, and CodeGen was never re-run for it.
 *
 * WHAT THIS READS. The migrations in Flyway apply order, with comments stripped (`view-definer.ts`),
 * folding `CREATE TABLE`, `ALTER TABLE ... ADD`, `ALTER TABLE ... DROP COLUMN`, column `sp_rename` and
 * `DROP TABLE` into the columns each table ends up with. The generated entity file is the witness for
 * the metadata: CodeGen writes it from the `__mj.EntityField` rows, so a column absent from it is a
 * column absent from the metadata the committed migrations register.
 *
 * WHAT IT CANNOT SEE. DDL built inside dynamic SQL strings, and a database whose metadata was changed
 * outside the migrations. The database-level gate for that is bizapps-common's
 * `check-entityfield-drift.mjs`.
 */
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { describe, expect, it } from 'vitest';
import { migrationFiles, readMigration } from './helpers/view-definer';

const MIGRATIONS = fileURLToPath(new URL('../../../../migrations', import.meta.url));
const GENERATED = fileURLToPath(new URL('../generated/entities/__mj_BizAppsOrders.ts', import.meta.url));

/** The app schema, in each spelling the migrations use: bare, bracketed or the Flyway placeholder. */
const SCHEMA = String.raw`\[?(?:__mj_BizAppsOrders|\$\{flyway:defaultSchema\})\]?`;
const NAME = String.raw`\[?(\w+)\]?`;

/** Keywords that open a table-level clause in a column list rather than a column definition. */
const NOT_A_COLUMN = /^(CONSTRAINT|PRIMARY|FOREIGN|UNIQUE|CHECK|INDEX|PERIOD)$/i;

/** Splits `a, b(c, d), e` on the commas at depth zero. */
function splitTopLevel(list: string): string[] {
    const parts: string[] = [];
    let depth = 0;
    let start = 0;
    for (let i = 0; i < list.length; i++) {
        const ch = list[i];
        if (ch === '(') depth++;
        else if (ch === ')') depth--;
        else if (ch === ',' && depth === 0) {
            parts.push(list.slice(start, i));
            start = i + 1;
        }
    }
    parts.push(list.slice(start));
    return parts;
}

/** Column names declared in a column-definition list; table constraints are skipped. */
function columnNames(list: string): string[] {
    const names: string[] = [];
    for (const part of splitTopLevel(list)) {
        const match = part.trim().match(/^\[?(\w+)\]?/);
        if (match && !NOT_A_COLUMN.test(match[1])) names.push(match[1]);
    }
    return names;
}

/** The text between the `(` at `open` and its matching `)`. */
function parenthesised(sql: string, open: number): string {
    let depth = 0;
    for (let i = open; i < sql.length; i++) {
        if (sql[i] === '(') depth++;
        else if (sql[i] === ')' && --depth === 0) return sql.slice(open + 1, i);
    }
    throw new Error(`unbalanced parenthesis at offset ${open}`);
}

/** The columns each app table has after every migration has run, in Flyway apply order. */
function columnsAfterMigrations(): Map<string, Set<string>> {
    const tables = new Map<string, Set<string>>();
    for (const file of migrationFiles(MIGRATIONS)) {
        for (const batch of readMigration(MIGRATIONS, file).split(/^[ \t]*GO[ \t]*$/im)) {
            for (const m of batch.matchAll(new RegExp(String.raw`\bDROP\s+TABLE\s+(?:IF\s+EXISTS\s+)?${SCHEMA}\.${NAME}`, 'gi'))) {
                tables.delete(m[1]);
            }
            for (const m of batch.matchAll(new RegExp(String.raw`\bCREATE\s+TABLE\s+${SCHEMA}\.${NAME}\s*\(`, 'gi'))) {
                const open = (m.index ?? 0) + m[0].length - 1;
                tables.set(m[1], new Set(columnNames(parenthesised(batch, open))));
            }
            // An ADD list runs to the end of its statement: a `;`, or the batch end.
            for (const m of batch.matchAll(new RegExp(String.raw`\bALTER\s+TABLE\s+${SCHEMA}\.${NAME}\s+ADD\s+([^;]*)`, 'gi'))) {
                const columns = tables.get(m[1]);
                if (!columns) continue;
                const statement = m[2].split(/\n\s*(?:END|ALTER|CREATE|IF|EXEC|GO|UPDATE|INSERT|DECLARE)\b/i)[0];
                for (const name of columnNames(statement)) columns.add(name);
            }
            for (const m of batch.matchAll(new RegExp(String.raw`\bALTER\s+TABLE\s+${SCHEMA}\.${NAME}\s+DROP\s+COLUMN\s+(?:IF\s+EXISTS\s+)?([\w\s,\[\]]+)`, 'gi'))) {
                const columns = tables.get(m[1]);
                for (const name of m[2].split(',').map((s) => s.replace(/[\[\]\s]/g, ''))) columns?.delete(name);
            }
            for (const m of batch.matchAll(/sp_rename\s+N?'(?:[^'.]*\.)?\[?(\w+)\]?\.\[?(\w+)\]?'\s*,\s*N?'(\w+)'\s*,\s*N?'COLUMN'/gi)) {
                const columns = tables.get(m[1]);
                if (columns?.delete(m[2])) columns.add(m[3]);
            }
        }
    }
    return tables;
}

/** Base table -> field names, read from the class headers and field doc comments CodeGen writes. */
function generatedFields(): Map<string, Set<string>> {
    const fields = new Map<string, Set<string>>();
    let current: Set<string> | undefined;
    for (const line of readFileSync(GENERATED, 'utf8').split('\n')) {
        const table = line.match(/^ \* \* Base Table: (\w+)\s*$/);
        if (table) {
            current = new Set();
            fields.set(table[1], current);
            continue;
        }
        const field = line.match(/^\s+\* \* Field Name: (\w+)\s*$/);
        if (field && current) current.add(field[1]);
    }
    return fields;
}

describe('generated entities cover every column the migrations create (#1226)', () => {
    const tables = columnsAfterMigrations();
    const generated = generatedFields();

    it('reads a plausible schema (guards against a parser that silently matches nothing)', () => {
        expect(tables.size).toBeGreaterThanOrEqual(70);
        expect(generated.size).toBeGreaterThanOrEqual(70);
        expect(tables.get('OrderLinePriceComponent')).toContain('SourceRecordID');
        expect(tables.get('OrderLinePriceComponent')).toContain('SourceRecordUUID');
    });

    it('every app table has a generated entity class', () => {
        const missing = [...tables.keys()].filter((table) => !generated.has(table));
        expect(missing).toEqual([]);
    });

    it('every column on an app table has a generated field (an EntityField row)', () => {
        const missing: string[] = [];
        for (const [table, columns] of tables) {
            const fields = generated.get(table);
            if (!fields) continue;
            for (const column of columns) if (!fields.has(column)) missing.push(`${table}.${column}`);
        }
        expect(missing).toEqual([]);
    });
});
