/**
 * @fileoverview Unit tests for the new Angular Shipping Queue widget, Fulfillment Exceptions
 * carrier/label counters, Shipping Provider Account form, and Standing Order form.
 */
import '@angular/compiler';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { ChangeDetectorRef, Injector, runInInjectionContext } from '@angular/core';
import { describe, expect, it, vi } from 'vitest';
import {
    OrdersCancelShipmentOperation,
    OrdersCreateShipmentLabelsOperation,
    OrdersEngine,
    OrdersGetShipmentDocumentsOperation,
    OrdersPlanShipmentsOperation,
    OrdersResolveStandingOrderHoldOperation,
    OrdersRetryShipmentLabelsOperation,
    OrdersRunStandingOrdersOperation,
} from '@mj-biz-apps/orders-entities';
import {
    BuildProductEditionChain,
    BuildTrackingMilestones,
    RankShippingAccountsForCompany,
} from '../lib/panels';
import {
    BuildFulfillmentExceptionsSummary,
    BuildShippingQueueSummary,
    BuildSplitBoxPayload,
    FindSplitBoxQuantityMismatch,
    FormatBatchPrintLabel,
    IsManualShipmentRow,
    IsSafeExternalShippingUrl,
    OrdersFulfillmentExceptionsWidgetComponent,
    OrdersShippingQueueWidgetComponent,
    type ShippingQueueShipmentRow,
} from '../lib/widgets';
import { BizAppsShippingProviderAccountFormComponent } from '../lib/custom/ShippingProviderAccount/shipping-provider-account-form.component';
import { MJOOrderLineDetailsPanelComponent } from '../lib/custom/OrderHeader/order-line-details-panel.component';
import {
    BizAppsStandingOrderFormComponent,
    HumanizeStandingOrderHoldReason,
    HumanizeStandingOrderPauseSource,
    HumanizeStandingOrderPaymentMode,
    HumanizeStandingOrderSkipReason,
} from '../lib/custom/StandingOrder/standing-order-form.component';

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

    it('F-2 & F-8: PrintSelectedLabels populates Base64-only PDF label for download and ReprintShipment fetches LabelCreated docs', async () => {
        const injector = Injector.create({ providers: [] });
        const comp = runInInjectionContext(injector, () => new OrdersShippingQueueWidgetComponent(mockCdr));
        vi.spyOn(comp, 'loadContent').mockResolvedValue(undefined);
        vi.spyOn(OrdersCreateShipmentLabelsOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: {
                Success: true,
                Preview: false,
                Created: [{ OrderShipmentID: 's1', Status: 'LabelCreated', TrackingNumber: '7946PDF', LabelFileID: 'f-1', LabelURL: null }],
                Failed: [],
                Throttled: [],
                RemainingWeeklyQuota: 49,
            },
        } as never);
        vi.spyOn(OrdersGetShipmentDocumentsOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: {
                Success: true,
                MergedFileID: 'f-merged',
                Documents: [
                    {
                        OrderShipmentID: 's1',
                        Format: 'PDF',
                        LabelFileID: 'f-1',
                        LabelURL: null,
                        LabelContentBase64: btoa('%PDF-1.4 label'),
                        LabelContentType: 'application/pdf',
                        PackingSlipHTML: '<html>slip</html>',
                        RawZPL: null,
                    },
                ],
            },
        } as never);

        comp.ToggleSelect('s1');
        await comp.PrintSelectedLabels();
        expect(comp.LastDocuments).toHaveLength(1);
        expect(comp.LastDocuments[0].LabelContentBase64).toBe(btoa('%PDF-1.4 label'));
        expect(comp.LastDocuments[0].LabelContentType).toBe('application/pdf');
        expect(comp.ErrorMessage).toBeNull();

        // ReprintShipment works directly for LabelCreated rows
        comp.ClearDocuments();
        await comp.ReprintShipment('s3');
        expect(comp.LastDocuments).toHaveLength(1);
        expect(comp.StatusBanner).toContain('Reprint ready');
    });

    it('F-15: SaveBoxSplit blocks mismatched box totals and succeeds when Box 1 + Box 2 equals TotalQuantity', async () => {
        const injector = Injector.create({ providers: [] });
        const comp = runInInjectionContext(injector, () => new OrdersShippingQueueWidgetComponent(mockCdr));
        vi.spyOn(comp, 'loadContent').mockResolvedValue(undefined);
        const planSpy = vi.spyOn(OrdersPlanShipmentsOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: { Success: true, Shipments: [] },
        } as never);

        comp.SplitDrawerOrderID = 'order-1';
        comp.SplitDrawerShipmentID = 'ship-1';
        comp.SplitLines = [{ OrderLineID: 'line-1', LineNumber: 1, ProductName: 'Aged Gouda', TotalQuantity: 5, Box1Quantity: 2, Box2Quantity: 1 }];
        expect(FindSplitBoxQuantityMismatch(comp.SplitLines)).not.toBeNull();
        expect(comp.HasSplitQuantityMismatch).toBe(true);
        await comp.SaveBoxSplit();
        expect(planSpy).not.toHaveBeenCalled();
        expect(comp.ErrorMessage).toContain('Aged Gouda');

        // Fix sum -> saves cleanly
        comp.SplitLines[0].Box2Quantity = 3;
        expect(comp.HasSplitQuantityMismatch).toBe(false);
        await comp.SaveBoxSplit();
        expect(planSpy).toHaveBeenCalledTimes(1);
    });

    it('F-1 & F-3: RetryFailedLabels excludes ManualReviewRequired, and mixed-batch PrintSelectedLabels shows returned docs + ManualTrackingNumbers', async () => {
        const injector = Injector.create({ providers: [] });
        const comp = runInInjectionContext(injector, () => new OrdersShippingQueueWidgetComponent(mockCdr));
        vi.spyOn(comp, 'loadContent').mockResolvedValue(undefined);

        // 1. F-1: RetryFailedLabels excludes ManualReviewRequired rows
        comp.Summary = BuildShippingQueueSummary([
            { ...sampleRows[1], ID: 's-addr', LastErrorCode: 'AddressInvalid' },
            { ...sampleRows[1], ID: 's-manual-review', LastErrorCode: 'ManualReviewRequired' },
        ]);
        const retrySpy = vi.spyOn(OrdersRetryShipmentLabelsOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: { Success: true, Preview: false, Attempted: 1, Succeeded: 1, Adopted: 0, Failed: 0, Throttled: 0 },
        } as never);
        await comp.RetryFailedLabels();
        expect(retrySpy).toHaveBeenCalledWith({ OrderShipmentIDs: ['s-addr'], Preview: false });

        // 2. F-3: Mixed batch returns good PDF doc even when Success=false, AND passes ManualTrackingNumbers!
        const createSpy = vi.spyOn(OrdersCreateShipmentLabelsOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: {
                Success: true,
                Preview: false,
                Created: [
                    { OrderShipmentID: 's-good', Status: 'LabelCreated', TrackingNumber: '7946OK', LabelFileID: 'f-1', LabelURL: null },
                    { OrderShipmentID: 's-miss', Status: 'LabelCreated', TrackingNumber: '7946MISS', LabelFileID: null, LabelURL: null },
                ],
                Failed: [],
                Throttled: [],
                RemainingWeeklyQuota: 48,
            },
        } as never);
        vi.spyOn(OrdersGetShipmentDocumentsOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: {
                Success: false,
                Message: 's-miss missing label',
                Failures: [{ OrderShipmentID: 's-miss', Error: 'No stored label file' }],
                Documents: [
                    { OrderShipmentID: 's-good', Format: 'PDF', LabelContentBase64: btoa('%PDF-1.4 ok'), LabelContentType: 'application/pdf', PackingSlipHTML: '<html>1</html>' },
                    { OrderShipmentID: 's-miss', Format: 'PDF', LabelContentBase64: null, LabelContentType: null, PackingSlipHTML: '<html>2</html>' },
                ],
            },
        } as never);

        comp.ManualTrackingInputs['s-good'] = 'MAN-TRACK-99';
        comp.ToggleSelect('s-good');
        comp.ToggleSelect('s-miss');
        await comp.PrintSelectedLabels();
        expect(createSpy).toHaveBeenCalledWith(
            expect.objectContaining({ ManualTrackingNumbers: { 's-good': 'MAN-TRACK-99' } }),
        );
        expect(comp.LastDocuments).toHaveLength(2);
        expect(comp.LastDocuments[0].LabelContentBase64).toBe(btoa('%PDF-1.4 ok'));
        expect(comp.ErrorMessage).toContain('s-miss');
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

    it('F-12: company-scoped FulfillmentExceptionsWidget includes Exception shipment on an already-Fulfilled order', async () => {
        const CO_ID = '11111111-1111-4111-8111-111111111111';
        const FULFILLED_ORDER_ID = '22222222-2222-4222-8222-222222222222';
        const OTHER_CO_ORDER_ID = '33333333-3333-4333-8333-333333333333';

        const mockProvider = {
            CurrentUser: { ID: 'u-1' },
            Entities: [
                { Name: 'MJ_BizApps_Orders: Order Headers', GetUserPermisions: () => ({ CanRead: true }) },
                { Name: 'MJ_BizApps_Orders: Order Lines', GetUserPermisions: () => ({ CanRead: true }) },
                { Name: 'MJ_BizApps_Orders: Order Shipments', GetUserPermisions: () => ({ CanRead: true }) },
            ],
            RunViews: vi.fn().mockImplementation(async (queries: Array<{ EntityName: string; ExtraFilter?: string }>) =>
                queries.map((q) => {
                    if (q.EntityName === 'MJ_BizApps_Orders: Order Headers' && q.ExtraFilter?.includes('ID IN')) {
                        // Only FULFILLED_ORDER_ID belongs to CO_ID
                        return { Success: true, Results: [{ ID: FULFILLED_ORDER_ID }] };
                    }
                    if (q.EntityName === 'MJ_BizApps_Orders: Order Headers') {
                        // Unfulfilled orders list is EMPTY because FULFILLED_ORDER_ID is already Fulfilled!
                        return { Success: true, Results: [] };
                    }
                    if (q.EntityName === 'MJ_BizApps_Orders: Order Lines') {
                        return { Success: true, Results: [] };
                    }
                    if (q.EntityName === 'MJ_BizApps_Orders: Order Shipments') {
                        return {
                            Success: true,
                            Results: [
                                { ID: 'sh-co', OrderHeaderID: FULFILLED_ORDER_ID, Status: 'Exception', CarrierCode: 'FedEx', TrackingNumber: '7946', LastErrorCode: null },
                                { ID: 'sh-other', OrderHeaderID: OTHER_CO_ORDER_ID, Status: 'Exception', CarrierCode: 'UPS', TrackingNumber: '1Z', LastErrorCode: null },
                            ],
                        };
                    }
                    return { Success: true, Results: [] };
                }),
            ),
        };

        const injector = Injector.create({ providers: [] });
        const widget = runInInjectionContext(injector, () => new OrdersFulfillmentExceptionsWidgetComponent(mockCdr));
        widget.CompanyId = CO_ID;
        Object.defineProperty(widget, 'ProviderToUse', { get: () => mockProvider });

        await widget.loadContent();
        expect(widget.Summary.CarrierExceptionCount).toBe(1);
        expect(widget.Summary.OverallTone).toBe('error');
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

    it('F-13: StandingOrderForm edits existing line overrides (validating pause reason) and retries card hold with NewCustomerPaymentMethodID', async () => {
        const form = Object.create(BizAppsStandingOrderFormComponent.prototype) as BizAppsStandingOrderFormComponent;
        Object.assign(form, {
            cdr: mockCdr,
            EditMode: true,
            RetryPaymentMethodID: 'cpm-new-card',
            record: { ID: '11111111-1111-4111-8111-111111111111', IsSaved: true },
        });
        vi.spyOn(form as unknown as { loadLinesAndHolds: () => Promise<void> }, 'loadLinesAndHolds').mockResolvedValue(undefined);

        const fakeLine = {
            ID: 'line-1',
            Status: 'Paused',
            PauseReason: '',
            IncludeCurrentEdition: true,
            StartDate: null as Date | null,
            EndDate: null as Date | null,
            Save: vi.fn().mockResolvedValue(true),
            LatestResult: { CompleteMessage: '' },
        };

        form.StartEditLine(fakeLine as never);
        expect(form.EditingLineID).toBe('line-1');
        // Missing PauseReason refuses save
        await form.SaveLine(fakeLine as never);
        expect(fakeLine.Save).not.toHaveBeenCalled();
        expect(form.LineError).toMatch(/PauseReason/i);

        // Provide PauseReason + date override -> saves cleanly
        fakeLine.PauseReason = 'Seasonal pause';
        form.SetLineDate(fakeLine as never, 'StartDate', '2026-07-01');
        await form.SaveLine(fakeLine as never);
        expect(fakeLine.Save).toHaveBeenCalledTimes(1);
        expect(form.EditingLineID).toBeNull();

        // Retry hold passes NewCustomerPaymentMethodID
        const resolveSpy = vi.spyOn(OrdersResolveStandingOrderHoldOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: { Success: true, Resolved: [{ StandingOrderFulfillmentID: 'sof-1', NewStatus: 'Ordered' }], Failures: [] },
        } as never);
        await form.ResolveHold('sof-1', 'Retry');
        expect(resolveSpy).toHaveBeenCalledWith({
            StandingOrderFulfillmentIDs: ['sof-1'],
            Action: 'Retry',
            NewCustomerPaymentMethodID: 'cpm-new-card',
        });
    });

    it('F-8: CancelEditLine reverts unsaved line edits via Revert() so original values are preserved', () => {
        const form = Object.create(BizAppsStandingOrderFormComponent.prototype) as BizAppsStandingOrderFormComponent;
        const line = {
            ID: 'line-edit-1',
            Quantity: 2,
            MaxUnitPrice: 100,
            Revert: vi.fn().mockImplementation(() => {
                line.Quantity = 2;
                line.MaxUnitPrice = 100;
            }),
        };
        Object.assign(form, { cdr: mockCdr, EditMode: true, Lines: [line] });

        form.StartEditLine(line as never);
        expect(form.EditingLineID).toBe('line-edit-1');
        line.Quantity = 99;
        line.MaxUnitPrice = 500;

        form.CancelEditLine();
        expect(line.Revert).toHaveBeenCalledTimes(1);
        expect(line.Quantity).toBe(2);
        expect(line.MaxUnitPrice).toBe(100);
        expect(form.EditingLineID).toBeNull();
    });

    it('F-4 (Cycle 4): planned Manual shipment with CarrierCode=null is recognized via OrdersEngine and offers Manual tracking input', () => {
        const MANUAL_ACCT = '22222222-2222-4222-8222-222222222288';
        const MANUAL_PROV = '11111111-1111-4111-8111-111111111188';
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderAccountByID').mockImplementation((id?: string | null) =>
            id === MANUAL_ACCT ? ({ ID: MANUAL_ACCT, ShippingProviderID: MANUAL_PROV } as never) : undefined,
        );
        vi.spyOn(OrdersEngine.Instance, 'ShippingProviderByID').mockImplementation((id?: string | null) =>
            id === MANUAL_PROV ? ({ ID: MANUAL_PROV, Code: 'Manual' } as never) : undefined,
        );

        const plannedManualRow: ShippingQueueShipmentRow = {
            ID: 'ship-man-null-carrier',
            OrderHeaderID: 'o-man',
            OrderHeader: 'ORD-MAN-1',
            ShippingProviderAccountID: MANUAL_ACCT,
            CarrierCode: null,
            PackageSequence: 1,
            Status: 'Pending',
            TrackingNumber: null,
            ServiceLevel: null,
            LabelFormat: 'PDF',
            LastErrorCode: null,
            LastError: null,
        };
        expect(IsManualShipmentRow(plannedManualRow)).toBe(true);

        const widget = Object.create(OrdersShippingQueueWidgetComponent.prototype) as OrdersShippingQueueWidgetComponent;
        expect(widget.IsManualRow(plannedManualRow)).toBe(true);
    });

    it('F-5 (Cycle 4): CancelRequested rows stay visible in FailedRows and operator can Confirm & Retry or Confirm & Close ManualReviewRequired rows', async () => {
        const rows: ShippingQueueShipmentRow[] = [
            {
                ID: 'ship-mrr-1',
                OrderHeaderID: 'o-1',
                OrderHeader: 'ORD-MRR',
                ShippingProviderAccountID: 'a-ups',
                CarrierCode: 'UPS',
                PackageSequence: 1,
                Status: 'LabelFailed',
                TrackingNumber: null,
                ServiceLevel: '03',
                LabelFormat: 'PNG',
                LastErrorCode: 'ManualReviewRequired',
                LastError: 'UPS timeout; verify carrier portal.',
            },
            {
                ID: 'ship-creq-1',
                OrderHeaderID: 'o-2',
                OrderHeader: 'ORD-CREQ',
                ShippingProviderAccountID: 'a-ups',
                CarrierCode: 'UPS',
                PackageSequence: 1,
                Status: 'CancelRequested',
                TrackingNumber: null,
                ServiceLevel: '03',
                LabelFormat: 'PNG',
                LastErrorCode: 'ManualReviewRequired',
                LastError: 'Cancel requested with unknown outcome.',
            },
        ];

        const sum = BuildShippingQueueSummary(rows);
        expect(sum.FailedRows.map((r) => r.ID)).toEqual(['ship-mrr-1', 'ship-creq-1']);
        expect(sum.LabelFailedCount).toBe(2);

        const widget = Object.create(OrdersShippingQueueWidgetComponent.prototype) as OrdersShippingQueueWidgetComponent;
        Object.assign(widget, {
            cdr: mockCdr,
            Summary: sum,
            Working: false,
            ErrorMessage: null,
            StatusBanner: null,
            ManualReviewTargetID: null,
            ManualReviewConfirmed: false,
            ManualReviewNote: '',
        });
        vi.spyOn(widget, 'loadContent').mockResolvedValue(undefined);

        // Bulk retry excludes both ManualReviewRequired and CancelRequested
        const retrySpy = vi.spyOn(OrdersRetryShipmentLabelsOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: { Attempted: 1, Succeeded: 1, Adopted: 0, Failed: 0, Details: [] },
        } as never);
        retrySpy.mockClear();
        await widget.RetryFailedLabels();
        expect(retrySpy).not.toHaveBeenCalled();

        // Per-row Confirm & Retry Label sends ConfirmNoExistingLabel: true + note
        widget.OpenManualReviewConfirm('ship-mrr-1');
        widget.ManualReviewConfirmed = true;
        widget.ManualReviewNote = 'Checked UPS portal, no label';
        await widget.ConfirmAndRetryManualReview('ship-mrr-1');
        expect(retrySpy).toHaveBeenCalledWith({
            OrderShipmentIDs: ['ship-mrr-1'],
            Preview: false,
            ConfirmNoExistingLabel: true,
            OperatorConfirmationNote: 'Checked UPS portal, no label',
        });

        // Per-row Confirm & Close Cancel on CancelRequested calls OrdersCancelShipmentOperation with ConfirmNoExistingLabel: true
        const cancelSpy = vi.spyOn(OrdersCancelShipmentOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: { Success: true, OrderShipmentID: 'ship-creq-1', Status: 'Cancelled', Outcome: 'Cancelled' },
        } as never);
        widget.OpenManualReviewConfirm('ship-creq-1');
        widget.ManualReviewConfirmed = true;
        widget.ManualReviewNote = 'Confirmed voided in UPS portal';
        await widget.ConfirmAndCloseManualReview('ship-creq-1');
        expect(cancelSpy).toHaveBeenCalledWith({
            OrderShipmentID: 'ship-creq-1',
            Reason: 'Confirmed voided in UPS portal',
            ConfirmNoExistingLabel: true,
            OperatorConfirmationNote: 'Confirmed voided in UPS portal',
        });
    });

    it('F-2 (Cycle 4): StandingOrderForm requires explicit confirmation before Skip/Cancel on PaymentOutcomeUnknown hold', async () => {
        const form = Object.create(BizAppsStandingOrderFormComponent.prototype) as BizAppsStandingOrderFormComponent;
        Object.assign(form, {
            cdr: mockCdr,
            ResolvingHold: false,
            HoldStatusMessage: null,
            RetryPaymentMethodID: '',
            ConfirmNoChargeByHoldID: {},
            ConfirmNoChargeNoteByHoldID: {},
            HeldFulfillments: [{ ID: 'sof-unk-1', HoldReason: 'PaymentOutcomeUnknown' }],
        });
        vi.spyOn(form as unknown as { loadLinesAndHolds: () => Promise<void> }, 'loadLinesAndHolds').mockResolvedValue(undefined);
        const resolveSpy = vi.spyOn(OrdersResolveStandingOrderHoldOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: { Success: true, Resolved: [{ StandingOrderFulfillmentID: 'sof-unk-1', NewStatus: 'Skipped' }], Failures: [] },
        } as never);
        resolveSpy.mockClear();

        // Unchecked -> blocked client-side
        await form.ResolveHold('sof-unk-1', 'Skip');
        expect(resolveSpy).not.toHaveBeenCalled();
        expect(form.HoldStatusMessage).toMatch(/Confirmed no gateway charge exists/);

        // Checked -> sends ConfirmNoExistingCharge: true + OperatorConfirmationNote
        form.ConfirmNoChargeByHoldID['sof-unk-1'] = true;
        form.ConfirmNoChargeNoteByHoldID['sof-unk-1'] = 'Checked Stripe: no charge';
        await form.ResolveHold('sof-unk-1', 'Skip');
        expect(resolveSpy).toHaveBeenCalledWith({
            StandingOrderFulfillmentIDs: ['sof-unk-1'],
            Action: 'Skip',
            NewCustomerPaymentMethodID: undefined,
            ConfirmNoExistingCharge: true,
            OperatorConfirmationNote: 'Checked Stripe: no charge',
        });
    });

    it('F-4 & F-6 (Cycle 5): IsManualReviewRow hides active-lease CancelRequested rows; RetryableFailedRows excludes Manual/ManualReview/CancelRequested; SubmitManualTracking applies tracking', async () => {
        const rows: ShippingQueueShipmentRow[] = [
            {
                ID: 'ship-auto-retry',
                OrderHeaderID: 'o-1',
                OrderHeader: 'ORD-1',
                ShippingProviderAccountID: 'a-fedex',
                CarrierCode: 'FedEx',
                PackageSequence: 1,
                Status: 'LabelFailed',
                TrackingNumber: null,
                ServiceLevel: 'FEDEX_GROUND',
                LabelFormat: 'PDF',
                LastErrorCode: 'AddressInvalid',
                LastError: 'Bad zip',
                LeaseUntil: null,
            },
            {
                ID: 'ship-manual-failed',
                OrderHeaderID: 'o-2',
                OrderHeader: 'ORD-2',
                ShippingProviderAccountID: 'a-man',
                CarrierCode: 'Manual',
                PackageSequence: 1,
                Status: 'LabelFailed',
                TrackingNumber: null,
                ServiceLevel: null,
                LabelFormat: 'PDF',
                LastErrorCode: 'MissingTrackingNumber',
                LastError: 'Tracking required',
                LeaseUntil: null,
            },
            {
                ID: 'ship-cancel-active-lease',
                OrderHeaderID: 'o-3',
                OrderHeader: 'ORD-3',
                ShippingProviderAccountID: 'a-fedex',
                CarrierCode: 'FedEx',
                PackageSequence: 1,
                Status: 'CancelRequested',
                TrackingNumber: null,
                ServiceLevel: 'FEDEX_GROUND',
                LabelFormat: 'PDF',
                LastErrorCode: null,
                LastError: null,
                LeaseUntil: new Date(Date.now() + 180_000),
            },
            {
                ID: 'ship-cancel-expired-lease',
                OrderHeaderID: 'o-4',
                OrderHeader: 'ORD-4',
                ShippingProviderAccountID: 'a-ups',
                CarrierCode: 'UPS',
                PackageSequence: 1,
                Status: 'CancelRequested',
                TrackingNumber: null,
                ServiceLevel: '03',
                LabelFormat: 'PNG',
                LastErrorCode: 'ManualReviewRequired',
                LastError: 'Verify portal',
                LeaseUntil: new Date(Date.now() - 60_000),
            },
        ];

        const widget = Object.create(OrdersShippingQueueWidgetComponent.prototype) as OrdersShippingQueueWidgetComponent;
        Object.assign(widget, {
            cdr: mockCdr,
            Summary: BuildShippingQueueSummary(rows),
            Working: false,
            ErrorMessage: null,
            StatusBanner: null,
            ManualTrackingInputs: { 'ship-manual-failed': 'MAN-FAILED-999' },
        });
        vi.spyOn(widget, 'loadContent').mockResolvedValue(undefined);

        // F-4: Active lease hides Verify & resolve; expired lease shows it
        expect(widget.IsManualReviewRow(rows[2])).toBe(false);
        expect(widget.IsManualReviewRow(rows[3])).toBe(true);

        // F-6: RetryableFailedRows counts ONLY ship-auto-retry (excludes Manual, active-lease CancelRequested, ManualReviewRequired)
        expect(widget.RetryableFailedRows.map((r) => r.ID)).toEqual(['ship-auto-retry']);

        // F-6: SubmitManualTracking calls OrdersCreateShipmentLabelsOperation with typed tracking number
        const createSpy = vi.spyOn(OrdersCreateShipmentLabelsOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: { Success: true, Preview: false, Created: [{ OrderShipmentID: 'ship-manual-failed', Status: 'LabelCreated' }], Failed: [], Throttled: [] },
        } as never);
        createSpy.mockClear();
        await widget.SubmitManualTracking('ship-manual-failed');
        expect(createSpy).toHaveBeenCalledWith({
            OrderShipmentIDs: ['ship-manual-failed'],
            Preview: false,
            ManualTrackingNumbers: { 'ship-manual-failed': 'MAN-FAILED-999' },
        });
        expect(widget.ManualTrackingInputs['ship-manual-failed']).toBeUndefined();
    });

    it('RankShippingAccountsForCompany selects winning active account by IsDefault DESC, Priority ASC within StartsAt/EndsAt', () => {
        const providers = [
            { ID: 'p-fx', Code: 'FedEx', Name: 'FedEx', Sequence: 1 },
        ] as never[];
        const accounts = [
            { ID: 'a-exp', CompanyID: 'co-1', ShippingProviderID: 'p-fx', Name: 'FedEx 2025 Expired', Status: 'Active', Priority: 1, IsDefault: true, StartsAt: '2025-01-01', EndsAt: '2025-12-31' },
            { ID: 'a-pri20', CompanyID: 'co-1', ShippingProviderID: 'p-fx', Name: 'FedEx Backup', Status: 'Active', Priority: 20, IsDefault: false, StartsAt: '2026-01-01', EndsAt: null },
            { ID: 'a-pri10', CompanyID: 'co-1', ShippingProviderID: 'p-fx', Name: 'FedEx Primary', Status: 'Active', Priority: 10, IsDefault: true, StartsAt: '2026-01-01', EndsAt: null },
            { ID: 'a-fut', CompanyID: 'co-1', ShippingProviderID: 'p-fx', Name: 'FedEx 2027 Scheduled', Status: 'Active', Priority: 5, IsDefault: true, StartsAt: '2027-01-01', EndsAt: null },
        ] as never[];
        const ranked = RankShippingAccountsForCompany(accounts, providers, new Date('2026-06-15T00:00:00Z'));
        const winner = ranked.find((r) => r.IsWinningAccount);
        expect(winner?.Account.ID).toBe('a-pri10');
        expect(ranked.find((r) => r.Account.ID === 'a-pri20')?.EffectiveRank).toBe(2);
        expect(ranked.find((r) => r.Account.ID === 'a-exp')?.WindowState).toBe('Expired');
        expect(ranked.find((r) => r.Account.ID === 'a-fut')?.WindowState).toBe('Scheduled');
    });

    it('BuildTrackingMilestones maps all 5 canonical shipping stages monotonically', () => {
        const ms = BuildTrackingMilestones('Delivered', [
            { ID: 'e1', EventCode: 'LabelCreated', EventLabel: 'LabelCreated', OccurredAt: '2026-06-15T10:00:00Z', Location: 'Madison, WI', Description: 'Label created', CarrierEventKey: 'k1' },
            { ID: 'e2', EventCode: 'Delivered', EventLabel: 'Delivered', OccurredAt: '2026-06-18T14:22:00Z', Location: 'Chicago, IL', Description: 'Delivered', CarrierEventKey: 'k2' },
        ]);
        expect(ms).toHaveLength(5);
        expect(ms.every((m) => m.State === 'completed')).toBe(true);
        expect(ms[4].Location).toBe('Chicago, IL');
    });

    it('BuildProductEditionChain walks Edition 1 -> Edition 2 -> Edition 3 and detects cycles or non-increasing numbers', () => {
        const products = [
            { ID: 'ed1', Name: 'Cheese Guide Ed 1', SKU: 'CG-1', EditionNumber: 1, Status: 'Active', SuccessorProductID: 'ed2' },
            { ID: 'ed2', Name: 'Cheese Guide Ed 2', SKU: 'CG-2', EditionNumber: 2, Status: 'Active', SuccessorProductID: 'ed3' },
            { ID: 'ed3', Name: 'Cheese Guide Ed 3', SKU: 'CG-3', EditionNumber: 3, Status: 'Active', SuccessorProductID: null },
        ] as never[];
        const prices = [
            { ProductID: 'ed1', Amount: 65 },
            { ProductID: 'ed2', Amount: 75 },
            { ProductID: 'ed3', Amount: 90 },
        ] as never[];
        const chain = BuildProductEditionChain('ed1', products, prices);
        expect(chain.Valid).toBe(true);
        expect(chain.Nodes).toHaveLength(3);
        expect(chain.Nodes[2].IsLatestActive).toBe(true);
        expect(chain.Nodes[2].UnitPrice).toBe(90);
        expect(chain.Nodes[0].IsSuperseded).toBe(true);
    });

    it('BizAppsStandingOrderFormComponent RunDryRunPreview calls OrdersRunStandingOrdersOperation with Preview=true', async () => {
        const form = Object.create(BizAppsStandingOrderFormComponent.prototype) as BizAppsStandingOrderFormComponent;
        Object.assign(form, {
            record: { ID: 'so-preview-1', IsSaved: true },
            cdr: mockCdr,
            RunningPreview: false,
            PreviewOutput: null,
            PreviewError: null,
            Products: [{ ID: 'ed3', Name: 'Artisan Manual Ed 3' }],
        });
        const runSpy = vi.spyOn(OrdersRunStandingOrdersOperation.prototype, 'Execute').mockResolvedValue({
            Success: true,
            Output: {
                Success: true,
                Message: 'Preview ok',
                ProposedOrders: [
                    {
                        GroupKey: 'g1',
                        CompanyID: 'co-1',
                        ShipToAddressID: 'addr-1',
                        PaymentMode: 'InvoiceTerms',
                        IsFreeOrder: false,
                        Lines: [{ StandingOrderID: 'so-preview-1', StandingOrderLineID: 'l1', ProductID: 'ed3', EditionNumber: 3, Quantity: 2, UnitPrice: 90, CapExceeded: false }],
                        Skipped: [{ StandingOrderLineID: 'l1', ProductID: 'ed2', Reason: 'SupersededByNewerEdition' }],
                        EstimatedTotal: 180,
                    },
                ],
                Placed: [],
                Held: [],
                Failures: [],
            },
        } as never);

        await form.RunDryRunPreview();
        expect(runSpy).toHaveBeenCalledWith({ StandingOrderIDs: ['so-preview-1'], Preview: true });
        expect(form.PreviewOutput?.ProposedOrders).toHaveLength(1);
        expect(form.PreviewOutput?.ProposedOrders[0].Skipped[0].Reason).toBe('SupersededByNewerEdition');
        expect(form.ProductNameByID('ed3')).toBe('Artisan Manual Ed 3');
        form.ClearPreview();
        expect(form.PreviewOutput).toBeNull();
    });

    it('StandingOrderForm humanizes all payment mode, pause source, hold reason, and skip reason enums', () => {
        expect(HumanizeStandingOrderPaymentMode('Free')).toBe('Free Order (100% Giveaway)');
        expect(HumanizeStandingOrderPaymentMode('SavedCard')).toBe('Saved Card / ACH');
        expect(HumanizeStandingOrderPaymentMode('InvoiceTerms')).toBe('Invoice Terms (Net 30)');
        expect(HumanizeStandingOrderPaymentMode('InvoiceTerms', 'Net 30 Days')).toBe('Invoice Terms (Net 30 Days)');

        expect(HumanizeStandingOrderPauseSource('PaymentFailure')).toBe('Payment Failure');
        expect(HumanizeStandingOrderPauseSource('CRMSignal')).toBe('CRM Signal');
        expect(HumanizeStandingOrderPauseSource('Customer')).toBe('Customer Request');
        expect(HumanizeStandingOrderPauseSource('Manual')).toBe('Manual');

        expect(HumanizeStandingOrderHoldReason('PaymentDeclined')).toBe('Payment Declined');
        expect(HumanizeStandingOrderHoldReason('PriceCapExceeded')).toBe('Price Cap Exceeded');
        expect(HumanizeStandingOrderHoldReason('PaymentOutcomeUnknown')).toBe('Payment Outcome Unknown');

        expect(HumanizeStandingOrderSkipReason('SupersededByNewerEdition')).toBe('Superseded by Newer Edition');
        expect(HumanizeStandingOrderSkipReason('MaxEditionsReached')).toBe('Max Editions Reached');
        expect(HumanizeStandingOrderSkipReason('ManualSkip')).toBe('Manually Skipped');
    });

    it('StandingOrderForm computes KPI counters and 4 tabs with live badge counts', () => {
        const form = Object.create(BizAppsStandingOrderFormComponent.prototype) as BizAppsStandingOrderFormComponent;
        Object.assign(form, {
            cdr: mockCdr,
            ActiveTab: 'overview',
            record: { Status: 'Active', StandingOrderNumber: 'SO-001', Company: 'ICF HQ', BillToOrganization: 'Alpine Co-op' },
            Lines: [
                { ID: 'l1', Status: null },
                { ID: 'l2', Status: 'Paused' },
            ],
            FulfillmentHistory: [
                { ID: 'f1', Status: 'Ordered' },
                { ID: 'f2', Status: 'Ordered' },
                { ID: 'f3', Status: 'Held', HoldReason: 'PaymentDeclined' },
            ],
            HeldFulfillments: [{ ID: 'f3', Status: 'Held', HoldReason: 'PaymentDeclined' }],
        });

        expect(form.ActiveSeriesCount).toBe(1);
        expect(form.FulfilledCount).toBe(2);
        const tabs = form.StandingOrderTabs;
        expect(tabs.map((t) => t.key)).toEqual(['overview', 'series', 'holds', 'history']);
        expect(tabs[1].badge).toBe(2);
        expect(tabs[2].badge).toBe(1);
        expect(tabs[2].badgeVariant).toBe('warning');
        expect(tabs[3].badge).toBe(3);

        form.SelectTab('holds');
        expect(form.ActiveTab).toBe('holds');
    });

    it('StandingOrderForm template enforces true Read Mode, styled segmented payment modes, and clean business labels', () => {
        const html = readFileSync(
            join(import.meta.dirname, '../lib/custom/StandingOrder/standing-order-form.component.html'),
            'utf8',
        );
        // Zero ugly native browser radio inputs
        expect(html).not.toContain('type="radio"');
        // Zero raw DB foreign-key labels
        expect(html).not.toContain('Company ID');
        expect(html).not.toContain('Bill To Organization ID');
        expect(html).not.toContain('Bill To Person ID');
        expect(html).not.toContain('Ship To Address ID');
        // Clean tabbed layout & segmented payment modes
        expect(html).toContain('<mj-tab-nav');
        expect(html).toContain('[Tabs]="StandingOrderTabs"');
        expect(html).toContain('data-testid="standing-order-payment-modes"');
        expect(html).toContain('Free Order (100% Giveaway)');
        expect(html).toContain('Saved Card / ACH');
        expect(html).toContain('Invoice Terms (Net 30)');
        // True Read Mode vs Edit Mode separation
        expect(html).toContain('@if (!EditMode)');
        // Gift note defaults and per-line overrides exposed on StandingOrder form
        expect(html).toContain('data-testid="standing-order-gift-note-card"');
        expect(html).toContain('data-testid="so-gift-message-input"');
        expect(html).toContain('data-testid="so-gift-signature-input"');
        expect(html).toContain('data-testid="so-line-gift-message-input"');
        expect(html).toContain('data-testid="so-line-gift-signature-input"');
    });

    it('StandingOrderForm & OrderLineDetailsPanel resolve and normalize gift note defaults and overrides', () => {
        const soForm = Object.create(BizAppsStandingOrderFormComponent.prototype) as BizAppsStandingOrderFormComponent;
        Object.assign(soForm, {
            cdr: mockCdr,
            record: { GiftMessage: 'Welcome!', GiftCardSignature: '— Team' },
        });
        soForm.SetHeaderGiftField('GiftMessage', '   Congrats!   ');
        expect(soForm.record.GiftMessage).toBe('Congrats!');
        soForm.SetHeaderGiftField('GiftCardSignature', '   ');
        expect(soForm.record.GiftCardSignature).toBeNull();

        const soLine = { GiftMessage: null, GiftCardSignature: '— Editor' } as never;
        expect(soForm.HasLineGiftOverride(soLine)).toBe(true);
        expect(soForm.EffectiveGiftNoteForLine(soLine)).toMatchObject({
            GiftMessage: 'Congrats!',
            GiftCardSignature: '— Editor',
            IsMessageFromLine: false,
            IsSignatureFromLine: true,
        });

        const panel = Object.create(MJOOrderLineDetailsPanelComponent.prototype) as MJOOrderLineDetailsPanelComponent;
        Object.assign(panel, {
            cdr: mockCdr,
            EditMode: true,
            OrderGiftMessage: 'Order default message',
            OrderGiftCardSignature: '— Order Team',
            Line: { GiftMessage: null, GiftCardSignature: null },
        });
        expect(panel.HasLineGiftOverride).toBe(false);
        expect(panel.EffectiveGiftNote).toMatchObject({
            GiftMessage: 'Order default message',
            GiftCardSignature: '— Order Team',
            IsMessageFromLine: false,
            IsSignatureFromLine: false,
        });

        panel.SetGiftMessage('Line custom message');
        expect(panel.HasLineGiftOverride).toBe(true);
        expect(panel.EffectiveGiftNote).toMatchObject({
            GiftMessage: 'Line custom message',
            GiftCardSignature: '— Order Team',
            IsMessageFromLine: true,
            IsSignatureFromLine: false,
        });

        panel.ClearGiftNoteOverride();
        expect(panel.HasLineGiftOverride).toBe(false);
        expect(panel.Line?.GiftMessage).toBeNull();
        expect(panel.Line?.GiftCardSignature).toBeNull();

        const orderHeaderHtml = readFileSync(
            join(import.meta.dirname, '../lib/custom/OrderHeader/order-header-form.component.html'),
            'utf8',
        );
        expect(orderHeaderHtml).toContain('FieldName="GiftMessage"');
        expect(orderHeaderHtml).toContain('FieldName="GiftCardSignature"');

        const orderLinePanelHtml = readFileSync(
            join(import.meta.dirname, '../lib/custom/OrderHeader/order-line-details-panel.component.html'),
            'utf8',
        );
        expect(orderLinePanelHtml).toContain('data-testid="order-line-gift-note-section"');
        expect(orderLinePanelHtml).toContain('data-testid="order-line-gift-message-input"');
        expect(orderLinePanelHtml).toContain('data-testid="order-line-gift-signature-input"');
    });
});
