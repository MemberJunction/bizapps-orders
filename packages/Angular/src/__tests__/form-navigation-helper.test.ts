// @vitest-environment jsdom
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { CompositeKey } from '@memberjunction/core';

const { sharedOpenEntityRecord } = vi.hoisted(() => ({
    sharedOpenEntityRecord: vi.fn(),
}));

vi.mock('@memberjunction/ng-shared', () => ({
    NavigationService: class {},
    SharedService: {
        Instance: {
            OpenEntityRecord: sharedOpenEntityRecord,
        },
    },
}));

import {
    BuildSafeMailtoHref,
    DispatchFormNavigation,
    type FormNavigationServiceHost,
    ValidateExternalUrl,
} from '../lib/custom/form-navigation-helper';

describe('ValidateExternalUrl', () => {
    it('accepts valid https and http URLs and trims surrounding spaces', () => {
        expect(ValidateExternalUrl('https://example.com/orders/123?view=detail#top')).toBe(
            'https://example.com/orders/123?view=detail#top'
        );
        expect(ValidateExternalUrl('  http://billing.example.com/invoice  ')).toBe(
            'http://billing.example.com/invoice'
        );
    });

    it('rejects non-http(s) protocols, relative URLs, control characters, and empty values', () => {
        expect(ValidateExternalUrl('javascript:alert(1)')).toBeNull();
        expect(ValidateExternalUrl('data:text/html,<script>alert(1)</script>')).toBeNull();
        expect(ValidateExternalUrl('file:///etc/passwd')).toBeNull();
        expect(ValidateExternalUrl('vbscript:msgbox(1)')).toBeNull();
        expect(ValidateExternalUrl('ftp://files.example.com/report.csv')).toBeNull();
        expect(ValidateExternalUrl('mailto:billing@example.com')).toBeNull();
        expect(ValidateExternalUrl('/relative/path')).toBeNull();
        expect(ValidateExternalUrl('//example.com/protocol-relative')).toBeNull();
        expect(ValidateExternalUrl('https://example.com/\r\ninjected')).toBeNull();
        expect(ValidateExternalUrl('https://example.com/\u0000null')).toBeNull();
        expect(ValidateExternalUrl('https://example.com/\u0085nel')).toBeNull();
        expect(ValidateExternalUrl('https://example.com/\u009bcsi')).toBeNull();
        expect(ValidateExternalUrl('')).toBeNull();
        expect(ValidateExternalUrl('   ')).toBeNull();
        expect(ValidateExternalUrl(null)).toBeNull();
        expect(ValidateExternalUrl(undefined)).toBeNull();
    });
});

describe('BuildSafeMailtoHref', () => {
    it('builds a mailto href for valid single email addresses', () => {
        expect(BuildSafeMailtoHref('billing@example.com')).toBe('mailto:billing@example.com');
        expect(BuildSafeMailtoHref('  ar+orders@sub.example.co.uk  ')).toBe('mailto:ar+orders@sub.example.co.uk');
        expect(BuildSafeMailtoHref('first.last_1-a@my-company.org')).toBe('mailto:first.last_1-a@my-company.org');
    });

    it('rejects control characters (including C1), percent-encoded/header injection, multi-recipient delimiters, and malformed addresses', () => {
        expect(BuildSafeMailtoHref('billing@example.com\r\nBcc:evil@attacker.com')).toBeNull();
        expect(BuildSafeMailtoHref('billing@example.com\n')).toBeNull();
        expect(BuildSafeMailtoHref('billing@example.com\u0000')).toBeNull();
        expect(BuildSafeMailtoHref('billing@example.com\u0080')).toBeNull();
        expect(BuildSafeMailtoHref('billing@example.com\u0085')).toBeNull();
        expect(BuildSafeMailtoHref('billing@example.com\u009f')).toBeNull();
        expect(BuildSafeMailtoHref('a@b.com%0d%0aBcc:evil@attacker.com')).toBeNull();
        expect(BuildSafeMailtoHref('billing%0d%0a@example.com')).toBeNull();
        expect(BuildSafeMailtoHref('a@b.com%3fbcc=evil@attacker.com')).toBeNull();
        expect(BuildSafeMailtoHref('%3fbcc=evil@attacker.com')).toBeNull();
        expect(BuildSafeMailtoHref('a@b.com,evil@attacker.com')).toBeNull();
        expect(BuildSafeMailtoHref('a@b.com;evil@attacker.com')).toBeNull();
        expect(BuildSafeMailtoHref('a@b.com&subject=pwned')).toBeNull();
        expect(BuildSafeMailtoHref('a/b@example.com')).toBeNull();
        expect(BuildSafeMailtoHref('a\\b@example.com')).toBeNull();
        expect(BuildSafeMailtoHref('"a"@example.com')).toBeNull();
        expect(BuildSafeMailtoHref("o'brien@example.com")).toBeNull();
        expect(BuildSafeMailtoHref('billing@example.com?bcc=evil@attacker.com')).toBeNull();
        expect(BuildSafeMailtoHref('mailto:billing@example.com')).toBeNull();
        expect(BuildSafeMailtoHref('javascript:alert(1)')).toBeNull();
        expect(BuildSafeMailtoHref('user@localhost')).toBeNull();
        expect(BuildSafeMailtoHref('not-an-email')).toBeNull();
        expect(BuildSafeMailtoHref('a b@example.com')).toBeNull();
        expect(BuildSafeMailtoHref('')).toBeNull();
        expect(BuildSafeMailtoHref('   ')).toBeNull();
        expect(BuildSafeMailtoHref(null)).toBeNull();
        expect(BuildSafeMailtoHref(undefined)).toBeNull();
    });
});

describe('DispatchFormNavigation', () => {
    let windowOpenSpy: ReturnType<typeof vi.spyOn>;
    let warnSpy: ReturnType<typeof vi.spyOn>;

    beforeEach(() => {
        sharedOpenEntityRecord.mockReset();
        windowOpenSpy = vi.spyOn(window, 'open').mockImplementation(() => null);
        warnSpy = vi.spyOn(console, 'warn').mockImplementation(() => undefined);
    });

    afterEach(() => {
        vi.restoreAllMocks();
    });

    it('opens valid external URLs in _blank with noopener,noreferrer even when OpenInNewTab is false', () => {
        DispatchFormNavigation({
            Kind: 'external-link',
            Url: 'https://portal.example.com/invoice/42',
            OpenInNewTab: false,
        });

        expect(windowOpenSpy).toHaveBeenCalledTimes(1);
        expect(windowOpenSpy).toHaveBeenCalledWith(
            'https://portal.example.com/invoice/42',
            '_blank',
            'noopener,noreferrer'
        );
    });

    it('blocks unsafe external URLs and never calls window.open', () => {
        DispatchFormNavigation({
            Kind: 'external-link',
            Url: 'javascript:alert(document.domain)',
            OpenInNewTab: true,
        });
        DispatchFormNavigation({
            Kind: 'external-link',
            Url: 'file:///Users/test/.ssh/id_rsa',
        });

        expect(windowOpenSpy).not.toHaveBeenCalled();
        expect(warnSpy).toHaveBeenCalledTimes(2);
    });

    it('dispatches valid mailto links via a detached anchor click without calling window.open', () => {
        const createdAnchors: HTMLAnchorElement[] = [];
        const clickSpies: Array<ReturnType<typeof vi.spyOn>> = [];
        const originalCreateElement = document.createElement.bind(document);

        vi.spyOn(document, 'createElement').mockImplementation((tagName: string) => {
            const el = originalCreateElement(tagName);
            if (tagName.toLowerCase() === 'a') {
                const anchor = el as HTMLAnchorElement;
                createdAnchors.push(anchor);
                clickSpies.push(vi.spyOn(anchor, 'click').mockImplementation(() => undefined));
            }
            return el;
        });

        DispatchFormNavigation({
            Kind: 'email',
            EmailAddress: 'billing@example.com',
        });

        expect(windowOpenSpy).not.toHaveBeenCalled();
        expect(createdAnchors).toHaveLength(1);
        expect(createdAnchors[0].href).toBe('mailto:billing@example.com');
        expect(createdAnchors[0].rel).toBe('noopener noreferrer');
        expect(createdAnchors[0].isConnected).toBe(false);
        expect(clickSpies[0]).toHaveBeenCalledTimes(1);
    });

    it('blocks invalid mailto addresses (control chars, percent-encoding, delimiters) and does not click or open', () => {
        const createElementSpy = vi.spyOn(document, 'createElement');

        const maliciousPayloads = [
            'billing@example.com\r\nBcc:evil@attacker.com',
            'billing@example.com\u0085',
            '%3fbcc=evil@attacker.com',
            'a@b.com%0d%0aBcc:evil@attacker.com',
            'a@b.com,evil@attacker.com',
            'a@b.com;evil@attacker.com',
            'a@b.com&subject=pwned',
        ];

        for (const payload of maliciousPayloads) {
            DispatchFormNavigation({
                Kind: 'email',
                EmailAddress: payload,
            });
        }

        expect(windowOpenSpy).not.toHaveBeenCalled();
        expect(createElementSpy).not.toHaveBeenCalled();
        expect(warnSpy).toHaveBeenCalledTimes(maliciousPayloads.length);
    });

    it('dispatches record, new-record, and entity-hierarchy events to NavigationService', () => {
        const openEntityRecord = vi.fn(() => 'tab-1');
        const openNewEntityRecord = vi.fn(() => 'tab-2');
        const navService: FormNavigationServiceHost = {
            OpenEntityRecord: openEntityRecord,
            OpenNewEntityRecord: openNewEntityRecord,
        };
        const pk = CompositeKey.FromID('00000000-0000-0000-0000-000000000001');

        DispatchFormNavigation(
            { Kind: 'record', EntityName: 'MJ_BizApps_Orders: Order Headers', PrimaryKey: pk, OpenInNewTab: true },
            navService
        );
        expect(openEntityRecord).toHaveBeenCalledWith('MJ_BizApps_Orders: Order Headers', pk, { forceNewTab: true });

        DispatchFormNavigation(
            { Kind: 'new-record', EntityName: 'MJ_BizApps_Orders: Order Lines', DefaultValues: { OrderHeaderID: '1' } },
            navService
        );
        expect(openNewEntityRecord).toHaveBeenCalledWith('MJ_BizApps_Orders: Order Lines', {
            newRecordValues: { OrderHeaderID: '1' },
            forceNewTab: true,
        });

        DispatchFormNavigation(
            { Kind: 'entity-hierarchy', EntityName: 'MJ_BizApps_Orders: Products', PrimaryKey: pk, Direction: 'parent' },
            navService
        );
        expect(openEntityRecord).toHaveBeenCalledWith('MJ_BizApps_Orders: Products', pk);
    });

    it('falls back to SharedService.Instance when NavigationService is absent', () => {
        const pk = CompositeKey.FromID('00000000-0000-0000-0000-000000000002');
        DispatchFormNavigation({
            Kind: 'record',
            EntityName: 'MJ_BizApps_Orders: Order Headers',
            PrimaryKey: pk,
        });

        expect(sharedOpenEntityRecord).toHaveBeenCalledWith('MJ_BizApps_Orders: Order Headers', pk);
    });
});
