/**
 * PaymentJournalEntryFactory: the Processing Fee role is optional, but only "nothing linked" is.
 */
import { describe, expect, it } from 'vitest';
import { GLAccountResolutionError, GL_ROLE, type GLAccountResolver } from '../GLAccountResolver.js';
import { PaymentJournalEntryFactory, type PaymentCaptureContext } from '../PaymentJournalEntryFactory.js';

const ctx: PaymentCaptureContext = {
    PaymentID: 'pay-1',
    PaymentNumber: 'P-1',
    CompanyID: 'co-1',
    Amount: 100,
    ProcessingFeeAmount: 3,
    PaymentDate: new Date('2026-09-01'),
    IsReversal: false,
};

function factoryFailingFeeWith(err: Error) {
    const resolver = {
        Resolve: async (role: string) => {
            if (role === GL_ROLE.ProcessingFee) throw err;
            return 'acct-cash';
        },
    } as unknown as GLAccountResolver;
    return new PaymentJournalEntryFactory(resolver, 'ent-payment');
}

describe('PaymentJournalEntryFactory Processing Fee', () => {
    it('reports the fee as unbooked when nothing is linked', async () => {
        const f = factoryFailingFeeWith(new GLAccountResolutionError(GL_ROLE.ProcessingFee, '', 'NotLinked', 'none'));
        await expect(f.BuildCaptureDraft(ctx)).resolves.toEqual({ Draft: null, UnbookedFeeAmount: 3 });
    });

    it('rethrows a cross-company link rather than reporting an unbooked fee (D6)', async () => {
        const err = new GLAccountResolutionError(GL_ROLE.ProcessingFee, '', 'CrossCompany', 'other company');
        await expect(factoryFailingFeeWith(err).BuildCaptureDraft(ctx)).rejects.toBe(err);
    });

    it('rethrows an unrelated failure', async () => {
        const err = new Error('connection reset');
        await expect(factoryFailingFeeWith(err).BuildCaptureDraft(ctx)).rejects.toBe(err);
    });

    it('tags both Processing Fee and Cash lines when a single dimension split is supplied (#1184)', async () => {
        const resolver = {
            Resolve: async (role: string) => (role === GL_ROLE.ProcessingFee ? 'acct-fee' : 'acct-cash'),
        } as unknown as GLAccountResolver;
        const f = new PaymentJournalEntryFactory(resolver, 'ent-payment');
        const dims = [
            { DimensionID: 'dim-venture', DimensionValueID: 'val-v1' },
            { DimensionID: 'dim-product', DimensionValueID: 'val-p1' },
        ];
        const { Draft } = await f.BuildCaptureDraft({
            ...ctx,
            DimensionSplits: [{ Weight: 100, Dimensions: dims }],
        });
        expect(Draft?.Lines).toHaveLength(2);
        expect(Draft?.Lines[0]).toMatchObject({ GLAccountID: 'acct-fee', DebitAmount: 3, Dimensions: dims });
        expect(Draft?.Lines[1]).toMatchObject({ GLAccountID: 'acct-cash', CreditAmount: 3, Dimensions: dims });
    });

    it('splits Processing Fee and Cash pro rata across multiple dimension buckets and preserves exact cent totals (#1184)', async () => {
        const resolver = {
            Resolve: async (role: string) => (role === GL_ROLE.ProcessingFee ? 'acct-fee' : 'acct-cash'),
        } as unknown as GLAccountResolver;
        const f = new PaymentJournalEntryFactory(resolver, 'ent-payment');
        const dA = [{ DimensionID: 'dim-venture', DimensionValueID: 'val-a' }];
        const dB = [{ DimensionID: 'dim-venture', DimensionValueID: 'val-b' }];
        const { Draft } = await f.BuildCaptureDraft({
            ...ctx,
            ProcessingFeeAmount: 1.0,
            DimensionSplits: [
                { Weight: 1, Dimensions: dA },
                { Weight: 2, Dimensions: dB },
            ],
        });
        expect(Draft?.Lines).toHaveLength(4);
        const feeLines = Draft!.Lines.filter((l) => l.GLAccountID === 'acct-fee');
        const cashLines = Draft!.Lines.filter((l) => l.GLAccountID === 'acct-cash');
        expect(feeLines.map((l) => l.DebitAmount)).toEqual([0.33, 0.67]);
        expect(cashLines.map((l) => l.CreditAmount)).toEqual([0.33, 0.67]);
        expect(feeLines[0].Dimensions).toEqual(dA);
        expect(cashLines[0].Dimensions).toEqual(dA);
        expect(feeLines[1].Dimensions).toEqual(dB);
        expect(cashLines[1].Dimensions).toEqual(dB);
    });
});
