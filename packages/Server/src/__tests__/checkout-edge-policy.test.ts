import { describe, expect, it } from 'vitest';
import {
    CHECKOUT_RESERVED_SLUGS,
    isSameOrigin,
    isValidCheckoutSlug,
    originAllowed,
    resolveClientIp,
    resolveIpCountryHeader,
} from '../checkout-edge-policy.js';

describe('isValidCheckoutSlug', () => {
    it('accepts typical vanity slugs', () => {
        expect(isValidCheckoutSlug('summit-2027')).toBe(true);
        expect(isValidCheckoutSlug('A')).toBe(true);
        expect(isValidCheckoutSlug('event_1.2')).toBe(true);
    });

    it('rejects empty, too long, unsafe, and reserved POST verbs', () => {
        expect(isValidCheckoutSlug('')).toBe(false);
        expect(isValidCheckoutSlug('initialize')).toBe(false);
        expect(isValidCheckoutSlug('Draft')).toBe(false);
        expect(isValidCheckoutSlug('payment-intent')).toBe(false);
        expect(isValidCheckoutSlug('complete')).toBe(false);
        expect(isValidCheckoutSlug('../etc')).toBe(false);
        expect(isValidCheckoutSlug('has space')).toBe(false);
        expect(isValidCheckoutSlug('<script>')).toBe(false);
        expect(isValidCheckoutSlug('a'.repeat(129))).toBe(false);
    });

    it('reserved set covers every POST suffix on the edge, the update-card path (#289), the element bundle and the page island', () => {
        expect([...CHECKOUT_RESERVED_SLUGS].sort()).toEqual(
            ['access-status', 'account', 'complete', 'draft', 'element', 'initialize', 'page-island.js', 'payment-intent', 'renew'].sort()
        );
    });

    // Shared vectors: the same table is asserted by checkout-page-island.test.ts and
    // orders-checkout-page-widget-config.component.test.ts, so the edge, the island and the picker agree.
    it.each([
        ['summer_26', true],
        ['v2.0', true],
        ['summit-27', true],
        ['renew', false],
        ['page-island.js', false],
        ['account', false],
        ['access-status', false],
        ['element', false],
        ['-lead', false],
        ['a'.repeat(128), true],
        ['a'.repeat(129), false],
    ])('shared slug vector %s -> %s', (slug, valid) => {
        expect(isValidCheckoutSlug(slug)).toBe(valid);
    });
});

describe('isSameOrigin', () => {
    it('matches scheme-less Host against Origin host:port', () => {
        expect(isSameOrigin('http://localhost:4103', 'localhost:4103')).toBe(true);
        expect(isSameOrigin('https://api.example.com', 'api.example.com')).toBe(true);
    });

    it('rejects missing values, bad URLs, and different hosts', () => {
        expect(isSameOrigin('', 'localhost:4103')).toBe(false);
        expect(isSameOrigin('http://localhost:4103', undefined)).toBe(false);
        expect(isSameOrigin('not-a-url', 'localhost:4103')).toBe(false);
        expect(isSameOrigin('http://localhost:4103', 'localhost:4303')).toBe(false);
        expect(isSameOrigin('https://evil.example', 'api.example.com')).toBe(false);
    });
});

describe('originAllowed', () => {
    it('allows same-origin even when the widget allowlist names another site', () => {
        expect(
            originAllowed('http://localhost:4103', { allowedOrigins: ['https://events.example.com'] }, 'localhost:4103')
        ).toBe(true);
    });

    it('allows any origin when the allowlist is absent or empty', () => {
        expect(originAllowed('https://anywhere.example', {}, 'api.example.com')).toBe(true);
        expect(originAllowed('https://anywhere.example', { allowedOrigins: [] }, 'api.example.com')).toBe(true);
    });

    it('enforces the allowlist for cross-origin embeds (trailing slash insensitive)', () => {
        const policy = { allowedOrigins: ['https://events.example.com/'] };
        expect(originAllowed('https://events.example.com', policy, 'api.example.com')).toBe(true);
        expect(originAllowed('https://other.example.com', policy, 'api.example.com')).toBe(false);
    });
});

describe('resolveClientIp', () => {
    const req = (xff?: string | string[], socket = '10.0.0.9') => ({
        headers: { 'x-forwarded-for': xff },
        socket: { remoteAddress: socket },
    });

    it('ignores X-Forwarded-For when no proxy hops are declared (default)', () => {
        expect(resolveClientIp(req('1.2.3.4, 10.0.0.1'))).toBe('10.0.0.9');
        expect(resolveClientIp(req('1.2.3.4'))).toBe('10.0.0.9');
    });

    it('takes the Nth-from-right hop when TrustedProxyHops is set', () => {
        // client, proxy1, proxy2 — with 1 trusted proxy the last hop is what that proxy saw
        expect(resolveClientIp(req('9.9.9.9, 203.0.113.10'), 1)).toBe('203.0.113.10');
        expect(resolveClientIp(req('9.9.9.9, 198.51.100.2, 203.0.113.10'), 2)).toBe('198.51.100.2');
    });

    it('falls back to the socket when XFF is missing or too short for the declared hop count', () => {
        expect(resolveClientIp(req(undefined), 1)).toBe('10.0.0.9');
        expect(resolveClientIp(req('only-one'), 2)).toBe('10.0.0.9');
    });
});

describe('resolveIpCountryHeader (#480)', () => {
    it('reads the configured header, whatever case the setting names it in', () => {
        expect(resolveIpCountryHeader({ headers: { 'cf-ipcountry': 'DE' } }, 'CF-IPCountry')).toBe('DE');
    });

    it('takes the first value of a repeated header', () => {
        expect(resolveIpCountryHeader({ headers: { 'x-country': ['NL', 'US'] } }, 'X-Country')).toBe('NL');
    });

    it('reads nothing when no header is configured, even if the request carries one', () => {
        expect(resolveIpCountryHeader({ headers: { 'cf-ipcountry': 'DE' } }, undefined)).toBeUndefined();
        expect(resolveIpCountryHeader({ headers: { 'cf-ipcountry': 'DE' } }, '  ')).toBeUndefined();
    });

    it('is undefined when the request lacks the header', () => {
        expect(resolveIpCountryHeader({ headers: {} }, 'CF-IPCountry')).toBeUndefined();
    });
});
