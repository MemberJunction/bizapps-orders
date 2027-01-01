/**
 * @fileoverview Custom form for `MJ_BizApps_Orders: Standing Orders` (F-13 & F-29):
 *   - Wrapped in `<mj-record-form-container>` for standard MJ Explorer toolbar & persistence
 *   - Full header inputs: StandingOrderNumber, CompanyID, BillTo, ShipToAddressID, StartDate, EndDate
 *   - Explicitly tracked 3 mutually exclusive payment modes (`Free` | `SavedCard` | `InvoiceTerms`)
 *   - Add & edit StandingOrderLine rows with per-line override fields
 *   - Holds lane displaying `Held` `StandingOrderFulfillment` rows invoking
 *     `OrdersResolveStandingOrderHoldOperation` directly (zero data-access service layer)
 *   - Uses `record.ProviderToUse` (multi-provider safe)
 */
import { ChangeDetectionStrategy, Component, OnInit } from '@angular/core';
import { BaseFormComponent } from '@memberjunction/ng-base-forms';
import { Metadata, RunView, type IMetadataProvider } from '@memberjunction/core';
import { RegisterClass } from '@memberjunction/global';
import {
    LoadOrdersEngine,
    OrdersEngine,
    OrdersResolveStandingOrderHoldOperation,
    OrdersRunStandingOrdersOperation,
    RequireUUID,
    type OrdersRunStandingOrdersOutput,
    type mjBizAppsOrdersPaymentTermsTypeEntity,
    type mjBizAppsOrdersProductEntity,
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
            <mj-record-form-container
                [Record]="record"
                [FormComponent]="this"
                (Navigate)="OnFormNavigate($event)"
                (DeleteRequested)="OnDeleteRequested()"
                (FavoriteToggled)="OnFavoriteToggled()"
                (HistoryRequested)="OnHistoryRequested()"
                (ListManagementRequested)="OnListManagementRequested()">
                <div class="mjo-so-form" data-testid="standing-order-form">
                    <header class="mjo-so-header">
                        <div>
                            <h2 class="mjo-so-title">{{ record.StandingOrderNumber || 'New Standing Order' }}</h2>
                            <span class="mjo-so-sub">Automatic edition fulfillment · Payment mode: {{ ActivePaymentMode }}</span>
                        </div>
                        <div class="mjo-so-header-actions">
                            @if (record.IsSaved) {
                                <button
                                    type="button"
                                    class="mjo-so-btn"
                                    [disabled]="RunningPreview"
                                    (click)="RunDryRunPreview()"
                                    data-testid="standing-order-preview-btn">
                                    {{ RunningPreview ? 'Running preview…' : 'Dry-Run Preview' }}
                                </button>
                            }
                            <span class="mjo-so-status" [attr.data-status]="record.Status">{{ record.Status }}</span>
                        </div>
                    </header>

                    <section class="mjo-so-section">
                        <h3 class="mjo-so-section-title">Header &amp; Parties</h3>
                        <div class="mjo-so-grid">
                            <label class="mjo-so-field">
                                <span>Standing Order Number (auto-generated if blank)</span>
                                <input type="text" [(ngModel)]="record.StandingOrderNumber" [disabled]="!EditMode" data-testid="so-number-input" />
                            </label>
                            <div class="mjo-so-field">
                                <mj-form-field
                                    [Record]="record"
                                    [ShowLabel]="true"
                                    FieldName="CompanyID"
                                    Type="textbox"
                                    [EditMode]="EditMode"
                                    [FormContext]="formContext"
                                    LinkType="Record">
                                </mj-form-field>
                            </div>
                            <div class="mjo-so-field">
                                <mj-form-field
                                    [Record]="record"
                                    [ShowLabel]="true"
                                    FieldName="BillToOrganizationID"
                                    Type="textbox"
                                    [EditMode]="EditMode"
                                    [FormContext]="formContext"
                                    LinkType="Record">
                                </mj-form-field>
                            </div>
                            <div class="mjo-so-field">
                                <mj-form-field
                                    [Record]="record"
                                    [ShowLabel]="true"
                                    FieldName="BillToPersonID"
                                    Type="textbox"
                                    [EditMode]="EditMode"
                                    [FormContext]="formContext"
                                    LinkType="Record">
                                </mj-form-field>
                            </div>
                            <div class="mjo-so-field">
                                <mj-form-field
                                    [Record]="record"
                                    [ShowLabel]="true"
                                    FieldName="ShipToAddressID"
                                    Type="textbox"
                                    [EditMode]="EditMode"
                                    [FormContext]="formContext"
                                    LinkType="Record">
                                </mj-form-field>
                            </div>
                            <div class="mjo-so-field">
                                <mj-form-field
                                    [Record]="record"
                                    [ShowLabel]="true"
                                    FieldName="StartDate"
                                    Type="datepicker"
                                    [EditMode]="EditMode"
                                    [FormContext]="formContext">
                                </mj-form-field>
                            </div>
                            <div class="mjo-so-field">
                                <mj-form-field
                                    [Record]="record"
                                    [ShowLabel]="true"
                                    FieldName="EndDate"
                                    Type="datepicker"
                                    [EditMode]="EditMode"
                                    [FormContext]="formContext">
                                </mj-form-field>
                            </div>
                        </div>
                    </section>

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
                                <div class="mjo-so-field">
                                    <mj-form-field
                                        [Record]="record"
                                        [ShowLabel]="true"
                                        FieldName="CustomerPaymentMethodID"
                                        Type="textbox"
                                        [EditMode]="EditMode"
                                        [FormContext]="formContext"
                                        LinkType="Record">
                                    </mj-form-field>
                                </div>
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
                                <select [(ngModel)]="record.Status" [disabled]="!EditMode" (ngModelChange)="OnStatusChange($event)" data-testid="so-status-select">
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
                                    <span>Pause Reason (required)</span>
                                    <input type="text" [(ngModel)]="record.PauseReason" [disabled]="!EditMode" data-testid="so-pause-reason-input" />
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
                                            @if (h.OrderHeaderID) { · Draft order blocked from fulfillment queue }
                                        </div>
                                        <div class="mjo-so-hold-task" data-testid="standing-order-review-task-badge">
                                            Linked via <strong>Task Links</strong>: <code>ORDERS_STANDING_ORDER_REVIEW</code>
                                            @if (h.OrderHeader) { · Order {{ h.OrderHeader }} }
                                        </div>
                                        @if (IsCardHold(h.HoldReason)) {
                                            <label class="mjo-so-field">
                                                <span>Retry with payment method</span>
                                                <select [(ngModel)]="RetryPaymentMethodID" data-testid="standing-order-retry-cpm-select">
                                                    <option value="">Keep current saved payment method</option>
                                                    @for (pm of CustomerPaymentMethods; track pm.ID) {
                                                        <option [value]="pm.ID">{{ pm.DisplayLabel || pm.ID }}</option>
                                                    }
                                                </select>
                                            </label>
                                        }
                                        @if (h.HoldReason === 'PaymentOutcomeUnknown') {
                                            <div class="mjo-so-sub" data-testid="standing-order-unknown-payment-warning">
                                                <strong>Warning:</strong> Gateway payment outcome is unknown. Check the payment portal first: if no charge exists, check the confirmation box below before clicking Retry, Skip, or Cancel (Skip/Cancel voids the order rather than deleting it). If a charge succeeded, ensure the settled PaymentIntent is recorded and click Retry for capture-only recovery.
                                                <label class="mjo-so-inline-confirm">
                                                    <input
                                                        type="checkbox"
                                                        [(ngModel)]="ConfirmNoChargeByHoldID[h.ID]"
                                                        data-testid="standing-order-confirm-no-charge-checkbox" />
                                                    <span>Confirmed no gateway charge exists</span>
                                                </label>
                                                <input
                                                    type="text"
                                                    [(ngModel)]="ConfirmNoChargeNoteByHoldID[h.ID]"
                                                    placeholder="Verification note"
                                                    aria-label="Gateway verification note" />
                                            </div>
                                        }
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
                        @if (LineError) {
                            <div class="mjo-so-hold-banner">{{ LineError }}</div>
                        }
                        @if (Lines.length === 0) {
                            <div class="mjo-so-empty">No tracked product series lines yet.</div>
                        } @else {
                            <table class="mjo-so-table">
                                <thead>
                                    <tr>
                                        <th>#</th>
                                        <th>Series Product</th>
                                        <th>Qty (Min/Max)</th>
                                        <th>Max Unit Price</th>
                                        <th>Status Override</th>
                                        <th>Window &amp; Editions</th>
                                        <th>Include Current</th>
                                        @if (EditMode) {
                                            <th>Actions</th>
                                        }
                                    </tr>
                                </thead>
                                <tbody>
                                    @for (line of Lines; track line.ID) {
                                        @if (EditingLineID === line.ID) {
                                            <tr data-testid="standing-order-edit-line-row">
                                                <td>{{ line.LineNumber }}</td>
                                                <td>{{ line.TrackedProduct || line.TrackedProductID }}</td>
                                                <td>
                                                    <div class="mjo-so-inline-fields">
                                                        <input type="number" min="1" [(ngModel)]="line.Quantity" aria-label="Quantity" />
                                                        <input type="number" min="1" [(ngModel)]="line.MinQuantity" placeholder="Min" aria-label="Min Quantity" />
                                                        <input type="number" min="1" [(ngModel)]="line.MaxQuantity" placeholder="Max" aria-label="Max Quantity" />
                                                    </div>
                                                </td>
                                                <td>
                                                    <input type="number" min="0" step="0.01" [(ngModel)]="line.MaxUnitPrice" placeholder="None" aria-label="Max Unit Price" />
                                                </td>
                                                <td>
                                                    <div class="mjo-so-inline-fields">
                                                        <select [(ngModel)]="line.Status" aria-label="Line Status Override">
                                                            <option [ngValue]="null">Inherit ({{ record.Status }})</option>
                                                            <option value="Active">Active</option>
                                                            <option value="Paused">Paused</option>
                                                            <option value="Ended">Ended</option>
                                                        </select>
                                                        @if (line.Status === 'Paused') {
                                                            <input type="text" [(ngModel)]="line.PauseReason" placeholder="Pause reason (required)" aria-label="Line Pause Reason" />
                                                        }
                                                    </div>
                                                </td>
                                                <td>
                                                    <div class="mjo-so-inline-fields">
                                                        <input type="date" [ngModel]="FormatDateInput(line.StartDate)" (ngModelChange)="SetLineDate(line, 'StartDate', $event)" aria-label="Line Start Date" />
                                                        <input type="date" [ngModel]="FormatDateInput(line.EndDate)" (ngModelChange)="SetLineDate(line, 'EndDate', $event)" aria-label="Line End Date" />
                                                        <input type="number" min="1" [(ngModel)]="line.MaxEditions" placeholder="Inherit" aria-label="Line Max Editions" />
                                                    </div>
                                                </td>
                                                <td>
                                                    <input type="checkbox" [(ngModel)]="line.IncludeCurrentEdition" aria-label="Include Current Edition" />
                                                </td>
                                                <td>
                                                    <div class="mjo-so-hold-actions">
                                                        <button type="button" class="mjo-so-btn mjo-so-btn--primary" [disabled]="SavingLine" (click)="SaveLine(line)" data-testid="standing-order-save-line-btn">Save</button>
                                                        <button type="button" class="mjo-so-btn" [disabled]="SavingLine" (click)="CancelEditLine()">Cancel</button>
                                                    </div>
                                                </td>
                                            </tr>
                                        } @else {
                                            <tr>
                                                <td>{{ line.LineNumber }}</td>
                                                <td>{{ line.TrackedProduct || line.TrackedProductID }}</td>
                                                <td>{{ line.Quantity }} ({{ line.MinQuantity ?? '—' }}/{{ line.MaxQuantity ?? '—' }})</td>
                                                <td>{{ line.MaxUnitPrice != null ? line.MaxUnitPrice : 'None' }}</td>
                                                <td>
                                                    {{ line.Status || 'Inherit (' + record.Status + ')' }}
                                                    @if (line.Status === 'Paused' && line.PauseReason) {
                                                        <div class="mjo-so-sub">{{ line.PauseReason }}</div>
                                                    }
                                                </td>
                                                <td>
                                                    {{ FormatDateInput(line.StartDate) || 'Inherit' }} → {{ FormatDateInput(line.EndDate) || 'Inherit' }} ·
                                                    {{ line.MaxEditions != null ? line.MaxEditions : 'Inherit (' + (record.MaxEditions ?? '∞') + ')' }}
                                                </td>
                                                <td>{{ line.IncludeCurrentEdition ? 'Yes' : 'No' }}</td>
                                                @if (EditMode) {
                                                    <td>
                                                        <button type="button" class="mjo-so-btn" (click)="StartEditLine(line)" data-testid="standing-order-edit-line-btn">Edit</button>
                                                    </td>
                                                }
                                            </tr>
                                        }
                                    }
                                </tbody>
                            </table>
                        }

                        @if (EditMode && record.IsSaved) {
                            <div class="mjo-so-add-line" data-testid="standing-order-add-line">
                                <label class="mjo-so-field">
                                    <span>Add Series Product</span>
                                    <select [(ngModel)]="NewLineProductID">
                                        <option value="">Select product...</option>
                                        @for (prod of Products; track prod.ID) {
                                            <option [value]="prod.ID">{{ prod.Name }}{{ prod.EditionNumber ? ' (Ed. ' + prod.EditionNumber + ')' : '' }}</option>
                                        }
                                    </select>
                                </label>
                                <label class="mjo-so-field">
                                    <span>Qty</span>
                                    <input type="number" min="1" [(ngModel)]="NewLineQuantity" />
                                </label>
                                <label class="mjo-so-field">
                                    <span>Max Unit Price</span>
                                    <input type="number" min="0" step="0.01" [(ngModel)]="NewLineMaxUnitPrice" placeholder="Optional" />
                                </label>
                                <label class="mjo-so-field">
                                    <span>Max Editions</span>
                                    <input type="number" min="1" [(ngModel)]="NewLineMaxEditions" placeholder="Inherit" />
                                </label>
                                <button
                                    type="button"
                                    class="mjo-so-btn mjo-so-btn--primary"
                                    [disabled]="!NewLineProductID || AddingLine"
                                    (click)="AddLine()">
                                    Add line
                                </button>
                            </div>
                        }
                    </section>

                    @if (PreviewOutput || PreviewError) {
                        <section class="mjo-so-preview" data-testid="standing-order-dry-run-preview">
                            <div class="mjo-so-preview-head">
                                <div>
                                    <h3 class="mjo-so-section-title">Standing Order Dry-Run Preview</h3>
                                    <span class="mjo-so-sub">Preview = true · Evaluates qualifying editions &amp; grouping with zero database writes</span>
                                </div>
                                <span class="mjo-so-badge mjo-so-badge--info">Dry-Run Only (0 Writes)</span>
                            </div>
                            @if (PreviewError) {
                                <div class="mjo-so-hold-banner">{{ PreviewError }}</div>
                            }
                            @if (PreviewOutput) {
                                <div class="mjo-so-preview-grid">
                                    @for (grp of PreviewOutput.ProposedOrders; track grp.GroupKey) {
                                        <div class="mjo-so-preview-card" data-testid="standing-order-preview-group">
                                            <div class="mjo-so-preview-head">
                                                <strong>Grouped Order · {{ grp.PaymentMode }}</strong>
                                                <span class="mjo-so-badge mjo-so-badge--ok">
                                                    {{ grp.Lines.length }} line(s) · Est. {{ FormatMoney(grp.EstimatedTotal) }}
                                                </span>
                                            </div>
                                            <table class="mjo-so-table">
                                                <thead>
                                                    <tr>
                                                        <th>Edition</th>
                                                        <th>Product</th>
                                                        <th>Qty</th>
                                                        <th>Unit Price</th>
                                                    </tr>
                                                </thead>
                                                <tbody>
                                                    @for (pl of grp.Lines; track pl.StandingOrderLineID + ':' + pl.ProductID) {
                                                        <tr>
                                                            <td>Ed. #{{ pl.EditionNumber ?? '—' }}</td>
                                                            <td>{{ ProductNameByID(pl.ProductID) }}</td>
                                                            <td>{{ pl.Quantity }}</td>
                                                            <td>
                                                                {{ FormatMoney(pl.UnitPrice) }}
                                                                @if (pl.CapExceeded) {
                                                                    <span class="mjo-so-badge" data-fstatus="Held">Cap Exceeded</span>
                                                                }
                                                            </td>
                                                        </tr>
                                                    }
                                                </tbody>
                                            </table>
                                            @if (grp.Skipped.length > 0) {
                                                <div class="mjo-so-sub" data-testid="standing-order-preview-skipped">
                                                    <strong>Skipped Superseded Editions ({{ grp.Skipped.length }}):</strong>
                                                    @for (sk of grp.Skipped; track sk.StandingOrderLineID + ':' + sk.ProductID) {
                                                        <div>{{ ProductNameByID(sk.ProductID) }} — <code>{{ sk.Reason }}</code></div>
                                                    }
                                                </div>
                                            }
                                        </div>
                                    }
                                    @if (PreviewOutput.Held.length > 0) {
                                        <div class="mjo-so-preview-card" data-testid="standing-order-preview-held">
                                            <strong>Projected Holds ({{ PreviewOutput.Held.length }})</strong>
                                            @for (hl of PreviewOutput.Held; track hl.StandingOrderID + ':' + (hl.StandingOrderLineID || 'grp') + ':' + hl.Reason) {
                                                <div class="mjo-so-sub">
                                                    {{ LineLabelByID(hl.StandingOrderLineID) }} — <code>{{ hl.Reason }}</code>
                                                    @if (hl.TaskID) { · Linked <code>ORDERS_STANDING_ORDER_REVIEW</code> Task }
                                                </div>
                                            }
                                        </div>
                                    }
                                </div>
                            }
                        </section>
                    }

                    @if (FulfillmentHistory.length > 0) {
                        <section class="mjo-so-section" data-testid="standing-order-fulfillment-history">
                            <div class="mjo-so-preview-head">
                                <div>
                                    <h3 class="mjo-so-section-title">Fulfillment History Audit Trail ({{ FulfillmentHistory.length }})</h3>
                                    <span class="mjo-so-sub">Zero-duplicate edition tracking enforced by <code>UQ_StandingOrderFulfillment_Line_Product</code></span>
                                </div>
                                <span class="mjo-so-badge mjo-so-badge--ok">Unique (Line, Edition) Enforced</span>
                            </div>
                            <table class="mjo-so-table">
                                <thead>
                                    <tr>
                                        <th>Edition</th>
                                        <th>Fulfilled Product</th>
                                        <th>Qty</th>
                                        <th>Unit Price</th>
                                        <th>Status</th>
                                        <th>Reason / Order</th>
                                        <th>Processed</th>
                                    </tr>
                                </thead>
                                <tbody>
                                    @for (fh of FulfillmentHistory; track fh.ID) {
                                        <tr data-testid="standing-order-history-row">
                                            <td>Ed. #{{ fh.EditionNumber ?? '—' }}</td>
                                            <td>{{ fh.FulfilledProduct || ProductNameByID(fh.FulfilledProductID) }}</td>
                                            <td>{{ fh.Quantity }}</td>
                                            <td>{{ fh.UnitPrice != null ? FormatMoney(fh.UnitPrice) : '—' }}</td>
                                            <td>
                                                <span class="mjo-so-badge" [attr.data-fstatus]="fh.Status">{{ fh.Status }}</span>
                                            </td>
                                            <td>
                                                @if (fh.OrderHeader) {
                                                    <span>{{ fh.OrderHeader }}</span>
                                                } @else if (fh.SkipReason) {
                                                    <code>{{ fh.SkipReason }}</code>
                                                } @else if (fh.HoldReason) {
                                                    <code>{{ fh.HoldReason }}</code>
                                                } @else {
                                                    <span>—</span>
                                                }
                                            </td>
                                            <td>{{ FormatDateInput(fh.ProcessedAt || fh.RunAsOfDate) }}</td>
                                        </tr>
                                    }
                                </tbody>
                            </table>
                        </section>
                    }
                </div>
            </mj-record-form-container>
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
                grid-template-columns: repeat(auto-fit, minmax(240px, 1fr));
                gap: var(--mj-space-3, 12px);
            }
            .mjo-so-field {
                display: flex;
                flex-direction: column;
                gap: 4px;
                font-size: var(--mj-text-xs, 12px);
                color: var(--mj-text-secondary);
                min-width: 0;
            }
            /* Stack mj-form-field label above control inside multi-column cards so the default
               200px horizontal label column never squeezes FK/date inputs to a sliver. */
            .mjo-so-field ::ng-deep .mj-forms-field {
                display: flex;
                flex-direction: column;
                align-items: stretch;
                gap: 4px;
                padding: 0;
            }
            .mjo-so-field ::ng-deep .mj-forms-field-label {
                font-size: var(--mj-text-xs, 12px);
                font-weight: 500;
                color: var(--mj-text-secondary);
                padding-top: 0;
            }
            .mjo-so-field ::ng-deep .mj-forms-field--editing:hover {
                margin: 0;
                padding: 0;
            }
            .mjo-so-field ::ng-deep .mj-fk-search .mj-forms-field-input {
                padding-right: 48px;
                text-overflow: ellipsis;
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
            .mjo-so-inline-confirm {
                display: inline-flex;
                align-items: center;
                gap: 6px;
                margin-right: 8px;
                color: var(--mj-text-primary);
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
            .mjo-so-add-line {
                display: flex;
                flex-wrap: wrap;
                gap: var(--mj-space-2, 8px);
                align-items: flex-end;
                padding-top: var(--mj-space-2, 8px);
                border-top: 1px solid var(--mj-border-subtle);
            }
            .mjo-so-inline-fields {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-1, 4px);
            }
            .mjo-so-header-actions {
                display: flex;
                align-items: center;
                gap: 8px;
            }
            .mjo-so-hold-task {
                margin-top: 4px;
                font-size: 11px;
                color: var(--mj-text-secondary);
            }
            .mjo-so-preview {
                border: 1px solid var(--mj-status-info-border, var(--mj-border-default));
                border-radius: var(--mj-radius-md, 8px);
                padding: var(--mj-space-3, 12px);
                background: var(--mj-bg-surface-sunken);
                display: flex;
                flex-direction: column;
                gap: 10px;
            }
            .mjo-so-preview-head {
                display: flex;
                justify-content: space-between;
                align-items: center;
                gap: 8px;
                flex-wrap: wrap;
            }
            .mjo-so-preview-grid {
                display: flex;
                flex-direction: column;
                gap: 8px;
            }
            .mjo-so-preview-card {
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-subtle);
                border-radius: var(--mj-radius-sm, 6px);
                padding: 10px 12px;
                display: flex;
                flex-direction: column;
                gap: 6px;
            }
            .mjo-so-badge {
                display: inline-flex;
                align-items: center;
                padding: 2px 9px;
                border-radius: 999px;
                font-size: 11px;
                font-weight: 600;
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-secondary);
            }
            .mjo-so-badge--ok,
            .mjo-so-badge[data-fstatus='Ordered'] {
                background: var(--mj-status-success-bg, #ecfdf5);
                color: var(--mj-status-success-text, #047857);
            }
            .mjo-so-badge--info {
                background: var(--mj-status-info-bg, #eff6ff);
                color: var(--mj-status-info-text, #1d4ed8);
            }
            .mjo-so-badge[data-fstatus='Held'] {
                background: var(--mj-status-warning-bg, #fffbeb);
                color: var(--mj-status-warning-text, #b45309);
            }
            .mjo-so-badge[data-fstatus='Skipped'],
            .mjo-so-badge[data-fstatus='Cancelled'] {
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-muted);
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
    public Products: mjBizAppsOrdersProductEntity[] = [];
    public Lines: mjBizAppsOrdersStandingOrderLineEntity[] = [];
    public HeldFulfillments: mjBizAppsOrdersStandingOrderFulfillmentEntity[] = [];
    public FulfillmentHistory: mjBizAppsOrdersStandingOrderFulfillmentEntity[] = [];
    public RunningPreview = false;
    public PreviewOutput: OrdersRunStandingOrdersOutput | null = null;
    public PreviewError: string | null = null;
    public ResolvingHold = false;
    public HoldStatusMessage: string | null = null;
    public AddingLine = false;
    public LineError: string | null = null;

    public NewLineProductID = '';
    public NewLineQuantity = 1;
    public NewLineMaxUnitPrice: number | null = null;
    public NewLineMaxEditions: number | null = null;
    public EditingLineID: string | null = null;
    public SavingLine = false;
    public CustomerPaymentMethods: Array<{ ID: string; DisplayLabel: string | null }> = [];
    public RetryPaymentMethodID = '';
    /** F-2 (Cycle 4): Per-hold operator confirmation that no gateway charge exists before Skip/Cancel on PaymentOutcomeUnknown. */
    public ConfirmNoChargeByHoldID: Record<string, boolean> = {};
    public ConfirmNoChargeNoteByHoldID: Record<string, string> = {};

    /** F-13: Track selected payment mode explicitly so choosing InvoiceTerms renders the terms picker even before a terms ID is chosen. */
    private selectedPaymentMode: StandingOrderFormPaymentMode | null = null;

    private get activeProvider(): IMetadataProvider {
        return this.ProviderToUse ?? Metadata.Provider;
    }

    public get ActivePaymentMode(): StandingOrderFormPaymentMode {
        if (this.selectedPaymentMode) return this.selectedPaymentMode;
        if (this.record?.IsFreeOrder) return 'Free';
        if (this.record?.PaymentTermsTypeID) return 'InvoiceTerms';
        return 'SavedCard';
    }

    public SetPaymentMode(mode: StandingOrderFormPaymentMode): void {
        if (!this.record || !this.EditMode) return;
        this.selectedPaymentMode = mode;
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

    public OnStatusChange(status: mjBizAppsOrdersStandingOrderEntity['Status']): void {
        if (!this.record) return;
        if (status === 'Paused') {
            if (!this.record.PausedAt) this.record.PausedAt = new Date();
            if (!this.record.PauseSource) this.record.PauseSource = 'Manual';
        }
        this.cdr.markForCheck();
    }

    public override async ngOnInit(): Promise<void> {
        await super.ngOnInit();
        const provider = this.activeProvider;
        await LoadOrdersEngine(provider, provider.CurrentUser);
        this.PaymentTermsTypes = [...OrdersEngine.Instance.PaymentTermsTypes];
        this.Products = [...OrdersEngine.Instance.Products].filter((p) => p.Status === 'Active');
        await this.loadLinesAndHolds();
    }

    public async AddLine(): Promise<void> {
        if (!this.record?.IsSaved || !this.record?.ID || !this.NewLineProductID) return;
        this.AddingLine = true;
        this.LineError = null;
        this.cdr.markForCheck();
        try {
            const provider = this.activeProvider;
            const line = await provider.GetEntityObject<mjBizAppsOrdersStandingOrderLineEntity>(
                MJO_ENTITIES.StandingOrderLine,
                provider.CurrentUser,
            );
            line.NewRecord();
            line.StandingOrderID = this.record.ID;
            line.LineNumber = this.Lines.reduce((m, l) => Math.max(m, Number(l.LineNumber ?? 0)), 0) + 1;
            line.TrackedProductID = this.NewLineProductID;
            line.Quantity = Math.max(1, Number(this.NewLineQuantity ?? 1));
            line.MaxUnitPrice = this.NewLineMaxUnitPrice != null ? Number(this.NewLineMaxUnitPrice) : null;
            line.MaxEditions = this.NewLineMaxEditions != null ? Number(this.NewLineMaxEditions) : null;
            if (!(await line.Save())) {
                throw new Error(line.LatestResult?.CompleteMessage || 'Could not add standing order line.');
            }
            this.NewLineProductID = '';
            this.NewLineQuantity = 1;
            this.NewLineMaxUnitPrice = null;
            this.NewLineMaxEditions = null;
            await this.loadLinesAndHolds();
        } catch (err) {
            this.LineError = err instanceof Error ? err.message : 'Could not add standing order line.';
        } finally {
            this.AddingLine = false;
            this.cdr.markForCheck();
        }
    }

    private async loadLinesAndHolds(): Promise<void> {
        if (!this.record?.IsSaved || !this.record?.ID) return;
        const provider = this.activeProvider;
        const soID = RequireUUID(this.record.ID, 'StandingOrderID');
        const rv = RunView.FromMetadataProvider(provider);

        // F-11: Batch independent StandingOrderLine and CustomerPaymentMethod reads into ONE RunViews call (Rule 3)!
        const ownerClauses: string[] = [];
        if (this.record.BillToPersonID) {
            ownerClauses.push(`OwnerPersonID = '${RequireUUID(this.record.BillToPersonID, 'BillToPersonID')}'`);
        }
        if (this.record.BillToOrganizationID) {
            ownerClauses.push(`OwnerOrganizationID = '${RequireUUID(this.record.BillToOrganizationID, 'BillToOrganizationID')}'`);
        }
        const batchQueries: Array<{
            EntityName: string;
            ExtraFilter: string;
            OrderBy: string;
            Fields?: string[];
            ResultType: 'entity_object' | 'simple';
        }> = [
            {
                EntityName: MJO_ENTITIES.StandingOrderLine,
                ExtraFilter: `StandingOrderID = '${soID}'`,
                OrderBy: 'LineNumber ASC',
                ResultType: 'entity_object',
            },
        ];
        if (ownerClauses.length > 0) {
            batchQueries.push({
                EntityName: MJO_ENTITIES.CustomerPaymentMethod,
                ExtraFilter: `IsActive = 1 AND (${ownerClauses.join(' OR ')})`,
                Fields: ['ID', 'Nickname', 'PaymentDetail'],
                OrderBy: 'IsDefault DESC, Nickname ASC',
                ResultType: 'simple',
            });
        }

        const batchResults = await rv.RunViews(batchQueries, provider.CurrentUser);
        const linesRes = batchResults?.[0];
        this.Lines = linesRes?.Success
            ? ((linesRes.Results as mjBizAppsOrdersStandingOrderLineEntity[] | undefined) ?? [])
            : [];

        if (ownerClauses.length > 0) {
            const pmRes = batchResults?.[1];
            if (pmRes?.Success) {
                const pmRows =
                    (pmRes.Results as Array<{ ID: string; Nickname?: string | null; PaymentDetail?: string | null }> | undefined) ?? [];
                this.CustomerPaymentMethods = pmRows.map((r) => ({
                    ID: r.ID,
                    DisplayLabel: r.Nickname || r.PaymentDetail || r.ID,
                }));
            } else {
                this.CustomerPaymentMethods = [];
                this.HoldStatusMessage = `Could not load saved payment methods: ${pmRes?.ErrorMessage || 'query failed'}`;
            }
        } else {
            this.CustomerPaymentMethods = [];
        }

        if (this.Lines.length > 0) {
            const lineIDs = this.Lines.map((l) => `'${RequireUUID(l.ID, 'StandingOrderLineID')}'`).join(',');
            const fulfRes = await rv.RunView<mjBizAppsOrdersStandingOrderFulfillmentEntity>(
                {
                    EntityName: MJO_ENTITIES.StandingOrderFulfillment,
                    ExtraFilter: `StandingOrderLineID IN (${lineIDs})`,
                    OrderBy: 'ProcessedAt DESC',
                    ResultType: 'entity_object',
                },
                provider.CurrentUser,
            );
            const allFulfillments = fulfRes.Success ? fulfRes.Results ?? [] : [];
            this.FulfillmentHistory = allFulfillments;
            this.HeldFulfillments = allFulfillments.filter((f) => f.Status === 'Held');
        } else {
            this.FulfillmentHistory = [];
            this.HeldFulfillments = [];
        }
        this.cdr.markForCheck();
    }

    public async RunDryRunPreview(): Promise<void> {
        if (!this.record?.IsSaved || !this.record?.ID || this.RunningPreview) return;
        this.RunningPreview = true;
        this.PreviewError = null;
        this.cdr.markForCheck();
        try {
            const op = new OrdersRunStandingOrdersOperation();
            const res = await op.Execute({
                StandingOrderIDs: [this.record.ID],
                Preview: true,
            });
            if (!res.Success || !res.Output) {
                throw new Error(res.ErrorMessage || 'Dry-run preview failed.');
            }
            this.PreviewOutput = res.Output;
        } catch (err) {
            this.PreviewError = err instanceof Error ? err.message : 'Dry-run preview failed.';
        } finally {
            this.RunningPreview = false;
            this.cdr.markForCheck();
        }
    }

    public LineLabelByID(lineID: string | null | undefined): string {
        if (!lineID) return 'Standing Order Group';
        const match = this.Lines.find((l) => l.ID.toLowerCase() === lineID.toLowerCase());
        if (!match) return 'Standing Order Line';
        const prod = match.TrackedProduct || this.ProductNameByID(match.TrackedProductID);
        return `Line #${match.LineNumber} · ${prod}`;
    }

    public ProductNameByID(productID: string | null | undefined): string {
        if (!productID) return '—';
        const match = this.Products.find((p) => p.ID.toLowerCase() === productID.toLowerCase());
        return match?.Name ?? OrdersEngine.Instance.ProductByID(productID)?.Name ?? productID;
    }

    public FormatMoney(amount: number | null | undefined): string {
        return amount != null ? `$${Number(amount).toFixed(2)}` : '—';
    }

    public IsCardHold(holdReason: string | null | undefined): boolean {
        return (
            holdReason === 'PaymentDeclined' ||
            holdReason === 'CardInactive' ||
            holdReason === 'AuthenticationRequired' ||
            holdReason === 'PaymentOutcomeUnknown'
        );
    }

    public FormatDateInput(val: Date | string | null | undefined): string {
        if (!val) return '';
        const d = val instanceof Date ? val : new Date(val);
        return Number.isNaN(d.getTime()) ? '' : d.toISOString().slice(0, 10);
    }

    public SetLineDate(
        line: mjBizAppsOrdersStandingOrderLineEntity,
        field: 'StartDate' | 'EndDate',
        iso: string,
    ): void {
        const trimmed = (iso ?? '').trim();
        line[field] = trimmed ? new Date(`${trimmed}T00:00:00.000Z`) : null;
    }

    private revertEditingLine(): void {
        if (!this.EditingLineID) return;
        const openLine = this.Lines.find((l) => l.ID === this.EditingLineID);
        if (openLine && typeof openLine.Revert === 'function') {
            openLine.Revert();
        }
    }

    public StartEditLine(line: mjBizAppsOrdersStandingOrderLineEntity): void {
        // F-8: Revert any previously open edited line before switching rows
        if (this.EditingLineID && this.EditingLineID !== line.ID) {
            this.revertEditingLine();
        }
        this.EditingLineID = line.ID;
        this.LineError = null;
        this.cdr.markForCheck();
    }

    public CancelEditLine(): void {
        // F-8: Undo unsaved inline edits on Cancel so stale values never remain in the table!
        this.revertEditingLine();
        this.EditingLineID = null;
        this.LineError = null;
        this.cdr.markForCheck();
    }

    public async SaveLine(line: mjBizAppsOrdersStandingOrderLineEntity): Promise<void> {
        if (line.Status === 'Paused' && !(line.PauseReason ?? '').trim()) {
            this.LineError = 'A PauseReason is required when pausing a standing order line.';
            this.cdr.markForCheck();
            return;
        }
        this.SavingLine = true;
        this.LineError = null;
        this.cdr.markForCheck();
        try {
            if (!(await line.Save())) {
                throw new Error(line.LatestResult?.CompleteMessage || 'Could not save standing order line.');
            }
            this.EditingLineID = null;
            await this.loadLinesAndHolds();
        } catch (err) {
            this.LineError = err instanceof Error ? err.message : 'Could not save standing order line.';
        } finally {
            this.SavingLine = false;
            this.cdr.markForCheck();
        }
    }

    public async ResolveHold(fulfillmentID: string, action: 'Retry' | 'Skip' | 'Cancel'): Promise<void> {
        const hold = (this.HeldFulfillments ?? []).find((h) => h.ID === fulfillmentID);
        const isUnknownOutcome = hold?.HoldReason === 'PaymentOutcomeUnknown';
        const confirmChecked = Boolean(this.ConfirmNoChargeByHoldID?.[fulfillmentID]);
        if ((action === 'Skip' || action === 'Cancel') && isUnknownOutcome && !confirmChecked) {
            this.HoldStatusMessage =
                'Verify the payment gateway and check "Confirmed no gateway charge exists" before skipping or cancelling a PaymentOutcomeUnknown hold.';
            this.cdr.markForCheck();
            return;
        }
        this.ResolvingHold = true;
        this.HoldStatusMessage = null;
        this.cdr.markForCheck();
        try {
            const op = new OrdersResolveStandingOrderHoldOperation();
            const confirmNote = (this.ConfirmNoChargeNoteByHoldID?.[fulfillmentID] ?? '').trim() || undefined;
            const res = await op.Execute({
                StandingOrderFulfillmentIDs: [fulfillmentID],
                Action: action,
                NewCustomerPaymentMethodID:
                    action === 'Retry' && this.RetryPaymentMethodID.trim() ? this.RetryPaymentMethodID.trim() : undefined,
                ...(isUnknownOutcome && confirmChecked
                    ? {
                          ConfirmNoExistingCharge: true,
                          OperatorConfirmationNote: confirmNote,
                      }
                    : {}),
            });
            if (!res.Success || !res.Output?.Success) {
                throw new Error(res.ErrorMessage || res.Output?.Failures?.[0]?.Error || 'Hold resolution failed.');
            }
            this.RetryPaymentMethodID = '';
            if (this.ConfirmNoChargeByHoldID) delete this.ConfirmNoChargeByHoldID[fulfillmentID];
            if (this.ConfirmNoChargeNoteByHoldID) delete this.ConfirmNoChargeNoteByHoldID[fulfillmentID];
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
    void BizAppsStandingOrderFormComponent;
}
