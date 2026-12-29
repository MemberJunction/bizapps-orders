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
    BuildRecentOrdersFilter,
    BuildRecentOrdersSummary,
    LoadOrdersRecentOrdersWidget,
    ORDERS_RECENT_ORDERS_WIDGET_CLASS,
    ORDERS_RECENT_ORDERS_WIDGET_METADATA,
    OrdersRecentOrdersWidgetComponent,
    RECENT_ORDERS_FIELDS,
    type RecentOrderRow,
} from './orders-recent-orders-widget.component';
import type { OrdersWidgetHostProps } from './orders-widgets.types';

LoadOrdersRecentOrdersWidget();

function createMockProvider(options: { canReadOrders?: boolean } = {}): IMetadataProvider {
    const canRead = options.canReadOrders ?? true;
    const user = new UserInfo(undefined, {
        ID: '00000000-0000-4000-8000-000000000104',
        Name: 'Sales Ops',
    });
    const orderEntity = new EntityInfo({
        ID: 'E-ORDERS-HEADER',
        Name: MJO_ENTITIES.OrderHeader,
        SchemaName: '__mj_BizAppsOrders',
        BaseTable: 'OrderHeader',
        BaseView: 'vwOrderHeaders',
    });
    Object.defineProperty(orderEntity, 'GetUserPermisions', {
        value: () => ({ CanRead: canRead, CanCreate: false, CanUpdate: false, CanDelete: false }),
        configurable: true,
    });
    const entities = [orderEntity];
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
        placementId: 'orders-recent-orders-1',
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

const RECENT_FIXTURES: readonly RecentOrderRow[] = [
    {
        ID: '12121212-1212-4121-8121-121212121201',
        OrderNumber: 'ORD-2026-501',
        OrderType: 'Sale',
        Status: 'Confirmed',
        FulfillmentStatus: 'Fulfilled',
        OrderDate: '2026-11-29',
        DueDate: '2026-12-29',
        NextDueDate: '2026-12-29',
        TotalGross: 5000,
        AmountPaid: 5000,
        Balance: 0,
        BillToOrganizationID: '11111111-1111-4111-8111-111111111001',
        BillToOrganization: 'Adventure Works',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'Northwind Corp',
    },
    {
        ID: '12121212-1212-4121-8121-121212121202',
        OrderNumber: 'ORD-2026-502',
        OrderType: 'Sale',
        Status: 'Confirmed',
        FulfillmentStatus: 'Pending',
        OrderDate: '2026-11-28',
        DueDate: '2026-12-28',
        NextDueDate: '2026-12-28',
        TotalGross: 3000,
        AmountPaid: 1000,
        Balance: 2000,
        BillToOrganizationID: '11111111-1111-4111-8111-111111111002',
        BillToOrganization: 'Alpine Ski House',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'Northwind Corp',
    },
    {
        ID: '12121212-1212-4121-8121-121212121203',
        OrderNumber: 'ORD-2026-503',
        OrderType: 'Sale',
        Status: 'Draft',
        FulfillmentStatus: 'NotApplicable',
        OrderDate: '2026-11-27',
        DueDate: null,
        NextDueDate: null,
        TotalGross: 1200,
        AmountPaid: 0,
        Balance: 1200,
        BillToOrganizationID: null,
        BillToOrganization: null,
        BillToPersonID: '33333333-3333-4333-8333-333333333003',
        BillToPerson: 'Sora Takahashi',
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'Northwind Corp',
    },
];

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

describe('OrdersRecentOrdersWidgetComponent', () => {
    const originalProvider = Metadata.Provider;

    beforeEach(() => {
        vi.restoreAllMocks();
    });

    afterEach(() => {
        TestBed.resetTestingModule();
        Metadata.Provider = originalProvider;
    });

    it('registers under BaseDashboardPart and exposes discovery metadata', () => {
        LoadOrdersRecentOrdersWidget();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseDashboardPart,
            ORDERS_RECENT_ORDERS_WIDGET_CLASS,
        );
        expect(reg?.SubClass).toBe(OrdersRecentOrdersWidgetComponent);

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);
        const match = discovered.find(
            (w) => w.CompiledWidgetClassName === 'OrdersRecentOrdersWidget',
        );
        expect(match?.Kind).toBe('compiled-angular');
        expect(match?.Icon).toBe('fa-solid fa-clock-rotate-left');

        const meta = OrdersRecentOrdersWidgetComponent.WidgetDiscoveryMetadata;
        expect(meta).toEqual(ORDERS_RECENT_ORDERS_WIDGET_METADATA);
        expect(meta.supportedSurfaces).toEqual(['home', 'dashboard', 'desktop-widget']);
        expect(meta.defaultSpan).toEqual({ colSpan: 6, rowSpan: 2 });
        expect(meta.sourceApp).toBe('Orders');
    });

    it('builds safe SQL ExtraFilter and computes recent orders summary', () => {
        expect(BuildRecentOrdersFilter()).toBe("Status <> 'Voided'");
        expect(
            BuildRecentOrdersFilter({
                organizationId: '11111111-1111-4111-8111-111111111001',
                companyId: '22222222-2222-4222-8222-222222222001',
            }),
        ).toBe(
            "Status <> 'Voided' AND BillToOrganizationID = '11111111-1111-4111-8111-111111111001' AND CompanyID = '22222222-2222-4222-8222-222222222001'",
        );

        const summary = BuildRecentOrdersSummary({
            rows: RECENT_FIXTURES,
            referenceDay: '2026-11-29',
        });
        expect(summary.TotalCount).toBe(3);
        expect(summary.ConfirmedCount).toBe(2);
        expect(summary.DraftQuotedCount).toBe(1);
        expect(summary.OpenBalanceCount).toBe(1);
        expect(summary.TotalVolume).toBe(9200);
        expect(summary.CollectedTotal).toBe(6000);
        expect(summary.OverallTone).toBe('info');

        const openOnly = BuildRecentOrdersSummary({
            rows: RECENT_FIXTURES,
            activeFilter: 'open-balance',
        });
        expect(openOnly.VisibleItems).toHaveLength(1);
        expect(openOnly.VisibleItems[0]?.CustomerName).toBe('Alpine Ski House');
    });

    it('renders primitives, tiles, and rows with filter and open-record intent', async () => {
        const runViewsSpy = vi
            .spyOn(RunView.prototype, 'RunViews')
            .mockImplementation(async (params: RunViewParams[]) => {
                expect(params).toHaveLength(1);
                expect(params[0]?.EntityName).toBe(MJO_ENTITIES.OrderHeader);
                expect(params[0]?.ResultType).toBe('simple');
                expect(params[0]?.Fields).toEqual([...RECENT_ORDERS_FIELDS]);
                return [okResult([...RECENT_FIXTURES])];
            });

        const navMock: Pick<NavigationService, 'OpenEntityRecord'> = {
            OpenEntityRecord: vi.fn(),
        };

        TestBed.configureTestingModule({
            imports: [OrdersRecentOrdersWidgetComponent],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: navMock },
            ],
        });

        const fixture = TestBed.createComponent(OrdersRecentOrdersWidgetComponent);
        const component = fixture.componentInstance;
        const onOpenRecord = vi.fn();
        component.Provider = createMockProvider();
        component.WidgetHostProps = createHostProps({
            onOpenRecord,
            userSettings: { maxItems: 2 },
        });
        fixture.detectChanges();
        await fixture.whenStable();
        await vi.waitFor(() => expect(component.IsLoading).toBe(false));
        fixture.detectChanges();

        expect(runViewsSpy).toHaveBeenCalledTimes(1);
        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface.orow-surface')).not.toBeNull();
        expect(el.querySelectorAll('mj-stat-tile').length).toBe(4);
        expect(el.querySelectorAll('mj-row.orow-order-row').length).toBe(2);
        expect(el.textContent).toContain('Adventure Works');
        expect(el.textContent).toContain('$9,200');
        expect(el.textContent).toContain('$6,000');

        component.SetFilter('draft-quoted');
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.orow-order-row').length).toBe(1);
        expect(el.textContent).toContain('Sora Takahashi');

        component.SetFilter('all');
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.orow-order-row').length).toBe(2);

        component.OnOpenOrder('12121212-1212-4121-8121-121212121201');
        expect(onOpenRecord).toHaveBeenCalledWith({
            entityName: MJO_ENTITIES.OrderHeader,
            primaryKey: [{ fieldName: 'ID', value: '12121212-1212-4121-8121-121212121201' }],
            openMode: 'default',
        });
    });

    it('handles empty, error, permission-denied, and compact states cleanly', async () => {
        const runViewsSpy = vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([okResult([])]);

        TestBed.configureTestingModule({
            imports: [OrdersRecentOrdersWidgetComponent],
            providers: [provideZonelessChangeDetection()],
        });

        const fixture = TestBed.createComponent(OrdersRecentOrdersWidgetComponent);
        fixture.componentInstance.Provider = createMockProvider();
        fixture.detectChanges();
        await vi.waitFor(() => expect(runViewsSpy).toHaveBeenCalledTimes(1));
        await vi.waitFor(() => expect(fixture.componentInstance.IsLoading).toBe(false));
        fixture.detectChanges();
        expect((fixture.nativeElement as HTMLElement).textContent).toContain(
            'No recent orders found.',
        );

        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([
            {
                Success: false,
                Results: [],
                RowCount: 0,
                TotalRowCount: 0,
                ExecutionTime: 0,
                ErrorMessage: 'Recent orders query failed',
            },
        ]);
        await fixture.componentInstance.loadContent();
        fixture.detectChanges();
        expect(
            (fixture.nativeElement as HTMLElement).querySelector('[role="alert"]')?.textContent,
        ).toContain('Recent orders query failed');

        const restricted = TestBed.createComponent(OrdersRecentOrdersWidgetComponent);
        restricted.componentInstance.Provider = createMockProvider({ canReadOrders: false });
        restricted.componentInstance.WidgetHostProps = createHostProps({
            surface: 'desktop-widget',
        });
        restricted.detectChanges();
        await vi.waitFor(() => expect(restricted.componentInstance.IsLoading).toBe(false));
        expect(restricted.componentInstance.IsCompactSurface).toBe(true);
    });
});
