// @vitest-environment jsdom
import '@angular/compiler';
import { readdirSync, readFileSync, statSync } from 'node:fs';
import { join } from 'node:path';
import { provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { Metadata, type EntityInfo } from '@memberjunction/core';
import { Today, type mjBizAppsOrdersOrderHeaderEntity, type mjBizAppsOrdersPaymentHeaderEntity } from '@mj-biz-apps/orders-entities';

interface MockDashboardOrderRow {
    ID: string;
    OrderNumber: string;
    Status: mjBizAppsOrdersOrderHeaderEntity['Status'];
    FulfillmentStatus: mjBizAppsOrdersOrderHeaderEntity['FulfillmentStatus'];
    OrderDate: string;
    DueDate: string | null;
    NextDueDate?: string | null;
    TotalGross: number;
    Balance: number;
    BillToOrganizationID: string | null;
    BillToOrganization: string | null;
    BillToPersonID: string | null;
    BillToPerson: string | null;
}

interface MockOpenInstalmentRow {
    OrderHeaderID: string;
    DueDate: string | null;
    Balance: number;
}

interface MockPaymentRow {
    ID: string;
    Status: mjBizAppsOrdersPaymentHeaderEntity['Status'];
    Amount: number;
    ProcessingFeeAmount: number;
    PaymentType: string;
    PaymentDate: string;
}

const mocks = vi.hoisted(() => ({
    ordersResult: {
        Orders: [] as MockDashboardOrderRow[],
        Instalments: [] as MockOpenInstalmentRow[],
    },
    paymentsResult: [] as MockPaymentRow[],
}));

vi.mock('@mj-biz-apps/tasks-ng', () => import('../panels/__tests__/approval-inbox.stub'));
vi.mock('../data/orders-queries', async (importOriginal) => {
    const actual = await importOriginal<typeof import('../data/orders-queries')>();
    return {
        ...actual,
        GetDashboardOrdersAndInstalments: vi.fn(async () => mocks.ordersResult),
        GetPayments: vi.fn(async () => mocks.paymentsResult),
    };
});
vi.mock('../data/order-views', () => ({
    LoadOrdersWorkingView: vi.fn(async () => ({ ID: 'view-1', Name: 'Orders: Working', GridState: null })),
    NewPresetView: vi.fn(async (_entity: EntityInfo, name: string, whereClause: string) => ({
        ID: `preset-${name}`,
        Name: name,
        WhereClause: whereClause,
    })),
}));

import { MJOOrdersDashboardPageComponent } from './orders/orders-dashboard.page';
import { MJOPaymentsDashboardPageComponent } from './payments/payments-dashboard.page';
import { ResolveCurrentPersonID } from '../panels/__tests__/approval-inbox.stub';

const PAGES_DIR = import.meta.dirname;

function stripComments(source: string): string {
    return source.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
}

function extractCssBlocks(source: string): string {
    const blocks: string[] = [];
    for (const match of source.matchAll(/styles:\s*\[([\s\S]*?)\]\s*,?\s*\}\)/g)) {
        blocks.push(match[1]);
    }
    return blocks.join('\n').replace(/\/\*[\s\S]*?\*\//g, '');
}

function walkTsFiles(dir: string, out: string[] = []): string[] {
    for (const entry of readdirSync(dir)) {
        if (entry === '__tests__') continue;
        const full = join(dir, entry);
        if (statSync(full).isDirectory()) {
            walkTsFiles(full, out);
        } else if (entry.endsWith('.ts') && !entry.endsWith('.spec.ts') && !entry.endsWith('.test.ts')) {
            out.push(full);
        }
    }
    return out;
}

const originalProviderDescriptor = Object.getOwnPropertyDescriptor(Metadata, 'Provider');

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in shared worker
    }
});

beforeEach(() => {
    mocks.ordersResult = { Orders: [], Instalments: [] };
    mocks.paymentsResult = [];
    ResolveCurrentPersonID.mockReset();
    ResolveCurrentPersonID.mockResolvedValue(null);
    Object.defineProperty(Metadata, 'Provider', {
        configurable: true,
        get: () => ({ Entities: [] }),
    });
});

afterEach(() => {
    TestBed.resetTestingModule();
    if (originalProviderDescriptor) {
        Object.defineProperty(Metadata, 'Provider', originalProviderDescriptor);
    }
});

describe('Orders & Payments dashboard pages UI primitives composition', () => {
    it('renders MJOOrdersDashboardPageComponent empty state with mj-surface, mj-stat-tile, and mj-card', async () => {
        TestBed.configureTestingModule({
            imports: [MJOOrdersDashboardPageComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(MJOOrdersDashboardPageComponent);
        fixture.detectChanges();
        await fixture.whenStable();
        fixture.detectChanges();
        const el = fixture.nativeElement as HTMLElement;

        expect(el.querySelectorAll('mj-surface').length).toBeGreaterThanOrEqual(1);
        const tiles = el.querySelectorAll('mj-stat-tile');
        expect(tiles.length).toBe(4);
        expect(tiles[0]?.textContent).toContain('Open orders');
        expect(tiles[0]?.textContent).toContain('0');

        const cards = el.querySelectorAll('mj-card');
        expect(cards.length).toBe(7);
        expect(el.textContent).toContain('No open work items.');
        expect(el.textContent).toContain('No organization orders recorded.');
        expect(el.textContent).toContain('No customer orders recorded.');
        expect(el.textContent).toContain('No items need attention');
    });

    it('renders populated MJOOrdersDashboardPageComponent queues, leaderboards, aging, and fulfillment primitives', async () => {
        const today = Today();
        mocks.ordersResult = {
            Orders: [
                {
                    ID: 'ord-1',
                    OrderNumber: 'ORD-1001',
                    Status: 'Confirmed',
                    FulfillmentStatus: 'Pending',
                    OrderDate: today,
                    DueDate: '2020-01-01',
                    TotalGross: 500,
                    Balance: 500,
                    BillToOrganizationID: 'org-1',
                    BillToOrganization: 'Acme Corp',
                    BillToPersonID: null,
                    BillToPerson: null,
                },
                {
                    ID: 'ord-2',
                    OrderNumber: 'ORD-1002',
                    Status: 'Confirmed',
                    FulfillmentStatus: 'Fulfilled',
                    OrderDate: today,
                    DueDate: '2099-01-01',
                    TotalGross: 200,
                    Balance: -50,
                    BillToOrganizationID: null,
                    BillToOrganization: null,
                    BillToPersonID: 'per-1',
                    BillToPerson: 'Jane Doe',
                },
                {
                    ID: 'ord-3',
                    OrderNumber: 'ORD-1003',
                    Status: 'Draft',
                    FulfillmentStatus: 'Pending',
                    OrderDate: today,
                    DueDate: null,
                    TotalGross: 100,
                    Balance: 100,
                    BillToOrganizationID: 'org-1',
                    BillToOrganization: 'Acme Corp',
                    BillToPersonID: null,
                    BillToPerson: null,
                },
            ],
            Instalments: [],
        };

        TestBed.configureTestingModule({
            imports: [MJOOrdersDashboardPageComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const fixture = TestBed.createComponent(MJOOrdersDashboardPageComponent);
        fixture.detectChanges();
        await fixture.whenStable();
        fixture.detectChanges();
        const el = fixture.nativeElement as HTMLElement;

        const queueRows = el.querySelectorAll('mj-row.mjo-dash__queue');
        expect(queueRows.length).toBeGreaterThanOrEqual(3);
        expect(el.querySelector('mj-row.mjo-dash__queue mj-badge')).not.toBeNull();

        const leaderRows = el.querySelectorAll('mj-row.mjo-dash__leader-row');
        expect(leaderRows.length).toBe(2);
        expect(el.textContent).toContain('Acme Corp');
        expect(el.textContent).toContain('Jane Doe');

        const page = fixture.componentInstance;
        page.OnTabChange('aging');
        fixture.detectChanges();
        expect(el.querySelectorAll('mj-stat-tile').length).toBe(4);
        expect(el.querySelectorAll('mj-card').length).toBe(1);

        page.OnTabChange('fulfillment');
        fixture.detectChanges();
        expect(el.querySelector('mj-icon')).not.toBeNull();
    });

    it('renders MJOPaymentsDashboardPageComponent empty and populated states using UI primitives', async () => {
        TestBed.configureTestingModule({
            imports: [MJOPaymentsDashboardPageComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const emptyFixture = TestBed.createComponent(MJOPaymentsDashboardPageComponent);
        emptyFixture.detectChanges();
        await emptyFixture.whenStable();
        emptyFixture.detectChanges();
        const emptyEl = emptyFixture.nativeElement as HTMLElement;

        expect(emptyEl.querySelector('mj-surface')).not.toBeNull();
        expect(emptyEl.querySelectorAll('mj-stat-tile').length).toBe(4);
        expect(emptyEl.querySelectorAll('mj-card').length).toBe(5);
        expect(emptyEl.querySelectorAll('mj-row.mjo-pd__row').length).toBe(2);
        expect(emptyEl.querySelector('mj-icon')).not.toBeNull();
        expect(emptyEl.textContent).toContain('No payments yet.');

        TestBed.resetTestingModule();

        mocks.paymentsResult = [
            {
                ID: 'pay-1',
                Status: 'Captured',
                Amount: 400,
                ProcessingFeeAmount: 12,
                PaymentType: 'Credit Card',
                PaymentDate: Today(),
            },
            {
                ID: 'pay-2',
                Status: 'Pending',
                Amount: 150,
                ProcessingFeeAmount: 0,
                PaymentType: 'ACH',
                PaymentDate: Today(),
            },
        ];

        TestBed.configureTestingModule({
            imports: [MJOPaymentsDashboardPageComponent],
            providers: [provideZonelessChangeDetection()],
        });
        const populatedFixture = TestBed.createComponent(MJOPaymentsDashboardPageComponent);
        populatedFixture.detectChanges();
        await populatedFixture.whenStable();
        populatedFixture.detectChanges();
        const popEl = populatedFixture.nativeElement as HTMLElement;

        expect(popEl.textContent).toContain('$400');
        expect(popEl.textContent).toContain('$150');
        expect(popEl.textContent).toContain('$12.00');
        expect(popEl.textContent).toContain('3.00%');
    });

    it('enforces zero localStorage, FA6 Free Solid icons, and semantic tokens across pages', () => {
        for (const file of walkTsFiles(PAGES_DIR)) {
            const raw = readFileSync(file, 'utf8');
            const codeOnly = stripComments(raw);
            expect(codeOnly, `${file} must not access localStorage`).not.toMatch(/\blocalStorage\b/);
            expect(codeOnly, `${file} must use FA6 Free Solid icons only`).not.toMatch(
                /\bfa-(regular|brands|light|thin|duotone)\b/,
            );
        }

        for (const dashFile of [
            'orders/orders-dashboard.page.ts',
            'payments/payments-dashboard.page.ts',
        ]) {
            const raw = readFileSync(join(PAGES_DIR, dashFile), 'utf8');
            const code = stripComments(raw);
            const css = extractCssBlocks(raw);
            expect(raw).toContain("from '@memberjunction/ui-primitives-core/angular'");
            expect(code).not.toMatch(/:\s*any\b/);
            expect(code).not.toMatch(/\bas\s+any\b/);
            expect(code).not.toMatch(/<any>/);
            expect(code).not.toMatch(/\.\s*(Get|Set)\s*\(/);
            expect(css).not.toMatch(/#[0-9a-fA-F]{3,8}\b/);
            expect(css).not.toMatch(/\brgba?\s*\(/i);
        }
    });
});
