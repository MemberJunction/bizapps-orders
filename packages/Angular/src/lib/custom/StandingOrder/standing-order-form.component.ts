/**
 * @fileoverview Custom form for `MJ_BizApps_Orders: Standing Orders` with:
 *   - 3 mutually exclusive payment modes (`Free Order` | `Saved Card / ACH` | `Invoice Terms`)
 *   - Line overrides table (`Status`, `StartDate`, `EndDate`, `MaxEditions`, `MaxUnitPrice`, `Quantity`)
 *   - Holds lane displaying `Held` `StandingOrderFulfillment` rows with Retry / Skip / Cancel calling
 *     `OrdersResolveStandingOrderHoldOperation` directly (zero data-access service layer).
 */
import { ChangeDetectionStrategy, Component, OnInit } from '@angular/core';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import { Metadata, RunView } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    LoadOrdersEngine,
    OrdersEngine,
    OrdersResolveStandingOrderHoldOperation,
    RequireUUID,
    type mjBizAppsOrdersPaymentTermsTypeEntity,
    type mjBizAppsOrdersStandingOrderEntity,
    type mjBizAppsOrdersStandingOrderFulfillmentEntity,
    type mjBizAppsOrdersStandingOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { MJO_ENTITIES } from '../../data/entity-names';

export type StandingOrderFormPaymentMode = 'Free' | 'SavedCard' | 'InvoiceTerms';

@RegisterClass(BaseFormComponent, 'MJ_BizApps_Orders: Standing Orders', 2)
@Component({
    standalone: false,
    selector: 'bizapps-standing-order-form',
    changeDetection: ChangeDetectionStrategy.OnPush,
    template: `
        @if (record) {
            <div class="mjo-so-form" data-testid="standing-order-form">
                <header class="mjo-so-header">
                    <div>
                        <h2 class="mjo-so-title">{{ record.StandingOrderNumber || 'New Standing Order' }}</h2>
                        <span class="mjo-so-sub">Automatic edition fulfillment · Payment mode: {{ ActivePaymentMode }}</span>
                    </div>
                    <span class="mjo-so-status" [attr.data-status]="record.Status">{{ record.Status }}</span>
                </header>

                <section class="mjo-so-section">
                    <h3 class="mjo-so-section-title">Payment Mode (mutually exclusive)</h3>
                    <div class="mjo-so-modes" data-testid="standing-order-payment-modes">
                        <label class="mjo-so-mode-option">
                            <input
                                type="radio"
                                name="soPaymentMode"
                                [checked]="ActivePaymentMode === 'Free'"
                                (change)="SetPaymentMode('Free')"
                                [disabled]="!EditMode"
                                data-testid="so-mode-free" />
                            <span>Free Order (100% giveaway discount)</span>
                        </label>
                        <label class="mjo-so-mode-option">
                            <input
                                type="radio"
                                name="soPaymentMode"
                                [checked]="ActivePaymentMode === 'SavedCard'"
                                (change)="SetPaymentMode('SavedCard')"
                                [disabled]="!EditMode"
                                data-testid="so-mode-card" />
                            <span>Saved Card / ACH</span>
                        </label>
                        <label class="mjo-so-mode-option">
                            <input
                                type="radio"
                                name="soPaymentMode"
                                [checked]="ActivePaymentMode === 'InvoiceTerms'"
                                (change)="SetPaymentMode('InvoiceTerms')"
                                [disabled]="!EditMode"
                                data-testid="so-mode-terms" />
                            <span>Invoice Terms (Net 30)</span>
                        </label>
                    </div>

                    @switch (ActivePaymentMode) {
                        @case ('Free') {
                            <label class="mjo-so-field">
                                <span>Free Order Reason (required)</span>
                                <input
                                    type="text"
                                    [(ngModel)]="record.FreeOrderReason"
                                    [disabled]="!EditMode"
                                    placeholder="e.g., Complimentary board member edition"
                                    data-testid="so-free-reason-input" />
                            </label>
                        }
                        @case ('SavedCard') {
                            <label class="mjo-so-field">
                                <span>Customer Payment Method ID</span>
                                <input
                                    type="text"
                                    [(ngModel)]="record.CustomerPaymentMethodID"
                                    [disabled]="!EditMode"
                                    placeholder="Saved CustomerPaymentMethod UUID"
                                    data-testid="so-cpm-input" />
                            </label>
                        }
                        @case ('InvoiceTerms') {
                            <label class="mjo-so-field">
                                <span>Payment Terms</span>
                                <select [(ngModel)]="record.PaymentTermsTypeID" [disabled]="!EditMode" data-testid="so-terms-select">
                                    <option value="">Select terms...</option>
                                    @for (t of PaymentTermsTypes; track t.ID) {
                                        <option [value]="t.ID">{{ t.Name }}</option>
                                    }
                                </select>
                            </label>
                        }
                    }
                </section>

                <section class="mjo-so-section">
                    <h3 class="mjo-so-section-title">Schedule &amp; Lifecycle</h3>
                    <div class="mjo-so-grid">
                        <label class="mjo-so-field">
                            <span>Status</span>
                            <select [(ngModel)]="record.Status" [disabled]="!EditMode" data-testid="so-status-select">
                                <option value="Active">Active</option>
                                <option value="Paused">Paused</option>
                                <option value="Ended">Ended</option>
                            </select>
                        </label>
                        <label class="mjo-so-field">
                            <span>Max Editions (default per line)</span>
                            <input type="number" min="1" [(ngModel)]="record.MaxEditions" [disabled]="!EditMode" />
                        </label>
                        @if (record.Status === 'Paused') {
                            <label class="mjo-so-field">
                                <span>Pause Source</span>
                                <input type="text" [value]="record.PauseSource || 'Manual'" disabled />
                            </label>
                            <label class="mjo-so-field">
                                <span>Pause Reason</span>
                                <input type="text" [(ngModel)]="record.PauseReason" [disabled]="!EditMode" />
                            </label>
                        }
                    </div>
                </section>

                @if (HeldFulfillments.length > 0) {
                    <section class="mjo-so-holds" data-testid="standing-order-holds-lane">
                        <h3 class="mjo-so-holds-title">Held Fulfillments ({{ HeldFulfillments.length }})</h3>
                        @if (HoldStatusMessage) {
                            <div class="mjo-so-hold-banner">{{ HoldStatusMessage }}</div>
                        }
                        @for (h of HeldFulfillments; track h.ID) {
                            <div class="mjo-so-hold-row">
                                <div>
                                    <strong>{{ h.HoldReason }}</strong>
                                    <div class="mjo-so-sub">
                                        Edition #{{ h.EditionNumber ?? '—' }} · Qty {{ h.Quantity }}
                                        @if (h.UnitPrice != null) { · Observed price {{ h.UnitPrice }} }
                                    </div>
                                </div>
                                <div class="mjo-so-hold-actions">
                                    <button type="button" class="mjo-so-btn mjo-so-btn--primary" [disabled]="ResolvingHold" (click)="ResolveHold(h.ID, 'Retry')">Retry</button>
                                    <button type="button" class="mjo-so-btn" [disabled]="ResolvingHold" (click)="ResolveHold(h.ID, 'Skip')">Skip</button>
                                    <button type="button" class="mjo-so-btn mjo-so-btn--danger" [disabled]="ResolvingHold" (click)="ResolveHold(h.ID, 'Cancel')">Cancel</button>
                                </div>
                            </div>
                        }
                    </section>
                }

                <section class="mjo-so-section" data-testid="standing-order-lines-section">
                    <h3 class="mjo-so-section-title">Tracked Series &amp; Line Overrides ({{ Lines.length }})</h3>
                    @if (Lines.length === 0) {
                        <div class="mjo-so-empty">No tracked product series lines yet.</div>
                    } @else {
                        <table class="mjo-so-table">
                            <thead>
                                <tr>
                                    <th>#</th>
                                    <th>Series Product</th>
                                    <th>Qty</th>
                                    <th>Max Unit Price</th>
                                    <th>Status Override</th>
                                    <th>Max Editions Override</th>
                                </tr>
                            </thead>
                            <tbody>
                                @for (line of Lines; track line.ID) {
                                    <tr>
                                        <td>{{ line.LineNumber }}</td>
                                        <td>{{ line.TrackedProduct || line.TrackedProductID }}</td>
                                        <td>{{ line.Quantity }}</td>
                                        <td>{{ line.MaxUnitPrice != null ? line.MaxUnitPrice : 'None' }}</td>
                                        <td>{{ line.Status || 'Inherit (' + record.Status + ')' }}</td>
                                        <td>{{ line.MaxEditions != null ? line.MaxEditions : 'Inherit (' + (record.MaxEditions ?? '∞') + ')' }}</td>
                                    </tr>
                                }
                            </tbody>
                        </table>
                    }
                </section>
            </div>
        }
    `,
    styles: [
        `
            .mjo-so-form {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-4, 16px);
                padding: var(--mj-space-4, 16px);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
            }
            .mjo-so-header {
                display: flex;
                justify-content: space-between;
                align-items: center;
                border-bottom: 1px solid var(--mj-border-subtle);
                padding-bottom: var(--mj-space-3, 12px);
            }
            .mjo-so-title {
                margin: 0;
                font-size: var(--mj-text-lg, 18px);
            }
            .mjo-so-sub {
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-muted);
            }
            .mjo-so-status {
                padding: 4px 10px;
                border-radius: var(--mj-radius-full, 999px);
                font-weight: 600;
                font-size: var(--mj-text-xs, 12px);
                background: var(--mj-bg-surface-sunken);
            }
            .mjo-so-status[data-status='Active'] { color: var(--mj-status-success); }
            .mjo-so-status[data-status='Paused'] { color: var(--mj-status-warning); }
            .mjo-so-status[data-status='Ended'] { color: var(--mj-text-muted); }
            .mjo-so-section {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2, 8px);
            }
            .mjo-so-section-title {
                margin: 0;
                font-size: var(--mj-text-sm, 13px);
                font-weight: 600;
                color: var(--mj-text-secondary);
            }
            .mjo-so-modes {
                display: flex;
                flex-wrap: wrap;
                gap: var(--mj-space-4, 16px);
            }
            .mjo-so-mode-option {
                display: flex;
                align-items: center;
                gap: 6px;
                font-size: var(--mj-text-sm, 13px);
            }
            .mjo-so-grid {
                display: grid;
                grid-template-columns: repeat(auto-fit, minmax(200px, 1fr));
                gap: var(--mj-space-3, 12px);
            }
            .mjo-so-field {
                display: flex;
                flex-direction: column;
                gap: 4px;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-secondary);
            }
            .mjo-so-field input,
            .mjo-so-field select {
                padding: 7px 10px;
                border-radius: var(--mj-radius-sm, 6px);
                border: 1px solid var(--mj-border-default);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
            }
            .mjo-so-holds {
                border: 1px solid var(--mj-status-warning);
                border-radius: var(--mj-radius-md, 8px);
                padding: var(--mj-space-3, 12px);
                background: var(--mj-bg-surface-sunken);
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2, 8px);
            }
            .mjo-so-holds-title {
                margin: 0;
                font-size: var(--mj-text-sm, 13px);
                color: var(--mj-status-warning);
            }
            .mjo-so-hold-row {
                display: flex;
                justify-content: space-between;
                align-items: center;
                gap: var(--mj-space-2, 8px);
                padding: var(--mj-space-2, 8px);
                border-radius: var(--mj-radius-sm, 6px);
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-subtle);
            }
            .mjo-so-hold-actions {
                display: flex;
                gap: 6px;
            }
            .mjo-so-btn {
                padding: 5px 10px;
                border-radius: var(--mj-radius-sm, 6px);
                border: 1px solid var(--mj-border-default);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
                font-size: var(--mj-text-xs, 12px);
                cursor: pointer;
            }
            .mjo-so-btn--primary {
                background: var(--mj-brand-primary);
                color: var(--mj-text-inverse);
                border-color: var(--mj-brand-primary);
            }
            .mjo-so-btn--danger {
                background: var(--mj-status-error);
                color: var(--mj-text-inverse);
                border-color: var(--mj-status-error);
            }
            .mjo-so-table {
                width: 100%;
                border-collapse: collapse;
                font-size: var(--mj-text-xs, 12px);
            }
            .mjo-so-table th,
            .mjo-so-table td {
                text-align: left;
                padding: 8px;
                border-bottom: 1px solid var(--mj-border-subtle);
            }
            .mjo-so-empty,
            .mjo-so-hold-banner {
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-muted);
            }
        `,
    ],
})
export class BizAppsStandingOrderFormComponent extends BaseFormComponent implements OnInit {
    public declare record: mjBizAppsOrdersStandingOrderEntity;
    public PaymentTermsTypes: mjBizAppsOrdersPaymentTermsTypeEntity[] = [];
    public Lines: mjBizAppsOrdersStandingOrderLineEntity[] = [];
    public HeldFulfillments: mjBizAppsOrdersStandingOrderFulfillmentEntity[] = [];
    public ResolvingHold = false;
    public HoldStatusMessage: string | null = null;

    public get ActivePaymentMode(): StandingOrderFormPaymentMode {
        if (this.record?.IsFreeOrder) return 'Free';
        if (this.record?.PaymentTermsTypeID) return 'InvoiceTerms';
        return 'SavedCard';
    }

    public SetPaymentMode(mode: StandingOrderFormPaymentMode): void {
        if (!this.record || !this.EditMode) return;
        if (mode === 'Free') {
            this.record.IsFreeOrder = true;
            this.record.CustomerPaymentMethodID = null;
            this.record.PaymentTermsTypeID = null;
        } else if (mode === 'SavedCard') {
            this.record.IsFreeOrder = false;
            this.record.FreeOrderReason = null;
            this.record.PaymentTermsTypeID = null;
        } else {
            this.record.IsFreeOrder = false;
            this.record.FreeOrderReason = null;
            this.record.CustomerPaymentMethodID = null;
        }
        this.cdr.markForCheck();
    }

    public override async ngOnInit(): Promise<void> {
        await super.ngOnInit();
        await LoadOrdersEngine(Metadata.Provider, Metadata.Provider.CurrentUser);
        this.PaymentTermsTypes = [...OrdersEngine.Instance.PaymentTermsTypes];
        await this.loadLinesAndHolds();
    }

    private async loadLinesAndHolds(): Promise<void> {
        if (!this.record?.IsSaved || !this.record?.ID) return;
        const soID = RequireUUID(this.record.ID, 'StandingOrderID');
        const rv = RunView.FromMetadataProvider(Metadata.Provider);
        const linesRes = await rv.RunView<mjBizAppsOrdersStandingOrderLineEntity>(
            {
                EntityName: MJO_ENTITIES.StandingOrderLine,
                ExtraFilter: `StandingOrderID = '${soID}'`,
                OrderBy: 'LineNumber ASC',
                ResultType: 'entity_object',
            },
            Metadata.Provider.CurrentUser,
        );
        this.Lines = linesRes.Success ? linesRes.Results ?? [] : [];

        if (this.Lines.length > 0) {
            const lineIDs = this.Lines.map((l) => `'${RequireUUID(l.ID, 'StandingOrderLineID')}'`).join(',');
            const holdsRes = await rv.RunView<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
                {
                    EntityName: MJO_ENTITIES.StandingOrderFulfillment,
                    ExtraFilter: `StandingOrderLineID IN (${lineIDs}) AND Status = 'Held'`,
                    OrderBy: 'ProcessedAt DESC',
                    ResultType: 'entity_object',
                },
                Metadata.Provider.CurrentUser,
            );
            this.HeldFulfillments = holdsRes.Success ? holdsRes.Results ?? [] : [];
        } else {
            this.HeldFulfillments = [];
        }
        this.cdr.markForCheck();
    }

    public async ResolveHold(fulfillmentID: string, action: 'Retry' | 'Skip' | 'Cancel'): Promise<void> {
        this.ResolvingHold = true;
        this.HoldStatusMessage = null;
        this.cdr.markForCheck();
        try {
            const op = new OrdersResolveStandingOrderHoldOperation();
            const res = await op.Execute({ StandingOrderFulfillmentIDs: [fulfillmentID], Action: action });
            if (!res.Success || !res.Output?.Success) {
                throw new Error(res.ErrorMessage || res.Output?.Failures?.[0]?.Error || 'Hold resolution failed.');
            }
            this.HoldStatusMessage = `Hold resolved (${action}).`;
            await this.loadLinesAndHolds();
        } catch (err) {
            this.HoldStatusMessage = err instanceof Error ? err.message : 'Could not resolve hold.';
        } finally {
            this.ResolvingHold = false;
            this.cdr.markForCheck();
        }
    }
}

export function LoadStandingOrderFormComponent(): void {
    // tree-shaking anchor
}
