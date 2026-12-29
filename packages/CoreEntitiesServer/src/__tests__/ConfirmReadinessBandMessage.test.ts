import { describe, expect, it } from 'vitest';

import { IsRevenueBandMessage, RevenueBandMessage, RevenueBandRequiredError } from '@mj-biz-apps/orders-entities';

const CARE = 'AAAAAAAA-0000-4000-8000-000000000001';
const BAND = 'cccccccc-0000-4000-8000-000000000009';

describe('RevenueBandMessage', () => {
    it('names the line and its product', () => {
        const message = RevenueBandMessage(
            [
                { ProductID: 'bbbbbbbb-0000-4000-8000-000000000002', LineNumber: 1, Product: 'Team' },
                { ProductID: CARE.toLowerCase(), LineNumber: 4, Product: 'Care Plus' },
            ],
            CARE,
        );
        expect(message).toBe('Line 4 (Care Plus) needs a revenue band.');
    });

    it('names every line of the product that has no band, and leaves out one whose band is picked', () => {
        const lines = [
            { ProductID: CARE, LineNumber: 2, Product: 'Care Plus', ProductPriceID: BAND },
            { ProductID: CARE, LineNumber: 5, Product: 'Care Plus', ProductPriceID: null },
            { ProductID: CARE, LineNumber: 6, Product: 'Care Plus' },
        ];
        expect(RevenueBandMessage(lines, CARE)).toBe('Line 5 (Care Plus) and Line 6 (Care Plus) need a revenue band.');
    });

    it('still says something true when the line cannot be found, has no product name, or every line has a band', () => {
        expect(RevenueBandMessage([], CARE)).toBe('A line on this order needs a revenue band.');
        expect(RevenueBandMessage([{ ProductID: CARE, LineNumber: 3 }], CARE)).toBe('Line 3 needs a revenue band.');
        expect(RevenueBandMessage([{ ProductID: CARE, LineNumber: 3, ProductPriceID: BAND }], CARE)).toBe('Line 3 needs a revenue band.');
    });

    it('is recognized as a band message in every wording, the resolver\'s own included, and nothing else is', () => {
        expect(IsRevenueBandMessage(new RevenueBandRequiredError(CARE, ['Under 1M', '1M to 5M']).message)).toBe(true);
        expect(IsRevenueBandMessage(RevenueBandMessage([{ ProductID: CARE, LineNumber: 4, Product: 'Care Plus' }], CARE))).toBe(true);
        expect(IsRevenueBandMessage(RevenueBandMessage([{ ProductID: CARE, LineNumber: 2 }, { ProductID: CARE, LineNumber: 5 }], CARE))).toBe(true);
        expect(IsRevenueBandMessage(RevenueBandMessage([], CARE))).toBe(true);
        expect(IsRevenueBandMessage('network down')).toBe(false);
        expect(IsRevenueBandMessage(null)).toBe(false);
    });

    it('keeps the bands in the resolver\'s message, for a caller that is not a form', () => {
        expect(new RevenueBandRequiredError(CARE, ['Under 1M', '1M to 5M']).message).toContain('Bands: Under 1M, 1M to 5M.');
    });
});
