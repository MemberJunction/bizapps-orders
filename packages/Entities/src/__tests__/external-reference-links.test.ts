import { describe, expect, it } from 'vitest';
import { BuildExternalReferenceUrl, ExternalReferenceUrlSettingName, FindOrdersApplicationID } from '../external-reference-links';

describe('ExternalReferenceUrlSettingName', () => {
    it('names the setting from the provider type code and the kind of reference', () => {
        expect(ExternalReferenceUrlSettingName('BillCom', 'Invoice')).toBe('BillComInvoiceUrlPattern');
        expect(ExternalReferenceUrlSettingName(' HubSpotPayments ', 'Payment')).toBe('HubSpotPaymentsPaymentUrlPattern');
        expect(ExternalReferenceUrlSettingName('BillCom', 'Customer')).toBe('BillComCustomerUrlPattern');
    });

    it('names no setting for a missing or unusable code', () => {
        expect(ExternalReferenceUrlSettingName(null, 'Invoice')).toBeNull();
        expect(ExternalReferenceUrlSettingName('', 'Invoice')).toBeNull();
        expect(ExternalReferenceUrlSettingName('Bill Com', 'Invoice')).toBeNull();
    });
});

describe('FindOrdersApplicationID', () => {
    it('takes the application the settings hang off when a navigation app named Orders is listed first', () => {
        expect(FindOrdersApplicationID([{ ID: 'nav', Name: 'Orders' }, { ID: 'settings', Name: '__mj_BizAppsOrders' }])).toBe('settings');
    });

    it('falls back to an older name, and to nothing', () => {
        expect(FindOrdersApplicationID([{ ID: 'nav', Name: 'Orders' }, { ID: 'sales', Name: 'Sales' }])).toBe('nav');
        expect(FindOrdersApplicationID([{ ID: 'sales', Name: 'Sales' }])).toBeUndefined();
        expect(FindOrdersApplicationID(null)).toBeUndefined();
    });
});

describe('BuildExternalReferenceUrl', () => {
    const PATTERN = 'https://provider.example/neo/invoice/{ref}';

    it('puts the reference where the pattern says', () => {
        expect(BuildExternalReferenceUrl(PATTERN, '00e02ABC', true)).toBe('https://provider.example/neo/invoice/00e02ABC');
        expect(BuildExternalReferenceUrl('https://provider.example/open?id={ref}&tab=1', '00e02ABC', true)).toBe('https://provider.example/open?id=00e02ABC&tab=1');
    });

    it('encodes a reference so it cannot change where the link goes', () => {
        expect(BuildExternalReferenceUrl(PATTERN, 'a/b?c#d', true)).toBe('https://provider.example/neo/invoice/a%2Fb%3Fc%23d');
    });

    it('gives no link for a provider that is not in live mode', () => {
        expect(BuildExternalReferenceUrl(PATTERN, '00e02ABC', false)).toBeNull();
        expect(BuildExternalReferenceUrl(PATTERN, '00e02ABC', null)).toBeNull();
    });

    it('gives no link when there is no pattern or no reference', () => {
        expect(BuildExternalReferenceUrl('', '00e02ABC', true)).toBeNull();
        expect(BuildExternalReferenceUrl(undefined, '00e02ABC', true)).toBeNull();
        expect(BuildExternalReferenceUrl(PATTERN, null, true)).toBeNull();
        expect(BuildExternalReferenceUrl(PATTERN, '  ', true)).toBeNull();
    });

    it('gives no link for a pattern that does not place the reference', () => {
        expect(BuildExternalReferenceUrl('https://provider.example/neo/invoice/', '00e02ABC', true)).toBeNull();
    });

    it('gives no link for anything that is not an http(s) address', () => {
        expect(BuildExternalReferenceUrl('javascript:alert("{ref}")', '00e02ABC', true)).toBeNull();
        expect(BuildExternalReferenceUrl('{ref}', 'javascript:alert(1)', true)).toBeNull();
        expect(BuildExternalReferenceUrl('provider.example/{ref}', '00e02ABC', true)).toBeNull();
    });
});
