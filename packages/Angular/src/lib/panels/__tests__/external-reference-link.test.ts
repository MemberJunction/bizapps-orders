/**
 * Whether a provider reference shows as a link or as text in the browser (bc-aidp-next-golive#514).
 *
 * The linker goes from the provider row to its type's code to the Orders application setting named
 * from that code. Every miss on the way has to come out as "no link", never as an error on screen.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest';

const mocks = vi.hoisted(() => ({
    settings: {} as Record<string, string>,
    settingsFail: false,
    askedApplicationIDs: [] as Array<string | undefined>,
    providers: {} as Record<string, { PaymentProviderTypeID: string; IsLiveMode: boolean }>,
    types: {} as Record<string, { Code: string }>,
}));

vi.mock('@memberjunction/core-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@memberjunction/core-entities')>();
    return {
        ...actual,
        ApplicationSettingEngine: {
            Instance: {
                Config: async () => {
                    if (mocks.settingsFail) throw new Error('No read permission on MJ: Application Settings');
                },
                GetSetting: (name: string, applicationID?: string) => {
                    mocks.askedApplicationIDs.push(applicationID);
                    return mocks.settings[name];
                },
            },
        },
    };
});

vi.mock('@mj-biz-apps/orders-entities', async (importOriginal) => {
    const actual = await importOriginal<typeof import('@mj-biz-apps/orders-entities')>();
    return {
        ...actual,
        LoadOrdersEngine: async () => undefined,
        OrdersEngine: {
            Instance: {
                PaymentProviderByID: (id: string | null | undefined) => (id ? mocks.providers[id] : undefined),
                PaymentProviderTypeByID: (id: string | null | undefined) => (id ? mocks.types[id] : undefined),
            },
        },
    };
});

import type { IMetadataProvider } from '@memberjunction/core';
import { LoadExternalReferenceLinker } from '../external-reference-link';

const provider = { CurrentUser: {}, Applications: [{ ID: 'app-nav', Name: 'Orders' }, { ID: 'app-orders', Name: '__mj_BizAppsOrders' }, { ID: 'app-other', Name: 'Sales' }] } as unknown as IMetadataProvider;

beforeEach(() => {
    mocks.settings = {
        BillComInvoiceUrlPattern: 'https://provider.example/neo/invoice/{ref}',
        BillComPaymentUrlPattern: 'https://provider.example/payments/{ref}',
        BillComCustomerUrlPattern: 'https://provider.example/customers/{ref}',
    };
    mocks.settingsFail = false;
    mocks.askedApplicationIDs = [];
    mocks.providers = {
        'pp-live': { PaymentProviderTypeID: 'type-billcom', IsLiveMode: true },
        'pp-sandbox': { PaymentProviderTypeID: 'type-billcom', IsLiveMode: false },
        'pp-other': { PaymentProviderTypeID: 'type-other', IsLiveMode: true },
    };
    mocks.types = { 'type-billcom': { Code: 'BillCom' }, 'type-other': { Code: 'HubSpotPayments' } };
});

describe('LoadExternalReferenceLinker', () => {
    it("links a reference through its provider type's setting, by kind", async () => {
        const link = await LoadExternalReferenceLinker(provider);
        expect(link('pp-live', 'Invoice', '00e02ABC')).toBe('https://provider.example/neo/invoice/00e02ABC');
        expect(link('pp-live', 'Payment', '0rp02ABC')).toBe('https://provider.example/payments/0rp02ABC');
        expect(link('pp-live', 'Customer', '0cu02ABC')).toBe('https://provider.example/customers/0cu02ABC');
    });

    it('reads the setting scoped to the application the Orders settings hang off, not a navigation app named Orders', async () => {
        const link = await LoadExternalReferenceLinker(provider);
        link('pp-live', 'Invoice', '00e02ABC');
        expect(mocks.askedApplicationIDs).toEqual(['app-orders']);
    });

    it('links nothing for a provider type with no setting', async () => {
        const link = await LoadExternalReferenceLinker(provider);
        expect(link('pp-other', 'Invoice', '00e02ABC')).toBeNull();
    });

    it('links nothing when the setting is emptied', async () => {
        mocks.settings.BillComInvoiceUrlPattern = '';
        const link = await LoadExternalReferenceLinker(provider);
        expect(link('pp-live', 'Invoice', '00e02ABC')).toBeNull();
    });

    it('links nothing for a provider that is not in live mode', async () => {
        const link = await LoadExternalReferenceLinker(provider);
        expect(link('pp-sandbox', 'Invoice', '00e02ABC')).toBeNull();
    });

    it('links nothing for an unknown provider or a missing reference', async () => {
        const link = await LoadExternalReferenceLinker(provider);
        expect(link('pp-gone', 'Invoice', '00e02ABC')).toBeNull();
        expect(link(null, 'Invoice', '00e02ABC')).toBeNull();
        expect(link('pp-live', 'Invoice', null)).toBeNull();
    });

    it('links nothing, without throwing, when the settings cannot be read', async () => {
        mocks.settingsFail = true;
        const link = await LoadExternalReferenceLinker(provider);
        expect(link('pp-live', 'Invoice', '00e02ABC')).toBeNull();
    });
});
