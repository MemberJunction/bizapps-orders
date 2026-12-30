/**
 * Plain-language error formatting for "Check for Payments Now" (`Orders.PollExternalPayments`).
 *
 * A long-running Bill.com poll can exceed the API gateway's ~60s timeout and surface as
 * `GraphQL Error (Code: 504)` even while the server-side poll finishes in the background
 * (golive #512). Turn raw gateway/network/GraphQL errors into calm, actionable messages.
 */

export interface ExternalPaymentPollNotice {
    Tone: 'warning' | 'error';
    Text: string;
}

const TIMEOUT_PATTERNS = [
    /\b504\b/i,
    /gateway\s*time[- ]?out/i,
    /\btimed?\s*out\b/i,
    /\bETIMEDOUT\b/i,
    /\bECONNABORTED\b/i,
    /\bAbortError\b/i,
];

const SERVICE_UNAVAILABLE_PATTERNS = [
    /\b502\b/i,
    /\b503\b/i,
    /bad\s*gateway/i,
    /service\s*unavailable/i,
    /failed\s*to\s*fetch/i,
    /network\s*error/i,
    /load\s*failed/i,
];

const RAW_GRAPHQL_PATTERN = /^graphql\s+error\s*\(\s*code\s*:\s*[^)]+\)\s*$/i;

/**
 * Translate a failed or thrown `Orders.PollExternalPayments` error into a user-friendly notice.
 * Pass `surface` (`'order'` or `'queue'`) to tailor the refresh hint.
 */
export function FormatExternalPaymentPollError(
    errorOrMessage: unknown,
    surface: 'order' | 'queue' = 'order',
): ExternalPaymentPollNotice {
    const raw = extractMessage(errorOrMessage);
    const target = surface === 'order' ? 'this order' : 'this page';

    if (TIMEOUT_PATTERNS.some((re) => re.test(raw))) {
        return {
            Tone: 'warning',
            Text: `The payment check is taking longer than expected and may still be finishing in the background. Wait a minute and refresh ${target} to see any newly recorded payments.`,
        };
    }

    if (SERVICE_UNAVAILABLE_PATTERNS.some((re) => re.test(raw))) {
        return {
            Tone: 'error',
            Text: 'Could not reach the payment service right now. Please try again in a moment, or wait for the scheduled payment check to run.',
        };
    }

    if (!raw || RAW_GRAPHQL_PATTERN.test(raw)) {
        return {
            Tone: 'error',
            Text: 'The payment check could not be completed right now. Please try again in a moment, or wait for the scheduled payment check to run.',
        };
    }

    return { Tone: 'error', Text: raw };
}

function extractMessage(errorOrMessage: unknown): string {
    if (typeof errorOrMessage === 'string') return errorOrMessage.trim();
    if (errorOrMessage instanceof Error) return errorOrMessage.message.trim();
    if (errorOrMessage && typeof errorOrMessage === 'object') {
        const obj = errorOrMessage as Record<string, unknown>;
        if (typeof obj['ErrorMessage'] === 'string' && obj['ErrorMessage'].trim()) {
            return obj['ErrorMessage'].trim();
        }
        if (typeof obj['message'] === 'string' && obj['message'].trim()) {
            return obj['message'].trim();
        }
    }
    return '';
}
