#!/usr/bin/env node
/**
 * Validate PostgreSQL parity for stored queries, RLS filters, and record processes.
 *
 * Ensures:
 *  1. Every stored query in metadata/queries/, at any folder depth, has a .pg.sql counterpart
 *     wired via relatedEntities["MJ: Query SQLs"] for SQLDialectID postgresql.
 *  2. No orphaned .pg.sql files exist below metadata/queries/.
 *  3. Every .pg.sql file is free of T-SQLisms and unquoted mixed-case identifiers
 *     (which PostgreSQL folds to lowercase and fails to resolve against quoted MJ objects).
 *  4. Every .pg.sql file returns the same output column names, in the same order, and uses the
 *     same template parameters as its .sql file.
 *  5. Any RLS filter with T-SQL brackets or functions declares a PostgreSQL PlatformVariants
 *     entry free of T-SQLisms.
 *  6. No record-process ScopeFilter has T-SQL brackets or functions. MJ: Record Processes has no
 *     PlatformVariants field, so one filter text must run on both platforms.
 *
 * Scope: the check reads the files. It does not run the SQL, and it does not prove that the two
 * files return the same rows or the same sort order.
 *
 * Usage:
 *   node ./.github/scripts/check-pg-query-parity.mjs [repo-root]
 *   node ./.github/scripts/check-pg-query-parity.mjs --self-test
 */
import assert from 'node:assert/strict';
import { existsSync, mkdirSync, mkdtempSync, readdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const PG_DIALECT_LOOKUP = '@lookup:MJ: SQL Dialects.PlatformKey=postgresql';
const UUID_RE = /^[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}$/i;

const SQL_TYPE_KEYWORDS = new Set([
    'INT', 'INTEGER', 'BIGINT', 'SMALLINT', 'NUMERIC', 'DECIMAL', 'REAL', 'DOUBLE',
    'TEXT', 'VARCHAR', 'CHAR', 'CHARACTER', 'BOOLEAN', 'BOOL', 'DATE', 'TIME',
    'TIMESTAMP', 'TIMESTAMPTZ', 'INTERVAL', 'UUID', 'JSON', 'JSONB', 'BYTEA',
]);

/**
 * Strip comments, single-quoted string literals, and Nunjucks tags from SQL while
 * preserving line offsets and double-quoted identifiers. Also reports N'...' literals
 * found outside comments and strings.
 */
export function maskPgSql(source) {
    const chunks = [];
    const nLiterals = [];
    let i = 0;
    const n = source.length;
    let line = 1;

    const advance = (text) => {
        for (let k = 0; k < text.length; k++) {
            if (text[k] === '\n') line++;
        }
    };

    const blank = (start, end) => {
        const slice = source.slice(start, end);
        advance(slice);
        return slice.replace(/[^\n]/g, ' ');
    };

    while (i < n) {
        const ch = source[i];
        const two = source.slice(i, i + 2);

        if (two === '--') {
            const end = source.indexOf('\n', i);
            const stop = end === -1 ? n : end;
            chunks.push(blank(i, stop));
            i = stop;
            continue;
        }

        if (two === '/*') {
            let depth = 1;
            let j = i + 2;
            while (j < n && depth > 0) {
                const open = source.indexOf('/*', j);
                const close = source.indexOf('*/', j);
                if (close === -1) {
                    j = n;
                    break;
                }
                if (open !== -1 && open < close) {
                    depth++;
                    j = open + 2;
                } else {
                    depth--;
                    j = close + 2;
                }
            }
            chunks.push(blank(i, j));
            i = j;
            continue;
        }

        if (two === '{%' || two === '{{' || two === '{#') {
            const closeToken = two === '{%' ? '%}' : two === '{{' ? '}}' : '#}';
            const close = source.indexOf(closeToken, i + 2);
            const stop = close === -1 ? n : close + 2;
            chunks.push(blank(i, stop));
            i = stop;
            continue;
        }

        if (ch === '"') {
            let j = i + 1;
            while (j < n) {
                const q = source.indexOf('"', j);
                if (q === -1) {
                    j = n;
                    break;
                }
                if (source[q + 1] === '"') {
                    j = q + 2;
                    continue;
                }
                j = q + 1;
                break;
            }
            const slice = source.slice(i, j);
            advance(slice);
            chunks.push(slice);
            i = j;
            continue;
        }

        if ((ch === 'N' || ch === 'n') && source[i + 1] === "'") {
            const prev = i > 0 ? source[i - 1] : '';
            if (!/[A-Za-z0-9_"]/.test(prev)) {
                nLiterals.push(line);
            }
        }

        if (ch === "'") {
            let j = i + 1;
            while (j < n) {
                const q = source.indexOf("'", j);
                if (q === -1) {
                    j = n;
                    break;
                }
                if (source[q + 1] === "'") {
                    j = q + 2;
                    continue;
                }
                j = q + 1;
                break;
            }
            chunks.push(blank(i, j));
            i = j;
            continue;
        }

        if (ch === '\n') line++;
        chunks.push(ch);
        i++;
    }

    return { masked: chunks.join(''), nLiteralLines: nLiterals };
}

function lineOfIndex(text, index) {
    let line = 1;
    for (let i = 0; i < index; i++) {
        if (text[i] === '\n') line++;
    }
    return line;
}

/**
 * Inspect PostgreSQL query text for T-SQLisms and unquoted mixed-case identifiers.
 */
export function checkPgSqlContent(sql, fileLabel) {
    const errors = [];
    const { masked, nLiteralLines } = maskPgSql(sql);

    for (const ln of nLiteralLines) {
        errors.push(`${fileLabel}:${ln}: T-SQL national string literal N'...' is not valid PostgreSQL`);
    }

    const tsqlPatterns = [
        { re: /(?<![A-Za-z0-9_)"'])\[[A-Za-z_][A-Za-z0-9_ ]*\]/g, msg: 'T-SQL bracketed identifier' },
        { re: /\bISNULL\s*\(/gi, msg: 'T-SQL ISNULL() (use COALESCE)' },
        { re: /\b(?:GETDATE|GETUTCDATE|SYSDATETIMEOFFSET|SYSUTCDATETIME)\s*\(/gi, msg: 'T-SQL date/time function (use NOW() or CURRENT_TIMESTAMP)' },
        { re: /\b(?:DATEADD|DATEDIFF)\s*\(/gi, msg: 'T-SQL DATEADD()/DATEDIFF() (use interval arithmetic or EXTRACT)' },
        { re: /\bTOP\s+(?:\d+|\()/gi, msg: 'T-SQL TOP clause (use LIMIT)' },
        { re: /\bFOR\s+JSON\b/gi, msg: 'T-SQL FOR JSON clause (use json_agg / json_build_object)' },
        { re: /\b(?:OUTER|CROSS)\s+APPLY\b/gi, msg: 'T-SQL OUTER/CROSS APPLY (use LEFT/CROSS JOIN LATERAL)' },
        { re: /\bFORMAT\s*\(/gi, msg: 'T-SQL FORMAT() (use to_char)' },
        { re: /\bCONVERT\s*\(/gi, msg: 'T-SQL CONVERT() (use CAST or ::)' },
        { re: /\bAS\s+BIT\b/gi, msg: 'T-SQL CAST(... AS BIT) (use BOOLEAN)' },
        { re: /(?:"__mj_[A-Za-z0-9_]*[A-Z][A-Za-z0-9_]*"|\b__mj_[A-Za-z0-9_]*[A-Z][A-Za-z0-9_]*)\s*\./g, msg: 'mixed-case PostgreSQL schema name (use lowercase e.g. __mj_bizappsorders)' },
    ];

    for (const { re, msg } of tsqlPatterns) {
        for (const m of masked.matchAll(re)) {
            const ln = lineOfIndex(masked, m.index);
            errors.push(`${fileLabel}:${ln}: ${msg}: ${m[0].trim()}`);
        }
    }

    // Strip double-quoted identifiers before scanning for unquoted mixed-case references.
    const withoutDoubleQuoted = masked.replace(/"(?:""|[^"])*"/g, (s) => s.replace(/[^\n]/g, ' '));

    // Start index of each unquoted identifier that a more specific rule below reports.
    const reportedAt = new Set();

    // Unquoted schema.Object or alias.Column where the right-hand identifier contains uppercase letters.
    const dotRefRe = /\b([A-Za-z_][A-Za-z0-9_]*)\.([A-Za-z_][A-Za-z0-9_]*)\b/g;
    for (const m of withoutDoubleQuoted.matchAll(dotRefRe)) {
        const [, lhs, rhs] = m;
        if (/[A-Z]/.test(rhs)) {
            const ln = lineOfIndex(withoutDoubleQuoted, m.index);
            errors.push(`${fileLabel}:${ln}: unquoted mixed-case identifier "${lhs}.${rhs}" (quote as ${lhs}."${rhs}")`);
            reportedAt.add(m.index + m[0].length - rhs.length);
        }
    }

    // Unquoted mixed-case or "ID" output aliases after AS.
    const asAliasRe = /\bAS\s+([A-Za-z_][A-Za-z0-9_]*)\b/gi;
    for (const m of withoutDoubleQuoted.matchAll(asAliasRe)) {
        const alias = m[1];
        if (SQL_TYPE_KEYWORDS.has(alias.toUpperCase())) continue;
        const isMixedCase = /[A-Z]/.test(alias) && /[a-z]/.test(alias);
        if (isMixedCase || alias === 'ID') {
            const ln = lineOfIndex(withoutDoubleQuoted, m.index);
            errors.push(`${fileLabel}:${ln}: unquoted mixed-case alias "AS ${alias}" (quote as AS "${alias}")`);
            reportedAt.add(m.index + m[0].length - alias.length);
        }
    }

    // Any other unquoted identifier that mixes upper and lower case. PostgreSQL folds it to lowercase.
    const bareIdentifierRe = /\b[A-Za-z_][A-Za-z0-9_]*\b/g;
    for (const m of withoutDoubleQuoted.matchAll(bareIdentifierRe)) {
        const name = m[0];
        if (reportedAt.has(m.index) || !/[A-Z]/.test(name) || !/[a-z]/.test(name)) continue;
        const ln = lineOfIndex(withoutDoubleQuoted, m.index);
        errors.push(
            `${fileLabel}:${ln}: unquoted mixed-case identifier "${name}" (PostgreSQL reads it as ${name.toLowerCase()}; quote a column or object name, write an alias in lowercase)`,
        );
    }

    return errors;
}

function parsePlatformVariants(raw) {
    if (!raw) return null;
    if (typeof raw === 'object') return raw;
    if (typeof raw === 'string') {
        try {
            return JSON.parse(raw);
        } catch {
            return null;
        }
    }
    return null;
}

const FILTER_TSQL_RE = /(?:\[[A-Za-z_][A-Za-z0-9_ ]*\]|\b(?:GETUTCDATE|GETDATE|SYSDATETIMEOFFSET|ISNULL|DATEADD|DATEDIFF)\s*\()/i;

/**
 * Check the filter field of each record in a metadata folder for T-SQL syntax.
 * When the entity has a PlatformVariants field, T-SQL is allowed with a clean postgresql variant.
 * When it has none, the filter text itself must run on both platforms.
 */
function checkFilterMetadataDir(dirPath, fieldName, hasPlatformVariants, repoRoot, errors) {
    if (!existsSync(dirPath)) return;
    const files = readdirSync(dirPath)
        .filter((f) => f.startsWith('.') && f.endsWith('.json') && f !== '.mj-sync.json')
        .sort();

    for (const file of files) {
        const fullPath = path.join(dirPath, file);
        const relPath = path.relative(repoRoot, fullPath);
        const records = JSON.parse(readFileSync(fullPath, 'utf8'));
        if (!Array.isArray(records)) continue;

        for (const rec of records) {
            if (rec?.deleteRecord?.delete === true) continue;
            const fields = rec?.fields ?? {};
            const filterText = fields[fieldName];
            if (typeof filterText !== 'string' || !FILTER_TSQL_RE.test(filterText)) continue;

            const name = fields.Name ?? rec?.primaryKey?.ID ?? '(unnamed)';
            if (!hasPlatformVariants) {
                errors.push(
                    `${relPath}: "${name}" ${fieldName} contains T-SQL syntax. This entity has no PlatformVariants field. Write the filter in SQL that runs on SQL Server and PostgreSQL`,
                );
                continue;
            }
            const variants = parsePlatformVariants(fields.PlatformVariants);
            const pgVariant = variants?.[fieldName]?.postgresql ?? variants?.postgresql;

            if (typeof pgVariant !== 'string' || pgVariant.trim().length === 0) {
                errors.push(`${relPath}: "${name}" ${fieldName} contains T-SQL syntax without a postgresql PlatformVariants entry`);
                continue;
            }

            if (FILTER_TSQL_RE.test(pgVariant)) {
                errors.push(`${relPath}: "${name}" postgresql PlatformVariants still contains T-SQL syntax`);
            }
        }
    }
}

/** Every file below `dir`, at any depth, whose name passes `matches`. Sorted. */
function findFilesRecursive(dir, matches) {
    if (!existsSync(dir)) return [];
    const found = [];
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
        const fullPath = path.join(dir, entry.name);
        if (entry.isDirectory()) {
            found.push(...findFilesRecursive(fullPath, matches));
        } else if (matches(entry.name)) {
            found.push(fullPath);
        }
    }
    return found.sort();
}

const isQueryJsonFile = (name) => name.startsWith('.') && name.endsWith('.json') && name !== '.mj-sync.json';

/** Remove the quotes or brackets around an identifier. */
function unquoteIdentifier(token) {
    if (token.startsWith('"')) return token.slice(1, -1).replace(/""/g, '"');
    if (token.startsWith('[')) return token.slice(1, -1);
    return token;
}

/**
 * Return the masked SQL with the content of every parenthesis removed, so that only the text of
 * the outer statement remains. Quoted and bracketed identifiers are kept whole.
 */
function outerStatementText(masked) {
    let out = '';
    let depth = 0;
    let i = 0;
    while (i < masked.length) {
        const ch = masked[i];
        const closer = ch === '"' ? '"' : ch === '[' ? ']' : null;
        if (closer) {
            const close = masked.indexOf(closer, i + 1);
            const stop = close === -1 ? masked.length : close + 1;
            if (depth === 0) out += masked.slice(i, stop);
            i = stop;
            continue;
        }
        if (ch === '(') {
            if (depth === 0) out += '(';
            depth++;
        } else if (ch === ')') {
            depth = Math.max(0, depth - 1);
            if (depth === 0) out += ')';
        } else if (depth === 0) {
            out += ch;
        }
        i++;
    }
    return out;
}

const IDENTIFIER_TOKEN = String.raw`"(?:""|[^"])*"|\[[^\]]*\]|[A-Za-z_][A-Za-z0-9_]*`;
const AS_ALIAS_RE = new RegExp(String.raw`\bAS\s+(${IDENTIFIER_TOKEN})$`, 'i');
const COLUMN_REF_RE = new RegExp(String.raw`^(?:(?:${IDENTIFIER_TOKEN})\s*\.\s*)*(${IDENTIFIER_TOKEN})$`);
const IMPLICIT_ALIAS_RE = new RegExp(String.raw`[A-Za-z0-9_)"\]]\s+(${IDENTIFIER_TOKEN})$`);
const NOT_AN_ALIAS = new Set(['END', 'NULL', 'TRUE', 'FALSE']);

/** The name that one item of a SELECT list returns, or null when the item has no name. */
function outputColumnName(item) {
    const explicit = item.match(AS_ALIAS_RE);
    if (explicit) return unquoteIdentifier(explicit[1]);
    const columnRef = item.match(COLUMN_REF_RE);
    if (columnRef) return unquoteIdentifier(columnRef[1]);
    const implicit = item.match(IMPLICIT_ALIAS_RE);
    if (implicit && !NOT_AN_ALIAS.has(implicit[1].toUpperCase())) return unquoteIdentifier(implicit[1]);
    return null;
}

/**
 * List the column names that the outer SELECT of a query returns, in order. For a UNION, this is
 * the first branch. An item with no name is listed as null. Returns null when the list cannot be
 * read: there is no outer SELECT, or it selects `*`.
 */
export function extractOutputColumns(sql) {
    const outer = outerStatementText(maskPgSql(sql).masked);
    const select = /\bSELECT\b(?:\s+(?:DISTINCT|ALL)\b)?(?:\s+TOP\s*(?:\d+|\(\)))?/i.exec(outer);
    if (!select) return null;
    const rest = outer.slice(select.index + select[0].length);
    const listEnd = rest.search(/\bFROM\b|\bUNION\b|\bEXCEPT\b|\bINTERSECT\b|\bORDER\s+BY\b|;/i);
    const items = (listEnd === -1 ? rest : rest.slice(0, listEnd)).split(',').map((item) => item.trim().replace(/\s+/g, ' '));
    if (items.some((item) => item === '*' || item.endsWith('.*'))) return null;
    return items.map(outputColumnName);
}

const TEMPLATE_KEYWORDS = new Set([
    'if', 'elif', 'else', 'endif', 'for', 'endfor', 'in', 'not', 'and', 'or', 'is', 'true', 'false', 'none', 'null',
]);

/** List the names of the template variables that a query reads. Sorted, no duplicates. */
export function extractTemplateParameters(sql) {
    const names = new Set();
    for (const m of sql.matchAll(/\{\{([\s\S]*?)\}\}|\{%-?\s*(?:if|elif|for)\b([\s\S]*?)%\}/g)) {
        const expression = (m[1] ?? m[2])
            .replace(/'[^']*'|"[^"]*"/g, ' ')
            .replace(/\|\s*[A-Za-z_][A-Za-z0-9_]*/g, ' ')
            .replace(/\bis\s+(?:not\s+)?[A-Za-z_][A-Za-z0-9_]*/g, ' ');
        for (const id of expression.matchAll(/(?<![.\w])[A-Za-z_][A-Za-z0-9_]*/g)) {
            if (!TEMPLATE_KEYWORDS.has(id[0])) names.add(id[0]);
        }
    }
    return [...names].sort();
}

/**
 * Compare the output columns and the template parameters of a query's SQL Server file and its
 * PostgreSQL file.
 */
export function compareQueryShapes(tsql, pgSql, tsqlLabel, pgLabel) {
    const errors = [];
    const describe = (columns) => columns.map((name) => name ?? '(no name)').join(', ');

    const tsqlColumns = extractOutputColumns(tsql);
    const pgColumns = extractOutputColumns(pgSql);
    if (tsqlColumns && pgColumns && describe(tsqlColumns) !== describe(pgColumns)) {
        errors.push(
            `${pgLabel}: output columns do not match ${tsqlLabel}. SQL Server: [${describe(tsqlColumns)}]. PostgreSQL: [${describe(pgColumns)}]`,
        );
    }

    const tsqlParams = extractTemplateParameters(tsql);
    const pgParams = extractTemplateParameters(pgSql);
    const onlyInTsql = tsqlParams.filter((name) => !pgParams.includes(name));
    const onlyInPg = pgParams.filter((name) => !tsqlParams.includes(name));
    if (onlyInTsql.length > 0) {
        errors.push(`${pgLabel}: does not use template parameter(s) that ${tsqlLabel} uses: ${onlyInTsql.join(', ')}`);
    }
    if (onlyInPg.length > 0) {
        errors.push(`${pgLabel}: uses template parameter(s) that ${tsqlLabel} does not use: ${onlyInPg.join(', ')}`);
    }
    return errors;
}

/** Check the PostgreSQL entries of one query record. Returns the .pg.sql path when it is wired correctly. */
function checkQuerySqlEntries(rec, queryName, relJson, expectedPgRel, expectedPgAbs, errors) {
    const querySqls = rec?.relatedEntities?.['MJ: Query SQLs'];
    const pgEntries = Array.isArray(querySqls)
        ? querySqls.filter((entry) => entry?.fields?.SQLDialectID === PG_DIALECT_LOOKUP)
        : [];

    if (pgEntries.length === 0) {
        errors.push(`${relJson}: "${queryName}" is missing relatedEntities["MJ: Query SQLs"] entry for ${PG_DIALECT_LOOKUP}`);
        return null;
    }

    let wiredPath = null;
    for (const pgEntry of pgEntries) {
        const pgFields = pgEntry?.fields ?? {};
        if (pgFields.QueryID !== '@parent:ID') {
            errors.push(`${relJson}: "${queryName}" MJ: Query SQLs postgresql entry must set QueryID to "@parent:ID"`);
        }
        const expectedSqlRef = `@file:${expectedPgRel}`;
        if (pgFields.SQL !== expectedSqlRef) {
            errors.push(`${relJson}: "${queryName}" MJ: Query SQLs postgresql SQL must be "${expectedSqlRef}", got "${pgFields.SQL}"`);
        } else {
            wiredPath = path.resolve(expectedPgAbs);
        }
        const pkId = pgEntry?.primaryKey?.ID;
        if (typeof pkId !== 'string' || !UUID_RE.test(pkId)) {
            errors.push(`${relJson}: "${queryName}" MJ: Query SQLs postgresql entry must have a valid UUID primaryKey.ID`);
        }
    }
    return wiredPath;
}

/** Check one query record. `@file:` references are relative to the folder of the JSON file. */
function checkQueryRecord(rec, jsonPath, repoRoot, referencedPgFiles, errors) {
    const relJson = path.relative(repoRoot, jsonPath);
    const fields = rec?.fields ?? {};
    const queryName = fields.Name ?? path.basename(jsonPath);
    const sqlRef = fields.SQL;
    if (typeof sqlRef !== 'string' || !sqlRef.startsWith('@file:')) {
        errors.push(`${relJson}: "${queryName}" SQL must be an @file: reference`);
        return;
    }

    const relSql = sqlRef.slice('@file:'.length);
    if (!relSql.endsWith('.sql') || relSql.endsWith('.pg.sql')) {
        errors.push(`${relJson}: "${queryName}" primary SQL should point to a .sql file, got "${relSql}"`);
        return;
    }

    const jsonDir = path.dirname(jsonPath);
    const tsqlAbs = path.join(jsonDir, relSql);
    const expectedPgRel = `${relSql.slice(0, -4)}.pg.sql`;
    const expectedPgAbs = path.join(jsonDir, expectedPgRel);
    const expectedPgRepoRel = path.relative(repoRoot, expectedPgAbs);

    const wiredPath = checkQuerySqlEntries(rec, queryName, relJson, expectedPgRel, expectedPgAbs, errors);
    if (wiredPath) referencedPgFiles.add(wiredPath);

    if (!existsSync(expectedPgAbs)) {
        errors.push(`${relJson}: "${queryName}" is missing PostgreSQL file ${expectedPgRepoRel}`);
        return;
    }
    const pgSql = readFileSync(expectedPgAbs, 'utf8');
    errors.push(...checkPgSqlContent(pgSql, expectedPgRepoRel));
    if (existsSync(tsqlAbs)) {
        errors.push(...compareQueryShapes(readFileSync(tsqlAbs, 'utf8'), pgSql, path.relative(repoRoot, tsqlAbs), expectedPgRepoRel));
    }
}

/**
 * Validate a repository root for PostgreSQL query and filter parity.
 */
export function checkRepo(repoRoot) {
    const errors = [];
    const queriesDir = path.join(repoRoot, 'metadata', 'queries');
    const referencedPgFiles = new Set();

    for (const jsonPath of findFilesRecursive(queriesDir, isQueryJsonFile)) {
        const records = JSON.parse(readFileSync(jsonPath, 'utf8'));
        if (!Array.isArray(records)) continue;
        for (const rec of records) {
            if (rec?.deleteRecord?.delete === true) continue;
            checkQueryRecord(rec, jsonPath, repoRoot, referencedPgFiles, errors);
        }
    }

    for (const pgPath of findFilesRecursive(queriesDir, (name) => name.endsWith('.pg.sql'))) {
        if (!referencedPgFiles.has(path.resolve(pgPath))) {
            errors.push(`${path.relative(repoRoot, pgPath)}: orphaned .pg.sql file is not wired in any query JSON relatedEntities["MJ: Query SQLs"]`);
        }
    }

    checkFilterMetadataDir(
        path.join(repoRoot, 'metadata', 'row-level-security-filters'),
        'FilterText',
        true,
        repoRoot,
        errors,
    );
    checkFilterMetadataDir(
        path.join(repoRoot, 'metadata', 'record-processes'),
        'ScopeFilter',
        false,
        repoRoot,
        errors,
    );

    return errors;
}

function writeFixture(root, relPath, content) {
    const abs = path.join(root, relPath);
    mkdirSync(path.dirname(abs), { recursive: true });
    writeFileSync(abs, typeof content === 'string' ? content : JSON.stringify(content, null, 2), 'utf8');
}

function validQueryJson(stem, includePg = true) {
    return [
        {
            fields: {
                Name: `Test ${stem}`,
                SQL: `@file:SQL/${stem}.sql`,
                UsesTemplate: false,
            },
            relatedEntities: includePg
                ? {
                      'MJ: Query SQLs': [
                          {
                              fields: {
                                  QueryID: '@parent:ID',
                                  SQLDialectID: PG_DIALECT_LOOKUP,
                                  SQL: `@file:SQL/${stem}.pg.sql`,
                              },
                              primaryKey: { ID: '11111111-1111-4111-8111-111111111111' },
                          },
                      ],
                  }
                : {},
            primaryKey: { ID: '22222222-2222-4222-8222-222222222222' },
        },
    ];
}

function withTempRepo(fn) {
    const dir = mkdtempSync(path.join(os.tmpdir(), 'pg-query-parity-'));
    try {
        fn(dir);
    } finally {
        rmSync(dir, { recursive: true, force: true });
    }
}

function selfTest() {
    // 1. Clean repo passes.
    withTempRepo((dir) => {
        writeFixture(dir, 'metadata/queries/.sample.json', validQueryJson('sample', true));
        writeFixture(
            dir,
            'metadata/queries/SQL/sample.sql',
            `SELECT h.ID, h.__mj_CreatedAt, COUNT(*) AS [Count]\nFROM [__mj_BizAppsOrders].vwOrderHeaders h\nWHERE h.Status <> N'Voided'\n  {% if PartyKind == "person" %}\n  AND h.BillToPersonID = {{ PartyID | sqlString }}\n  {% endif %}\nGROUP BY h.ID, h.__mj_CreatedAt;\n`,
        );
        writeFixture(
            dir,
            'metadata/queries/SQL/sample.pg.sql',
            `-- Comment mentioning ISNULL(x, 0) and __mj_BizAppsOrders.vwOrderHeaders\nSELECT h."ID" AS "ID", h."__mj_CreatedAt", COUNT(*)::int AS "Count"\nFROM __mj_bizappsorders."vwOrderHeaders" h\nWHERE h."Status" <> 'Voided'\n  {% if PartyKind == "person" %}\n  AND h."BillToPersonID" = {{ PartyID | sqlString }}\n  {% endif %}\nGROUP BY h."ID", h."__mj_CreatedAt";\n`,
        );
        writeFixture(dir, 'metadata/row-level-security-filters/.rls.json', [
            {
                fields: {
                    Name: 'Valid RLS',
                    FilterText: '[ID] IN (SELECT [ID] FROM [__mj].[RecordAccessGrant] WHERE [ExpiresAt] > GETUTCDATE())',
                    PlatformVariants: JSON.stringify({
                        FilterText: {
                            postgresql: '"ID" IN (SELECT "ID" FROM "__mj"."RecordAccessGrant" WHERE "ExpiresAt" > NOW())',
                        },
                    }),
                },
            },
        ]);
        writeFixture(dir, 'metadata/record-processes/.rp.json', [
            {
                fields: { Name: 'Deleted RP', ScopeFilter: '[Status] = 1' },
                deleteRecord: { delete: true },
            },
        ]);
        const errs = checkRepo(dir);
        assert.deepEqual(errs, [], `expected clean repo to pass, got: ${errs.join('; ')}`);
    });

    // 2. Missing .pg.sql file fails.
    withTempRepo((dir) => {
        writeFixture(dir, 'metadata/queries/.missing.json', validQueryJson('missing', true));
        writeFixture(dir, 'metadata/queries/SQL/missing.sql', 'SELECT 1;');
        const errs = checkRepo(dir);
        assert.ok(errs.some((e) => e.includes('missing PostgreSQL file')), `expected missing file error, got: ${errs}`);
    });

    // 3. Missing MJ: Query SQLs postgresql entry AND orphaned .pg.sql file fail.
    withTempRepo((dir) => {
        writeFixture(dir, 'metadata/queries/.unwired.json', validQueryJson('unwired', false));
        writeFixture(dir, 'metadata/queries/SQL/unwired.sql', 'SELECT 1;');
        writeFixture(dir, 'metadata/queries/SQL/unwired.pg.sql', 'SELECT 1 AS "One";');
        const errs = checkRepo(dir);
        assert.ok(errs.some((e) => e.includes('missing relatedEntities["MJ: Query SQLs"]')), `expected unwired error, got: ${errs}`);
        assert.ok(errs.some((e) => e.includes('orphaned .pg.sql')), `expected orphan error, got: ${errs}`);
    });

    // 4. T-SQLisms in .pg.sql fail.
    const tsqlSamples = [
        ["SELECT ISNULL(h.\"ID\", 'x') FROM __mj_bizappsorders.\"vwOrderHeaders\" h;", 'ISNULL'],
        ['SELECT TOP 6 h."ID" FROM __mj_bizappsorders."vwOrderHeaders" h;', 'TOP'],
        ['SELECT h."ID" FROM __mj_bizappsorders."vwOrderHeaders" h FOR JSON PATH;', 'FOR JSON'],
        ['SELECT * FROM a OUTER APPLY (SELECT 1) b;', 'APPLY'],
        ["SELECT h.\"ID\" FROM __mj_bizappsorders.\"vwOrderHeaders\" h WHERE h.\"Status\" <> N'Voided';", "N'...'"],
        ['SELECT [ID] FROM [__mj_BizAppsOrders]."vwOrderHeaders";', 'bracketed'],
        ['SELECT DATEADD(month, -1, NOW());', 'DATEADD'],
        ['SELECT DATEDIFF(year, a."StartDate", NOW());', 'DATEDIFF'],
        ['SELECT SYSDATETIMEOFFSET();', 'date/time'],
        ["SELECT FORMAT(NOW(), 'yyyy-MM');", 'FORMAT'],
        ['SELECT CAST(1 AS BIT);', 'BIT'],
        ['SELECT CAST(COALESCE(l."Acknowledged", 0) AS BIT) AS "Acknowledged" FROM t l;', 'BIT'],
        ['SELECT 1 FROM __mj_BizAppsOrders."vwOrderHeaders";', 'mixed-case PostgreSQL schema'],
        ['SELECT 1 FROM "__mj_BizAppsOrders"."vwOrderHeaders";', 'mixed-case PostgreSQL schema'],
    ];
    for (const [sql, expected] of tsqlSamples) {
        const errs = checkPgSqlContent(sql, 'test.pg.sql');
        assert.ok(errs.some((e) => e.includes(expected)), `expected "${expected}" error for "${sql}", got: ${errs}`);
    }

    // 5. Unquoted mixed-case schema object, column, and alias references fail.
    const unquotedSamples = [
        ['SELECT h."ID" FROM __mj_bizappsorders.vwOrderHeaders h;', 'vwOrderHeaders'],
        ['SELECT h.BillToOrganizationID FROM __mj_bizappsorders."vwOrderHeaders" h;', 'BillToOrganizationID'],
        ['SELECT h.ID FROM __mj_bizappsorders."vwOrderHeaders" h;', 'h.ID'],
        ['SELECT 1 AS OrderCount;', 'AS OrderCount'],
        ['SELECT h."ID" FROM __mj_bizappsorders."vwOrderHeaders" h WHERE Status <> \'Voided\';', '"Status"'],
        ['SELECT h."ID" FROM __mj_bizappsorders."vwOrderHeaders" h ORDER BY OrderDate DESC;', '"OrderDate"'],
    ];
    for (const [sql, expected] of unquotedSamples) {
        const errs = checkPgSqlContent(sql, 'test.pg.sql');
        assert.ok(errs.some((e) => e.includes(expected)), `expected "${expected}" error for "${sql}", got: ${errs}`);
    }

    // 6. Unguarded [schema] brackets in RLS and record-process filters fail.
    withTempRepo((dir) => {
        writeFixture(dir, 'metadata/row-level-security-filters/.rls.json', [
            {
                fields: {
                    Name: 'Unported RLS',
                    FilterText: '[ID] IN (SELECT [ID] FROM [__mj].[RecordAccessGrant])',
                },
            },
        ]);
        writeFixture(dir, 'metadata/record-processes/.rp.json', [
            {
                fields: {
                    Name: 'Unported RP',
                    ScopeFilter: '[Status] = \'Active\' AND [DueDate] < GETUTCDATE()',
                },
            },
        ]);
        const errs = checkRepo(dir);
        assert.ok(errs.some((e) => e.includes('Unported RLS')), `expected RLS error, got: ${errs}`);
        assert.ok(errs.some((e) => e.includes('Unported RP')), `expected record-process error, got: ${errs}`);
    });

    // 7. A record process has no PlatformVariants field, so a variant does not clear the error.
    withTempRepo((dir) => {
        writeFixture(dir, 'metadata/record-processes/.rp.json', [
            {
                fields: {
                    Name: 'Variant RP',
                    ScopeFilter: '[DueDate] < GETUTCDATE()',
                    PlatformVariants: JSON.stringify({ ScopeFilter: { postgresql: '"DueDate" < NOW()' } }),
                },
            },
        ]);
        const errs = checkRepo(dir);
        const rpErrors = errs.filter((e) => e.includes('Variant RP'));
        assert.equal(rpErrors.length, 1, `expected one record-process error, got: ${errs}`);
        assert.ok(rpErrors[0].includes('runs on SQL Server and PostgreSQL'), `expected dialect-neutral advice, got: ${rpErrors[0]}`);
        assert.ok(!rpErrors[0].includes('PlatformVariants entry'), `record-process error must not ask for a PlatformVariants entry: ${rpErrors[0]}`);
    });

    // 8. Query JSON files in subfolders are checked.
    withTempRepo((dir) => {
        writeFixture(dir, 'metadata/queries/finance/.nested.json', validQueryJson('nested', false));
        writeFixture(dir, 'metadata/queries/finance/SQL/nested.sql', 'SELECT 1 AS One;');
        writeFixture(dir, 'metadata/queries/finance/SQL/stray.pg.sql', 'SELECT 1 AS "One";');
        const errs = checkRepo(dir);
        assert.ok(
            errs.some((e) => e.includes('finance') && e.includes('missing relatedEntities["MJ: Query SQLs"]')),
            `expected unwired error for a nested query, got: ${errs}`,
        );
        assert.ok(errs.some((e) => e.includes('stray.pg.sql') && e.includes('orphaned')), `expected nested orphan error, got: ${errs}`);
    });
    withTempRepo((dir) => {
        writeFixture(dir, 'metadata/queries/finance/.nested.json', validQueryJson('nested', true));
        writeFixture(dir, 'metadata/queries/finance/SQL/nested.sql', 'SELECT 1 AS One;');
        writeFixture(dir, 'metadata/queries/finance/SQL/nested.pg.sql', 'SELECT 1 AS "One";');
        const errs = checkRepo(dir);
        assert.deepEqual(errs, [], `expected a wired nested query to pass, got: ${errs.join('; ')}`);
    });

    // 9. The output columns and template parameters of the two SQL files must match.
    const tsqlShape = [
        '-- Header comment, with a comma and the word FROM.',
        'WITH agg AS (SELECT h.PartyID, COUNT(*) AS OrderCount FROM [__mj_BizAppsOrders].vwOrderHeaders h GROUP BY h.PartyID)',
        'SELECT TOP 5',
        "    N'person' AS PartyKind,",
        '    a.PartyID,',
        '    ISNULL(a.OrderCount, 0) AS [Count],',
        '    CASE WHEN a.OrderCount > 0 THEN CAST(1 AS BIT) ELSE CAST(0 AS BIT) END AS HasOrders',
        'FROM agg a',
        'WHERE 1 = 1',
        '  {% if CompanyID %}',
        '  AND a.CompanyID = {{ CompanyID | sqlString }}',
        '  {% endif %}',
        '  {% if PartyKind == "person" %}',
        '  AND a.PartyID = {{ PartyID | sqlString }}',
        '  {% endif %}',
        'ORDER BY a.PartyID;',
    ].join('\n');
    const pgShape = [
        'WITH agg AS (SELECT h."PartyID", COUNT(*)::int AS "OrderCount" FROM __mj_bizappsorders."vwOrderHeaders" h GROUP BY h."PartyID")',
        'SELECT',
        "    'person' AS \"PartyKind\",",
        '    a."PartyID",',
        '    COALESCE(a."OrderCount", 0) AS "Count",',
        '    (a."OrderCount" > 0) AS "HasOrders"',
        'FROM agg a',
        'WHERE 1 = 1',
        '  {% if CompanyID %}',
        '  AND a."CompanyID" = {{ CompanyID | sqlString }}',
        '  {% endif %}',
        '  {% if PartyKind == "person" %}',
        '  AND a."PartyID" = {{ PartyID | sqlString }}',
        '  {% endif %}',
        'ORDER BY a."PartyID"',
        'LIMIT 5;',
    ].join('\n');
    assert.deepEqual(extractOutputColumns(tsqlShape), ['PartyKind', 'PartyID', 'Count', 'HasOrders']);
    assert.deepEqual(extractOutputColumns(pgShape), ['PartyKind', 'PartyID', 'Count', 'HasOrders']);
    assert.deepEqual(extractTemplateParameters(tsqlShape), ['CompanyID', 'PartyID', 'PartyKind']);
    assert.deepEqual(compareQueryShapes(tsqlShape, pgShape, 'a.sql', 'a.pg.sql'), []);

    const shapeMutations = [
        [pgShape.replace('    (a."OrderCount" > 0) AS "HasOrders"\n', '').replace('AS "Count",', 'AS "Count"'), 'HasOrders'],
        [pgShape.replace('AS "Count"', 'AS "Total"'), 'Total'],
        [pgShape.replace('a."PartyID",\n    COALESCE(a."OrderCount", 0) AS "Count",', 'COALESCE(a."OrderCount", 0) AS "Count",\n    a."PartyID",'), 'output columns'],
        [pgShape.replace(/\s*\{% if CompanyID %\}[\s\S]*?\{% endif %\}/, ''), 'CompanyID'],
    ];
    for (const [mutated, expected] of shapeMutations) {
        const errs = compareQueryShapes(tsqlShape, mutated, 'a.sql', 'a.pg.sql');
        assert.ok(errs.some((e) => e.includes(expected)), `expected "${expected}" shape error, got: ${errs}`);
    }

    withTempRepo((dir) => {
        writeFixture(dir, 'metadata/queries/.shape.json', validQueryJson('shape', true));
        writeFixture(dir, 'metadata/queries/SQL/shape.sql', tsqlShape);
        writeFixture(dir, 'metadata/queries/SQL/shape.pg.sql', pgShape.replace('AS "Count"', 'AS "Total"'));
        const errs = checkRepo(dir);
        assert.ok(errs.some((e) => e.includes('output columns')), `expected output column error from checkRepo, got: ${errs}`);
    });

    console.log('check-pg-query-parity self-test passed');
}

if (process.argv[2] === '--self-test') {
    selfTest();
} else {
    const repoRoot = process.argv[2] ? path.resolve(process.argv[2]) : process.cwd();
    const errors = checkRepo(repoRoot);
    if (errors.length > 0) {
        console.error(`PostgreSQL query parity check failed with ${errors.length} issue(s):`);
        for (const err of errors) {
            console.error(`  - ${err}`);
        }
        process.exit(1);
    }
    console.log('PostgreSQL query parity check passed.');
}
