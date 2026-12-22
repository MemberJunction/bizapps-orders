import type { FormNavigationEvent } from '@memberjunction/ng-base-forms';
import { NavigationService, SharedService } from '@memberjunction/ng-shared';

const ALLOWED_EXTERNAL_PROTOCOLS: ReadonlySet<string> = new Set(['https:', 'http:']);
// Reject C0 controls (U+0000-U+001F), DEL (U+007F), and C1 controls (U+0080-U+009F).
const CONTROL_CHAR_PATTERN = /[\u0000-\u001F\u007F-\u009F]/;
// Strict single-address allowlist: RFC-safe unquoted local-part + dotted hostname domain.
// Explicitly excludes URI/header delimiters such as %, ,, ;, &, /, \, ", ', ?, #, :, <, >.
const SAFE_EMAIL_PATTERN =
    /^[A-Za-z0-9_+-]+(?:\.[A-Za-z0-9_+-]+)*@(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$/;
const MAX_EMAIL_LENGTH = 254;

/**
 * Validates that a URL is an absolute `http:` or `https:` URL free of control characters.
 * Returns the normalized URL string, or `null` if unsafe or invalid.
 */
export function ValidateExternalUrl(rawUrl: string | null | undefined): string | null {
    if (typeof rawUrl !== 'string' || CONTROL_CHAR_PATTERN.test(rawUrl)) {
        return null;
    }
    const trimmed = rawUrl.trim();
    if (!trimmed) {
        return null;
    }
    try {
        const parsed = new URL(trimmed);
        if (!ALLOWED_EXTERNAL_PROTOCOLS.has(parsed.protocol)) {
            return null;
        }
        return parsed.href;
    } catch {
        return null;
    }
}

/**
 * Validates an email address (rejecting control characters, whitespace, and header/scheme injection)
 * and builds a safe `mailto:` href, or returns `null` if invalid.
 */
export function BuildSafeMailtoHref(rawEmail: string | null | undefined): string | null {
    if (typeof rawEmail !== 'string' || CONTROL_CHAR_PATTERN.test(rawEmail)) {
        return null;
    }
    const trimmed = rawEmail.trim();
    if (!trimmed || trimmed.length > MAX_EMAIL_LENGTH || !SAFE_EMAIL_PATTERN.test(trimmed)) {
        return null;
    }
    const href = `mailto:${trimmed}`;
    try {
        const parsed = new URL(href);
        return parsed.protocol === 'mailto:' ? href : null;
    } catch {
        return null;
    }
}

function openExternalUrl(rawUrl: string): void {
    const safeUrl = ValidateExternalUrl(rawUrl);
    if (!safeUrl) {
        console.warn('Blocked unsafe or invalid external URL:', rawUrl);
        return;
    }
    if (typeof window !== 'undefined') {
        // Always open external URLs in a new window/OS browser with noopener,noreferrer;
        // never use '_self' so Explorer/Electron's main frame is never replaced.
        window.open(safeUrl, '_blank', 'noopener,noreferrer');
    }
}

function openMailtoLink(rawEmail: string): void {
    const safeHref = BuildSafeMailtoHref(rawEmail);
    if (!safeHref) {
        console.warn('Blocked invalid email address for mailto link:', rawEmail);
        return;
    }
    if (typeof document !== 'undefined') {
        // Dispatch via a detached anchor click rather than window.open(..., '_self')
        // so Electron never disrupts the main frame.
        const anchor = document.createElement('a');
        anchor.href = safeHref;
        anchor.rel = 'noopener noreferrer';
        anchor.click();
    }
}

export type FormNavigationServiceHost = Pick<NavigationService, 'OpenEntityRecord' | 'OpenNewEntityRecord'>;

/**
 * Dispatches a FormNavigationEvent to NavigationService or SharedService.
 *
 * Ensures all hyperlinks, entity lookups, and grid record clicks in custom forms
 * properly navigate to records in Explorer tabs or open external links safely.
 */
export function DispatchFormNavigation(
    event: FormNavigationEvent,
    navigationService?: FormNavigationServiceHost | null
): void {
    if (!event) return;

    if (event.Kind === 'record') {
        if (navigationService) {
            navigationService.OpenEntityRecord(event.EntityName, event.PrimaryKey, { forceNewTab: event.OpenInNewTab });
            return;
        }

        try {
            SharedService.Instance.OpenEntityRecord(event.EntityName, event.PrimaryKey);
        } catch (err) {
            console.warn('Could not open entity record via SharedService:', err);
        }
    } else if (event.Kind === 'new-record') {
        if (navigationService) {
            navigationService.OpenNewEntityRecord(event.EntityName, {
                newRecordValues: event.DefaultValues,
                forceNewTab: true,
            });
        }
    } else if (event.Kind === 'entity-hierarchy') {
        if (navigationService) {
            navigationService.OpenEntityRecord(event.EntityName, event.PrimaryKey);
        } else {
            try {
                SharedService.Instance.OpenEntityRecord(event.EntityName, event.PrimaryKey);
            } catch (err) {
                console.warn('Could not open entity hierarchy record via SharedService:', err);
            }
        }
    } else if (event.Kind === 'external-link') {
        openExternalUrl(event.Url);
    } else if (event.Kind === 'email') {
        openMailtoLink(event.EmailAddress);
    }
}
