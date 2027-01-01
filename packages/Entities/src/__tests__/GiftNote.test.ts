import { describe, expect, it } from 'vitest';
import {
    GIFT_CARD_SIGNATURE_MAX_LENGTH,
    GIFT_MESSAGE_MAX_LENGTH,
    NormalizeGiftText,
    PropagateStandingOrderGiftNotes,
    ResolveEffectiveGiftNote,
} from '../gift-note';

describe('GiftNote helpers', () => {
    it('exports expected schema max lengths', () => {
        expect(GIFT_MESSAGE_MAX_LENGTH).toBe(1000);
        expect(GIFT_CARD_SIGNATURE_MAX_LENGTH).toBe(250);
    });

    it('normalizes blank and whitespace-only strings to null', () => {
        expect(NormalizeGiftText(null)).toBeNull();
        expect(NormalizeGiftText(undefined)).toBeNull();
        expect(NormalizeGiftText('')).toBeNull();
        expect(NormalizeGiftText('   \t\n  ')).toBeNull();
        expect(NormalizeGiftText('  Welcome aboard!  ')).toBe('Welcome aboard!');
    });

    it('resolves empty when neither line nor header specifies gift fields', () => {
        expect(ResolveEffectiveGiftNote(null, null)).toEqual({
            GiftMessage: null,
            GiftCardSignature: null,
            HasGiftNote: false,
            IsMessageFromLine: false,
            IsSignatureFromLine: false,
        });
    });

    it('inherits header defaults when line overrides are null or blank', () => {
        expect(
            ResolveEffectiveGiftNote(
                { GiftMessage: '   ', GiftCardSignature: null },
                { GiftMessage: 'Welcome to the association!', GiftCardSignature: '— Executive Team' },
            ),
        ).toEqual({
            GiftMessage: 'Welcome to the association!',
            GiftCardSignature: '— Executive Team',
            HasGiftNote: true,
            IsMessageFromLine: false,
            IsSignatureFromLine: false,
        });
    });

    it('prefers line overrides independently for message and signature', () => {
        // Line overrides message only -> inherits header signature
        expect(
            ResolveEffectiveGiftNote(
                { GiftMessage: 'Enjoy this special edition!', GiftCardSignature: null },
                { GiftMessage: 'Default order note', GiftCardSignature: '— Member Services' },
            ),
        ).toEqual({
            GiftMessage: 'Enjoy this special edition!',
            GiftCardSignature: '— Member Services',
            HasGiftNote: true,
            IsMessageFromLine: true,
            IsSignatureFromLine: false,
        });

        // Line overrides signature only -> inherits header message
        expect(
            ResolveEffectiveGiftNote(
                { GiftMessage: '', GiftCardSignature: '— Jane Doe' },
                { GiftMessage: 'Default order note', GiftCardSignature: '— Member Services' },
            ),
        ).toEqual({
            GiftMessage: 'Default order note',
            GiftCardSignature: '— Jane Doe',
            HasGiftNote: true,
            IsMessageFromLine: false,
            IsSignatureFromLine: true,
        });

        // Line overrides both with no header defaults
        expect(
            ResolveEffectiveGiftNote(
                { GiftMessage: 'Line only message', GiftCardSignature: '— Sender' },
                { GiftMessage: null, GiftCardSignature: null },
            ),
        ).toEqual({
            GiftMessage: 'Line only message',
            GiftCardSignature: '— Sender',
            HasGiftNote: true,
            IsMessageFromLine: true,
            IsSignatureFromLine: true,
        });
    });

    describe('PropagateStandingOrderGiftNotes', () => {
        it('handles empty item list cleanly', () => {
            expect(PropagateStandingOrderGiftNotes([])).toEqual({
                OrderHeader: { GiftMessage: null, GiftCardSignature: null },
                OrderLines: [],
            });
        });

        it('copies StandingOrder header defaults and preserves StandingOrderLine overrides for a single standing order', () => {
            const res = PropagateStandingOrderGiftNotes([
                {
                    Header: { GiftMessage: 'Congrats on the new role!', GiftCardSignature: '— Leadership' },
                    Line: { GiftMessage: null, GiftCardSignature: null },
                },
                {
                    Header: { GiftMessage: 'Congrats on the new role!', GiftCardSignature: '— Leadership' },
                    Line: { GiftMessage: 'Bonus reference guide!', GiftCardSignature: '— Editorial' },
                },
            ]);
            expect(res.OrderHeader).toEqual({
                GiftMessage: 'Congrats on the new role!',
                GiftCardSignature: '— Leadership',
            });
            expect(res.OrderLines).toEqual([
                { GiftMessage: null, GiftCardSignature: null },
                { GiftMessage: 'Bonus reference guide!', GiftCardSignature: '— Editorial' },
            ]);
            // Verify resolved effective notes match each standing order line's effective note
            expect(ResolveEffectiveGiftNote(res.OrderLines[0], res.OrderHeader)).toMatchObject({
                GiftMessage: 'Congrats on the new role!',
                GiftCardSignature: '— Leadership',
            });
            expect(ResolveEffectiveGiftNote(res.OrderLines[1], res.OrderHeader)).toMatchObject({
                GiftMessage: 'Bonus reference guide!',
                GiftCardSignature: '— Editorial',
            });
        });

        it('materializes per-line gift notes without cross-leakage when combining two standing orders with divergent header notes', () => {
            const res = PropagateStandingOrderGiftNotes([
                {
                    Header: { GiftMessage: 'Welcome Box A', GiftCardSignature: '— Team A' },
                    Line: { GiftMessage: null, GiftCardSignature: null },
                },
                {
                    Header: { GiftMessage: null, GiftCardSignature: '— Team A' },
                    Line: { GiftMessage: null, GiftCardSignature: null },
                },
            ]);
            // Messages diverge ('Welcome Box A' vs null) -> OrderHeader.GiftMessage is null; Line 0 keeps 'Welcome Box A', Line 1 stays null!
            // Signatures agree ('— Team A') -> stays on OrderHeader!
            expect(res.OrderHeader).toEqual({
                GiftMessage: null,
                GiftCardSignature: '— Team A',
            });
            expect(res.OrderLines).toEqual([
                { GiftMessage: 'Welcome Box A', GiftCardSignature: null },
                { GiftMessage: null, GiftCardSignature: null },
            ]);
            expect(ResolveEffectiveGiftNote(res.OrderLines[0], res.OrderHeader)).toMatchObject({
                GiftMessage: 'Welcome Box A',
                GiftCardSignature: '— Team A',
            });
            expect(ResolveEffectiveGiftNote(res.OrderLines[1], res.OrderHeader)).toMatchObject({
                GiftMessage: null,
                GiftCardSignature: '— Team A',
            });
        });
    });
});
