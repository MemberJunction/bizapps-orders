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
    BuildPaymentsSummary,
    BuildPaymentsSummaryFilter,
    ClassifyPaymentBucket,
    LoadOrdersPaymentsSummaryWidget,
    ORDERS_PAYMENTS_SUMMARY_WIDGET_CLASS,
    ORDERS_PAYMENTS_SUMMARY_WIDGET_METADATA,
    OrdersPaymentsSummaryWidgetComponent,
    PAYMENTS_SUMMARY_FIELDS,
    type PaymentSummaryRow,
} from './orders-payments-summary-widget.component';
import type { OrdersWidgetHostProps } from './orders-widgets.types';

LoadOrdersPaymentsSummaryWidget();

function createMockProvider(options: { canReadPayments?: boolean } = {}): IMetadataProvider {
    const canRead = options.canReadPayments ?? true;
    const user = new UserInfo(undefined, {
        ID: '00000000-0000-4000-8000-000000000102',
        Name: 'AR Specialist',
    });
    const paymentEntity = new EntityInfo({
        ID: 'E-ORDERS-PAYMENT',
        Name: MJO_ENTITIES.PaymentHeader,
        SchemaName: '__mj_BizAppsOrders',
        BaseTable: 'PaymentHeader',
        BaseView: 'vwPaymentHeaders',
    });
    Object.defineProperty(paymentEntity, 'GetUserPermisions', {
        value: () => ({ CanRead: canRead, CanCreate: false, CanUpdate: false, CanDelete: false }),
        configurable: true,
    });
    const entities = [paymentEntity];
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
        placementId: 'orders-payments-summary-1',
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

const PAYMENT_FIXTURES: readonly PaymentSummaryRow[] = [
    {
        ID: 'dddddddd-dddd-4ddd-8ddd-ddddddddddd1',
        PaymentNumber: 'PMT-2026-101',
        PaymentDate: '2026-11-28',
        Status: 'Captured',
        Amount: 4000,
        ProcessingFeeAmount: 100,
        NetAmount: 3900,
        PaymentType: 'Credit Card',
        BillToOrganizationID: '11111111-1111-4111-8111-111111111001',
        BillToOrganization: 'Contoso Logistics',
        BillToPersonID: null,
        BillToPerson: null,
        ReceivingCompanyID: '22222222-2222-4222-8222-222222222001',
        ReceivingCompany: 'Northwind Corp',
    },
    {
        ID: 'dddddddd-dddd-4ddd-8ddd-ddddddddddd2',
        PaymentNumber: 'PMT-2026-102',
        PaymentDate: '2026-11-27',
        Status: 'Captured',
        Amount: 6000,
        ProcessingFeeAmount: 0,
        NetAmount: 6000,
        PaymentType: 'ACH',
        BillToOrganizationID: null,
        BillToOrganization: null,
        BillToPersonID: '33333333-3333-4333-8333-333333333002',
        BillToPerson: 'Marcus Vance',
        ReceivingCompanyID: '22222222-2222-4222-8222-222222222001',
        ReceivingCompany: 'Northwind Corp',
    },
    {
        ID: 'dddddddd-dddd-4ddd-8ddd-ddddddddddd3',
        PaymentNumber: 'PMT-2026-103',
        PaymentDate: '2026-11-26',
        Status: 'Pending',
        Amount: 1500,
        ProcessingFeeAmount: 0,
        NetAmount: 1500,
        PaymentType: 'Check',
        BillToOrganizationID: '11111111-1111-4111-8111-111111111002',
        BillToOrganization: 'Fabrikam Health',
        BillToPersonID: null,
        BillToPerson: null,
        ReceivingCompanyID: '22222222-2222-4222-8222-222222222001',
        ReceivingCompany: 'Northwind Corp',
    },
    {
        ID: 'dddddddd-dddd-4ddd-8ddd-ddddddddddd4',
        PaymentNumber: 'PMT-2026-104',
        PaymentDate: '2026-11-25',
        Status: 'Failed',
        Amount: 500,
        ProcessingFeeAmount: 0,
        NetAmount: 500,
        PaymentType: 'Credit Card',
        BillToOrganizationID: '11111111-1111-4111-8111-111111111003',
        BillToOrganization: 'Tailspin Toys',
        BillToPersonID: null,
        BillToPerson: null,
        ReceivingCompanyID: '22222222-2222-4222-8222-222222222001',
        ReceivingCompany: 'Northwind Corp',
    },
];

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

describe('OrdersPaymentsSummaryWidgetComponent', () => {
    const originalProvider = Metadata.Provider;

    beforeEach(() => {
        vi.restoreAllMocks();
    });

    afterEach(() => {
        TestBed.resetTestingModule();
        Metadata.Provider = originalProvider;
    });

    it('registers under BaseDashboardPart and exposes discovery metadata', () => {
        LoadOrdersPaymentsSummaryWidget();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseDashboardPart,
            ORDERS_PAYMENTS_SUMMARY_WIDGET_CLASS,
        );
        expect(reg?.SubClass).toBe(OrdersPaymentsSummaryWidgetComponent);

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);
        const match = discovered.find(
            (w) => w.CompiledWidgetClassName === 'OrdersPaymentsSummaryWidget',
        );
        expect(match?.Kind).toBe('compiled-angular');
        expect(match?.Icon).toBe('fa-solid fa-money-check-dollar');

        const meta = OrdersPaymentsSummaryWidgetComponent.WidgetDiscoveryMetadata;
        expect(meta).toEqual(ORDERS_PAYMENTS_SUMMARY_WIDGET_METADATA);
        expect(meta.supportedSurfaces).toEqual(['home', 'dashboard', 'desktop-widget']);
        expect(meta.defaultSpan).toEqual({ colSpan: 6, rowSpan: 2 });
        expect(meta.sourceApp).toBe('Orders');
    });

    it('builds safe SQL ExtraFilter using ReceivingCompanyID and computes accurate rollups', () => {
        expect(BuildPaymentsSummaryFilter()).toBe('');
        expect(
            BuildPaymentsSummaryFilter({
                organizationId: '11111111-1111-4111-8111-111111111001',
                companyId: '22222222-2222-4222-8222-222222222001',
            }),
        ).toBe(
            "BillToOrganizationID = '11111111-1111-4111-8111-111111111001' AND ReceivingCompanyID = '22222222-2222-4222-8222-222222222001'",
        );
        expect(BuildPaymentsSummaryFilter({ companyId: "bad'id" })).toBe('');

        expect(ClassifyPaymentBucket('Captured')).toBe('captured');
        expect(ClassifyPaymentBucket('Pending')).toBe('pending');
        expect(ClassifyPaymentBucket('Failed')).toBe('attention');
        expect(ClassifyPaymentBucket('Disputed')).toBe('attention');
        expect(ClassifyPaymentBucket('Refunded')).toBe('refunded');

        const summary = BuildPaymentsSummary({
            rows: PAYMENT_FIXTURES,
            referenceDay: '2026-11-29',
        });
        expect(summary.TotalPayments).toBe(4);
        expect(summary.CapturedTotal).toBe(10000);
        expect(summary.PendingTotal).toBe(1500);
        expect(summary.FeeTotal).toBe(100);
        expect(summary.EffectiveFeeRate).toBe('1.00%');
        expect(summary.OverallTone).toBe('error');
        expect(summary.TenderMix[0]?.Method).toBe('ACH');
        expect(summary.TenderMix[0]?.TotalAmount).toBe(6000);
        expect(summary.TenderMix[1]?.Method).toBe('Credit Card');
    });

    it('renders primitives, metrics, buckets, and rows via batched simple RunViews', async () => {
        const runViewsSpy = vi
            .spyOn(RunView.prototype, 'RunViews')
            .mockImplementation(async (params: RunViewParams[]) => {
                expect(params).toHaveLength(1);
                expect(params[0]?.EntityName).toBe(MJO_ENTITIES.PaymentHeader);
                expect(params[0]?.ResultType).toBe('simple');
                expect(params[0]?.Fields).toEqual([...PAYMENTS_SUMMARY_FIELDS]);
                return [okResult([...PAYMENT_FIXTURES])];
            });

        const navMock: Pick<NavigationService, 'OpenEntityRecord'> = {
            OpenEntityRecord: vi.fn(),
        };

        TestBed.configureTestingModule({
            imports: [OrdersPaymentsSummaryWidgetComponent],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: navMock },
            ],
        });

        const fixture = TestBed.createComponent(OrdersPaymentsSummaryWidgetComponent);
        const component = fixture.componentInstance;
        const onOpenRecord = vi.fn();
        component.Provider = createMockProvider();
        component.WidgetHostProps = createHostProps({
            onOpenRecord,
            userSettings: { maxItems: 3 },
        });
        fixture.detectChanges();
        await fixture.whenStable();
        await vi.waitFor(() => expect(component.IsLoading).toBe(false));
        fixture.detectChanges();

        expect(runViewsSpy).toHaveBeenCalledTimes(1);
        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface.opsw-surface')).not.toBeNull();
        expect(el.querySelectorAll('mj-stat-tile').length).toBe(4);
        expect(el.querySelectorAll('mj-row.opsw-payment-row').length).toBe(3);
        expect(el.textContent).toContain('$10,000');
        expect(el.textContent).toContain('1.00%');
        expect(el.textContent).toContain('Contoso Logistics');

        component.ToggleBucket('attention');
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.opsw-payment-row').length).toBe(1);
        expect(el.textContent).toContain('Tailspin Toys');

        component.ClearBucketFilter();
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.opsw-payment-row').length).toBe(3);

        component.OnOpenPayment('dddddddd-dddd-4ddd-8ddd-ddddddddddd1');
        expect(onOpenRecord).toHaveBeenCalledWith({
            entityName: MJO_ENTITIES.PaymentHeader,
            primaryKey: [{ fieldName: 'ID', value: 'dddddddd-dddd-4ddd-8ddd-ddddddddddd1' }],
            openMode: 'default',
        });
    });

    it('handles empty, error, permission-denied, and NavigationService fallback states', async () => {
        const runViewsSpy = vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([okResult([])]);
        const navMock: Pick<NavigationService, 'OpenEntityRecord'> = {
            OpenEntityRecord: vi.fn(),
        };

        TestBed.configureTestingModule({
            imports: [OrdersPaymentsSummaryWidgetComponent],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: navMock },
            ],
        });

        const fixture = TestBed.createComponent(OrdersPaymentsSummaryWidgetComponent);
        fixture.componentInstance.Provider = createMockProvider();
        fixture.detectChanges();
        await vi.waitFor(() => expect(runViewsSpy).toHaveBeenCalledTimes(1));
        await vi.waitFor(() => expect(fixture.componentInstance.IsLoading).toBe(false));
        fixture.detectChanges();
        expect((fixture.nativeElement as HTMLElement).textContent).toContain(
            'No payments recorded yet.',
        );

        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([
            {
                Success: false,
                Results: [],
                RowCount: 0,
                TotalRowCount: 0,
                ExecutionTime: 0,
                ErrorMessage: 'Payment header query failed',
            },
        ]);
        await fixture.componentInstance.loadContent();
        fixture.detectChanges();
        expect(
            (fixture.nativeElement as HTMLElement).querySelector('[role="alert"]')?.textContent,
        ).toContain('Payment header query failed');

        fixture.componentInstance.OnOpenPayment('pmt-standalone-1');
        expect(navMock.OpenEntityRecord).toHaveBeenCalledTimes(1);

        const restricted = TestBed.createComponent(OrdersPaymentsSummaryWidgetComponent);
        restricted.componentInstance.Provider = createMockProvider({ canReadPayments: false });
        restricted.detectChanges();
        await vi.waitFor(() => expect(restricted.componentInstance.IsLoading).toBe(false));
        expect(restricted.componentInstance.Summary.TotalPayments).toBe(0);
    });
});
