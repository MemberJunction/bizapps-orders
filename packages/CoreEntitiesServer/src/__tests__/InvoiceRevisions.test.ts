/**
 * A booked order's invoice, revised (golive #221): a free extension, a moved or shortened term, or new
 * payment terms keeps the document's number and marks it revised, saying the amount due has not changed.
 * Accounting's acknowledgment task says to send it when the original already went out on the rail.
 */
import { describe, expect, it } from 'vitest';
import { BuildDocuments, DescribeRevisions, NO_CHANGE_TO_AMOUNT_DUE, type InvoiceRevisionFacts } from '../InvoiceBehavior.js';
import { DecorateInvoice } from '../InvoiceDisplay.js';
import { RevisionFacts } from '../InvoiceBuilder.js';
import { RevisedInvoiceNoteText } from '../RevisedInvoiceNotice.js';

const fact = (over: Partial<InvoiceRevisionFacts>): InvoiceRevisionFacts => ({
    DeliveryForm: 'Duration',
    DecidedAt: '2026-11-02',
    PriorStartDate: '2026-01-01',
    PriorEndDate: '2026-12-31',
    NewStartDate: null,
    NewEndDate: '2027-01-31',
    PriorPaymentTerms: null,
    NewPaymentTerms: null,
    ...over,
});

describe('DescribeRevisions', () => {
    it('words each kind of change, oldest first, each saying the amount due is unchanged', () => {
        const out = DescribeRevisions(
            [
                fact({ DeliveryForm: 'Terms', DecidedAt: '2026-11-20', PriorPaymentTerms: 'Net 30', NewPaymentTerms: 'Net 45' }),
                fact({}),
                fact({ DeliveryForm: 'Shift', DecidedAt: '2026-11-10', NewStartDate: '2026-02-01', NewEndDate: '2027-01-31' }),
                fact({ DeliveryForm: 'Shorten', DecidedAt: '2026-11-15', NewEndDate: '2026-10-31' }),
            ],
            false,
        );
        expect(out).toEqual([
            { Date: '2026-11-02', Text: `Service period extended to Jan 31, 2027 at no charge. ${NO_CHANGE_TO_AMOUNT_DUE}` },
            { Date: '2026-11-10', Text: `Service period moved to Feb 1, 2026 – Jan 31, 2027. ${NO_CHANGE_TO_AMOUNT_DUE}` },
            { Date: '2026-11-15', Text: `Service period shortened to Jan 1, 2026 – Oct 31, 2026. ${NO_CHANGE_TO_AMOUNT_DUE}` },
            { Date: '2026-11-20', Text: `Payment terms changed from Net 30 to Net 45. ${NO_CHANGE_TO_AMOUNT_DUE}` },
        ]);
    });

    it("leaves payment terms off an instalment's document, whose due date they do not move", () => {
        expect(DescribeRevisions([fact({ DeliveryForm: 'Terms', PriorPaymentTerms: 'Net 30', NewPaymentTerms: 'Net 45' })], true)).toEqual([]);
    });

    it('ignores forms that change money or scope', () => {
        expect(DescribeRevisions([fact({ DeliveryForm: 'Price' }), fact({ DeliveryForm: 'Seats' })], false)).toEqual([]);
    });
});

describe('the document carries its revisions', () => {
    const order = {
        ID: 'o-1', OrderNumber: 'ORD-1', OrderType: 'Standard', OrderDate: '2026-01-01', Status: 'Confirmed', CompanyID: 'c-1', CompanyName: 'Seller',
        TotalGross: 100, AmountPaid: 0, Balance: 100, DueDate: '2026-01-31', ExternalDocumentNumber: null, ReversesOrderHeaderID: null,
        ReversesOrderNumber: null, ReversalReason: null, Description: null, PaymentTermsName: 'Net 30', PaymentTermsNetDays: 30,
    };
    const build = (revisions?: InvoiceRevisionFacts[]) =>
        BuildDocuments({ Order: order, Lines: [], Charges: [], Adjustments: [], Payments: [], BillTo: { Name: 'Buyer', AttentionOf: null, AddressLines: [], Email: null }, ShipTo: null, AsOf: '2026-12-01', Revisions: revisions })[0];

    it('keeps the number, lists each change, and marks Revised with the latest revision date', () => {
        const doc = build([
            fact({ DeliveryForm: 'Duration', DecidedAt: '2026-11-02' }),
            fact({ DeliveryForm: 'Terms', DecidedAt: '2026-11-20', PriorPaymentTerms: 'Net 30', NewPaymentTerms: 'Net 45' }),
        ]);
        expect(doc.DocumentNumber).toBe('ORD-1');
        expect(doc.Revisions).toHaveLength(2);
        const shown = DecorateInvoice(doc);
        expect(shown.Revisions[0].DateText).toBe('Nov 2, 2026');
        expect(shown.Revisions[1].DateText).toBe('Nov 20, 2026');
        expect(shown.RevisedOnText).toBe('Nov 20, 2026');
    });

    it('an unrevised document has none', () => {
        const shown = DecorateInvoice(build());
        expect(shown.Revisions).toEqual([]);
        expect(shown.RevisedOnText).toBeNull();
    });
});

describe('RevisionFacts', () => {
    it('reads a concession row, dates as calendar days', () => {
        expect(
            RevisionFacts({
                DeliveryForm: 'Terms', DecidedAt: new Date('2026-11-20T15:00:00Z'), PriorStartDate: null, PriorEndDate: null, NewStartDate: null, NewEndDate: null,
                PriorPaymentTermsType: 'Net 30', NewPaymentTermsType: 'Net 45',
            }),
        ).toMatchObject({ DeliveryForm: 'Terms', DecidedAt: '2026-11-20', PriorPaymentTerms: 'Net 30', NewPaymentTerms: 'Net 45' });
    });
});

describe('RevisedInvoiceNoteText', () => {
    it('says nothing when no invoice went out', () => {
        expect(RevisedInvoiceNoteText([])).toBeNull();
    });

    it('names what went out and asks for the revised invoice', () => {
        expect(RevisedInvoiceNoteText([{ DocumentNumber: 'ORD-1', PaymentProvider: 'Bill.com' }])).toBe(
            "This order's invoice already went out through Bill.com (ORD-1). Send the customer the revised invoice: the same number, marked revised; the amount due has not changed.",
        );
    });
});
