import { ChangeDetectionStrategy, ChangeDetectorRef, Component, Input, OnInit, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { CompositeKey, LogError, RunQuery, RunView, type IMetadataProvider, type IRunQueryProvider, type IRunViewProvider } from '@memberjunction/core';
import { NavigationService } from '@memberjunction/ng-shared';
import { BaseFormComponent, BaseFormsModule } from '@memberjunction/ng-base-forms';
import {
    MJCardGridComponent,
    MJEmptyStateComponent,
} from '@memberjunction/ng-ui-components';
import {
    MJCardBodyDirective,
    MJCardComponent,
    MJCardHeaderDirective,
} from '@memberjunction/ui-primitives-core/angular';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import { MJO_ENTITIES } from '../data/entity-names';
import { FormatDate, FormatMoney } from './money-format';
import { Today, ToISODate } from '@mj-biz-apps/orders-entities';
import { ReadsPartyOrdersUnfiltered, type PartyKind } from '../form-panels/party-order-stats';

interface OrderRow {
    ID: string;
    OrderNumber: string;
    OrderDate: Date | string | null;
    Status: string;
    FulfillmentStatus?: string;
    IsOverdue?: boolean | number;
    TotalGross: number;
    AmountPaid: number;
    Balance: number;
}

interface SubRow {
    ID: string;
    SubscriptionNumber: string;
    Product: string;
    SubscriptionType: string;
    Status: string;
    StartDate: Date | string | null;
    EndDate: Date | string | null;
    AutoRenew: boolean;
}

interface MonthSpend {
    MonthOffset?: number;
    MonthLabel: string;
    MonthShort: string;
    Amount: number;
    HeightPct: number;
    IsPeak: boolean;
}

interface TimelineItem {
    Title: string;
    Subtitle: string;
    TimeAgo: string;
    Icon: string;
    Tone: 'info' | 'success' | 'warning' | 'primary';
    EntityName?: string;
    RecordID?: string;
}

@Component({
    selector: 'mjo-party-orders-overview',
    standalone: true,
    imports: [
        CommonModule,
        BaseFormsModule,
        SharedGenericModule,
        MJEmptyStateComponent,
        MJCardGridComponent,
        MJCardComponent,
        MJCardHeaderDirective,
        MJCardBodyDirective,
    ],
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        <div class="mjo-overview">
            @if (Loading) {
                <div class="mjo-overview__loading">
                    <mj-loading text="Loading account overview &amp; order intelligence..." size="small"></mj-loading>
                </div>
            } @else {
                <mj-card-grid [(MaximizedCardId)]="MaximizedCardId" [Columns]="2" Gap="var(--mj-space-4, 16px)">
                    
                    <!-- 1. Spend & Revenue Trajectory Chart Card -->
                    <mj-card class="mjo-card"
                             [class.mjo-card--maximized]="MaximizedCardId === 'trajectory'"
                             [class.mjo-card--hidden]="!!MaximizedCardId && MaximizedCardId !== 'trajectory'"
                             Level="elevated"
                             Elevation="sm"
                             Padding="md"
                             Gap="sm"
                             AriaLabel="Revenue & Order Trajectory">
                        <header mjCardHeader class="mjo-card__head">
                            <div class="mjo-card__title-group">
                                <h3 class="mjo-card__title">
                                    <i class="fa-solid fa-chart-area" aria-hidden="true"></i>
                                    <span>Revenue &amp; Order Trajectory</span>
                                </h3>
                                <p class="mjo-card__subtitle">Last 6 Months</p>
                            </div>
                            <div class="mjo-card__actions">
                                <button type="button"
                                        class="mjo-card__toggle-btn"
                                        [title]="MaximizedCardId === 'trajectory' ? 'Restore view' : 'Expand card'"
                                        [attr.aria-label]="MaximizedCardId === 'trajectory' ? 'Restore Revenue & Order Trajectory' : 'Expand Revenue & Order Trajectory'"
                                        (click)="ToggleCardMaximize('trajectory', $event)">
                                    <i [class]="MaximizedCardId === 'trajectory' ? 'fa-solid fa-compress' : 'fa-solid fa-expand'" aria-hidden="true"></i>
                                </button>
                            </div>
                        </header>

                        <div mjCardBody class="mjo-card__body">
                            <div class="mjo-chart">
                                @if (SpendMonths.length > 0) {
                                    <div class="mjo-chart__bars">
                                        @for (m of SpendMonths; track m.MonthShort) {
                                            <div class="mjo-chart__bar-group">
                                                <div class="mjo-chart__tooltip">
                                                    {{ FormatCurrency(m.Amount) }} ({{ m.MonthLabel }})
                                                </div>
                                                <div class="mjo-chart__bar"
                                                     [class.mjo-chart__bar--highlight]="m.IsPeak"
                                                     [style.height.%]="m.HeightPct">
                                                </div>
                                                <span class="mjo-chart__label">{{ m.MonthShort }}</span>
                                            </div>
                                        }
                                    </div>
                                } @else {
                                    <mj-empty-state
                                        Size="compact"
                                        Icon="fa-solid fa-chart-line"
                                        Message="No completed orders in the last 6 months" />
                                }
                            </div>

                            <div class="mjo-chart__footer">
                                <div class="mjo-chart__metric">
                                    <span class="mjo-chart__metric-label">Avg Order Value</span>
                                    <span class="mjo-chart__metric-val">{{ FormatCurrency(AvgOrderValue) }}</span>
                                </div>
                                <div class="mjo-chart__metric">
                                    <span class="mjo-chart__metric-label">Lifetime Value</span>
                                    <span class="mjo-chart__metric-val mjo-chart__metric-val--success">{{ FormatCurrency(LifetimeValue) }}</span>
                                </div>
                                <div class="mjo-chart__metric">
                                    <span class="mjo-chart__metric-label">Payment Terms</span>
                                    <span class="mjo-chart__metric-val">Net 30 ACH</span>
                                </div>
                            </div>
                        </div>
                    </mj-card>

                    <!-- 2. Active Subscriptions & Licenses Deck -->
                    <mj-card class="mjo-card"
                             [class.mjo-card--maximized]="MaximizedCardId === 'subscriptions'"
                             [class.mjo-card--hidden]="!!MaximizedCardId && MaximizedCardId !== 'subscriptions'"
                             Level="elevated"
                             Elevation="sm"
                             Padding="md"
                             Gap="sm"
                             AriaLabel="Active Subscriptions & Licenses">
                        <header mjCardHeader class="mjo-card__head">
                            <div class="mjo-card__title-group">
                                <h3 class="mjo-card__title">
                                    <i class="fa-solid fa-rotate" aria-hidden="true"></i>
                                    <span>Active Subscriptions &amp; Licenses</span>
                                </h3>
                            </div>
                            <div class="mjo-card__actions">
                                <span class="mjo-badge mjo-badge--green">{{ Subscriptions.length }} Active</span>
                                <button type="button"
                                        class="mjo-card__toggle-btn"
                                        [title]="MaximizedCardId === 'subscriptions' ? 'Restore view' : 'Expand card'"
                                        [attr.aria-label]="MaximizedCardId === 'subscriptions' ? 'Restore Active Subscriptions & Licenses' : 'Expand Active Subscriptions & Licenses'"
                                        (click)="ToggleCardMaximize('subscriptions', $event)">
                                    <i [class]="MaximizedCardId === 'subscriptions' ? 'fa-solid fa-compress' : 'fa-solid fa-expand'" aria-hidden="true"></i>
                                </button>
                            </div>
                        </header>

                        <div mjCardBody class="mjo-card__body">
                            <div class="mjo-sub-list">
                                @if (Subscriptions.length > 0) {
                                    @for (sub of Subscriptions; track sub.ID) {
                                        <div class="mjo-sub-item" mjRecordLink [EntityName]="SubscriptionEntity" [RecordID]="sub.ID" [DisplayName]="sub.Product || sub.SubscriptionType || ('Subscription #' + sub.SubscriptionNumber)" [HandleClick]="false" (click)="OnSubClick(sub.ID)">
                                            <div class="mjo-sub-item__info">
                                                <h4>{{ sub.Product || sub.SubscriptionType || ('Subscription #' + sub.SubscriptionNumber) }}</h4>
                                                <p>
                                                    @if (sub.EndDate) {
                                                        Renews {{ FormatDate(sub.EndDate) }} &bull;
                                                    }
                                                    {{ sub.SubscriptionType || 'Active Subscription' }}
                                                </p>
                                            </div>
                                            <div class="mjo-sub-item__badge">
                                                <span class="mjo-badge mjo-badge--pill">
                                                    <i class="fa-solid fa-circle-check"></i>
                                                    {{ sub.AutoRenew ? 'Auto-Renew' : 'Active' }}
                                                </span>
                                            </div>
                                        </div>
                                    }
                                } @else {
                                    <mj-empty-state
                                        Size="inline"
                                        Icon="fa-solid fa-rotate"
                                        [Message]="'No active subscriptions on file for this ' + Mode + '.'" />
                                }
                            </div>

                            <div class="mjo-chart__footer">
                                <div class="mjo-chart__metric">
                                    <span class="mjo-chart__metric-label">Active Licenses</span>
                                    <span class="mjo-chart__metric-val mjo-chart__metric-val--success">{{ Subscriptions.length }} Active</span>
                                </div>
                                <div class="mjo-chart__metric">
                                    <span class="mjo-chart__metric-label">Billing Cycle</span>
                                    <span class="mjo-chart__metric-val">{{ Subscriptions.length > 0 ? (Subscriptions[0].SubscriptionType || 'Annual') : '—' }}</span>
                                </div>
                                <div class="mjo-chart__metric">
                                    <span class="mjo-chart__metric-label">Renewal</span>
                                    <span class="mjo-chart__metric-val">{{ Subscriptions.length > 0 && Subscriptions[0].AutoRenew ? 'Auto-Renew' : 'Manual' }}</span>
                                </div>
                            </div>
                        </div>
                    </mj-card>

                    <!-- 3. Recent Orders & Invoices Table -->
                    <mj-card class="mjo-card"
                             [class.mjo-card--maximized]="MaximizedCardId === 'recent-orders'"
                             [class.mjo-card--hidden]="!!MaximizedCardId && MaximizedCardId !== 'recent-orders'"
                             Level="elevated"
                             Elevation="sm"
                             Padding="md"
                             Gap="sm"
                             AriaLabel="Recent Orders & Invoices">
                        <header mjCardHeader class="mjo-card__head">
                            <div class="mjo-card__title-group">
                                <h3 class="mjo-card__title">
                                    <i class="fa-solid fa-receipt" aria-hidden="true"></i>
                                    <span>Recent Orders &amp; Invoices</span>
                                </h3>
                            </div>
                            <div class="mjo-card__actions">
                                @if (Orders.length > 0) {
                                    <span class="mjo-card__count">{{ Orders.length }} Total</span>
                                }
                                <button type="button"
                                        class="mjo-card__toggle-btn"
                                        [title]="MaximizedCardId === 'recent-orders' ? 'Restore view' : 'Expand card'"
                                        [attr.aria-label]="MaximizedCardId === 'recent-orders' ? 'Restore Recent Orders & Invoices' : 'Expand Recent Orders & Invoices'"
                                        (click)="ToggleCardMaximize('recent-orders', $event)">
                                    <i [class]="MaximizedCardId === 'recent-orders' ? 'fa-solid fa-compress' : 'fa-solid fa-expand'" aria-hidden="true"></i>
                                </button>
                            </div>
                        </header>

                        <div mjCardBody class="mjo-card__body">
                            @if (Orders.length > 0) {
                                <div class="mjo-table-wrap">
                                    <table class="mjo-table">
                                        <thead>
                                            <tr>
                                                <th>Order #</th>
                                                <th>Date</th>
                                                <th>Amount</th>
                                                <th>Payment</th>
                                                <th>Status</th>
                                                <th></th>
                                            </tr>
                                        </thead>
                                        <tbody>
                                            @for (ord of Orders; track ord.ID) {
                                                <tr mjRecordLink [EntityName]="OrderHeaderEntity" [RecordID]="ord.ID" [DisplayName]="ord.OrderNumber" [HandleClick]="false" (click)="OnOrderClick(ord.ID)">
                                                    <td class="mjo-table__order-num" [title]="ord.OrderNumber">{{ ord.OrderNumber }}</td>
                                                    <td>{{ FormatDate(ord.OrderDate) }}</td>
                                                    <td class="mjo-table__amount">{{ FormatCurrency(ord.TotalGross) }}</td>
                                                    <td>
                                                        <span [class]="GetPaymentBadgeClass(GetPaymentStatus(ord))">
                                                            {{ GetPaymentStatus(ord) }}
                                                        </span>
                                                    </td>
                                                    <td>
                                                        <span [class]="GetStatusBadgeClass(ord.Status)">
                                                            {{ ord.Status || 'Completed' }}
                                                        </span>
                                                    </td>
                                                    <td class="mjo-table__action">
                                                        <i class="fa-solid fa-arrow-up-right-from-square"></i>
                                                    </td>
                                                </tr>
                                            }
                                        </tbody>
                                    </table>
                                </div>
                            } @else {
                                <mj-empty-state
                                    Size="compact"
                                    Icon="fa-solid fa-shopping-cart"
                                    [Message]="'No orders on file yet for this ' + Mode + '.'" />
                            }
                        </div>
                    </mj-card>

                    <!-- 4. Touchpoints Timeline Feed -->
                    <mj-card class="mjo-card"
                             [class.mjo-card--maximized]="MaximizedCardId === 'touchpoints'"
                             [class.mjo-card--hidden]="!!MaximizedCardId && MaximizedCardId !== 'touchpoints'"
                             Level="elevated"
                             Elevation="sm"
                             Padding="md"
                             Gap="sm"
                             AriaLabel="Recent Touchpoints">
                        <header mjCardHeader class="mjo-card__head">
                            <div class="mjo-card__title-group">
                                <h3 class="mjo-card__title">
                                    <i class="fa-solid fa-bolt-lightning" aria-hidden="true"></i>
                                    <span>Recent Touchpoints</span>
                                </h3>
                            </div>
                            <div class="mjo-card__actions">
                                <button type="button"
                                        class="mjo-card__toggle-btn"
                                        [title]="MaximizedCardId === 'touchpoints' ? 'Restore view' : 'Expand card'"
                                        [attr.aria-label]="MaximizedCardId === 'touchpoints' ? 'Restore Recent Touchpoints' : 'Expand Recent Touchpoints'"
                                        (click)="ToggleCardMaximize('touchpoints', $event)">
                                    <i [class]="MaximizedCardId === 'touchpoints' ? 'fa-solid fa-compress' : 'fa-solid fa-expand'" aria-hidden="true"></i>
                                </button>
                            </div>
                        </header>

                        <div mjCardBody class="mjo-card__body">
                            <div class="mjo-timeline">
                                @if (Timeline.length > 0) {
                                    @for (item of Timeline; track item.Title + item.TimeAgo) {
                                        <div class="mjo-timeline__item"
                                             [class.mjo-timeline__item--clickable]="!!item.EntityName && !!item.RecordID"
                                             mjRecordLink
                                             [EntityName]="item.EntityName ?? ''"
                                             [RecordID]="item.RecordID ?? ''"
                                             [DisplayName]="item.Title"
                                             [HandleClick]="false"
                                             (click)="OnTimelineItemClick(item)">
                                            <div class="mjo-timeline__icon mjo-timeline__icon--{{ item.Tone }}">
                                                <i [class]="item.Icon"></i>
                                            </div>
                                            <div class="mjo-timeline__content">
                                                <h5>{{ item.Title }}</h5>
                                                <p>{{ item.Subtitle }}</p>
                                                <span class="mjo-timeline__time">{{ item.TimeAgo }}</span>
                                            </div>
                                            @if (item.EntityName && item.RecordID) {
                                                <div class="mjo-timeline__arrow">
                                                    <i class="fa-solid fa-arrow-up-right-from-square"></i>
                                                </div>
                                            }
                                        </div>
                                    }
                                } @else {
                                    <mj-empty-state
                                        Size="compact"
                                        Icon="fa-solid fa-bolt-lightning"
                                        Message="No recent touchpoints recorded." />
                                }
                            </div>
                        </div>
                    </mj-card>

                </mj-card-grid>
            }
        </div>
    `,
    styles: [`
        :host {
            display: block;
            width: 100%;
        }

        .mjo-overview {
            display: flex;
            flex-direction: column;
            gap: var(--mj-space-4, 16px);
            padding: var(--mj-space-2, 8px) 0;
        }

        .mjo-overview__loading {
            display: flex;
            align-items: center;
            justify-content: center;
            gap: 12px;
            padding: 48px 24px;
            color: var(--mj-text-secondary);
            font-size: 13px;
        }

        .mjo-card {
            display: flex;
            flex-direction: column;
            min-width: 0;
            height: 100%;
        }

        .mjo-card--maximized {
            grid-column: 1 / -1;
        }

        .mjo-card--hidden {
            display: none;
        }

        .mjo-card__head {
            display: flex;
            align-items: flex-start;
            justify-content: space-between;
            gap: var(--mj-space-3, 12px);
            width: 100%;
        }

        .mjo-card__title-group {
            display: flex;
            flex-direction: column;
            gap: 2px;
            min-width: 0;
        }

        .mjo-card__title {
            margin: 0;
            display: flex;
            align-items: center;
            gap: var(--mj-space-2, 8px);
            font-size: var(--mj-text-sm, 14px);
            font-weight: var(--mj-font-semibold, 600);
            color: var(--mj-text-primary);
        }

        .mjo-card__title i {
            color: var(--mj-brand-primary);
        }

        .mjo-card__subtitle {
            margin: 0;
            font-size: var(--mj-text-xs, 12px);
            color: var(--mj-text-muted);
        }

        .mjo-card__actions {
            display: flex;
            align-items: center;
            gap: var(--mj-space-2, 8px);
            flex-shrink: 0;
        }

        .mjo-card__body {
            display: flex;
            flex-direction: column;
            flex: 1;
            min-height: 0;
        }

        .mjo-card__toggle-btn {
            display: inline-flex;
            align-items: center;
            justify-content: center;
            width: 28px;
            height: 28px;
            padding: 0;
            border: 1px solid transparent;
            border-radius: var(--mj-radius-md, 6px);
            background: transparent;
            color: var(--mj-text-muted);
            cursor: pointer;
            transition: background-color 0.15s ease, color 0.15s ease, border-color 0.15s ease;
        }

        .mjo-card__toggle-btn:hover {
            background: var(--mj-bg-surface-hover);
            border-color: var(--mj-border-default);
            color: var(--mj-text-primary);
        }

        .mjo-card__count {
            font-size: 11.5px;
            font-weight: 700;
            color: var(--mj-text-muted);
            background: var(--mj-bg-surface-sunken);
            padding: 2px 8px;
            border-radius: var(--mj-radius-full);
        }

        /* ── Chart ── */
        .mjo-chart {
            height: 160px;
            display: flex;
            align-items: flex-end;
            position: relative;
            padding-top: 24px;
        }

        .mjo-chart__bars {
            display: flex;
            align-items: flex-end;
            justify-content: space-between;
            width: 100%;
            height: 100%;
            gap: 12px;
        }

        .mjo-chart__bar-group {
            flex: 1;
            display: flex;
            flex-direction: column;
            align-items: center;
            gap: 6px;
            height: 100%;
            justify-content: flex-end;
            position: relative;
            cursor: pointer;
        }

        .mjo-chart__bar {
            width: 100%;
            max-width: 36px;
            min-height: 4px;
            border-radius: 6px 6px 0 0;
            background: linear-gradient(180deg, #38bdf8 0%, rgba(56, 189, 248, 0.35) 100%);
            transition: all 0.2s ease;
        }

        .mjo-chart__bar--highlight {
            background: linear-gradient(180deg, #10b981 0%, rgba(16, 185, 129, 0.35) 100%);
        }

        .mjo-chart__bar-group:hover .mjo-chart__bar {
            filter: brightness(1.2);
            transform: scaleY(1.04);
        }

        .mjo-chart__label {
            font-size: 11px;
            color: var(--mj-text-muted);
            font-weight: 600;
        }

        .mjo-chart__tooltip {
            position: absolute;
            top: -12px;
            background: var(--mj-bg-surface-elevated, #1e293b);
            border: 1px solid var(--mj-border-default);
            padding: 3px 8px;
            border-radius: 6px;
            font-size: 11px;
            font-weight: 700;
            color: #ffffff;
            white-space: nowrap;
            opacity: 0;
            pointer-events: none;
            transition: opacity 0.15s ease;
            box-shadow: 0 4px 12px rgba(0, 0, 0, 0.3);
            z-index: 10;
        }

        .mjo-chart__bar-group:hover .mjo-chart__tooltip {
            opacity: 1;
        }

        .mjo-chart__footer {
            display: flex;
            align-items: center;
            justify-content: space-between;
            padding-top: 12px;
            border-top: 1px solid var(--mj-border-default);
            gap: 12px;
            flex-wrap: wrap;
            margin-top: auto;
        }

        .mjo-chart__metric {
            display: flex;
            flex-direction: column;
            gap: 2px;
        }

        .mjo-chart__metric-label {
            font-size: 10.5px;
            font-weight: 700;
            color: var(--mj-text-muted);
            text-transform: uppercase;
            letter-spacing: 0.04em;
        }

        .mjo-chart__metric-val {
            font-size: 14px;
            font-weight: 800;
            font-variant-numeric: tabular-nums;
            color: var(--mj-text-primary);
        }

        .mjo-chart__metric-val--success {
            color: var(--mj-status-success, #10b981);
        }

        /* ── Subscriptions ── */
        .mjo-sub-list {
            display: flex;
            flex-direction: column;
            gap: 8px;
        }

        .mjo-sub-item {
            background: var(--mj-bg-surface-sunken, #090e17);
            border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-md, 10px);
            padding: 10px 14px;
            display: flex;
            align-items: center;
            justify-content: space-between;
            gap: 12px;
            cursor: pointer;
            transition: all 0.15s ease;
        }

        .mjo-sub-item:hover {
            border-color: var(--mj-brand-primary, #38bdf8);
            transform: translateY(-1px);
        }

        .mjo-sub-item__info h4 {
            font-size: 12.5px;
            font-weight: 700;
            color: var(--mj-text-primary);
            margin: 0 0 2px 0;
        }

        .mjo-sub-item__info p {
            font-size: 11.5px;
            color: var(--mj-text-secondary);
            margin: 0;
        }

        /* ── AI Box ── */
        .mjo-ai-box {
            background: linear-gradient(135deg, color-mix(in srgb, var(--mj-brand-primary) 8%, var(--mj-bg-surface-card)) 0%, color-mix(in srgb, #6366f1 10%, var(--mj-bg-surface-card)) 100%);
            border: 1px solid color-mix(in srgb, var(--mj-brand-primary) 30%, transparent);
            border-radius: var(--mj-radius-md, 10px);
            padding: 12px 14px;
            display: flex;
            flex-direction: column;
            gap: 6px;
            margin-top: 10px;
        }

        .mjo-ai-box__header {
            display: flex;
            align-items: center;
            gap: 6px;
            font-size: 12px;
            font-weight: 700;
            color: var(--mj-brand-primary, #38bdf8);
        }

        .mjo-ai-box__text {
            font-size: 11.5px;
            color: var(--mj-text-secondary);
            line-height: 1.45;
            margin: 0;
        }

        .mjo-ai-box__actions {
            display: flex;
            align-items: center;
            gap: 8px;
            margin-top: 4px;
        }

        /* ── Table ── */
        .mjo-table-wrap {
            overflow-x: auto;
        }

        .mjo-table {
            width: 100%;
            border-collapse: collapse;
            font-size: 12px;
        }

        .mjo-table th {
            text-align: left;
            padding: 6px 10px;
            font-size: 10.5px;
            font-weight: 700;
            color: var(--mj-text-muted);
            text-transform: uppercase;
            letter-spacing: 0.04em;
            border-bottom: 1px solid var(--mj-border-default);
        }

        .mjo-table td {
            padding: 8px 10px;
            border-bottom: 1px solid var(--mj-border-subtle, var(--mj-border-default));
            color: var(--mj-text-secondary);
        }

        .mjo-table tr:hover td {
            background: var(--mj-bg-surface-hover);
            color: var(--mj-text-primary);
            cursor: pointer;
        }

        .mjo-table__order-num {
            font-family: var(--mj-font-family-mono);
            font-weight: 600;
            color: var(--mj-brand-primary, #38bdf8);
            max-width: 140px;
            white-space: nowrap;
            overflow: hidden;
            text-overflow: ellipsis;
        }

        .mjo-table__amount {
            font-family: var(--mj-font-family-mono);
            font-weight: 700;
            color: var(--mj-text-primary);
        }

        .mjo-table__action {
            text-align: right;
            color: var(--mj-text-muted);
        }

        .mjo-table tr:hover .mjo-table__action {
            color: var(--mj-brand-primary, #38bdf8);
        }

        /* ── Timeline ── */
        .mjo-timeline {
            display: flex;
            flex-direction: column;
            gap: 6px;
            max-height: 220px;
            overflow-y: auto;
            padding-right: 4px;
            scrollbar-width: thin;
        }

        .mjo-timeline::-webkit-scrollbar {
            width: 4px;
        }

        .mjo-timeline::-webkit-scrollbar-track {
            background: transparent;
        }

        .mjo-timeline::-webkit-scrollbar-thumb {
            background: var(--mj-border-default, #2a3852);
            border-radius: 4px;
        }

        .mjo-timeline__item {
            display: flex;
            align-items: center;
            gap: 10px;
            padding: 8px 10px;
            border-radius: var(--mj-radius-md, 8px);
            border: 1px solid transparent;
            transition: all 0.15s ease;
        }

        .mjo-timeline__item--clickable {
            cursor: pointer;
        }

        .mjo-timeline__item--clickable:hover {
            background: var(--mj-bg-surface-sunken, #090e17);
            border-color: var(--mj-border-default, #2a3852);
            transform: translateX(2px);
        }

        .mjo-timeline__icon {
            width: 28px;
            height: 28px;
            border-radius: 50%;
            background: var(--mj-bg-surface-sunken);
            border: 1px solid var(--mj-border-default);
            display: flex;
            align-items: center;
            justify-content: center;
            font-size: 11.5px;
            flex-shrink: 0;
        }

        .mjo-timeline__icon--info { color: #38bdf8; }
        .mjo-timeline__icon--success { color: #10b981; }
        .mjo-timeline__icon--warning { color: #f59e0b; }
        .mjo-timeline__icon--primary { color: #818cf8; }

        .mjo-timeline__content {
            flex: 1;
            min-width: 0;
        }

        .mjo-timeline__content h5 {
            font-size: 12px;
            font-weight: 600;
            color: var(--mj-text-primary);
            margin: 0;
            white-space: nowrap;
            overflow: hidden;
            text-overflow: ellipsis;
        }

        .mjo-timeline__content p {
            font-size: 11px;
            color: var(--mj-text-secondary);
            margin: 2px 0 0 0;
            white-space: nowrap;
            overflow: hidden;
            text-overflow: ellipsis;
        }

        .mjo-timeline__time {
            font-size: 10px;
            color: var(--mj-text-muted);
            display: block;
            margin-top: 1px;
        }

        .mjo-timeline__arrow {
            font-size: 10px;
            color: var(--mj-text-muted);
            opacity: 0;
            transition: opacity 0.15s ease, color 0.15s ease;
            flex-shrink: 0;
        }

        .mjo-timeline__item--clickable:hover .mjo-timeline__arrow {
            opacity: 1;
            color: var(--mj-brand-primary, #38bdf8);
        }

        /* ── Badges & Buttons ── */
        .mjo-badge {
            font-size: 10.5px;
            font-weight: 700;
            padding: 2px 7px;
            border-radius: 4px;
            display: inline-flex;
            align-items: center;
            gap: 4px;
        }

        .mjo-badge--pill { border-radius: var(--mj-radius-full); }
        .mjo-badge--green { background: rgba(16, 185, 129, 0.15); color: #10b981; }
        .mjo-badge--blue { background: rgba(56, 189, 248, 0.15); color: #38bdf8; }
        .mjo-badge--amber { background: rgba(245, 158, 11, 0.15); color: #f59e0b; }
        .mjo-badge--gray { background: var(--mj-bg-surface-sunken); color: var(--mj-text-muted); border: 1px solid var(--mj-border-default); }

        .mjo-btn {
            border: none;
            font-family: inherit;
            font-weight: 600;
            border-radius: var(--mj-radius-sm, 6px);
            cursor: pointer;
            transition: all 0.15s ease;
        }

        .mjo-btn--sm {
            font-size: 11px;
            padding: 4px 10px;
        }

        .mjo-btn--primary {
            background: var(--mj-brand-primary, #38bdf8);
            color: var(--mj-text-inverse, #0f172a);
        }

        .mjo-btn--ghost {
            background: transparent;
            color: var(--mj-text-muted);
        }

        .mjo-btn--ghost:hover {
            color: var(--mj-text-primary);
        }
    `]
})
export class PartyOrdersOverviewComponent implements OnInit {
    @Input({ required: true }) Mode: PartyKind = 'person';
    @Input({ required: true }) PartyID!: string;
    @Input() FormComponent?: BaseFormComponent;
    @Input() Provider?: IMetadataProvider;
    @Input() RunQueryProvider?: IRunQueryProvider;

    private navigationService = inject(NavigationService, { optional: true });
    private cdr = inject(ChangeDetectorRef);

    public readonly OrderHeaderEntity = MJO_ENTITIES.OrderHeader;
    public readonly SubscriptionEntity = MJO_ENTITIES.Subscription;

    public Loading = true;
    public MaximizedCardId: string | null = null;
    public Orders: OrderRow[] = [];
    public Subscriptions: SubRow[] = [];
    public SpendMonths: MonthSpend[] = [];
    public AvgOrderValue = 0;
    public LifetimeValue = 0;
    public Timeline: TimelineItem[] = [];

    public async ngOnInit(): Promise<void> {
        if (!this.PartyID) {
            this.Loading = false;
            this.cdr.detectChanges();
            return;
        }
        await this.LoadOverviewData();
        this.cdr.detectChanges();
    }

    public async LoadOverviewData(): Promise<void> {
        this.Loading = true;
        this.cdr.detectChanges();

        try {
            const runQueryProvider = this.RunQueryProvider || (this.FormComponent?.RunQueryToUse as IRunQueryProvider);
            const provider = (this.Provider || this.FormComponent?.ProviderToUse) as IMetadataProvider | undefined;

            // The query applies no Record Access filter, so it runs only for users who read orders and
            // subscriptions unfiltered; everyone else reads through RunViews, which apply the filter.
            if (runQueryProvider && provider && ReadsPartyOrdersUnfiltered(provider)) {
                const rq = new RunQuery(runQueryProvider);
                const queryResult = await rq.RunQuery({
                    QueryName: 'Party Orders Overview',
                    CategoryPath: 'Orders',
                    Parameters: {
                        PartyKind: this.Mode,
                        PartyID: this.PartyID,
                    },
                });

                if (queryResult.Success && queryResult.Results && queryResult.Results.length > 0) {
                    const row = queryResult.Results[0] as Record<string, unknown>;
                    const getField = (name: string): unknown =>
                        row[name] ?? row[name.toLowerCase()] ?? row[name.toUpperCase()];

                    this.LifetimeValue = Number(getField('LifetimeValue')) || 0;
                    this.AvgOrderValue = Number(getField('AvgOrderValue')) || 0;

                    // Parse Recent Orders JSON
                    this.Orders = this.ParseJsonArray<OrderRow>(getField('RecentOrdersJson'));

                    // Parse Active Subscriptions JSON
                    this.Subscriptions = this.ParseJsonArray<SubRow>(getField('ActiveSubscriptionsJson'));

                    // Parse Monthly Trajectory JSON
                    const trajectory = this.ParseJsonArray<MonthSpend>(getField('MonthlyTrajectoryJson'));
                    this.ProcessSpendTrajectory(trajectory);

                    // Synthesize Activity Timeline
                    this.SynthesizeTimeline();
                    return;
                }
                if (!queryResult.Success) {
                    // Logged because the fallback below is partial (six recent orders, no trajectory):
                    // MJ 6.3 refused this query for every non-admin and nothing said so (#1225).
                    LogError(`Party Orders Overview could not run for ${this.Mode} ${this.PartyID}; showing recent orders only: ${queryResult.ErrorMessage ?? 'no error message'}`);
                }
            }

            // Fallback via RunView if query is not available
            await this.LoadViaRunView();
        } catch (e) {
            console.error('Error loading party orders overview data:', e);
            await this.LoadViaRunView();
        } finally {
            this.Loading = false;
            this.cdr.detectChanges();
        }
    }

    private async LoadViaRunView(): Promise<void> {
        const provider = (this.Provider || this.FormComponent?.ProviderToUse) as (IMetadataProvider & IRunViewProvider) | undefined;
        if (!provider) return;

        try {
            const filterField = this.Mode === 'person' ? 'BillToPersonID' : 'BillToOrganizationID';
            const subField = this.Mode === 'person' ? 'BeneficiaryPersonID' : 'HolderOrganizationID';

            const rv = RunView.FromMetadataProvider(provider);
            const [ordersRes, subsRes] = await rv.RunViews([
                {
                    EntityName: MJO_ENTITIES.OrderHeader,
                    ExtraFilter: `${filterField} = '${this.PartyID}' AND Status <> 'Voided'`,
                    OrderBy: 'OrderDate DESC',
                    MaxRows: 6,
                    ResultType: 'simple',
                },
                {
                    EntityName: MJO_ENTITIES.Subscription,
                    ExtraFilter: `${subField} = '${this.PartyID}' AND Status = 'Active'`,
                    OrderBy: 'StartDate DESC',
                    MaxRows: 4,
                    ResultType: 'simple',
                },
            ]);

            if (ordersRes?.Success && ordersRes.Results) {
                this.Orders = ordersRes.Results as OrderRow[];
                let total = 0;
                this.Orders.forEach(o => { total += Number(o.TotalGross) || 0; });
                this.LifetimeValue = total;
                this.AvgOrderValue = this.Orders.length > 0 ? total / this.Orders.length : 0;
            }

            if (subsRes?.Success && subsRes.Results) {
                this.Subscriptions = subsRes.Results as SubRow[];
            }

            this.ProcessSpendTrajectory([]);
            this.SynthesizeTimeline();
            this.cdr.detectChanges();
        } catch (err) {
            console.error('Error in LoadViaRunView fallback:', err);
        }
    }

    private ParseJsonArray<T>(val: unknown): T[] {
        if (!val) return [];
        if (Array.isArray(val)) return val as T[];
        if (typeof val === 'string') {
            try {
                const parsed = JSON.parse(val);
                return Array.isArray(parsed) ? (parsed as T[]) : [];
            } catch {
                return [];
            }
        }
        return [];
    }

    private ProcessSpendTrajectory(months?: MonthSpend[]): void {
        const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
        const fullNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
        // The window ends at the BUSINESS month, not the browser's: at 10 PM Central on Oct 31 a
        // viewer in Pune is already in November, and the chart slid a month ahead of the books.
        const [todayYear, todayMonth] = Today().split('-').map(Number);

        const monthBuckets: MonthSpend[] = [];
        const monthMap = new Map<string, MonthSpend>();

        for (let i = 5; i >= 0; i--) {
            const d = new Date(Date.UTC(todayYear, todayMonth - 1 - i, 1));
            const key = `${d.getUTCFullYear()}-${String(d.getUTCMonth() + 1).padStart(2, '0')}`;
            const item: MonthSpend = {
                MonthLabel: `${fullNames[d.getUTCMonth()]} ${d.getUTCFullYear()}`,
                MonthShort: monthNames[d.getUTCMonth()],
                Amount: 0,
                HeightPct: 4,
                IsPeak: false,
            };
            monthBuckets.push(item);
            monthMap.set(key, item);
        }

        // Merge query results if present
        if (months && months.length > 0) {
            months.forEach(m => {
                const found = monthBuckets.find(b => b.MonthShort === m.MonthShort);
                if (found) {
                    found.Amount = Number(m.Amount) || 0;
                }
            });
        }

        // Aggregate orders to ensure live correctness for current and previous months
        if (this.Orders && this.Orders.length > 0) {
            this.Orders.forEach(o => {
                // `OrderDate` is a `date` column: its month is read off the day it names (UTC parts
                // of a driver Date, or the ISO string), never local getters — an order dated Oct 1
                // filed under September for every viewer west of Greenwich.
                const key = ToISODate(o.OrderDate)?.slice(0, 7);
                if (!key) return;
                const found = monthMap.get(key);
                if (found) {
                    const amt = Number(o.TotalGross) || 0;
                    if (found.Amount < amt) {
                        found.Amount = amt;
                    }
                }
            });
        }

        let maxVal = 0;
        monthBuckets.forEach(m => {
            if (m.Amount > maxVal) maxVal = m.Amount;
        });

        monthBuckets.forEach(m => {
            if (maxVal > 0 && m.Amount > 0) {
                m.HeightPct = Math.max(16, Math.round((m.Amount / maxVal) * 100));
                m.IsPeak = m.Amount === maxVal;
            } else {
                m.HeightPct = 4;
                m.IsPeak = false;
            }
        });

        this.SpendMonths = monthBuckets;
    }

    private SynthesizeTimeline(): void {
        const list: TimelineItem[] = [];

        if (this.Orders.length > 0) {
            this.Orders.forEach(ord => {
                const status = ord.Status || 'Confirmed';
                list.push({
                    Title: `Order (${status})`,
                    Subtitle: `${this.FormatCurrency(ord.TotalGross)} • ${this.GetPaymentStatus(ord)}`,
                    TimeAgo: this.FormatDate(ord.OrderDate),
                    Icon: 'fa-solid fa-cart-shopping',
                    Tone: 'success',
                    EntityName: MJO_ENTITIES.OrderHeader,
                    RecordID: ord.ID,
                });
            });
        }

        if (this.Subscriptions.length > 0) {
            this.Subscriptions.forEach(sub => {
                const name = sub.Product || sub.SubscriptionType || ('Subscription #' + sub.SubscriptionNumber);
                list.push({
                    Title: `Subscription Active: ${name}`,
                    Subtitle: sub.EndDate ? `Renews ${this.FormatDate(sub.EndDate)}` : 'Active Term',
                    TimeAgo: sub.StartDate ? this.FormatDate(sub.StartDate) : 'Active',
                    Icon: 'fa-solid fa-rotate',
                    Tone: 'primary',
                    EntityName: MJO_ENTITIES.Subscription,
                    RecordID: sub.ID,
                });
            });
        }

        if (list.length === 0) {
            list.push({
                Title: 'Account Provisioned',
                Subtitle: 'Customer record active and synchronized.',
                TimeAgo: 'Initial',
                Icon: 'fa-solid fa-circle-check',
                Tone: 'info',
            });
        }

        this.Timeline = list;
    }

    public ToggleCardMaximize(cardId: string, event?: MouseEvent): void {
        event?.stopPropagation();
        this.MaximizedCardId = this.MaximizedCardId === cardId ? null : cardId;
        this.cdr.markForCheck();
    }

    public OnTimelineItemClick(item: TimelineItem): void {
        if (!item.EntityName || !item.RecordID) return;
        const pk = CompositeKey.FromID(item.RecordID);
        if (this.navigationService) {
            this.navigationService.OpenEntityRecord(item.EntityName, pk);
        } else if (this.FormComponent) {
            this.FormComponent.OnFormNavigate({
                Kind: 'record',
                EntityName: item.EntityName,
                PrimaryKey: pk,
            });
        }
    }

    public OnOrderClick(orderId: string): void {
        if (!orderId) return;
        const pk = CompositeKey.FromID(orderId);
        if (this.navigationService) {
            this.navigationService.OpenEntityRecord(MJO_ENTITIES.OrderHeader, pk);
        } else if (this.FormComponent) {
            this.FormComponent.OnFormNavigate({
                Kind: 'record',
                EntityName: MJO_ENTITIES.OrderHeader,
                PrimaryKey: pk,
            });
        }
    }

    public OnSubClick(subId: string): void {
        if (!subId) return;
        const pk = CompositeKey.FromID(subId);
        if (this.navigationService) {
            this.navigationService.OpenEntityRecord(MJO_ENTITIES.Subscription, pk);
        } else if (this.FormComponent) {
            this.FormComponent.OnFormNavigate({
                Kind: 'record',
                EntityName: MJO_ENTITIES.Subscription,
                PrimaryKey: pk,
            });
        }
    }

    public OnActionClick(action: string): void {
        if (action === 'quote' && this.navigationService) {
            this.navigationService.OpenEntityRecord(MJO_ENTITIES.OrderHeader, new CompositeKey());
        }
    }

    public FormatCurrency(val: number | null | undefined): string {
        return FormatMoney(val || 0, { Round: true, Zero: '$0' });
    }

    public FormatDate(d: Date | string | null | undefined): string {
        return FormatDate(d);
    }

    public GetPaymentStatus(ord: OrderRow): string {
        if (ord.IsOverdue === true || ord.IsOverdue === 1) return 'Overdue';
        const bal = ord.Balance != null ? Number(ord.Balance) : (Number(ord.TotalGross ?? 0) - Number(ord.AmountPaid ?? 0));
        const paid = Number(ord.AmountPaid ?? 0);
        const gross = Number(ord.TotalGross ?? 0);
        if (bal <= 0 && gross > 0) return 'Paid';
        if (paid > 0) return 'PartiallyPaid';
        return 'Unpaid';
    }

    public GetPaymentBadgeClass(status: string | null | undefined): string {
        switch ((status || '').toLowerCase()) {
            case 'paid': return 'mjo-badge mjo-badge--green';
            case 'partiallypaid': return 'mjo-badge mjo-badge--amber';
            case 'overdue': return 'mjo-badge mjo-badge--amber';
            default: return 'mjo-badge mjo-badge--blue';
        }
    }

    public GetStatusBadgeClass(status: string | null | undefined): string {
        switch ((status || '').toLowerCase()) {
            case 'confirmed':
            case 'fulfilled': return 'mjo-badge mjo-badge--green';
            case 'pending': return 'mjo-badge mjo-badge--blue';
            case 'cancelled': return 'mjo-badge mjo-badge--gray';
            default: return 'mjo-badge mjo-badge--blue';
        }
    }
}
