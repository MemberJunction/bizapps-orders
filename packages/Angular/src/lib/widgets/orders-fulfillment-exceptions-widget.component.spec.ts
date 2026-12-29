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
    BuildFulfillmentExceptionsLineFilter,
    BuildFulfillmentExceptionsOrderFilter,
    BuildFulfillmentExceptionsSummary,
    ClassifyFulfillmentException,
    FULFILLMENT_EXCEPTION_LINE_FIELDS,
    FULFILLMENT_EXCEPTION_ORDER_FIELDS,
    LoadOrdersFulfillmentExceptionsWidget,
    ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_CLASS,
    ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_METADATA,
    OrdersFulfillmentExceptionsWidgetComponent,
    type FulfillmentExceptionLineRow,
    type FulfillmentExceptionOrderRow,
} from './orders-fulfillment-exceptions-widget.component';
import type { OrdersWidgetHostProps } from './orders-widgets.types';

LoadOrdersFulfillmentExceptionsWidget();

interface MockProviderOptions {
    canReadOrders?: boolean;
    canReadLines?: boolean;
}

function createMockProvider(options: MockProviderOptions = {}): IMetadataProvider {
    const canReadOrders = options.canReadOrders ?? true;
    const canReadLines = options.canReadLines ?? true;
    const user = new UserInfo(undefined, {
        ID: '00000000-0000-4000-8000-000000000201',
        Name: 'Fulfillment Manager',
    });

    const orderEntity = new EntityInfo({
        ID: 'E-ORDERS-HEADER',
        Name: MJO_ENTITIES.OrderHeader,
        SchemaName: '__mj_BizAppsOrders',
        BaseTable: 'OrderHeader',
        BaseView: 'vwOrderHeaders',
    });
    Object.defineProperty(orderEntity, 'GetUserPermisions', {
        value: () => ({ CanRead: canReadOrders, CanCreate: false, CanUpdate: false, CanDelete: false }),
        configurable: true,
    });

    const lineEntity = new EntityInfo({
        ID: 'E-ORDERS-LINE',
        Name: MJO_ENTITIES.OrderLine,
        SchemaName: '__mj_BizAppsOrders',
        BaseTable: 'OrderLine',
        BaseView: 'vwOrderLines',
    });
    Object.defineProperty(lineEntity, 'GetUserPermisions', {
        value: () => ({ CanRead: canReadLines, CanCreate: false, CanUpdate: false, CanDelete: false }),
        configurable: true,
    });

    const entities = [orderEntity, lineEntity];
    const provider = Object.create(Metadata.Provider ?? Object.prototype) as IMetadataProvider;
    Object.defineProperty(provider, 'CurrentUser', {
        value: user,
        configurable: true,
    });
    Object.defineProperty(provider, 'Entities', {
        value: entities,
        configurable: true,
    });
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
        placementId: 'orders-fulfillment-exceptions-1',
        sizeClass: 'md',
        hostContext: {
            applicationName: 'Orders',
            isCompact: false,
        },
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

function daysAgoIso(days: number): string {
    const d = new Date();
    d.setUTCDate(d.getUTCDate() - days);
    return d.toISOString().slice(0, 10);
}

const EXCEPTION_ORDERS: readonly FulfillmentExceptionOrderRow[] = [
    {
        ID: 'BBBBBBBB-BBBB-4BBB-8BBB-BBBBBBBBBBB1',
        OrderNumber: 'ORD-2026-301',
        Status: 'Confirmed',
        FulfillmentStatus: 'Pending',
        OrderDate: daysAgoIso(12),
        RequestedDeliveryDate: daysAgoIso(2),
        BillToOrganizationID: '11111111-1111-4111-8111-111111111001',
        BillToOrganization: 'Alpine Dairy Guild',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'International Cheese Federation',
    },
    {
        ID: 'BBBBBBBB-BBBB-4BBB-8BBB-BBBBBBBBBBB2',
        OrderNumber: 'ORD-2026-302',
        Status: 'Confirmed',
        FulfillmentStatus: 'PartiallyFulfilled',
        OrderDate: daysAgoIso(2),
        RequestedDeliveryDate: null,
        BillToOrganizationID: null,
        BillToOrganization: null,
        BillToPersonID: '33333333-3333-4333-8333-333333333001',
        BillToPerson: 'Marcus Vance',
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'International Cheese Federation',
    },
    {
        ID: 'BBBBBBBB-BBBB-4BBB-8BBB-BBBBBBBBBBB3',
        OrderNumber: 'ORD-2026-303',
        Status: 'Confirmed',
        FulfillmentStatus: 'Returned',
        OrderDate: daysAgoIso(4),
        RequestedDeliveryDate: null,
        BillToOrganizationID: '11111111-1111-4111-8111-111111111002',
        BillToOrganization: 'Cascadia Health Society',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'International Cheese Federation',
    },
];

const EXCEPTION_LINES: readonly FulfillmentExceptionLineRow[] = [
    {
        ID: 'line-1',
        OrderHeaderID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
        LineNumber: 1,
        Product: 'Aged Gruyere Reserve Crate',
        Quantity: 4,
        FulfillmentStatus: 'Pending',
    },
    {
        ID: 'line-2',
        OrderHeaderID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
        LineNumber: 2,
        Product: 'Tasting Kit Box',
        Quantity: 2,
        FulfillmentStatus: 'Pending',
    },
    {
        ID: 'line-3',
        OrderHeaderID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
        LineNumber: 1,
        Product: 'Artisan Starter Pack',
        Quantity: 1,
        FulfillmentStatus: 'Pending',
    },
    {
        ID: 'line-4',
        OrderHeaderID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3',
        LineNumber: 1,
        Product: 'Summit Badge Lanyard Pack',
        Quantity: 10,
        FulfillmentStatus: 'Returned',
    },
];

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

describe('OrdersFulfillmentExceptionsWidgetComponent', () => {
    const originalProvider = Metadata.Provider;

    beforeEach(() => {
        vi.restoreAllMocks();
    });

    afterEach(() => {
        TestBed.resetTestingModule();
        Metadata.Provider = originalProvider;
    });

    it('AC-1: registers under BaseDashboardPart and appears in DiscoverCompiledWidgets', () => {
        LoadOrdersFulfillmentExceptionsWidget();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseDashboardPart,
            ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_CLASS,
        );
        expect(reg).toBeDefined();
        expect(reg?.SubClass).toBe(OrdersFulfillmentExceptionsWidgetComponent);

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);
        const match = discovered.find(
            (w) => w.CompiledWidgetClassName === 'OrdersFulfillmentExceptionsWidget',
        );
        expect(match).toBeDefined();
        expect(match?.Kind).toBe('compiled-angular');
        expect(match?.Icon).toBe('fa-solid fa-triangle-exclamation');
        expect(match?.SupportedSurfaces).toEqual(['home', 'dashboard', 'mobile', 'tray']);
    });

    it('AC-2: exposes exact WidgetDiscoveryMetadata values', () => {
        const meta = OrdersFulfillmentExceptionsWidgetComponent.WidgetDiscoveryMetadata;
        expect(meta).toEqual(ORDERS_FULFILLMENT_EXCEPTIONS_WIDGET_METADATA);
        expect(meta.id).toBe('OrdersFulfillmentExceptionsWidget');
        expect(meta.WidgetId).toBe('OrdersFulfillmentExceptionsWidget');
        expect(meta.title).toBe('Fulfillment Exceptions');
        expect(meta.Title).toBe('Fulfillment Exceptions');
        expect(meta.description).toBeTruthy();
        expect(meta.category).toBe('Orders');
        expect(meta.icon).toBe('fa-solid fa-triangle-exclamation');
        expect(meta.Icon).toBe('fa-solid fa-triangle-exclamation');
        expect(meta.kind).toBe('compiled-angular');
        expect(meta.Kind).toBe('compiled-angular');
        expect(meta.classRegistrationKey).toBe('OrdersFulfillmentExceptionsWidget');
        expect(meta.CompiledWidgetClassName).toBe('OrdersFulfillmentExceptionsWidget');
        expect(meta.supportedSurfaces).toEqual(['home', 'dashboard', 'mobile', 'tray']);
        expect(meta.SupportedSurfaces).toEqual(['home', 'dashboard', 'mobile', 'tray']);
        expect(meta.defaultSizeClass).toBe('sm');
        expect(meta.defaultSpan).toEqual({ colSpan: 4, rowSpan: 2 });
        expect(meta.sourceApp).toBe('Orders');
        expect(meta.Properties?.map((p) => p.name)).toEqual(['maxItems', 'slaDays', 'companyId']);
    });

    it('builds safe ExtraFilters and classifies delayed, pending, and returned orders', () => {
        expect(BuildFulfillmentExceptionsOrderFilter()).toBe(
            "Status = 'Confirmed' AND FulfillmentStatus IN ('Pending', 'PartiallyFulfilled', 'Returned')",
        );
        expect(
            BuildFulfillmentExceptionsOrderFilter({
                organizationId: '11111111-1111-4111-8111-111111111001',
                companyId: '22222222-2222-4222-8222-222222222001',
            }),
        ).toContain("BillToOrganizationID = '11111111-1111-4111-8111-111111111001'");

        expect(BuildFulfillmentExceptionsLineFilter()).toBe(
            "FulfillmentStatus IN ('Pending', 'Returned')",
        );
        expect(
            BuildFulfillmentExceptionsLineFilter({ companyId: "bad'id" }),
        ).toBe("FulfillmentStatus IN ('Pending', 'Returned')");

        expect(
            ClassifyFulfillmentException(
                {
                    FulfillmentStatus: 'Pending',
                    OrderDate: '2026-11-20',
                    RequestedDeliveryDate: '2026-11-25',
                },
                '2026-11-29',
                5,
            ).category,
        ).toBe('delayed');

        expect(
            ClassifyFulfillmentException(
                {
                    FulfillmentStatus: 'PartiallyFulfilled',
                    OrderDate: '2026-11-27',
                    RequestedDeliveryDate: null,
                },
                '2026-11-29',
                5,
            ).category,
        ).toBe('pending');

        expect(
            ClassifyFulfillmentException(
                {
                    FulfillmentStatus: 'Returned',
                    OrderDate: '2026-11-10',
                    RequestedDeliveryDate: '2026-11-12',
                },
                '2026-11-29',
                5,
            ).category,
        ).toBe('returned');
    });

    it('summarizes exceptions and aggregates line counts case-insensitively', () => {
        const summary = BuildFulfillmentExceptionsSummary({
            orders: EXCEPTION_ORDERS,
            lines: EXCEPTION_LINES,
            slaDays: 5,
            maxItems: 5,
        });

        expect(summary.TotalExceptions).toBe(3);
        expect(summary.DelayedCount).toBe(1);
        expect(summary.PendingCount).toBe(1);
        expect(summary.ReturnedCount).toBe(1);
        expect(summary.OpenLineCount).toBe(3);
        expect(summary.OverallTone).toBe('error');
        expect(summary.VisibleItems[0]?.OrderNumber).toBe('ORD-2026-301');
        expect(summary.VisibleItems[0]?.PendingLineCount).toBe(2);
        expect(summary.VisibleItems[0]?.PrimaryProduct).toBe('Aged Gruyere Reserve Crate');
        expect(summary.VisibleItems[1]?.CategoryLabel).toBe('Partial Ship');
        expect(summary.VisibleItems[2]?.CategoryLabel).toBe('Returned');
    });

    it('renders primitives in DOM via single batched RunViews request and handles category toggles', async () => {
        const runViewsSpy = vi
            .spyOn(RunView.prototype, 'RunViews')
            .mockImplementation(async (params: RunViewParams[]) => {
                expect(params).toHaveLength(2);
                expect(params[0]?.EntityName).toBe(MJO_ENTITIES.OrderHeader);
                expect(params[0]?.Fields).toEqual([...FULFILLMENT_EXCEPTION_ORDER_FIELDS]);
                expect(params[0]?.ResultType).toBe('simple');
                expect(params[1]?.EntityName).toBe(MJO_ENTITIES.OrderLine);
                expect(params[1]?.Fields).toEqual([...FULFILLMENT_EXCEPTION_LINE_FIELDS]);
                expect(params[1]?.ResultType).toBe('simple');
                return [okResult([...EXCEPTION_ORDERS]), okResult([...EXCEPTION_LINES])];
            });

        TestBed.configureTestingModule({
            imports: [OrdersFulfillmentExceptionsWidgetComponent],
            providers: [provideZonelessChangeDetection()],
        });

        const fixture = TestBed.createComponent(OrdersFulfillmentExceptionsWidgetComponent);
        const component = fixture.componentInstance;
        const onOpenRecord = vi.fn();
        component.Provider = createMockProvider();
        component.WidgetHostProps = createHostProps({
            onOpenRecord,
            userSettings: { maxItems: 4, slaDays: 5 },
        });
        fixture.detectChanges();
        await fixture.whenStable();
        await vi.waitFor(() => expect(component.IsLoading).toBe(false));
        fixture.detectChanges();

        expect(runViewsSpy).toHaveBeenCalledTimes(1);
        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface.ofew-surface')).not.toBeNull();
        expect(el.querySelectorAll('mj-card').length).toBeGreaterThanOrEqual(1);
        expect(el.querySelectorAll('mj-metric').length).toBeGreaterThanOrEqual(2);
        expect(el.querySelectorAll('mj-stat-tile').length).toBe(2);
        expect(el.querySelectorAll('mj-row.ofew-exception-row').length).toBe(3);
        expect(el.querySelector('i.fa-solid.fa-triangle-exclamation')).not.toBeNull();
        expect(el.textContent).toContain('Fulfillment Exceptions');
        expect(el.textContent).toContain('Alpine Dairy Guild');
        expect(el.textContent).toContain('Aged Gruyere Reserve Crate');

        // Filter delayed only
        component.ToggleCategory('delayed');
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.ofew-exception-row').length).toBe(1);
        expect(el.textContent).toContain('ORD-2026-301');

        // Clear filter
        component.ClearCategoryFilter();
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.ofew-exception-row').length).toBe(3);

        // Open record intent
        component.OnOpenOrder('BBBBBBBB-BBBB-4BBB-8BBB-BBBBBBBBBBB1');
        expect(onOpenRecord).toHaveBeenCalledWith({
            entityName: MJO_ENTITIES.OrderHeader,
            primaryKey: [{ fieldName: 'ID', value: 'BBBBBBBB-BBBB-4BBB-8BBB-BBBBBBBBBBB1' }],
            openMode: 'default',
        });
    });

    it('renders loading, empty, error, permission-gated, and compact mobile/tray states', async () => {
        let resolveSlow: ((value: RunViewResult<FulfillmentExceptionOrderRow>[]) => void) | null =
            null;
        vi.spyOn(RunView.prototype, 'RunViews').mockImplementation(
            () =>
                new Promise<RunViewResult<FulfillmentExceptionOrderRow>[]>((resolve) => {
                    resolveSlow = resolve;
                }),
        );

        const navMock: Pick<NavigationService, 'OpenEntityRecord'> = {
            OpenEntityRecord: vi.fn(),
        };

        TestBed.configureTestingModule({
            imports: [OrdersFulfillmentExceptionsWidgetComponent],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: navMock },
            ],
        });

        const fixture = TestBed.createComponent(OrdersFulfillmentExceptionsWidgetComponent);
        fixture.componentInstance.Provider = createMockProvider({ canReadLines: false });
        fixture.detectChanges();
        await vi.waitFor(() => expect(fixture.componentInstance.IsLoading).toBe(true));
        fixture.detectChanges();
        expect((fixture.nativeElement as HTMLElement).textContent).toContain(
            'Loading fulfillment exceptions…',
        );

        resolveSlow!([okResult([])]);
        await vi.waitFor(() => expect(fixture.componentInstance.IsLoading).toBe(false));
        fixture.detectChanges();
        expect((fixture.nativeElement as HTMLElement).textContent).toContain(
            'All physical orders fulfilled.',
        );

        // Error state
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([
            {
                Success: false,
                Results: [],
                RowCount: 0,
                TotalRowCount: 0,
                ExecutionTime: 0,
                ErrorMessage: 'Fulfillment view unavailable',
            },
        ]);
        await fixture.componentInstance.loadContent();
        fixture.detectChanges();
        expect((fixture.nativeElement as HTMLElement).querySelector('[role="alert"]')?.textContent).toContain(
            'Fulfillment view unavailable',
        );

        // Compact mobile & tray surfaces
        fixture.componentInstance.WidgetHostProps = createHostProps({
            surface: 'tray',
            sizeClass: 'md',
        });
        expect(fixture.componentInstance.IsCompactSurface).toBe(true);

        fixture.componentInstance.WidgetHostProps = createHostProps({
            surface: 'dashboard',
            sizeClass: 'md',
            hostContext: { isCompact: false },
        });
        expect(fixture.componentInstance.IsCompactSurface).toBe(false);

        const restrictedFixture = TestBed.createComponent(
            OrdersFulfillmentExceptionsWidgetComponent,
        );
        restrictedFixture.componentInstance.Provider = createMockProvider({ canReadOrders: false });
        restrictedFixture.detectChanges();
        await vi.waitFor(() =>
            expect(restrictedFixture.componentInstance.IsLoading).toBe(false),
        );
        restrictedFixture.detectChanges();
        expect((restrictedFixture.nativeElement as HTMLElement).textContent).toContain(
            'All physical orders fulfilled.',
        );

        // Standalone NavigationService fallback
        restrictedFixture.componentInstance.OnOpenOrder('ord-fulfill-fallback');
        expect(navMock.OpenEntityRecord).toHaveBeenCalledTimes(1);
    });
});
