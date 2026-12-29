/** {@link RoleSeparationRefusal} — one person does not record and replace progress on the same order (golive #397). */
import { describe, expect, it } from 'vitest';
import { RoleSeparationRefusal } from '../ProgressRoleSeparation.js';

const ME = '44444444-4444-4444-8444-444444444444';
const OTHER = '88888888-8888-4888-8888-888888888888';
const PRIOR = '55555555-5555-4555-8555-555555555555';

describe('RoleSeparationRefusal', () => {
    it('allows either act on an order the user has not signed anything on', () => {
        expect(RoleSeparationRefusal('Record', ME, 'ORD-1', [])).toBeNull();
        expect(RoleSeparationRefusal('Supersede', ME, 'ORD-1', [{ AttestedByUserID: OTHER, SupersedesMeasurementID: null }])).toBeNull();
    });

    it('refuses a supersede to someone who recorded progress on the order', () => {
        expect(RoleSeparationRefusal('Supersede', ME, 'ORD-1', [{ AttestedByUserID: ME, SupersedesMeasurementID: null }])).toMatch(
            /^You recorded progress on order ORD-1, so someone else must replace its entries\. Finance requires/,
        );
    });

    it('refuses a recording to someone who replaced an entry on the order', () => {
        expect(RoleSeparationRefusal('Record', ME, 'ORD-1', [{ AttestedByUserID: ME, SupersedesMeasurementID: PRIOR }])).toMatch(
            /^You replaced a progress entry on order ORD-1, so someone else must record its progress\./,
        );
    });

    it('allows repeating the same act', () => {
        expect(RoleSeparationRefusal('Record', ME, 'ORD-1', [{ AttestedByUserID: ME, SupersedesMeasurementID: null }])).toBeNull();
        expect(RoleSeparationRefusal('Supersede', ME, 'ORD-1', [{ AttestedByUserID: ME, SupersedesMeasurementID: PRIOR }])).toBeNull();
    });

    it('matches the user id whatever its case, as SQL Server and PostgreSQL differ', () => {
        expect(RoleSeparationRefusal('Supersede', ME.toUpperCase(), 'ORD-1', [{ AttestedByUserID: ME, SupersedesMeasurementID: null }])).not.toBeNull();
    });

    it('ignores rows with no signer', () => {
        expect(RoleSeparationRefusal('Supersede', ME, 'ORD-1', [{ AttestedByUserID: null, SupersedesMeasurementID: null }])).toBeNull();
    });
});
