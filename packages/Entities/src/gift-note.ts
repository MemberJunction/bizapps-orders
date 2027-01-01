/**
 * @fileoverview Shared gift message & gift card signature helpers (L0 pure TS).
 *
 * All four order/standing-order tables (`OrderHeader`, `OrderLine`, `StandingOrder`,
 * `StandingOrderLine`) carry nullable `GiftMessage NVARCHAR(1000)` and
 * `GiftCardSignature NVARCHAR(250)`.
 *
 * Resolution follows clean default + override precedence:
 *   - Effective message   = non-blank `line.GiftMessage` ?? non-blank `header.GiftMessage` ?? `null`
 *   - Effective signature = non-blank `line.GiftCardSignature` ?? non-blank `header.GiftCardSignature` ?? `null`
 *
 * Lives in `@mj-biz-apps/orders-entities` so server operations (`StandingOrderOperations`,
 * `ShipmentService`) and Angular UI forms share one single source of truth.
 *
 * @module @mj-biz-apps/orders-entities
 */

export const GIFT_MESSAGE_MAX_LENGTH = 1000;
export const GIFT_CARD_SIGNATURE_MAX_LENGTH = 250;

export interface GiftNoteFields {
    GiftMessage?: string | null;
    GiftCardSignature?: string | null;
}

export interface EffectiveGiftNote {
    /** Effective resolved gift message (line override wins over header default), or null when none. */
    GiftMessage: string | null;
    /** Effective resolved gift card signature (line override wins over header default), or null when none. */
    GiftCardSignature: string | null;
    /** True when either an effective gift message or an effective gift card signature is present. */
    HasGiftNote: boolean;
    /** True when the effective message came from the line-level override rather than the header default. */
    IsMessageFromLine: boolean;
    /** True when the effective signature came from the line-level override rather than the header default. */
    IsSignatureFromLine: boolean;
}

/**
 * Normalize an optional gift note string: trims outer whitespace and collapses blank/whitespace-only
 * values to `null` so an empty line override cleanly falls back to the header default.
 */
export function NormalizeGiftText(value: string | null | undefined): string | null {
    if (value == null) return null;
    const trimmed = value.trim();
    return trimmed.length > 0 ? trimmed : null;
}

/**
 * Resolve the effective gift message and card signature for an `OrderLine` or `StandingOrderLine`
 * against its parent `OrderHeader` or `StandingOrder`.
 *
 * Line-level fields override header-level defaults independently: a line may override only the
 * message while inheriting the header's signature, or vice versa.
 */
export function ResolveEffectiveGiftNote(
    line?: GiftNoteFields | null,
    header?: GiftNoteFields | null,
): EffectiveGiftNote {
    const lineMessage = NormalizeGiftText(line?.GiftMessage);
    const headerMessage = NormalizeGiftText(header?.GiftMessage);
    const lineSignature = NormalizeGiftText(line?.GiftCardSignature);
    const headerSignature = NormalizeGiftText(header?.GiftCardSignature);

    const effectiveMessage = lineMessage ?? headerMessage ?? null;
    const effectiveSignature = lineSignature ?? headerSignature ?? null;

    return {
        GiftMessage: effectiveMessage,
        GiftCardSignature: effectiveSignature,
        HasGiftNote: effectiveMessage !== null || effectiveSignature !== null,
        IsMessageFromLine: lineMessage !== null,
        IsSignatureFromLine: lineSignature !== null,
    };
}

export interface StandingOrderGiftPropagationItem {
    Header: GiftNoteFields | null | undefined;
    Line: GiftNoteFields | null | undefined;
}

export interface PropagatedOrderGiftNotes {
    /** Values to stamp onto the generated `OrderHeader`. */
    OrderHeader: {
        GiftMessage: string | null;
        GiftCardSignature: string | null;
    };
    /** Values to stamp onto each generated `OrderLine` in matching index order. */
    OrderLines: Array<{
        GiftMessage: string | null;
        GiftCardSignature: string | null;
    }>;
}

/**
 * Compute `OrderHeader` and per-`OrderLine` gift note fields when fulfilling one or more
 * `StandingOrder` / `StandingOrderLine` pairs into a single generated `OrderHeader`.
 *
 * - Single standing order (or multiple standing orders sharing identical header gift defaults):
 *   copies `StandingOrder.GiftMessage` -> `OrderHeader.GiftMessage` and
 *   `StandingOrderLine.GiftMessage` -> `OrderLine.GiftMessage` (same for `GiftCardSignature`),
 *   preserving clean default + override inheritance on the generated order.
 * - Combined order merging multiple standing orders with DIFFERENT header gift defaults:
 *   leaves the divergent field `null` on `OrderHeader` and materializes each item's effective
 *   value (`ResolveEffectiveGiftNote(item.Line, item.Header)`) onto its `OrderLine`, so one
 *   standing order's default never leaks onto another standing order's line.
 */
export function PropagateStandingOrderGiftNotes(
    items: readonly StandingOrderGiftPropagationItem[],
): PropagatedOrderGiftNotes {
    if (items.length === 0) {
        return {
            OrderHeader: { GiftMessage: null, GiftCardSignature: null },
            OrderLines: [],
        };
    }

    const headerMessages = items.map((i) => NormalizeGiftText(i.Header?.GiftMessage));
    const headerSignatures = items.map((i) => NormalizeGiftText(i.Header?.GiftCardSignature));

    const firstMsg = headerMessages[0];
    const firstSig = headerSignatures[0];
    const allMessagesSame = headerMessages.every((m) => m === firstMsg);
    const allSignaturesSame = headerSignatures.every((s) => s === firstSig);

    const orderHeaderMessage = allMessagesSame ? firstMsg : null;
    const orderHeaderSignature = allSignaturesSame ? firstSig : null;

    const orderLines = items.map((item) => {
        const lineMsg = NormalizeGiftText(item.Line?.GiftMessage);
        const lineSig = NormalizeGiftText(item.Line?.GiftCardSignature);
        const resolved = ResolveEffectiveGiftNote(item.Line, item.Header);

        return {
            GiftMessage: allMessagesSame ? lineMsg : resolved.GiftMessage,
            GiftCardSignature: allSignaturesSame ? lineSig : resolved.GiftCardSignature,
        };
    });

    return {
        OrderHeader: {
            GiftMessage: orderHeaderMessage,
            GiftCardSignature: orderHeaderSignature,
        },
        OrderLines: orderLines,
    };
}
