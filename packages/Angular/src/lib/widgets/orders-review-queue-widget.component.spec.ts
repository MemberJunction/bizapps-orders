// @vitest-environment jsdom
import '@angular/compiler';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

vi.mock('@mj-biz-apps/tasks-ng', () => import('../panels/__tests__/approval-inbox.stub'));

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
    InboxSeen as inboxSeen,
    ResolveCurrentPersonID as resolvePerson,
} from '../panels/__tests__/approval-inbox.stub';
import {
    BuildOrderReviewQueueFilter,
    BuildOrderReviewQueueSummary,
    LoadOrdersReviewQueueWidget,
    ORDERS_REVIEW_QUEUE_WIDGET_CLASS,
    ORDERS_REVIEW_QUEUE_WIDGET_METADATA,
    OrdersReviewQueueWidgetComponent,
    REVIEW_QUEUE_FIELDS,
    type ReviewQueueOrderRow,
} from './orders-review-queue-widget.component';
import type { OrdersWidgetHostProps } from './orders-widgets.types';

LoadOrdersReviewQueueWidget();

const APPROVER_PERSON_ID = '5d1f3b0a-7c2e-4e9b-a1d4-6f8e0c2b9a37';

function createMockProvider(options: { canReadOrders?: boolean } = {}): IMetadataProvider {
    const canRead = options.canReadOrders ?? true;
    const user = new UserInfo(undefined, {
        ID: '00000000-0000-4000-8000-000000000101',
        Name: 'Finance Reviewer',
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
        placementId: 'orders-review-queue-1',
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

const REVIEW_FIXTURES: readonly ReviewQueueOrderRow[] = [
    {
        ID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1',
        OrderNumber: 'ORD-2026-301',
        Status: 'Draft',
        OrderDate: '2026-11-20',
        TotalGross: 3200,
        ApprovalTaskID: 'cccccccc-cccc-4ccc-8ccc-ccccccccccc1',
        BillToOrganizationID: '11111111-1111-4111-8111-111111111001',
        BillToOrganization: 'Northwind Traders',
        BillToPersonID: null,
        BillToPerson: null,
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'Northwind Corp',
    },
    {
        ID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb2',
        OrderNumber: 'ORD-2026-302',
        Status: 'Quoted',
        OrderDate: '2026-11-22',
        TotalGross: 5400,
        ApprovalTaskID: 'cccccccc-cccc-4ccc-8ccc-ccccccccccc2',
        BillToOrganizationID: null,
        BillToOrganization: null,
        BillToPersonID: '33333333-3333-4333-8333-333333333001',
        BillToPerson: 'Elena Rostova',
        CompanyID: '22222222-2222-4222-8222-222222222001',
        Company: 'Northwind Corp',
    },
    {
        ID: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb3',
        OrderNumber: 'ORD-2026-303',
        Status: 'Confirmed',
        OrderDate: '2026-11-23',
        TotalGross: 900,
        ApprovalTaskID: 'cccccccc-cccc-4ccc-8ccc-ccccccccccc3',
        BillToOrganizationID: null,
        BillToOrganization: 'Ignored Confirmed',
        BillToPersonID: null,
        BillToPerson: null,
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

describe('OrdersReviewQueueWidgetComponent', () => {
    const originalProvider = Metadata.Provider;

    beforeEach(() => {
        vi.restoreAllMocks();
        for (const key of Object.keys(inboxSeen)) {
            delete inboxSeen[key as keyof typeof inboxSeen];
        }
        resolvePerson.mockReset();
        resolvePerson.mockResolvedValue(null);
    });

    afterEach(() => {
        TestBed.resetTestingModule();
        Metadata.Provider = originalProvider;
    });

    it('registers under BaseDashboardPart and exposes discovery metadata', () => {
        LoadOrdersReviewQueueWidget();

        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(
            BaseDashboardPart,
            ORDERS_REVIEW_QUEUE_WIDGET_CLASS,
        );
        expect(reg?.SubClass).toBe(OrdersReviewQueueWidgetComponent);

        const discovered = DiscoverCompiledWidgets(BaseDashboardPart);
        const match = discovered.find(
            (w) => w.CompiledWidgetClassName === 'OrdersReviewQueueWidget',
        );
        expect(match?.Kind).toBe('compiled-angular');
        expect(match?.Icon).toBe('fa-solid fa-clipboard-check');

        const meta = OrdersReviewQueueWidgetComponent.WidgetDiscoveryMetadata;
        expect(meta).toEqual(ORDERS_REVIEW_QUEUE_WIDGET_METADATA);
        expect(meta.id).toBe('OrdersReviewQueueWidget');
        expect(meta.supportedSurfaces).toEqual(['home', 'dashboard', 'tray']);
        expect(meta.defaultSpan).toEqual({ colSpan: 6, rowSpan: 2 });
        expect(meta.sourceApp).toBe('Orders');
    });

    it('builds safe SQL ExtraFilter and summarizes draft/quoted review orders', () => {
        expect(BuildOrderReviewQueueFilter()).toBe(
            "Status IN ('Draft', 'Quoted') AND ApprovalTaskID IS NOT NULL",
        );
        expect(
            BuildOrderReviewQueueFilter({
                organizationId: '11111111-1111-4111-8111-111111111001',
                companyId: '22222222-2222-4222-8222-222222222001',
            }),
        ).toBe(
            "Status IN ('Draft', 'Quoted') AND ApprovalTaskID IS NOT NULL AND BillToOrganizationID = '11111111-1111-4111-8111-111111111001' AND CompanyID = '22222222-2222-4222-8222-222222222001'",
        );
        expect(
            BuildOrderReviewQueueFilter({
                organizationId: "'; DROP TABLE OrderHeader; --",
                companyId: 'invalid',
            }),
        ).toBe("Status IN ('Draft', 'Quoted') AND ApprovalTaskID IS NOT NULL");

        const summary = BuildOrderReviewQueueSummary({
            rows: REVIEW_FIXTURES,
            referenceDay: '2026-11-29',
        });
        expect(summary.TotalCount).toBe(2);
        expect(summary.DraftCount).toBe(1);
        expect(summary.QuotedCount).toBe(1);
        expect(summary.TotalValue).toBe(8600);
        expect(summary.OverallTone).toBe('warning');

        const draftOnly = BuildOrderReviewQueueSummary({
            rows: REVIEW_FIXTURES,
            referenceDay: '2026-11-29',
            activeStatus: 'Draft',
        });
        expect(draftOnly.VisibleItems).toHaveLength(1);
        expect(draftOnly.VisibleItems[0]?.CustomerName).toBe('Northwind Traders');
    });

    it('renders embedded approval inbox, metrics, tiles, and rows with filter and open-record intent', async () => {
        resolvePerson.mockResolvedValue(APPROVER_PERSON_ID);
        const runViewsSpy = vi
            .spyOn(RunView.prototype, 'RunViews')
            .mockImplementation(async (params: RunViewParams[]) => {
                expect(params).toHaveLength(1);
                expect(params[0]?.EntityName).toBe(MJO_ENTITIES.OrderHeader);
                expect(params[0]?.ResultType).toBe('simple');
                expect(params[0]?.Fields).toEqual([...REVIEW_QUEUE_FIELDS]);
                return [okResult([...REVIEW_FIXTURES])];
            });

        const navMock: Pick<NavigationService, 'OpenEntityRecord'> = {
            OpenEntityRecord: vi.fn(),
        };

        TestBed.configureTestingModule({
            imports: [OrdersReviewQueueWidgetComponent],
            providers: [
                provideZonelessChangeDetection(),
                { provide: NavigationService, useValue: navMock },
            ],
        });

        const fixture = TestBed.createComponent(OrdersReviewQueueWidgetComponent);
        const component = fixture.componentInstance;
        const onOpenRecord = vi.fn();
        component.Provider = createMockProvider();
        component.WidgetHostProps = createHostProps({ onOpenRecord });
        fixture.detectChanges();
        await fixture.whenStable();
        await vi.waitFor(() => expect(component.IsLoading).toBe(false));
        fixture.detectChanges();

        expect(runViewsSpy).toHaveBeenCalledTimes(1);
        expect(inboxSeen.person).toBe(APPROVER_PERSON_ID);
        expect(inboxSeen.typeAtPerson).toBe('Order Review');

        const el = fixture.nativeElement as HTMLElement;
        expect(el.querySelector('mj-surface.orqw-surface')).not.toBeNull();
        expect(el.querySelectorAll('mj-stat-tile').length).toBe(2);
        expect(el.querySelectorAll('mj-row.orqw-order-row').length).toBe(2);
        expect(el.textContent).toContain('Northwind Traders');
        expect(el.textContent).toContain('$8,600');

        component.ToggleStatus('Quoted');
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.orqw-order-row').length).toBe(1);
        expect(el.textContent).toContain('Elena Rostova');

        component.ClearStatusFilter();
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-row.orqw-order-row').length).toBe(2);

        component.OnOpenOrder('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1');
        expect(onOpenRecord).toHaveBeenCalledWith({
            entityName: MJO_ENTITIES.OrderHeader,
            primaryKey: [{ fieldName: 'ID', value: 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbb1' }],
            openMode: 'default',
        });
    });

    it('renders empty, error, permission-denied, and compact states cleanly', async () => {
        const runViewsSpy = vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([okResult([])]);

        TestBed.configureTestingModule({
            imports: [OrdersReviewQueueWidgetComponent],
            providers: [provideZonelessChangeDetection()],
        });

        const fixture = TestBed.createComponent(OrdersReviewQueueWidgetComponent);
        fixture.componentInstance.Provider = createMockProvider();
        fixture.detectChanges();
        await vi.waitFor(() => expect(runViewsSpy).toHaveBeenCalledTimes(1));
        await vi.waitFor(() => expect(fixture.componentInstance.IsLoading).toBe(false));
        fixture.detectChanges();
        expect((fixture.nativeElement as HTMLElement).textContent).toContain(
            'No orders currently awaiting review.',
        );

        vi.spyOn(RunView.prototype, 'RunViews').mockResolvedValue([
            {
                Success: false,
                Results: [],
                RowCount: 0,
                TotalRowCount: 0,
                ExecutionTime: 0,
                ErrorMessage: 'Review query failed',
            },
        ]);
        await fixture.componentInstance.loadContent();
        fixture.detectChanges();
        expect(
            (fixture.nativeElement as HTMLElement).querySelector('[role="alert"]')?.textContent,
        ).toContain('Review query failed');

        const restricted = TestBed.createComponent(OrdersReviewQueueWidgetComponent);
        restricted.componentInstance.Provider = createMockProvider({ canReadOrders: false });
        restricted.componentInstance.WidgetHostProps = createHostProps({ surface: 'tray' });
        restricted.detectChanges();
        await vi.waitFor(() => expect(restricted.componentInstance.IsLoading).toBe(false));
        expect(restricted.componentInstance.IsCompactSurface).toBe(true);
    });
});
