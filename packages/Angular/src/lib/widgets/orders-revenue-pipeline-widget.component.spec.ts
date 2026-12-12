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
    BuildRevenuePipelineFilter,
    BuildRevenuePipelineSummary,
    ClassifyRevenuePipelineStage,
    LoadOrdersRevenuePipelineWidget,
    ORDERS_REVENUE_PIPELINE_WIDGET_CLASS,
    ORDERS_REVENUE_PIPELINE_WIDGET_METADATA,
    OrdersRevenuePipelineWidgetComponent,
    REVENUE_PIPELINE_FIELDS,
    type RevenuePipelineOrderRow,
} from './orders-revenue-pipeline-widget.component';
import type { OrdersWidgetHostProps } from './orders-widgets.types';

LoadOrdersRevenuePipelineWidget();

interface MockProviderOptions {
    canReadOrders?: boolean;
    includeEntityMetadata?: boolean;
}

function createMockProvider(options: MockProviderOptions = {}): IMetadataProvider {
    const canRead = options.canReadOrders ?? true;
    const includeEntityMetadata = options.includeEntityMetadata ?? true;
    const user = new UserInfo(undefined, { ID: '00000000-0000-4000-8000-000000000101', Name: 'Orders Manager' });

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

    const entities = includeEntityMetadata ? [orderEntity] : [];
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
        placementId: 'orders-revenue-pipeline-1',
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

function makeOrderRow(
    overrides: Partial<RevenuePipelineOrderRow> & { ID: string },
): RevenuePipelineOrderRow {
    return {
        OrderNumber: 'ORD-2026-100',
        Status: 'Confirmed',
        FulfillmentStatus: 'Pending',
        OrderDate: '2026-11-20',
        DueDate: '2026-12-20',
        NextDueDate: '2026-12-20',
        TotalGross: 1200,
        Balance: 1200,
        BillToOrganizationID: '11111111-1111-4111-8111-111111111001',
        BillToOrganization: 'Alpine Dairy Guild',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'International Cheese Federation',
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

const PIPELINE_FIXTURES: readonly RevenuePipelineOrderRow[] = [
    makeOrderRow({
        ID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1',
        OrderNumber: 'ORD-2026-201',
        Status: 'Confirmed',
        OrderDate: '2026-10-01',
        DueDate: '2026-11-01',
        NextDueDate: '2026-11-01',
        TotalGross: 4500,
        Balance: 3000,
        BillToOrganization: 'Cascadia Health Society',
    }),
    makeOrderRow({
        ID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa2',
        OrderNumber: 'ORD-2026-202',
        Status: 'Quoted',
        OrderDate: '2026-11-25',
        DueDate: null,
        NextDueDate: null,
        TotalGross: 2800,
        Balance: 2800,
        BillToOrganization: 'Northwind Cloud Platform',
    }),
    makeOrderRow({
        ID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa3',
        OrderNumber: 'ORD-2026-203',
        Status: 'Draft',
        OrderDate: '2026-11-28',
        DueDate: null,
        NextDueDate: null,
        TotalGross: 950,
        Balance: 950,
        BillToOrganization: null,
        BillToOrganizationID: null,
        BillToPersonID: '33333333-3333-4333-8333-333333333001',
        BillToPerson: 'Claire Dubois',
    }),
    makeOrderRow({
        ID: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa4',
        OrderNumber: 'ORD-2026-204',
        Status: 'Confirmed',
        OrderDate: '2026-11-18',
        DueDate: '2026-12-18',
        NextDueDate: '2026-12-18',
        TotalGross: 6200,
        Balance: 0,
        BillToOrganization: 'Meridian Credit Union',
    }),
];

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

describe('OrdersRevenuePipelineWidgetComponent', () => {
    const originalProvider = Metadata.Provider;

    beforeEach(() => {
        vi.restoreAllMocks();
    });

    afterEach(() => {
        TestBed.resetTestingModule();
        Metadata.Provider = originalProvider;
    });

    it('AC-1: registers under BaseDashboardPart and exports via public-api.ts + ClassFactory', () => {
        LoadOrdersRevenuePipelineWidget();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseDashboardPart,
            ORDERS_REVENUE_PIPELINE_WIDGET_CLASS,
        );
        expect(reg).toBeDefined();
        expect(reg?.SubClass).toBe(OrdersRevenuePipelineWidgetComponent);

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);
        const match = discovered.find(
            (w) => w.CompiledWidgetClassName === 'OrdersRevenuePipelineWidget',
        );
        expect(match).toBeDefined();
        expect(match?.Kind).toBe('compiled-angular');
        expect(match?.Icon).toBe('fa-solid fa-cart-shopping');
        expect(match?.SupportedSurfaces).toEqual(['home', 'dashboard', 'desktop-widget']);
    });

    it('AC-2: exposes exact WidgetDiscoveryMetadata values', () => {
        const meta = OrdersRevenuePipelineWidgetComponent.WidgetDiscoveryMetadata;
        expect(meta).toEqual(ORDERS_REVENUE_PIPELINE_WIDGET_METADATA);
        expect(meta.id).toBe('OrdersRevenuePipelineWidget');
        expect(meta.WidgetId).toBe('OrdersRevenuePipelineWidget');
        expect(meta.title).toBe('Orders Revenue Pipeline');
        expect(meta.Title).toBe('Orders Revenue Pipeline');
        expect(meta.description).toBeTruthy();
        expect(meta.category).toBe('Orders');
        expect(meta.icon).toBe('fa-solid fa-cart-shopping');
        expect(meta.Icon).toBe('fa-solid fa-cart-shopping');
        expect(meta.kind).toBe('compiled-angular');
        expect(meta.Kind).toBe('compiled-angular');
        expect(meta.classRegistrationKey).toBe('OrdersRevenuePipelineWidget');
        expect(meta.CompiledWidgetClassName).toBe('OrdersRevenuePipelineWidget');
        expect(meta.supportedSurfaces).toEqual(['home', 'dashboard', 'desktop-widget']);
        expect(meta.SupportedSurfaces).toEqual(['home', 'dashboard', 'desktop-widget']);
        expect(meta.defaultSizeClass).toBe('md');
        expect(meta.defaultSpan).toEqual({ colSpan: 6, rowSpan: 2 });
        expect(meta.sourceApp).toBe('Orders');
        expect(meta.Properties?.map((p) => p.name)).toEqual(['maxItems', 'companyId']);
    });

    it('builds safe SQL ExtraFilter and classifies stages accurately', () => {
        expect(BuildRevenuePipelineFilter()).toBe("Status <> 'Voided'");
        expect(
            BuildRevenuePipelineFilter({
                organizationId: '11111111-1111-4111-8111-111111111001',
                companyId: '22222222-2222-4222-8222-222222222001',
            }),
        ).toBe(
            "Status <> 'Voided' AND BillToOrganizationID = '11111111-1111-4111-8111-111111111001' AND CompanyID = '22222222-2222-4222-8222-222222222001'",
        );
        expect(
            BuildRevenuePipelineFilter({
                organizationId: "'; DROP TABLE OrderHeader; --",
                companyId: 'not-a-uuid',
            }),
        ).toBe("Status <> 'Voided'");

        expect(
            ClassifyRevenuePipelineStage(
                { Status: 'Draft', Balance: 500, DueDate: '2020-01-01', NextDueDate: '2020-01-01' },
                '2026-11-29',
            ),
        ).toBe('draft');
        expect(
            ClassifyRevenuePipelineStage(
                { Status: 'Quoted', Balance: 500, DueDate: '2020-01-01', NextDueDate: '2020-01-01' },
                '2026-11-29',
            ),
        ).toBe('quoted');
        expect(
            ClassifyRevenuePipelineStage(
                { Status: 'Confirmed', Balance: 500, DueDate: '2026-11-01', NextDueDate: '2026-11-01' },
                '2026-11-29',
            ),
        ).toBe('overdue');
        expect(
            ClassifyRevenuePipelineStage(
                { Status: 'Confirmed', Balance: 0, DueDate: '2026-11-01', NextDueDate: '2026-11-01' },
                '2026-11-29',
            ),
        ).toBe('confirmed');
    });

    it('summarizes pipeline revenue, stage totals, and stage filtering cleanly', () => {
        const summary = BuildRevenuePipelineSummary({
            rows: PIPELINE_FIXTURES,
            referenceDay: '2026-11-29',
            maxItems: 2,
        });

        expect(summary.TotalOrders).toBe(4);
        expect(summary.PipelineTotal).toBe(14450);
        expect(summary.OpenBalanceTotal).toBe(3000);
        expect(summary.OverdueTotal).toBe(3000);
        expect(summary.OverdueCount).toBe(1);
        expect(summary.HealthTone).toBe('error');
        expect(summary.VisibleItems).toHaveLength(2);
        // Overdue sorts first
        expect(summary.VisibleItems[0]?.OrderNumber).toBe('ORD-2026-201');
        expect(summary.VisibleItems[1]?.OrderNumber).toBe('ORD-2026-202');

        const quotedOnly = BuildRevenuePipelineSummary({
            rows: PIPELINE_FIXTURES,
            referenceDay: '2026-11-29',
            activeStage: 'quoted',
        });
        expect(quotedOnly.VisibleItems).toHaveLength(1);
        expect(quotedOnly.VisibleItems[0]?.CustomerName).toBe('Northwind Cloud Platform');
    });

    it('renders primitives, metrics, stages, and rows in DOM via batched simple RunViews', async () => {
        const runViewsSpy = vi
            .spyOn(RunView.prototype, 'RunViews')
            .mockImplementation(async (params: RunViewParams[]) => {
                expect(params).toHaveLength(1);
                expect(params[0]?.EntityName).toBe(MJO_ENTITIES.OrderHeader);
                expect(params[0]?.ResultType).toBe('simple');
                expect(params[0]?.Fields).toEqual([...REVENUE_PIPELINE_FIELDS]);
                return [okResult([...PIPELINE_FIXTURES])];
            });

        const navMock: Pick<NavigationService, 'OpenEntityRecord'> = {
            OpenEntityRecord: vi.fn(),
        };

        TestBed.configureTestingModule({
            imports: [OrdersRevenuePipelineWidgetComponent],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: navMock },
            ],
        });

        const fixture = TestBed.createComponent(OrdersRevenuePipelineWidgetComponent);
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
        expect(el.querySelector('mj-surface.orpw-surface')).not.toBeNull();
        expect(el.querySelectorAll('mj-card').length).toBeGreaterThanOrEqual(1);
        expect(el.querySelectorAll('mj-metric').length).toBeGreaterThanOrEqual(2);
        expect(el.querySelectorAll('mj-stat-tile').length).toBe(4);
        expect(el.querySelectorAll('mj-row.orpw-order-row').length).toBe(3);
        expect(el.querySelector('i.fa-solid.fa-cart-shopping')).not.toBeNull();
        expect(el.textContent).toContain('Orders Revenue Pipeline');
        expect(el.textContent).toContain('Cascadia Health Society');
        expect(el.textContent).toContain('$14,450');

        // Toggle stage filter to 'draft'
        component.ToggleStage('draft');
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.orpw-order-row').length).toBe(1);
        expect(el.textContent).toContain('Claire Dubois');

        // Clear filter
        component.ClearStageFilter();
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.orpw-order-row').length).toBe(3);

        // Upward open record intent
        component.OnOpenOrder('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1');
        expect(onOpenRecord).toHaveBeenCalledWith({
            entityName: MJO_ENTITIES.OrderHeader,
            primaryKey: [{ fieldName: 'ID', value: 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaa1' }],
            openMode: 'default',
        });
    });

    it('renders loading, empty, permission-denied, and error states cleanly', async () => {
        let resolveSlow: ((value: RunViewResult<RevenuePipelineOrderRow>[]) => void) | null = null;
        vi.spyOn(RunView.prototype, 'RunViews').mockImplementation(
            () =>
                new Promise<RunViewResult<RevenuePipelineOrderRow>[]>((resolve) => {
                    resolveSlow = resolve;
                }),
        );

        TestBed.configureTestingModule({
            imports: [OrdersRevenuePipelineWidgetComponent],
            providers: [provideZonelessChangeDetection()],
        });

        const fixture = TestBed.createComponent(OrdersRevenuePipelineWidgetComponent);
        fixture.componentInstance.Provider = createMockProvider();
        fixture.detectChanges();
        await vi.waitFor(() => expect(fixture.componentInstance.IsLoading).toBe(true));
        fixture.detectChanges();
        expect((fixture.nativeElement as HTMLElement).textContent).toContain(
            'Loading orders revenue pipeline…',
        );

        resolveSlow!([okResult([])]);
        await vi.waitFor(() => expect(fixture.componentInstance.IsLoading).toBe(false));
        fixture.detectChanges();
        expect((fixture.nativeElement as HTMLElement).textContent).toContain(
            'No active orders in pipeline.',
        );

        // Error state
        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([
            {
                Success: false,
                Results: [],
                RowCount: 0,
                TotalRowCount: 0,
                ExecutionTime: 0,
                ErrorMessage: 'Order header query failed',
            },
        ]);
        await fixture.componentInstance.loadContent();
        fixture.detectChanges();
        const errEl = fixture.nativeElement as HTMLElement;
        expect(errEl.querySelector('[role="alert"]')?.textContent).toContain(
            'Order header query failed',
        );

        // Permission gated
        const restrictedFixture = TestBed.createComponent(OrdersRevenuePipelineWidgetComponent);
        restrictedFixture.componentInstance.Provider = createMockProvider({ canReadOrders: false });
        restrictedFixture.detectChanges();
        await vi.waitFor(() => expect(restrictedFixture.componentInstance.IsLoading).toBe(false));
        restrictedFixture.detectChanges();
        expect((restrictedFixture.nativeElement as HTMLElement).textContent).toContain(
            'No active orders in pipeline.',
        );
    });

    it('adapts compact surface for desktop-widget and routes NavigationService fallback', () => {
        const navMock: Pick<NavigationService, 'OpenEntityRecord'> = {
            OpenEntityRecord: vi.fn(),
        };
        TestBed.configureTestingModule({
            imports: [OrdersRevenuePipelineWidgetComponent],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: navMock },
            ],
        });

        const fixture = TestBed.createComponent(OrdersRevenuePipelineWidgetComponent);
        const component = fixture.componentInstance;
        component.WidgetHostProps = createHostProps({
            surface: 'desktop-widget',
            sizeClass: 'md',
        });
        expect(component.IsCompactSurface).toBe(true);

        const standaloneFixture = TestBed.createComponent(OrdersRevenuePipelineWidgetComponent);
        standaloneFixture.componentInstance.OnOpenOrder('ord-standalone-1');
        expect(navMock.OpenEntityRecord).toHaveBeenCalledTimes(1);
    });
});
