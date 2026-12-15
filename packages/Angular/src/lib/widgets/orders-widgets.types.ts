import type { IMetadataProvider } from '@memberjunction/core';
import type {
    BaseDashboardPart,
    CompiledWidgetComponentInstance,
} from '@memberjunction/ng-dashboard-viewer';

/** Canonical MJ P13 WidgetHostProps derived from `CompiledWidgetComponentInstance` without cross-package re-exports. */
export type OrdersWidgetHostProps = NonNullable<CompiledWidgetComponentInstance['WidgetHostProps']>;
export type OrdersDashboardPanelConfig = NonNullable<BaseDashboardPart['Panel']>['config'];
export type OrdersWidgetSurface = OrdersWidgetHostProps['surface'];
export type OrdersWidgetSizeClass = OrdersWidgetHostProps['sizeClass'];
export type OrdersWidgetHostContext = OrdersWidgetHostProps['hostContext'];
export type OrdersWidgetJsonObject = Parameters<OrdersWidgetHostProps['onSaveUserSettings']>[0];
export type OrdersWidgetJsonValue = OrdersWidgetJsonObject[string];
export type OrdersWidgetSettingsSchema = NonNullable<OrdersWidgetHostProps['settingsSchema']>;
export type OrdersWidgetOpenRecordRequest = Parameters<OrdersWidgetHostProps['onOpenRecord']>[0];
export type OrdersWidgetInvokeActionRequest = Parameters<OrdersWidgetHostProps['onInvokeAction']>[0];
export type OrdersWidgetInvokeActionResult = Awaited<
    ReturnType<OrdersWidgetHostProps['onInvokeAction']>
>;
export type OrdersWidgetNotifyRequest = Parameters<OrdersWidgetHostProps['onNotify']>[0];

/** Source application identifier declared in Orders widget discovery metadata. */
export const ORDERS_WIDGET_SOURCE_APP = 'Orders' as const;

/** Built-in SVG icon slugs supported by `@memberjunction/ui-primitives-core` `mj-icon`. */
export type OrdersPrimitiveIcon =
    | 'circle'
    | 'check'
    | 'info'
    | 'alert-triangle'
    | 'arrow-up'
    | 'arrow-down'
    | 'minus'
    | 'chart-line'
    | 'activity'
    | 'user';

/** Semantic primitive tone values supported by `@memberjunction/ui-primitives-core`. */
export type OrdersPrimitiveTone = 'neutral' | 'success' | 'warning' | 'error' | 'info';

/** Compact span descriptor advertised by widget discovery metadata. */
export interface OrdersWidgetSpan {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    readonly colSpan: number;
    readonly rowSpan: number;
}

/** Clamps a numeric setting into an integer within `[min, max]`. */
export function ClampWidgetInteger(
    value: number | undefined,
    fallback: number,
    min: number,
    max: number,
): number {
    if (typeof value !== 'number' || !Number.isFinite(value)) {
        return fallback;
    }
    const floored = Math.floor(value);
    return Math.max(min, Math.min(floored, max));
}

/** Resolves a finite number or falls back to `0`. */
export function FiniteOrderNumber(value: number | null | undefined): number {
    return typeof value === 'number' && Number.isFinite(value) ? value : 0;
}

/** Checks whether the active provider user holds `CanRead` permission for `entityName`. */
export function CanReadOrdersEntity(provider: IMetadataProvider, entityName: string): boolean {
    const entities = Array.isArray(provider.Entities) ? provider.Entities : [];
    if (entities.length === 0) {
        return true;
    }
    const entityInfo =
        typeof provider.EntityByName === 'function'
            ? provider.EntityByName(entityName)
            : entities.find((e) => e.Name === entityName);
    if (!entityInfo) {
        return false;
    }
    if (typeof entityInfo.GetUserPermisions === 'function') {
        const perms = entityInfo.GetUserPermisions(provider.CurrentUser);
        if (perms && perms.CanRead === false) {
            return false;
        }
    }
    return true;
}

/** Reads a typed scalar prop from `Panel.config.props` when mounted via legacy dashboard panel config. */
export function ReadPanelConfigProp(
    panelConfig: OrdersDashboardPanelConfig | null | undefined,
    key: string,
): OrdersWidgetJsonValue | undefined {
    if (!panelConfig || typeof panelConfig !== 'object') {
        return undefined;
    }
    const props = Reflect.get(panelConfig, 'props');
    if (!props || typeof props !== 'object' || Array.isArray(props)) {
        return undefined;
    }
    const val = Reflect.get(props, key);
    if (
        val === null ||
        typeof val === 'string' ||
        typeof val === 'number' ||
        typeof val === 'boolean'
    ) {
        return val;
    }
    return undefined;
}

/** Resolves a numeric widget setting across host userSettings, panel props, and @Input fallback. */
export function ResolveNumericWidgetSetting(options: {
    key: string;
    hostUserSettings?: Readonly<OrdersWidgetJsonObject> | null;
    localUserSettings?: Readonly<OrdersWidgetJsonObject> | null;
    panelConfig?: OrdersDashboardPanelConfig | null;
    fallbackInput: number;
    defaultValue: number;
    min: number;
    max: number;
}): number {
    const candidates: Array<OrdersWidgetJsonValue | number | undefined> = [
        options.hostUserSettings?.[options.key],
        options.localUserSettings?.[options.key],
        ReadPanelConfigProp(options.panelConfig, options.key),
        options.fallbackInput,
    ];
    for (const candidate of candidates) {
        if (typeof candidate === 'number' && Number.isFinite(candidate)) {
            return ClampWidgetInteger(candidate, options.defaultValue, options.min, options.max);
        }
    }
    return ClampWidgetInteger(options.defaultValue, options.defaultValue, options.min, options.max);
}

/** Resolves a trimmed string widget setting across host userSettings, panel props, and @Input fallback. */
export function ResolveStringWidgetSetting(options: {
    key: string;
    hostUserSettings?: Readonly<OrdersWidgetJsonObject> | null;
    localUserSettings?: Readonly<OrdersWidgetJsonObject> | null;
    panelConfig?: OrdersDashboardPanelConfig | null;
    fallbackInput?: string | null;
}): string | null {
    const candidates: Array<OrdersWidgetJsonValue | string | null | undefined> = [
        options.hostUserSettings?.[options.key],
        options.localUserSettings?.[options.key],
        ReadPanelConfigProp(options.panelConfig, options.key),
        options.fallbackInput,
    ];
    for (const candidate of candidates) {
        if (typeof candidate === 'string') {
            const trimmed = candidate.trim();
            if (trimmed.length > 0) {
                return trimmed;
            }
        }
    }
    return null;
}

/** Formats the customer display name from an order's billing organization or person fields. */
export function FormatOrderCustomerName(order: {
    BillToOrganization?: string | null;
    BillToPerson?: string | null;
}): string {
    const org = order.BillToOrganization?.trim();
    if (org) return org;
    const person = order.BillToPerson?.trim();
    if (person) return person;
    return 'Direct Customer';
}
