/**
 * The sentence the order form shows when the order's lines or the catalog could not be read.
 * The reason is the reader's own message when it has one; the API's are specific enough to act on.
 */
export function OrderLoadFailureMessage(error: unknown): string {
    const reason = error instanceof Error ? error.message.trim() : typeof error === 'string' ? error.trim() : '';
    const base = 'This order did not load completely, so it cannot be confirmed yet.';
    if (!reason) return base;
    return `${base} ${/[.!?]$/.test(reason) ? reason : `${reason}.`}`;
}
