/**
 * @fileoverview Unit tests for the new Angular Shipping Queue widget, Fulfillment Exceptions
 * carrier/label counters, Shipping Provider Account form, and Standing Order form.
 */
import '@angular/compiler';
import { ChangeDetectorRef, Injector, runInInjectionContext } from '@angular/core';
import { describe, expect, it, vi } from 'vitest';
import {
    BuildFulfillmentExceptionsSummary,
    BuildShippingQueueSummary,
    BuildSplitBoxPayload,
    FormatBatchPrintLabel,
    IsSafeExternalShippingUrl,
    OrdersShippingQueueWidgetComponent,
    type ShippingQueueShipmentRow,
} from '../lib/widgets';
import { BizAppsShippingProviderAccountFormComponent } from '../lib/custom/ShippingProviderAccount/shipping-provider-account-form.component';
import { BizAppsStandingOrderFormComponent } from '../lib/custom/StandingOrder/standing-order-form.component';

const mockCdr = { markForCheck: vi.fn(), detectChanges: vi.fn() } as unknown as ChangeDetectorRef;

describe('OrdersShippingQueueWidget pure helpers & state', () => {
    const sampleRows: ShippingQueueShipmentRow[] = [
        { ID: 's1', OrderHeaderID: 'o1', OrderHeader: 'ORD-101', ShippingProviderAccountID: 'a1', CarrierCode: 'FedEx', PackageSequence: 1, Status: 'Pending', TrackingNumber: null, ServiceLevel: 'FEDEX_GROUND', LabelFormat: 'PDF', LastErrorCode: null, LastError: null },
        { ID: 's2', OrderHeaderID: 'o2', OrderHeader: 'ORD-102', ShippingProviderAccountID: 'a1', CarrierCode: 'FedEx', PackageSequence: 1, Status: 'LabelFailed', TrackingNumber: null, ServiceLevel: 'FEDEX_GROUND', LabelFormat: 'PDF', LastErrorCode: 'AddressInvalid', LastError: 'Postal code mismatch' },
        { ID: 's3', OrderHeaderID: 'o3', OrderHeader: 'ORD-103', ShippingProviderAccountID: 'a1', CarrierCode: 'UPS', PackageSequence: 1, Status: 'LabelCreated', TrackingNumber: '1Z123', ServiceLevel: '03', LabelFormat: 'PDF', LastErrorCode: null, LastError: null },
        { ID: 's4', OrderHeaderID: 'o4', OrderHeader: 'ORD-104', ShippingProviderAccountID: 'a1', CarrierCode: 'EasyPost', PackageSequence: 1, Status: 'InTransit', TrackingNumber: 'EP999', ServiceLevel: 'ExpeditedParcel', LabelFormat: 'PDF', LastErrorCode: null, LastError: null },
        { ID: 's5', OrderHeaderID: 'o5', OrderHeader: 'ORD-105', ShippingProviderAccountID: 'a1', CarrierCode: 'FedEx', PackageSequence: 1, Status: 'Exception', TrackingNumber: '7946', ServiceLevel: 'FEDEX_GROUND', LabelFormat: 'PDF', LastErrorCode: null, LastError: null },
    ];

    it('BuildShippingQueueSummary aggregates counts and segregates lanes', () => {
        const sum = BuildShippingQueueSummary(sampleRows);
        expect(sum.PendingCount).toBe(1);
        expect(sum.LabelFailedCount).toBe(1);
        expect(sum.LabelCreatedCount).toBe(1);
        expect(sum.InTransitCount).toBe(1);
        expect(sum.ExceptionCount).toBe(1);
        expect(sum.FailedRows.map((r) => r.ID)).toEqual(['s2']);
        expect(sum.ReadyRows.map((r) => r.ID)).toEqual(['s1']);
        expect(sum.ActiveRows.map((r) => r.ID)).toEqual(['s3', 's4', 's5']);
    });

    it('FormatBatchPrintLabel shows weekly throttle quota when configured', () => {
        expect(FormatBatchPrintLabel(12, 88, 250)).toBe('Print labels + slips (12 selected · 88 of 250 remaining this week)');
        expect(FormatBatchPrintLabel(5, null, null)).toBe('Print labels + slips (5 selected)');
    });

    it('OrdersShippingQueueWidgetComponent manages selection, tones, and split drawer', () => {
        const injector = Injector.create({ providers: [] });
        const comp = runInInjectionContext(injector, () => new OrdersShippingQueueWidgetComponent(mockCdr));
        expect(comp.StatusTone('LabelFailed')).toBe('error');
        expect(comp.StatusTone('Exception')).toBe('error');
        expect(comp.StatusTone('Delivered')).toBe('success');
        expect(comp.StatusTone('Pending')).toBe('warning');
        expect(comp.StatusTone('InTransit')).toBe('info');

        comp.ToggleSelect('s1');
        expect(comp.SelectedIDs.has('s1')).toBe(true);
        comp.WeeklyLimitDisplay = 100;
        comp.RemainingWeeklyQuota = 42;
        expect(comp.BatchPrintLabel).toContain('1 selected · 42 of 100 remaining this week');

        comp.OpenSplitDrawer(sampleRows[0]);
        expect(comp.SplitDrawerOrderID).toBe('o1');
        expect(comp.SplitServiceLevel).toBe('FEDEX_GROUND');
        comp.CloseSplitDrawer();
        expect(comp.SplitDrawerOrderID).toBeNull();
    });

    it('F-14 & F-15: BuildSplitBoxPayload builds valid two-box Lines payload and IsSafeExternalShippingUrl blocks unsafe schemes', () => {
        const payload = BuildSplitBoxPayload('order-1', 'ship-1', 'FEDEX_GROUND', 3.5, [
            { OrderLineID: 'line-1', TotalQuantity: 5, Box1Quantity: 3, Box2Quantity: 2 },
        ]);
        expect(payload.Boxes).toHaveLength(2);
        expect(payload.Boxes[0]).toMatchObject({
            OrderShipmentID: 'ship-1',
            Lines: [{ OrderLineID: 'line-1', Quantity: 3 }],
        });
        expect(payload.Boxes[1]).toMatchObject({
            OrderShipmentID: null,
            Lines: [{ OrderLineID: 'line-1', Quantity: 2 }],
        });

        expect(IsSafeExternalShippingUrl('https://carrier.example/label.pdf')).toBe(true);
        expect(IsSafeExternalShippingUrl('javascript:alert(1)')).toBe(false);
        expect(IsSafeExternalShippingUrl('file:///etc/passwd')).toBe(false);
    });
});

describe('OrdersFulfillmentExceptionsWidget carrier & label failure metrics', () => {
    it('rolls up CarrierExceptionCount and LabelFailedCount and elevates OverallTone to error', () => {
        const summary = BuildFulfillmentExceptionsSummary({
            orders: [],
            lines: [],
            shipments: [
                { ID: 'sh-1', OrderHeaderID: 'o-1', Status: 'Exception', CarrierCode: 'FedEx', TrackingNumber: '7946', LastErrorCode: null },
                { ID: 'sh-2', OrderHeaderID: 'o-2', Status: 'LabelFailed', CarrierCode: 'UPS', TrackingNumber: null, LastErrorCode: 'AddressInvalid' },
                { ID: 'sh-3', OrderHeaderID: 'o-3', Status: 'LabelFailed', CarrierCode: 'USPS', TrackingNumber: null, LastErrorCode: 'CarrierRefused' },
            ],
            referenceDay: '2026-06-15',
        });
        expect(summary.CarrierExceptionCount).toBe(1);
        expect(summary.LabelFailedCount).toBe(2);
        expect(summary.OverallTone).toBe('error');
    });
});

describe('ShippingProviderAccountForm & StandingOrderForm helpers', () => {
    it('SelectedProviderRequiresNoCredential returns true for Manual and false for FedEx', () => {
        const form = Object.create(BizAppsShippingProviderAccountFormComponent.prototype) as BizAppsShippingProviderAccountFormComponent;
        form.Providers = [
            { ID: 'p-fedex', Code: 'FedEx', CredentialTypeID: 'ct-1' } as never,
            { ID: 'p-manual', Code: 'Manual', CredentialTypeID: null } as never,
        ];
        form.record = { ShippingProviderID: 'p-manual' } as never;
        expect(form.SelectedProviderRequiresNoCredential).toBe(true);
        form.record = { ShippingProviderID: 'p-fedex' } as never;
        expect(form.SelectedProviderRequiresNoCredential).toBe(false);
    });

    it('StandingOrderForm toggles all 3 mutually exclusive payment modes cleanly', () => {
        const form = Object.create(BizAppsStandingOrderFormComponent.prototype) as BizAppsStandingOrderFormComponent;
        Object.assign(form, {
            cdr: mockCdr,
            EditMode: true,
            record: {
                IsFreeOrder: false,
                FreeOrderReason: null,
                CustomerPaymentMethodID: 'cpm-1',
                PaymentTermsTypeID: null,
            },
        });
        expect(form.ActivePaymentMode).toBe('SavedCard');

        form.SetPaymentMode('Free');
        expect(form.ActivePaymentMode).toBe('Free');
        expect(form.record.IsFreeOrder).toBe(true);
        expect(form.record.CustomerPaymentMethodID).toBeNull();
        expect(form.record.PaymentTermsTypeID).toBeNull();

        form.SetPaymentMode('InvoiceTerms');
        // F-13: ActivePaymentMode stays 'InvoiceTerms' even BEFORE PaymentTermsTypeID is chosen!
        expect(form.ActivePaymentMode).toBe('InvoiceTerms');
        expect(form.record.IsFreeOrder).toBe(false);
        expect(form.record.FreeOrderReason).toBeNull();
        expect(form.record.CustomerPaymentMethodID).toBeNull();
        form.record.PaymentTermsTypeID = 'net-30';
        expect(form.ActivePaymentMode).toBe('InvoiceTerms');

        form.SetPaymentMode('SavedCard');
        expect(form.record.IsFreeOrder).toBe(false);
        expect(form.record.PaymentTermsTypeID).toBeNull();
        expect(form.ActivePaymentMode).toBe('SavedCard');
    });
});
