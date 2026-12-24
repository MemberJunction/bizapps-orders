import { describe, expect, it } from 'vitest';
import { ValidationResult } from '@memberjunction/core';
import { OrderConcessionEntity } from '../OrderConcessionEntity';

function makeConcession(fields: { Status: string; WithdrawnByUserID: string | null; WithdrawnAt: Date | null }) {
    const entity = Object.create(OrderConcessionEntity.prototype) as OrderConcessionEntity;
    Object.defineProperty(entity, 'Status', { value: fields.Status, configurable: true });
    Object.defineProperty(entity, 'WithdrawnByUserID', { value: fields.WithdrawnByUserID, configurable: true });
    Object.defineProperty(entity, 'WithdrawnAt', { value: fields.WithdrawnAt, configurable: true });
    return entity;
}

describe('OrderConcessionEntity.ValidateWithdrawalDetailsByStatus (#1139)', () => {
    it('allows Status = Withdrawn with no client-supplied withdrawal fields so the server can stamp them', () => {
        const entity = makeConcession({ Status: 'Withdrawn', WithdrawnByUserID: null, WithdrawnAt: null });
        const result = new ValidationResult();
        entity.ValidateWithdrawalDetailsByStatus(result);
        expect(result.Errors).toHaveLength(0);
    });

    it('still refuses Status = Withdrawn when only one withdrawal field is populated', () => {
        const entity = makeConcession({
            Status: 'Withdrawn',
            WithdrawnByUserID: '11111111-1111-4111-8111-111111111111',
            WithdrawnAt: null,
        });
        const result = new ValidationResult();
        entity.ValidateWithdrawalDetailsByStatus(result);
        expect(result.Errors.length).toBeGreaterThan(0);
    });

    it('still refuses withdrawal fields on a non-Withdrawn status', () => {
        const entity = makeConcession({
            Status: 'Pending',
            WithdrawnByUserID: '11111111-1111-4111-8111-111111111111',
            WithdrawnAt: new Date('2026-11-23T00:00:00.000Z'),
        });
        const result = new ValidationResult();
        entity.ValidateWithdrawalDetailsByStatus(result);
        expect(result.Errors.length).toBeGreaterThan(0);
    });
});
