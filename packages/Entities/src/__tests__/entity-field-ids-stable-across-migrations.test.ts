/**
 * @fileoverview A field keeps one EntityField ID across every migration that registers it.
 *
 * WHY. CodeGen's field insert is guarded on the ID *or* the (EntityID, Name) pair, and the field
 * settings it writes afterwards (category, DefaultInView, display name) are keyed by ID alone. When a
 * later migration registers a field that an earlier one already registered, under a NEW ID, hosts
 * split in two:
 *   - a fresh install still has the earlier row, so the insert skips and every ID-keyed update after
 *     it matches nothing: the field keeps the old ID and none of the new settings;
 *   - a host whose metadata refresh had deleted the row (the field's column was missing from its view
 *     for a while) inserts the new ID and gets the settings.
 * From then on, any migration that targets the field by ID reaches only one of the two groups.
 *
 * That happened in #1229: CodeGen ran on a database where the refresh had removed five
 * payment-schedule name fields first registered in V202611301710, and re-registered them under new
 * IDs (found in review by rkihm-BC).
 *
 * WHAT IT READS. Every CodeGen field insert in the migrations, in Flyway apply order, with comments
 * stripped (`view-definer.ts`). It cannot see a field registered by hand-written SQL in another shape.
 */
import { describe, expect, it } from 'vitest';
import { fileURLToPath } from 'node:url';
import { migrationFiles, readMigration } from './helpers/view-definer';

const MIGRATIONS = fileURLToPath(new URL('../../../../migrations', import.meta.url));

/** CodeGen's guard on a field insert: `WHERE ID = '<id>' OR (EntityID = '<entity>' AND Name = '<field>')`. */
const FIELD_INSERT_GUARD =
    /\[EntityField\]\s+WHERE\s+ID\s*=\s*'([0-9a-f-]{36})'\s+OR\s+\(\s*EntityID\s*=\s*'([0-9a-f-]{36})'\s+AND\s+Name\s*=\s*'(\w+)'\s*\)/gi;

/**
 * Re-registrations in migrations already merged to `next`, which are locked (CLAUDE.md): they cannot be
 * corrected in place, and any host split they caused is already installed. Keyed `file/field`. Do not
 * add to this list; give a new migration the earlier ID instead.
 */
const LOCKED_BEFORE_THIS_GUARD = new Set([
    'V202609061900__v5.2.0__ProductPrice_Name_EntityFields.sql/Origin',
    'V202609061900__v5.2.0__ProductPrice_Name_EntityFields.sql/SourceCheckoutWidgetID',
    'V202609061900__v5.2.0__ProductPrice_Name_EntityFields.sql/FulfillmentStatus',
    'V202609061900__v5.2.0__ProductPrice_Name_EntityFields.sql/RootParentOrderLineID',
    'V202609230300__v5.13.0__Heal_OrderLine_Dimension_VirtualFields.sql/Dimension',
    'V202609230300__v5.13.0__Heal_OrderLine_Dimension_VirtualFields.sql/DimensionValue',
    'V202610131514__v5.32.x__OrderConcession_CreditMemo.sql/ReferralProgram',
]);

interface Registration {
    id: string;
    file: string;
}

/** Each place a migration registers a field whose (entity, name) an earlier migration registered under another ID. */
function conflictingRegistrations(): string[] {
    const first = new Map<string, Registration>();
    const conflicts: string[] = [];
    for (const file of migrationFiles(MIGRATIONS)) {
        for (const m of readMigration(MIGRATIONS, file).matchAll(FIELD_INSERT_GUARD)) {
            const id = m[1].toLowerCase();
            const key = `${m[2].toLowerCase()}/${m[3]}`;
            const earlier = first.get(key);
            if (!earlier) first.set(key, { id, file });
            else if (earlier.id !== id && !LOCKED_BEFORE_THIS_GUARD.has(`${file}/${m[3]}`)) conflicts.push(`${m[3]} on entity ${m[2]}: ${file} uses ${id}, ${earlier.file} used ${earlier.id}`);
        }
    }
    return conflicts;
}

describe('an entity field keeps one ID across the migrations that register it', () => {
    it('reads the field inserts (guards against a pattern that silently matches nothing)', () => {
        const all = migrationFiles(MIGRATIONS).flatMap((file) => [...readMigration(MIGRATIONS, file).matchAll(FIELD_INSERT_GUARD)]);
        expect(all.length).toBeGreaterThan(500);
    });

    it('no migration re-registers a field under a different ID', () => {
        expect(conflictingRegistrations()).toEqual([]);
    });
});
