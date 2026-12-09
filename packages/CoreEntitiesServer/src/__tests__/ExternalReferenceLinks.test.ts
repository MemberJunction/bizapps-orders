/**
 * The server's side of linking a provider reference to the provider's own site (bc-aidp-next-golive#514).
 *
 * The address pattern is one Orders application setting per provider type, named from the type's
 * code. A type with no setting must give no address, and the invoice-ready task and webhook must
 * carry the address only when there is one.
 */
import { afterEach, describe, expect, it } from 'vitest';
import { BuildExternalReferenceUrl } from '@mj-biz-apps/orders-entities';
import { OrdersSettings } from '../OrdersSettings';
import { InvoiceReadyTaskDescription, InvoiceReadyWebhookBody, type InvoiceReadyNoticeFacts } from '../IssueExternalInvoiceOperation';

const PATTERN = 'https://provider.example/neo/invoice/{ref}';

afterEach(() => OrdersSettings.ClearOverrides());

describe('OrdersSettings.ExternalReferenceUrlPattern', () => {
    it("reads the setting named from the provider type's code and the kind of reference", () => {
        OrdersSettings.SetOverride('BillComInvoiceUrlPattern', ` ${PATTERN} `);
        OrdersSettings.SetOverride('BillComPaymentUrlPattern', 'https://provider.example/payments/{ref}');
        expect(OrdersSettings.ExternalReferenceUrlPattern('BillCom', 'Invoice')).toBe(PATTERN);
        expect(OrdersSettings.ExternalReferenceUrlPattern('BillCom', 'Payment')).toBe('https://provider.example/payments/{ref}');
    });

    it('gives nothing for a provider type with no setting, or an empty one', () => {
        OrdersSettings.SetOverride('BillComInvoiceUrlPattern', PATTERN);
        OrdersSettings.SetOverride('StripeInvoiceUrlPattern', '  ');
        expect(OrdersSettings.ExternalReferenceUrlPattern('HubSpotPayments', 'Invoice')).toBeNull();
        expect(OrdersSettings.ExternalReferenceUrlPattern('Stripe', 'Invoice')).toBeNull();
        expect(OrdersSettings.ExternalReferenceUrlPattern(null, 'Invoice')).toBeNull();
    });

    it('builds the address for a live provider and none for a sandbox one', () => {
        OrdersSettings.SetOverride('BillComInvoiceUrlPattern', PATTERN);
        const pattern = OrdersSettings.ExternalReferenceUrlPattern('BillCom', 'Invoice');
        expect(BuildExternalReferenceUrl(pattern, '00e02ABC', true)).toBe('https://provider.example/neo/invoice/00e02ABC');
        expect(BuildExternalReferenceUrl(pattern, '00e02ABC', false)).toBeNull();
    });
});

describe('the invoice-ready notice', () => {
    const facts = (url: string | null): InvoiceReadyNoticeFacts => ({
        OrderHeaderID: 'order-1',
        OrderNumber: 'ORD-0001',
        CustomerName: 'Example Co',
        ExternalInvoiceID: 'xi-1',
        ExternalInvoiceRef: '00e02ABC',
        ExternalInvoiceUrl: url,
        DocumentNumber: 'ORD-0001',
        Amount: 600,
        DueDate: '2026-10-01',
        RailName: 'Bill.com',
        SentAt: '2026-09-01T00:00:00.000Z',
    });
    const URL = 'https://provider.example/neo/invoice/00e02ABC';

    it("ends the task with the invoice's address when there is one", () => {
        expect(InvoiceReadyTaskDescription(facts(URL))).toBe(
            `Invoice ORD-0001 for order ORD-0001 (Example Co) was created in Bill.com as 00e02ABC for 600.00. Review and send the invoice to the customer in Bill.com. ${URL}`,
        );
    });

    it('leaves the task as it was when there is no address', () => {
        expect(InvoiceReadyTaskDescription(facts(null))).toBe(
            'Invoice ORD-0001 for order ORD-0001 (Example Co) was created in Bill.com as 00e02ABC for 600.00. Review and send the invoice to the customer in Bill.com.',
        );
    });

    it('sends the address to the webhook, or null', () => {
        expect(InvoiceReadyWebhookBody(facts(URL))).toMatchObject({ Event: 'ExternalInvoiceReady', ExternalInvoiceRef: '00e02ABC', ExternalInvoiceUrl: URL });
        expect(InvoiceReadyWebhookBody(facts(null)).ExternalInvoiceUrl).toBeNull();
    });
});
