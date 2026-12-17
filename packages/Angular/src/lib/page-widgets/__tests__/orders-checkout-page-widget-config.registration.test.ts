import '@angular/compiler';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { describe, expect, it } from 'vitest';
import { MJGlobal } from '@memberjunction/global';
import { BaseAngularComponent } from '@memberjunction/ng-base-types';
import {
    LoadBizAppsOrdersClient,
    ORDERS_CHECKOUT_PAGE_WIDGET_CONFIG_CLASS,
    OrdersCheckoutPageWidgetConfigComponent,
} from '../../../public-api';

// Vitest runs from the repo root (root config; the package's `test` script passes `--root ../..`).
const PUBLIC_API = path.join(process.cwd(), 'packages/Angular/src/public-api.ts');

describe('Orders checkout page widget config — package wiring', () => {
    it('is exported from public-api.ts and registered by LoadBizAppsOrdersClient()', () => {
        LoadBizAppsOrdersClient();
        const reg = MJGlobal.Instance.ClassFactory.GetRegistration(BaseAngularComponent, ORDERS_CHECKOUT_PAGE_WIDGET_CONFIG_CLASS);
        expect(reg?.SubClass).toBe(OrdersCheckoutPageWidgetConfigComponent);
        const source = readFileSync(PUBLIC_API, 'utf8');
        expect(source).toContain("export * from './lib/page-widgets';");
        const loader = source.slice(source.indexOf('export function LoadBizAppsOrdersClient'));
        expect(loader).toContain('LoadOrdersCheckoutPageWidgetConfig();');
    });
});
