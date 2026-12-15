import { ChangeDetectionStrategy, ChangeDetectorRef, Component, EventEmitter, OnInit, Output, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { MJODayBarsComponent, type MJODayBar } from '../../panels/day-bars.component';
import { BuildDayBars } from '../../panels/day-bars';
import { MJOBarListComponent, type MJOBarRow } from '../../panels/stat-tile.component';
import type { PrimitiveTone } from '@memberjunction/ui-primitives-core';
import {
    MJBadgeComponent,
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
    MJIconComponent,
    MJRowComponent,
    MJRowContentDirective,
    MJRowLeadingDirective,
    MJRowTrailingDirective,
    MJStatTileComponent,
    MJSurfaceBodyDirective,
    MJSurfaceComponent,
} from '@memberjunction/ui-primitives-core/angular';

import { DaysSince, FormatMoney, MJOMoneyPipe } from '../../panels/money-format';
import { AddOrderToAgingBuckets, EmptyAgingBuckets, GroupInstalmentsByOrder, NextDueDayOf, PastDueAmountOf, type MJOAgingBuckets } from '../../panels/aging-bar.component';
import { MJAlertComponent, MJEmptyStateComponent, MJTabNavComponent, type TabConfig, type MJAlertVariant } from '@memberjunction/ng-ui-components';
import { EntityViewerModule } from '@memberjunction/ng-entity-viewer';
import { CompositeKey, Metadata, type EntityInfo } from '@memberjunction/core';
import { type MJUserViewEntityExtended } from '@memberjunction/core-entities';
import { GetDashboardOrdersAndInstalments, type MJODashboardOrderRow, type MJOOpenInstalmentRow } from '../../data/orders-queries';
import { CREDITS_HELD_WHERE } from '../../data/credit-statuses';
import { OverdueFilter, Today, ToISODate } from '@mj-biz-apps/orders-entities';
import { NavigationService } from '@memberjunction/ng-shared';
import { MJO_COMMON_ENTITIES, MJO_ENTITIES } from '../../data/entity-names';
import { LoadOrdersWorkingView, NewPresetView } from '../../data/order-views';
import { MJOOrderReviewQueueComponent } from '../../panels/order-review-queue.component';

/**
 * The payload `mj-view-workspace` emits from `OpenRecordRequested`.
 *
 * The workspace declares this shape inline rather than exporting a named type, so it is restated
 * here instead of widening the handler to `any` — the compiler still checks the binding.
 */
type OpenRecordRequest = { entity: EntityInfo; record: Record<string, unknown> };

/** A customer (organization or individual) ranked by lifetime order spend. */
export interface MJOTopCustomerItem {
    ID?: string;
    Name: string;
    OrderCount: number;
    TotalGross: number;
    FormattedTotal: string;
}

/** A queue worth someone's attention, with where it leads. */
interface MJOQueue {
    Label: string;
    Note?: string;
    Count: number;
    Icon: string;
    Tone: 'neutral' | 'info' | 'warning' | 'error' | 'success' | 'violet';
    PageId: string;
    Preset?: string;
}

/** Something specific worth acting on, with the order it concerns. */
interface MJOAttentionItem {
    Order: MJODashboardOrderRow;
    Tone: MJAlertVariant;
    Icon: string;
    Headline: string;
    Detail: string;
}

/**
 * `mjo-orders-dashboard-page` — Option B: Tabbed Command Workspace.
 *
 * Provides a unified workspace with 3 tabs:
 * 1. Executive Overview & Action Queues
 * 2. Full-featured Orders Explorer (mj-view-workspace)
 * 3. Receivables & Aging Breakdown
 */
@Component({
    selector: 'mjo-orders-dashboard-page',
    standalone: true,
    changeDetection: ChangeDetectionStrategy.OnPush,
    imports: [
        CommonModule,
        MJTabNavComponent,
        EntityViewerModule,
        MJAlertComponent,
        MJEmptyStateComponent,
        MJOBarListComponent,
        MJODayBarsComponent,
        MJOOrderReviewQueueComponent,
        MJSurfaceComponent,
        MJSurfaceBodyDirective,
        MJCardComponent,
        MJCardHeaderDirective,
        MJCardBodyDirective,
        MJStatTileComponent,
        MJBadgeComponent,
        MJRowComponent,
        MJRowLeadingDirective,
        MJRowContentDirective,
        MJRowTrailingDirective,
        MJIconComponent,
    ],
    template: `
        <div class="mjo-dashboard-container">
            <div class="mjo-tab-container">
                <mj-tab-nav [Tabs]="Tabs" [ActiveKey]="ActiveTab" (TabChange)="OnTabChange($event)"></mj-tab-nav>
            </div>

            @if (ActiveTab === 'overview') {
                <mj-surface Level="base" [Frameless]="true" Padding="none" aria-label="Orders overview metrics">
                    <div mjSurfaceBody class="mj-stat-grid">
                        <mj-stat-tile
                            Label="Open orders"
                            IconName="activity"
                            IconTone="info"
                            Level="elevated"
                            Elevation="sm"
                            Size="md"
                            [Interactive]="true"
                            [Value]="OpenCountDisplay"
                            [BadgeText]="OpenValueDisplay"
                            BadgeTone="info"
                            BadgeVariant="subtle"
                            (AfterActivate)="OpenExplorerPreset('all')" />

                        <mj-stat-tile
                            Label="Open balance"
                            IconName="chart-line"
                            IconTone="info"
                            Level="elevated"
                            Elevation="sm"
                            Size="md"
                            [Interactive]="true"
                            [Value]="OpenBalanceDisplay"
                            BadgeText="Unpaid balance"
                            BadgeTone="neutral"
                            BadgeVariant="outline"
                            (AfterActivate)="OpenExplorerPreset('unpaid')" />

                        <mj-stat-tile
                            Label="Overdue"
                            IconName="alert-triangle"
                            IconTone="error"
                            Tone="error"
                            Level="elevated"
                            Elevation="sm"
                            Size="md"
                            [Interactive]="true"
                            [Value]="OverdueValueDisplay"
                            [BadgeText]="OverdueDetail"
                            BadgeTone="error"
                            BadgeVariant="subtle"
                            (AfterActivate)="OpenExplorerPreset('overdue')" />

                        <mj-stat-tile
                            Label="Credits held"
                            IconName="check"
                            IconTone="success"
                            Level="elevated"
                            Elevation="sm"
                            Size="md"
                            [Interactive]="true"
                            [Value]="CreditsDisplay"
                            BadgeText="Available to apply"
                            BadgeTone="success"
                            BadgeVariant="subtle"
                            (AfterActivate)="OpenExplorerPreset('credits')" />
                    </div>
                </mj-surface>

                <!-- Order Review tasks waiting on the signed-in user (bc-aidp-next-golive#442). -->
                <mjo-order-review-queue />

                <div class="mjo-dash__split">
                    <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                        <div mjCardHeader class="mj-card-head">
                            <i class="fa-solid fa-list-check" aria-hidden="true"></i>
                            <h3>Work queues</h3>
                        </div>
                        <div mjCardBody class="mj-card-pad mjo-dash__queues">
                            @for (queue of Queues; track queue.Label) {
                                <mj-row
                                    Density="md"
                                    [Interactive]="true"
                                    class="mjo-dash__queue"
                                    (AfterSelect)="goQueue(queue)">
                                    <span mjRowLeading class="mjo-dash__icon" [class]="'mjo-tone-' + queue.Tone">
                                        <i [class]="queue.Icon" aria-hidden="true"></i>
                                    </span>
                                    <span mjRowContent class="mjo-dash__queue-body">
                                        <span class="mjo-dash__queue-label">{{ queue.Label }}</span>
                                        @if (queue.Note) {
                                            <span class="small muted mjo-dash__queue-note">{{ queue.Note }}</span>
                                        }
                                    </span>
                                    <span mjRowTrailing class="mjo-dash__queue-trailing">
                                        <mj-badge [Tone]="queueBadgeTone(queue.Tone)" Variant="subtle" Size="xs" Pill>
                                            {{ queue.Count }}
                                        </mj-badge>
                                        <i class="fa-solid fa-chevron-right muted tiny" aria-hidden="true"></i>
                                    </span>
                                </mj-row>
                            } @empty {
                                <div class="small muted">No open work items.</div>
                            }
                        </div>
                    </mj-card>

                    <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                        <div mjCardHeader class="mj-card-head">
                            <i class="fa-solid fa-chart-simple" aria-hidden="true"></i>
                            <h3>Orders per day</h3>
                            <span class="right">
                                <mj-badge Tone="neutral" Variant="subtle" Size="xs">last 7 days</mj-badge>
                            </span>
                        </div>
                        <div mjCardBody class="mj-card-pad">
                            <mjo-day-bars [Bars]="OrdersPerDay" Unit="orders" />
                        </div>
                    </mj-card>

                    <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                        <div mjCardHeader class="mj-card-head">
                            <i class="fa-solid fa-layer-group" aria-hidden="true"></i>
                            <h3>Orders by status</h3>
                        </div>
                        <div mjCardBody class="mj-card-pad">
                            <mjo-bar-list [Rows]="StatusMix" EmptyText="No orders yet." />
                        </div>
                    </mj-card>
                </div>

                <div class="mjo-dash__split mjo-dash__split--two">
                    <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                        <div mjCardHeader class="mj-card-head">
                            <i class="fa-solid fa-building" aria-hidden="true"></i>
                            <h3>Top organization customers</h3>
                            <span class="right">
                                <mj-badge Tone="neutral" Variant="subtle" Size="xs">by order total</mj-badge>
                            </span>
                        </div>
                        <div mjCardBody class="mj-card-pad mjo-dash__leaderboard">
                            @for (org of TopOrganizations; track (org.ID ?? org.Name); let idx = $index) {
                                <mj-row
                                    Density="md"
                                    [Interactive]="true"
                                    class="mjo-dash__leader-row"
                                    (AfterSelect)="OnCustomerClick('Organization', org.ID)">
                                    <span mjRowLeading class="mjo-dash__rank" [class.is-top]="idx === 0">
                                        {{ idx + 1 }}
                                    </span>
                                    <div mjRowContent class="mjo-dash__leader-info">
                                        <span class="mjo-dash__leader-name" [title]="org.Name">{{ org.Name }}</span>
                                        <span class="small muted">{{ org.OrderCount }} order{{ org.OrderCount === 1 ? '' : 's' }}</span>
                                    </div>
                                    <span mjRowTrailing class="mjo-dash__leader-trailing">
                                        <b class="mj-num mjo-dash__leader-amount">{{ org.FormattedTotal }}</b>
                                        <i class="fa-solid fa-chevron-right muted tiny" aria-hidden="true"></i>
                                    </span>
                                </mj-row>
                            } @empty {
                                <div class="small muted">No organization orders recorded.</div>
                            }
                        </div>
                    </mj-card>

                    <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                        <div mjCardHeader class="mj-card-head">
                            <i class="fa-solid fa-users" aria-hidden="true"></i>
                            <h3>Top individual customers</h3>
                            <span class="right">
                                <mj-badge Tone="neutral" Variant="subtle" Size="xs">by order total</mj-badge>
                            </span>
                        </div>
                        <div mjCardBody class="mj-card-pad mjo-dash__leaderboard">
                            @for (person of TopPeople; track (person.ID ?? person.Name); let idx = $index) {
                                <mj-row
                                    Density="md"
                                    [Interactive]="true"
                                    class="mjo-dash__leader-row"
                                    (AfterSelect)="OnCustomerClick('Person', person.ID)">
                                    <span mjRowLeading class="mjo-dash__rank" [class.is-top]="idx === 0">
                                        {{ idx + 1 }}
                                    </span>
                                    <div mjRowContent class="mjo-dash__leader-info">
                                        <span class="mjo-dash__leader-name" [title]="person.Name">{{ person.Name }}</span>
                                        <span class="small muted">{{ person.OrderCount }} order{{ person.OrderCount === 1 ? '' : 's' }}</span>
                                    </div>
                                    <span mjRowTrailing class="mjo-dash__leader-trailing">
                                        <b class="mj-num mjo-dash__leader-amount">{{ person.FormattedTotal }}</b>
                                        <i class="fa-solid fa-chevron-right muted tiny" aria-hidden="true"></i>
                                    </span>
                                </mj-row>
                            } @empty {
                                <div class="small muted">No customer orders recorded.</div>
                            }
                        </div>
                    </mj-card>
                </div>

                <div class="mjo-dash__split mjo-dash__split--wide">
                    <mj-card class="mjo-dash__viewer-card" Level="elevated" Elevation="sm" Padding="none" Gap="none">
                        <div mjCardHeader class="mj-card-head">
                            <i class="fa-solid fa-table-list" aria-hidden="true"></i>
                            <h3>Active Orders</h3>
                            <span class="right">
                                <a href="#" class="small" (click)="OnTabChange('explorer', $event)">Open in Orders Explorer</a>
                            </span>
                        </div>
                        <div mjCardBody class="mjo-dash__viewer-host">
                            @if (ViewError) {
                                <mj-alert Variant="error" Icon="fa-solid fa-triangle-exclamation" role="alert">{{ ViewError }}</mj-alert>
                            } @else if (OrderEntityInfo && WorkingView) {
                                <mj-view-workspace
                                    [Entity]="OrderEntityInfo"
                                    [SelectedView]="WorkingView"
                                    [AutoSaveView]="true"
                                    (OpenRecordRequested)="OnRecordOpened($event)"
                                    (CreateNewRecordRequested)="RecordCreateRequested.emit($event.Name)">
                                </mj-view-workspace>
                            } @else {
                                <div class="small muted" style="padding: 24px;">Loading order metadata...</div>
                            }
                        </div>
                    </mj-card>

                    <mj-card Level="elevated" Elevation="sm" Padding="none" Gap="none">
                        <div mjCardHeader class="mj-card-head">
                            <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                            <h3>Attention needed</h3>
                        </div>
                        <div mjCardBody class="mj-card-pad">
                            @for (item of WorthALook; track item.Order.ID) {
                                <mj-alert [Variant]="item.Tone" [Icon]="item.Icon" Role="note">
                                    <strong>{{ item.Headline }}</strong>
                                    {{ item.Detail }}
                                    <a href="#" class="small" (click)="openFrom($event, item.Order)">Open order</a>
                                </mj-alert>
                            } @empty {
                                <mj-empty-state
                                    Icon="fa-solid fa-circle-check"
                                    Title="No items need attention"
                                    Size="compact" />
                            }
                        </div>
                    </mj-card>
                </div>
            } @else if (ActiveTab === 'explorer') {
                <div class="mjo-explorer-wrapper">
                    @if (ViewError) {
                        <mj-alert Variant="error" Icon="fa-solid fa-triangle-exclamation" role="alert">{{ ViewError }}</mj-alert>
                    } @else if (OrderEntityInfo && WorkingView) {
                        <mj-view-workspace
                            [Entity]="OrderEntityInfo"
                            [SelectedView]="ExplorerView ?? WorkingView"
                            [AutoSaveView]="true"
                            (OpenRecordRequested)="OnRecordOpened($event)"
                            (CreateNewRecordRequested)="RecordCreateRequested.emit($event.Name)">
                        </mj-view-workspace>
                    } @else {
                        <div class="small muted" style="padding: 24px;">Loading order metadata...</div>
                    }
                </div>
            } @else if (ActiveTab === 'fulfillment') {
                <div class="mjo-fulfillment-pane">
                    <p class="mjo-note mjo-fq__note">
                        <mj-icon Name="info" Size="xs" Tone="info" [Decorative]="true" />
                        Order lines waiting to ship. Marking a line fulfilled updates shipping status only. It does not change the order's accounting.
                    </p>
                    <div class="mjo-explorer-wrapper">
                        @if (OrderLineEntityInfo && FulfillmentQueueView) {
                            <mj-view-workspace
                                [Entity]="OrderLineEntityInfo"
                                [SelectedView]="FulfillmentQueueView"
                                [AutoSaveView]="true"
                                (OpenRecordRequested)="OnRecordOpened($event)"
                                (CreateNewRecordRequested)="OnFulfillmentNew()">
                            </mj-view-workspace>
                        } @else {
                            <div class="small muted" style="padding: 24px;">Loading fulfillment queue...</div>
                        }
                    </div>
                </div>
            } @else if (ActiveTab === 'aging') {
                <div class="mjo-aging-pane">
                    <mj-surface Level="base" [Frameless]="true" Padding="none" aria-label="Receivables aging metrics">
                        <div mjSurfaceBody class="mj-stat-grid">
                            <mj-stat-tile
                                Label="Current"
                                IconName="check"
                                IconTone="success"
                                Level="elevated"
                                Elevation="sm"
                                Size="md"
                                [Value]="AgingCurrentDisplay"
                                BadgeText="Not yet due"
                                BadgeTone="success"
                                BadgeVariant="subtle" />
                            <mj-stat-tile
                                Label="1–30 days"
                                IconName="info"
                                IconTone="info"
                                Level="elevated"
                                Elevation="sm"
                                Size="md"
                                [Value]="Aging1To30Display"
                                BadgeText="First reminder"
                                BadgeTone="info"
                                BadgeVariant="subtle" />
                            <mj-stat-tile
                                Label="31–60 days"
                                IconName="alert-triangle"
                                IconTone="warning"
                                Tone="warning"
                                Level="elevated"
                                Elevation="sm"
                                Size="md"
                                [Value]="Aging31To60Display"
                                BadgeText="Second reminder"
                                BadgeTone="warning"
                                BadgeVariant="subtle" />
                            <mj-stat-tile
                                Label="61+ days"
                                IconName="alert-triangle"
                                IconTone="error"
                                Tone="error"
                                Level="elevated"
                                Elevation="sm"
                                Size="md"
                                [Value]="Aging61PlusDisplay"
                                BadgeText="At risk"
                                BadgeTone="error"
                                BadgeVariant="subtle" />
                        </div>
                    </mj-surface>

                    <div class="mjo-dash__split mjo-dash__split--wide" style="margin-top: var(--mj-space-6);">
                        <mj-card class="mjo-dash__viewer-card" style="grid-column: 1 / -1; height: 600px;" Level="elevated" Elevation="sm" Padding="none" Gap="none">
                            <div mjCardHeader class="mj-card-head">
                                <i class="fa-solid fa-hourglass-half" aria-hidden="true"></i>
                                <h3>Overdue Collections Worklist</h3>
                                <span class="right">
                                    <a href="#" class="small" (click)="OpenExplorerPreset('overdue', $event)">Open in Orders Explorer</a>
                                </span>
                            </div>
                            <div mjCardBody class="mjo-dash__viewer-host" style="min-height: 520px;">
                                @if (ViewError) {
                                    <mj-alert Variant="error" Icon="fa-solid fa-triangle-exclamation" role="alert">{{ ViewError }}</mj-alert>
                                } @else if (OrderEntityInfo && AgingOverdueView) {
                                    <mj-view-workspace
                                        [Entity]="OrderEntityInfo"
                                        [SelectedView]="AgingOverdueView"
                                        [AutoSaveView]="true"
                                        (OpenRecordRequested)="OnRecordOpened($event)"
                                        (CreateNewRecordRequested)="RecordCreateRequested.emit($event.Name)">
                                    </mj-view-workspace>
                                } @else {
                                    <div class="small muted" style="padding: 24px;">Loading order metadata...</div>
                                }
                            </div>
                        </mj-card>
                    </div>
                </div>
            }
        </div>
    `,
    styles: [
        `
            :host {
                display: flex;
                flex-direction: column;
                height: 100%;
                width: 100%;
                min-height: 0;
                overflow: hidden;
            }
            .mjo-dashboard-container {
                display: flex;
                flex-direction: column;
                height: 100%;
                width: 100%;
                min-height: 0;
                overflow-y: auto;
                padding: var(--mj-space-6);
                box-sizing: border-box;
                gap: var(--mj-space-4);
            }
            .mjo-tab-container {
                flex-shrink: 0;
                margin-bottom: var(--mj-space-2);
            }
            .mjo-explorer-wrapper {
                flex: 1 1 auto;
                min-height: 600px;
                height: 100%;
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md);
                overflow: hidden;
                display: flex;
                flex-direction: column;
            }
            .mjo-fulfillment-pane {
                flex: 1 1 auto;
                height: 100%;
                display: flex;
                flex-direction: column;
                min-height: 600px;
                gap: var(--mj-space-4);
            }
            .mjo-dash__viewer-card {
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md);
                overflow: hidden;
                display: flex;
                flex-direction: column;
                height: 560px;
                min-height: 480px;
            }
            .mjo-dash__viewer-host {
                flex: 1 1 auto;
                height: 100%;
                min-height: 400px;
                display: flex;
                flex-direction: column;
            }
            mj-view-workspace {
                display: flex;
                flex-direction: column;
                flex: 1 1 auto;
                height: 100%;
                min-height: 350px;
                width: 100%;
            }
            .mjo-aging-pane {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-4);
            }
            .mjo-dash__split--wide {
                grid-template-columns: minmax(0, 1.6fr) minmax(0, 1fr);
                margin-top: var(--mj-space-4);
            }
            .mjo-dash__split--two {
                grid-template-columns: repeat(2, minmax(0, 1fr));
                margin-top: var(--mj-space-4);
            }
            .mjo-dash__split {
                display: grid;
                grid-template-columns: minmax(0, 1.3fr) minmax(0, 1fr) minmax(0, 1fr);
                gap: var(--mj-space-4);
                margin-top: var(--mj-space-6);
            }
            .mjo-dash__leaderboard {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2);
            }
            .mjo-dash__leader-row {
                display: flex;
                align-items: center;
                gap: var(--mj-space-3);
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-md);
                cursor: pointer;
                transition: background-color 150ms ease;
            }
            .mjo-dash__leader-row:hover {
                background: var(--mj-bg-surface-hover);
            }
            .mjo-dash__rank {
                width: 24px;
                height: 24px;
                border-radius: 50%;
                background: var(--mj-bg-surface-card);
                color: var(--mj-text-muted);
                font-size: 12px;
                font-weight: var(--mj-font-bold, 600);
                display: flex;
                align-items: center;
                justify-content: center;
                flex-shrink: 0;
            }
            .mjo-dash__rank.is-top {
                background: var(--mj-status-info-bg);
                color: var(--mj-status-info-text);
            }
            .mjo-dash__leader-info {
                flex: 1;
                min-width: 0;
                display: flex;
                flex-direction: column;
                gap: 2px;
            }
            .mjo-dash__leader-name {
                font-weight: var(--mj-font-medium, 500);
                color: var(--mj-text-primary, inherit);
                white-space: nowrap;
                overflow: hidden;
                text-overflow: ellipsis;
            }
            .mjo-dash__leader-row:hover .mjo-dash__leader-name {
                color: var(--mj-brand-primary);
            }
            .mjo-dash__leader-trailing,
            .mjo-dash__queue-trailing {
                display: inline-flex;
                align-items: center;
                gap: var(--mj-space-2);
                flex-shrink: 0;
            }
            .mjo-dash__leader-amount {
                font-size: 14px;
                font-weight: var(--mj-font-semibold, 600);
                flex-shrink: 0;
            }
            .mjo-dash__queue {
                display: flex;
                align-items: center;
                gap: var(--mj-space-3);
                border-bottom: 1px solid var(--mj-border-subtle);
                color: inherit;
                cursor: pointer;
            }
            .mjo-dash__queue:last-child {
                border-bottom: none;
            }
            .mjo-dash__queue:hover .mjo-dash__queue-label {
                color: var(--mj-brand-primary);
            }
            .mjo-dash__icon {
                width: 32px;
                height: 32px;
                border-radius: var(--mj-radius-md);
                flex: none;
                display: flex;
                align-items: center;
                justify-content: center;
                font-size: 13px;
            }
            .mjo-tone-neutral { background: var(--mj-bg-surface-sunken); color: var(--mj-text-secondary); }
            .mjo-tone-info    { background: var(--mj-status-info-bg);    color: var(--mj-status-info-text); }
            .mjo-tone-warning { background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); }
            .mjo-tone-error   { background: var(--mj-status-error-bg);   color: var(--mj-status-error-text); }
            .mjo-tone-success { background: var(--mj-status-success-bg); color: var(--mj-status-success-text); }
            .mjo-tone-violet  { background: color-mix(in srgb, var(--mj-color-violet-600) 12%, var(--mj-bg-surface));  color: var(--mj-color-violet-700); }
            .mjo-dash__queue-body { flex: 1; min-width: 0; }
            .mjo-dash__queue-label { font-weight: var(--mj-font-medium); }
            .mjo-dash__queue-note { display: block; }
            .mjo-dash__count { font-size: 16px; }

            @media (max-width: 1200px) {
                .mjo-dash__split { grid-template-columns: repeat(2, minmax(0, 1fr)); }
            }
            @media (max-width: 1000px) {
                .mjo-dash__split,
                .mjo-dash__split--two,
                .mjo-dash__split--wide { grid-template-columns: 1fr; }
            }
            @media (max-width: 760px) {
                .mjo-dashboard-container {
                    padding: var(--mj-space-4);
                }
            }
        `,
    ],
})
export class MJOOrdersDashboardPageComponent implements OnInit {
    private readonly cdr = inject(ChangeDetectorRef);
    private readonly navigationService = inject(NavigationService, { optional: true });

    @Output() NavigateRequested = new EventEmitter<string>();
    /** The grid's New button: the section opens a blank form for this entity. */
    @Output() RecordCreateRequested = new EventEmitter<string>();
    @Output() OrderOpened = new EventEmitter<MJODashboardOrderRow>();

    public ActiveTab = 'overview';
    public Tabs: TabConfig[] = [
        { key: 'overview', label: 'Executive Overview', icon: 'fa-solid fa-chart-pie' },
        { key: 'explorer', label: 'Orders Explorer', icon: 'fa-solid fa-table-list' },
        { key: 'fulfillment', label: 'Fulfillment Queue', icon: 'fa-solid fa-dolly' },
        { key: 'aging', label: 'Receivables & Aging', icon: 'fa-solid fa-hourglass-half' }
    ];

    public OrderEntityInfo: EntityInfo | null = null;
    public OrderLineEntityInfo: EntityInfo | null = null;
    /** The shared "Orders: Working" view — the unfiltered Order Headers grids open on it. */
    public WorkingView: MJUserViewEntityExtended | null = null;
    /** The Explorer's preset view; `null` shows {@link WorkingView}. */
    public ExplorerView: MJUserViewEntityExtended | null = null;
    public AgingOverdueView: MJUserViewEntityExtended | null = null;
    public FulfillmentQueueView: MJUserViewEntityExtended | null = null;
    /** Set when the working view cannot be loaded; the Order Headers grids show it instead. */
    public ViewError: string | null = null;

    private orders: MJODashboardOrderRow[] = [];
    /**
     * Unpaid instalments by order id (lower case), so aging reads each on its own due date
     * (golive#481). Undefined until the first load; every order then ages on its header date.
     */
    private instalmentsByOrder: Map<string, MJOOpenInstalmentRow[]> | undefined;
    /** Bumped per preset request, so a slow earlier request cannot land after a later one. */
    private presetRequest = 0;

    public async ngOnInit(): Promise<void> {
        const md = new Metadata();
        this.OrderEntityInfo = md.Entities.find(e => e.Name === 'MJ_BizApps_Orders: Order Headers') || null;
        this.OrderLineEntityInfo = md.Entities.find(e => e.Name === 'MJ_BizApps_Orders: Order Lines') || null;
        await Promise.all([this.loadViews(), this.loadOrders()]);
        this.cdr.detectChanges();
    }

    private async loadOrders(): Promise<void> {
        const { Orders, Instalments } = await GetDashboardOrdersAndInstalments();
        this.orders = Orders;
        this.instalmentsByOrder = GroupInstalmentsByOrder(Instalments);
        this.cdr.detectChanges();
    }

    private async loadViews(): Promise<void> {
        if (this.OrderLineEntityInfo) {
            this.FulfillmentQueueView = await NewPresetView(
                this.OrderLineEntityInfo,
                'Fulfillment Queue',
                `FulfillmentStatus IN ('Pending', 'PartiallyFulfilled', 'Unfulfilled')`,
            );
        }
        try {
            this.WorkingView = await LoadOrdersWorkingView();
            if (this.OrderEntityInfo) {
                const today = Today();
                this.AgingOverdueView = await NewPresetView(this.OrderEntityInfo, 'Overdue Collections', OverdueFilter(today), this.WorkingView.GridState);
            }
        } catch (e) {
            this.ViewError = e instanceof Error ? e.message : String(e);
        }
        this.cdr.detectChanges();
    }

    public OnTabChange(tabKey: string, event?: Event): void {
        event?.preventDefault();
        this.ActiveTab = tabKey;
        if (tabKey !== 'explorer') {
            this.ExplorerView = null;
        }
        this.cdr.detectChanges();
    }

    public async OpenExplorerPreset(preset: string, event?: Event): Promise<void> {
        event?.preventDefault();
        const today = Today();
        let whereClause: string | null = null;
        let presetName = 'All Orders';
        switch (preset) {
            case 'overdue':
                whereClause = OverdueFilter(today);
                presetName = 'Overdue Orders';
                break;
            case 'unpaid':
                whereClause = `Balance > 0 AND Status NOT IN ('Draft','Quoted','Voided')`;
                presetName = 'Unpaid Orders';
                break;
            case 'drafts':
                whereClause = `Status IN ('Draft','Quoted')`;
                presetName = 'Draft & Quoted Orders';
                break;
            case 'credits':
                whereClause = CREDITS_HELD_WHERE;
                presetName = 'Credit Balance Orders';
                break;
            default:
                whereClause = null;
                break;
        }

        const request = ++this.presetRequest;
        const view = whereClause && this.OrderEntityInfo && this.WorkingView
            ? await NewPresetView(this.OrderEntityInfo, presetName, whereClause, this.WorkingView.GridState)
            : null;
        if (request !== this.presetRequest) return;

        this.ExplorerView = view;
        this.ActiveTab = 'explorer';
        this.cdr.detectChanges();
    }

    /**
     * The workspace hands back the row it opened, not a composite key. Every grid here opens an
     * ORDER: the order grids key on `ID`, and the fulfillment queue's rows are order lines, which
     * open the order they belong to. A row without that id is not openable and is dropped.
     */
    public OnRecordOpened(event: OpenRecordRequest): void {
        const isLine = event.entity.Name === MJO_ENTITIES.OrderLine;
        const id = event.record[isLine ? 'OrderHeaderID' : 'ID'] as string | undefined;
        if (id) {
            const match = this.orders.find(o => o.ID === id);
            if (match) {
                this.OrderOpened.emit(match);
            } else {
                const surrogate = { ID: id } as MJODashboardOrderRow;
                this.OrderOpened.emit(surrogate);
            }
        }
    }

    /**
     * New on the fulfillment queue starts an ORDER. A line is entered inside its order, so a blank
     * Order Line form opened on its own would have no order to belong to.
     */
    public OnFulfillmentNew(): void {
        this.RecordCreateRequested.emit(MJO_ENTITIES.OrderHeader);
    }

    public get OrdersPerDay(): MJODayBar[] {
        // BUSINESS calendar days throughout — see BuildDayBars — so the bar's label always names
        // the same day as the orders counted into it, whatever zone the viewer sits in.
        return BuildDayBars((iso) => this.orders.filter((o) => ToISODate(o.OrderDate) === iso).length);
    }

    public get LatestOrders(): MJODashboardOrderRow[] {
        return [...this.orders]
            .sort((a, b) => String(b.OrderDate ?? '').localeCompare(String(a.OrderDate ?? '')))
            .slice(0, 7);
    }

    public get TopOrganizations(): MJOTopCustomerItem[] {
        const orgMap = new Map<string, { ID?: string; Name: string; OrderCount: number; TotalGross: number }>();
        for (const order of this.orders) {
            if (order.Status === 'Voided') continue;
            const orgId = order.BillToOrganizationID;
            const orgName = order.BillToOrganization;
            if (orgId || orgName) {
                const key = orgId || orgName!;
                const existing = orgMap.get(key);
                const gross = order.TotalGross ?? 0;
                if (existing) {
                    existing.OrderCount++;
                    existing.TotalGross += gross;
                } else {
                    orgMap.set(key, {
                        ID: orgId ?? undefined,
                        Name: orgName || 'Unknown Organization',
                        OrderCount: 1,
                        TotalGross: gross
                    });
                }
            }
        }
        return Array.from(orgMap.values())
            .sort((a, b) => b.TotalGross - a.TotalGross || b.OrderCount - a.OrderCount)
            .slice(0, 5)
            .map(item => ({
                ...item,
                FormattedTotal: FormatMoney(item.TotalGross, { Round: true })
            }));
    }

    public get TopPeople(): MJOTopCustomerItem[] {
        const personMap = new Map<string, { ID?: string; Name: string; OrderCount: number; TotalGross: number }>();
        for (const order of this.orders) {
            if (order.Status === 'Voided') continue;
            const personId = order.BillToPersonID;
            const personName = order.BillToPerson;
            if (personId || personName) {
                const key = personId || personName!;
                const existing = personMap.get(key);
                const gross = order.TotalGross ?? 0;
                if (existing) {
                    existing.OrderCount++;
                    existing.TotalGross += gross;
                } else {
                    personMap.set(key, {
                        ID: personId ?? undefined,
                        Name: personName || 'Unknown Person',
                        OrderCount: 1,
                        TotalGross: gross
                    });
                }
            }
        }
        return Array.from(personMap.values())
            .sort((a, b) => b.TotalGross - a.TotalGross || b.OrderCount - a.OrderCount)
            .slice(0, 5)
            .map(item => ({
                ...item,
                FormattedTotal: FormatMoney(item.TotalGross, { Round: true })
            }));
    }

    public OnCustomerClick(kind: 'Organization' | 'Person', id?: string): void {
        if (!id || !this.navigationService) return;
        const entityName = kind === 'Organization' ? MJO_COMMON_ENTITIES.Organization : MJO_COMMON_ENTITIES.Person;
        this.navigationService.OpenEntityRecord(entityName, CompositeKey.FromID(id));
    }

    public get WorthALook(): MJOAttentionItem[] {
        const today = Today();
        const items: MJOAttentionItem[] = [];

        const worst = this.overdue
            .slice()
            .sort((a, b) => DaysSince(NextDueDayOf(b), today) - DaysSince(NextDueDayOf(a), today))[0];
        if (worst) {
            // The cell itself, never `String(cell)`: on a `Date` that is the long human form, which
            // no day reader can parse, and the headline read "0 days past due".
            const days = DaysSince(NextDueDayOf(worst), today);
            items.push({
                Order: worst,
                Tone: 'error',
                Icon: 'fa-solid fa-hourglass-half',
                Headline: `${worst.OrderNumber} is ${days} days past due.`,
                // What is late, not the whole balance: only some instalments may be (golive#481).
                Detail: `${FormatMoney(PastDueAmountOf(worst, this.instalmentsByOrder?.get(String(worst.ID).toLowerCase()), today))} from ${this.customerOf(worst)}.`,
            });
        }

        const biggestCredit = this.credits
            .slice()
            .sort((a, b) => (a.Balance ?? 0) - (b.Balance ?? 0))[0];
        if (biggestCredit) {
            items.push({
                Order: biggestCredit,
                Tone: 'info',
                Icon: 'fa-solid fa-piggy-bank',
                Headline: `${this.customerOf(biggestCredit)} has ${FormatMoney(Math.abs((biggestCredit.Balance ?? 0)))} credit on account.`,
                Detail: 'Apply it to their next open order.',
            });
        }

        return items;
    }

    public customerOf(order: MJODashboardOrderRow): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return order.BillToOrganization ?? order.BillToPerson ?? '—';
    }

    protected statusClass(order: MJODashboardOrderRow): string {
        switch (order.Status) {
            case 'Confirmed':
                return 'mjo-chip--success';
            case 'Quoted':
                return 'mjo-chip--info';
            case 'Voided':
                return 'mjo-chip--outline';
            default:
                return '';
        }
    }

    protected openFrom(event: Event, order: MJODashboardOrderRow): void {
        event.preventDefault();
        this.OrderOpened.emit(order);
    }

    public get open(): MJODashboardOrderRow[] {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.orders.filter((o) => !['Draft', 'Quoted', 'Voided'].includes(o.Status));
    }

    public get owing(): MJODashboardOrderRow[] {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.open.filter((o) => (o.Balance ?? 0) > 0);
    }

    public get overdue(): MJODashboardOrderRow[] {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const today = Today();
        // The next unpaid instalment's day, as `IsOverdue` reads it; the header date alone called an
        // instalment order late by a day that never moves (golive#481).
        return this.owing.filter((o) => NextDueDayOf(o) && DaysSince(NextDueDayOf(o), today) > 0);
    }

    public get credits(): MJODashboardOrderRow[] {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.open.filter((o) => (o.Balance ?? 0) < 0);
    }

    public get OpenCountDisplay(): string {
        return String(this.open.length);
    }

    public get OpenValueDisplay(): string {
        return `Total order value ${FormatMoney(this.open.reduce((s, o) => s + (o.TotalGross ?? 0), 0), { Round: true })}`;
    }

    public get OpenBalanceDisplay(): string {
        return FormatMoney(this.owing.reduce((s, o) => s + (o.Balance ?? 0), 0), { Round: true });
    }

    /**
     * The money that is actually late: the three past-due buckets, summed (bc-aidp-next-golive#481).
     *
     * This was the whole balance of every overdue order. For an order billed in instalments that
     * counted instalments not due for months as late, and the tile then disagreed with the aging
     * bar beside it. The tile and the past-due buckets are the same money (golive#361), so the
     * tile reads the buckets.
     */
    public get OverdueValue(): number {
        const b = this.AgingBuckets;
        return Math.round((b.Days1To30 + b.Days31To60 + b.Days61Plus) * 100) / 100;
    }

    public get OverdueValueDisplay(): string {
        return FormatMoney(this.OverdueValue, { Round: true });
    }

    public get OverdueDetail(): string {
        const customers = new Set(this.overdue.map((o) => o.BillToOrganization ?? o.BillToPerson)).size;
        return `${this.overdue.length} order${this.overdue.length === 1 ? '' : 's'} across ${customers} customer${customers === 1 ? '' : 's'}`;
    }

    public get CreditsDisplay(): string {
        const total = this.credits.reduce((s, o) => s + Math.abs((o.Balance ?? 0)), 0);
        return FormatMoney(total, { Zero: '—' });
    }

    /**
     * The open balance split by age, on the SAME rule the Customer A/R page uses (golive#361).
     *
     * These were four hand-rolled filters, and the first one swept everything up to thirty days PAST
     * DUE into a tile labelled "Current". On QA that put $6.5M of overdue money under "Due or
     * recently invoiced", while Receivables showed the same money as 1-30 days late. The breaks
     * differed too: 61-90 and 90+ here, 61+ there.
     *
     * Now both screens bucket through `AddOrderToAgingBuckets` (which asks `AgingBucketOf` once per
     * instalment, golive#481), so neither can drift, and the tiles below are
     * the four buckets the shared bar already draws -- including its colour ramp, which was validated
     * for exactly these four segments.
     */
    public get AgingBuckets(): MJOAgingBuckets {
        const today = Today();
        const buckets = EmptyAgingBuckets();
        for (const order of this.owing) {
            AddOrderToAgingBuckets(buckets, order, this.instalmentsByOrder?.get(String(order.ID).toLowerCase()), today);
        }
        return buckets;
    }

    public get AgingCurrentDisplay(): string {
        return FormatMoney(this.AgingBuckets.Current, { Round: true });
    }

    public get Aging1To30Display(): string {
        return FormatMoney(this.AgingBuckets.Days1To30, { Round: true });
    }

    public get Aging31To60Display(): string {
        return FormatMoney(this.AgingBuckets.Days31To60, { Round: true });
    }

    public get Aging61PlusDisplay(): string {
        return FormatMoney(this.AgingBuckets.Days61Plus, { Round: true });
    }

    public get Queues(): MJOQueue[] {
        const drafts = this.orders.filter((o) => o.Status === 'Draft' || o.Status === 'Quoted').length;
        const awaitingFulfillment = this.orders.filter(
            (o) => o.Status === 'Confirmed' && (o.FulfillmentStatus === 'Pending' || o.FulfillmentStatus === 'PartiallyFulfilled')
        ).length;

        const all: MJOQueue[] = [
            { Label: 'Draft orders', Count: drafts, Icon: 'fa-solid fa-pen-ruler', Tone: 'neutral', PageId: 'list', Preset: 'drafts' },
            {
                Label: 'Orders waiting to ship',
                Count: awaitingFulfillment,
                Icon: 'fa-solid fa-dolly',
                Tone: 'warning',
                PageId: 'fulfillment'
            },
            { Label: 'Overdue invoices', Count: this.overdue.length, Icon: 'fa-solid fa-hourglass-half', Tone: 'error', PageId: 'list', Preset: 'overdue' },
            {
                Label: 'Customer credits on account',
                Note: 'Available to apply to open orders',
                Count: this.credits.length,
                Icon: 'fa-solid fa-piggy-bank',
                Tone: 'success',
                PageId: 'list',
                Preset: 'credits'
            },
        ];
        return all.filter((q) => q.Count > 0);
    }

    public get StatusMix(): MJOBarRow[] {
        const counts = new Map<string, number>();
        for (const order of this.orders) {
            counts.set(order.Status, (counts.get(order.Status) ?? 0) + 1);
        }
        const order = ['Draft', 'Quoted', 'Confirmed', 'Voided'];
        return order
            .filter((s) => counts.has(s))
            .map((s) => ({ Label: s, Value: counts.get(s)!, Display: String(counts.get(s)) }));
    }

    protected queueBadgeTone(tone: MJOQueue['Tone']): PrimitiveTone {
        if (tone === 'violet') return 'info';
        return tone;
    }

    protected goQueue(queue: MJOQueue): void {
        if (queue.PageId === 'fulfillment') {
            this.OnTabChange('fulfillment');
            return;
        }
        if (queue.Preset) {
            void this.OpenExplorerPreset(queue.Preset);
        } else {
            this.NavigateRequested.emit(queue.PageId);
        }
    }
}
