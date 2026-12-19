// @vitest-environment jsdom
import '@angular/compiler';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import {
    EntityInfo,
    Metadata,
    RunView,
    UserInfo,
    type IMetadataProvider,
    type RunViewParams,
    type RunViewResult,
} from '@memberjunction/core';
import { MJGlobal } from '@memberjunction/global';
import { BaseDashboardPart, DiscoverCompiledWidgets } from '@memberjunction/ng-dashboard-viewer';
import { NavigationService } from '@memberjunction/ng-shared';
import { MJO_ENTITIES } from '../data/entity-names';
import {
    BuildExternalInvoiceQueueFilter,
    BuildExternalInvoicingQueueSummary,
    BuildExternalPaymentExceptionsFilter,
    EXTERNAL_INVOICE_QUEUE_FIELDS,
    EXTERNAL_PAYMENT_EXCEPTION_FIELDS,
    LoadOrdersExternalInvoicingQueueWidget,
    ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_CLASS,
    ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_METADATA,
    OrdersExternalInvoicingQueueWidgetComponent,
    type ExternalInvoiceQueueRow,
    type ExternalPaymentExceptionRow,
} from './orders-external-invoicing-queue-widget.component';
import type { OrdersWidgetHostProps } from './orders-widgets.types';

LoadOrdersExternalInvoicingQueueWidget();

function createMockProvider(
    options: { canReadInvoices?: boolean; canReadPayments?: boolean } = {},
): IMetadataProvider {
    const canReadInvoices = options.canReadInvoices ?? true;
    const canReadPayments = options.canReadPayments ?? true;
    const user = new UserInfo(undefined, {
        ID: '00000000-0000-4000-8000-000000000103',
        Name: 'Billing Ops',
    });

    const invEntity = new EntityInfo({
        ID: 'E-ORDERS-EXT-INV',
        Name: MJO_ENTITIES.ExternalInvoice,
        SchemaName: '__mj_BizAppsOrders',
        BaseTable: 'ExternalInvoice',
        BaseView: 'vwExternalInvoices',
    });
    Object.defineProperty(invEntity, 'GetUserPermisions', {
        value: () => ({
            CanRead: canReadInvoices,
            CanCreate: false,
            CanUpdate: false,
            CanDelete: false,
        }),
        configurable: true,
    });

    const pmtEntity = new EntityInfo({
        ID: 'E-ORDERS-EXT-PMT',
        Name: MJO_ENTITIES.ExternalPayment,
        SchemaName: '__mj_BizAppsOrders',
        BaseTable: 'ExternalPayment',
        BaseView: 'vwExternalPayments',
    });
    Object.defineProperty(pmtEntity, 'GetUserPermisions', {
        value: () => ({
            CanRead: canReadPayments,
            CanCreate: false,
            CanUpdate: false,
            CanDelete: false,
        }),
        configurable: true,
    });

    const entities = [invEntity, pmtEntity];
    const provider = Object.create(Metadata.Provider ?? Object.prototype) as IMetadataProvider;
    Object.defineProperty(provider, 'CurrentUser', { value: user, configurable: true });
    Object.defineProperty(provider, 'Entities', { value: entities, configurable: true });
    Object.defineProperty(provider, 'EntityByName', {
        value: (name: string) => entities.find((e) => e.Name === name),
        configurable: true,
    });
    return provider;
}

function createHostProps(overrides: Partial<OrdersWidgetHostProps> = {}): OrdersWidgetHostProps {
    return {
        componentRole: 'widget',
        surface: 'dashboard',
        placementId: 'orders-external-invoicing-queue-1',
        sizeClass: 'md',
        hostContext: { applicationName: 'Orders', isCompact: false },
        userSettings: {},
        onOpenRecord: vi.fn(),
        onInvokeAction: vi.fn().mockResolvedValue({ success: true }),
        onNotify: vi.fn(),
        onSaveUserSettings: vi.fn(),
        ...overrides,
    };
}

function okResult<T>(results: T[]): RunViewResult<T> {
    return {
        Success: true,
        Results: results,
        RowCount: results.length,
        TotalRowCount: results.length,
        ExecutionTime: 1,
        ErrorMessage: '',
    };
}

const INVOICE_FIXTURES: readonly ExternalInvoiceQueueRow[] = [
    {
        ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee1',
        OrderHeaderID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
        OrderHeader: 'ORD-2026-401',
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'Northwind Corp',
        PaymentProvider: 'External Billing Rail',
        DocumentNumber: 'INV-401',
        Amount: 2400,
        DueDate: '2026-12-15',
        Status: 'Failed',
        LastError: 'Customer address rejected',
        LastSyncedAt: '2026-11-28',
    },
    {
        ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee2',
        OrderHeaderID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
        OrderHeader: 'ORD-2026-402',
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'Northwind Corp',
        PaymentProvider: 'External Billing Rail',
        DocumentNumber: 'INV-402',
        Amount: 800,
        DueDate: '2026-12-20',
        Status: 'Sending',
        LastError: null,
        LastSyncedAt: '2026-11-29',
    },
    {
        ID: 'eeeeeeee-eeee-4eee-8eee-eeeeeeeeeee3',
        OrderHeaderID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3',
        OrderHeader: 'ORD-2026-403',
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'Northwind Corp',
        PaymentProvider: 'External Billing Rail',
        DocumentNumber: 'INV-403',
        Amount: 999,
        DueDate: '2026-12-25',
        Status: 'Sent',
        LastError: null,
        LastSyncedAt: '2026-11-29',
    },
];

const EXT_PAYMENT_FIXTURES: readonly ExternalPaymentExceptionRow[] = [
    {
        ID: 'ffffffff-ffff-4fff-8fff-fffffffffff1',
        PaymentProvider: 'External Billing Rail',
        ExternalPaymentRef: 'EP-9001',
        ExternalCustomerRef: 'CUST-99',
        Amount: 1100,
        UnappliedAmount: 1100,
        PaymentDate: '2026-11-27',
        Disposition: 'Unmatched',
        DispositionReason: 'Invoice number missing',
        PaymentHeaderID: null,
        LastSeenAt: '2026-11-28',
    },
];

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

describe('OrdersExternalInvoicingQueueWidgetComponent', () => {
    const originalProvider = Metadata.Provider;

    beforeEach(() => {
        vi.restoreAllMocks();
    });

    afterEach(() => {
        TestBed.resetTestingModule();
        Metadata.Provider = originalProvider;
    });

    it('registers under BaseDashboardPart and exposes discovery metadata', () => {
        LoadOrdersExternalInvoicingQueueWidget();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseDashboardPart,
            ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_CLASS,
        );
        expect(reg?.SubClass).toBe(OrdersExternalInvoicingQueueWidgetComponent);

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);
        const match = discovered.find(
            (w) => w.CompiledWidgetClassName === 'OrdersExternalInvoicingQueueWidget',
        );
        expect(match?.Kind).toBe('compiled-angular');
        expect(match?.Icon).toBe('fa-solid fa-paper-plane');

        const meta = OrdersExternalInvoicingQueueWidgetComponent.WidgetDiscoveryMetadata;
        expect(meta).toEqual(ORDERS_EXTERNAL_INVOICING_QUEUE_WIDGET_METADATA);
        expect(meta.supportedSurfaces).toEqual(['home', 'dashboard', 'mobile', 'tray']);
        expect(meta.defaultSpan).toEqual({ colSpan: 6, rowSpan: 2 });
        expect(meta.sourceApp).toBe('Orders');
    });

    it('builds safe SQL filters and prioritizes failed invoices, payment exceptions, then sending', () => {
        expect(BuildExternalInvoiceQueueFilter()).toBe("Status IN ('Failed', 'Sending')");
        expect(
            BuildExternalInvoiceQueueFilter({
                companyId: '22222222-2222-4222-8222-222222222001',
            }),
        ).toBe("Status IN ('Failed', 'Sending') AND CompanyID = '22222222-2222-4222-8222-222222222001'");
        expect(BuildExternalInvoiceQueueFilter({ companyId: 'not-a-uuid' })).toBe(
            "Status IN ('Failed', 'Sending')",
        );
        expect(BuildExternalPaymentExceptionsFilter()).toBe(
            "Disposition IN ('Held', 'Unmatched', 'Refused', 'Reapplied', 'ReversalNeeded')",
        );

        const summary = BuildExternalInvoicingQueueSummary({
            invoices: INVOICE_FIXTURES,
            payments: EXT_PAYMENT_FIXTURES,
            referenceDay: '2026-11-29',
        });
        expect(summary.TotalItems).toBe(3);
        expect(summary.FailedInvoiceCount).toBe(1);
        expect(summary.SendingInvoiceCount).toBe(1);
        expect(summary.PaymentExceptionCount).toBe(1);
        expect(summary.InvoiceIssueTotal).toBe(3200);
        expect(summary.PaymentExceptionTotal).toBe(1100);
        expect(summary.OverallTone).toBe('error');
        expect(summary.VisibleItems.map((i) => i.Reference)).toEqual([
            'INV-401',
            'EP-9001',
            'INV-402',
        ]);
    });

    it('renders batched invoice + payment exceptions and routes open-record intents', async () => {
        const runViewsSpy = vi
            .spyOn(RunView.prototype, 'RunViews')
            .mockImplementation(async (params: RunViewParams[]) => {
                expect(params).toHaveLength(2);
                expect(params[0]?.EntityName).toBe(MJO_ENTITIES.ExternalInvoice);
                expect(params[0]?.Fields).toEqual([...EXTERNAL_INVOICE_QUEUE_FIELDS]);
                expect(params[1]?.EntityName).toBe(MJO_ENTITIES.ExternalPayment);
                expect(params[1]?.Fields).toEqual([...EXTERNAL_PAYMENT_EXCEPTION_FIELDS]);
                return [okResult([...INVOICE_FIXTURES]), okResult([...EXT_PAYMENT_FIXTURES])];
            });

        const navMock: Pick<NavigationService, 'OpenEntityRecord'> = {
            OpenEntityRecord: vi.fn(),
        };

        TestBed.configureTestingModule({
            imports: [OrdersExternalInvoicingQueueWidgetComponent],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: navMock },
            ],
        });

        const fixture = TestBed.createComponent(OrdersExternalInvoicingQueueWidgetComponent);
        const component = fixture.componentInstance;
        const onOpenRecord = vi.fn();
        component.Provider = createMockProvider();
        component.WidgetHostProps = createHostProps({ onOpenRecord });
        fixture.detectChanges();
        await fixture.whenStable();
        await vi.waitFor(() => expect(component.IsLoading).toBe(false));
        fixture.detectChanges();

        expect(runViewsSpy).toHaveBeenCalledTimes(1);
        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface.oeiqw-surface')).not.toBeNull();
        expect(el.querySelectorAll('mj-stat-tile').length).toBe(3);
        expect(el.querySelectorAll('mj-row.oeiqw-queue-row').length).toBe(3);
        expect(el.textContent).toContain('INV-401');
        expect(el.textContent).toContain('EP-9001');

        component.ToggleCategory('payment-exception');
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.oeiqw-queue-row').length).toBe(1);

        component.ClearCategoryFilter();
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.oeiqw-queue-row').length).toBe(3);

        component.OnOpenItem(component.Summary.VisibleItems[0]!);
        expect(onOpenRecord).toHaveBeenCalledWith({
            entityName: MJO_ENTITIES.OrderHeader,
            primaryKey: [{ fieldName: 'ID', value: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' }],
            openMode: 'default',
        });

        component.OnOpenItem(component.Summary.VisibleItems[1]!);
        expect(onOpenRecord).toHaveBeenCalledWith({
            entityName: MJO_ENTITIES.ExternalPayment,
            primaryKey: [{ fieldName: 'ID', value: 'ffffffff-ffff-4fff-8fff-fffffffffff1' }],
            openMode: 'default',
        });
    });

    it('handles partial permission, error, and compact mobile states cleanly', async () => {
        const runViewsSpy = vi
            .spyOn(RunView.prototype, 'RunViews')
            .mockImplementation(async (params: RunViewParams[]) => {
                expect(params).toHaveLength(1);
                expect(params[0]?.EntityName).toBe(MJO_ENTITIES.ExternalPayment);
                return [okResult([...EXT_PAYMENT_FIXTURES])];
            });

        TestBed.configureTestingModule({
            imports: [OrdersExternalInvoicingQueueWidgetComponent],
            providers: [provideZonelessChangeDetection()],
        });

        const fixture = TestBed.createComponent(OrdersExternalInvoicingQueueWidgetComponent);
        fixture.componentInstance.Provider = createMockProvider({
            canReadInvoices: false,
            canReadPayments: true,
        });
        fixture.componentInstance.WidgetHostProps = createHostProps({ surface: 'tray' });
        fixture.detectChanges();
        await vi.waitFor(() => expect(runViewsSpy).toHaveBeenCalledTimes(1));
        await vi.waitFor(() => expect(fixture.componentInstance.IsLoading).toBe(false));
        expect(fixture.componentInstance.IsCompactSurface).toBe(true);
        expect(fixture.componentInstance.Summary.PaymentExceptionCount).toBe(1);
        expect(fixture.componentInstance.Summary.FailedInvoiceCount).toBe(0);

        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([
            {
                Success: false,
                Results: [],
                RowCount: 0,
                TotalRowCount: 0,
                ExecutionTime: 0,
                ErrorMessage: 'External payment query failed',
            },
        ]);
        await fixture.componentInstance.loadContent();
        fixture.detectChanges();
        expect(
            (fixture.nativeElement as HTMLElement).querySelector('[role="alert"]')?.textContent,
        ).toContain('External payment query failed');
    });
});
