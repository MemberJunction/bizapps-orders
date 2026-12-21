/**
 * @fileoverview `mjo-concession-request-dialog` — small, pre-filled dialog for requesting a line-level
 * Price or Scope concession directly from the order form (golive #511 items 2 & 3).
 *
 * Pre-fills the order, line summary, delivery form, and computed concession value, and previews
 * before saving whether the user's own sales authority covers it or who must approve it.
 */
import { ChangeDetectorRef, Component, EventEmitter, HostListener, Input, OnChanges, Output, SimpleChanges, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { Metadata } from '@memberjunction/core';
import {
    FormatConcessionMoney,
    FormatOrderLineOption,
    PreviewLineConcession,
    type LineConcessionForm,
    type LineConcessionPreview,
    type mjBizAppsOrdersOrderConcessionEntity,
    type mjBizAppsOrdersOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { LoadConcessionEscalationTargets } from './concession-escalation-setting';

export interface ConcessionDialogTarget {
    OrderHeaderID: string;
    OrderNumber: string | null;
    Line: mjBizAppsOrdersOrderLineEntity;
    ProductName: string | null;
    DeliveryForm: LineConcessionForm;
}

export type OrderConcessionReasonCategory = 'Retention' | 'Referral' | 'Dispute' | 'Other';

const ORDER_CONCESSION_ENTITY = 'MJ_BizApps_Orders: Order Concessions';

@Component({
    standalone: true,
    selector: 'mjo-concession-request-dialog',
    imports: [CommonModule, FormsModule],
    template: `
        @if (Target) {
            <div class="mjo-cd__backdrop" (click)="OnBackdropClick($event)">
                <div
                    class="mjo-cd__modal"
                    role="dialog"
                    aria-modal="true"
                    aria-labelledby="mjo-cd-title"
                    (click)="$event.stopPropagation()">
                    <div class="mjo-cd__head">
                        <h3 id="mjo-cd-title" class="mjo-cd__title">Request concession</h3>
                        <button type="button" class="mjo-cd__close" aria-label="Close" (click)="Close()">
                            <i class="fa-solid fa-xmark" aria-hidden="true"></i>
                        </button>
                    </div>

                    <div class="mjo-cd__body">
                        <div class="mjo-cd__summary">
                            @if (Target.OrderNumber) {
                                <div class="mjo-cd__meta">Order {{ Target.OrderNumber }}</div>
                            }
                            <div class="mjo-cd__line">{{ LineSummary }}</div>
                            <div class="mjo-cd__facts">
                                <span class="mjo-cd__pill">{{ ActiveDeliveryForm }} concession</span>
                                @if (Preview) {
                                    <span class="mjo-cd__value">{{ FormatMoney(Preview.ComputedValue) }}</span>
                                    @if (ShareText; as share) {
                                        <span class="mjo-cd__share">{{ share }}</span>
                                    }
                                }
                            </div>
                        </div>

                        @if (Loading) {
                            <div class="mjo-cd__banner mjo-cd__banner--neutral" role="status">
                                <i class="fa-solid fa-spinner fa-spin" aria-hidden="true"></i>
                                <span>Checking concession value and approval routing…</span>
                            </div>
                        } @else if (Preview) {
                            <div
                                class="mjo-cd__banner"
                                [class.mjo-cd__banner--ok]="Preview.Outcome === 'auto_approved_authority' || Preview.Outcome === 'auto_approved_role'"
                                [class.mjo-cd__banner--warn]="Preview.Outcome === 'needs_approval'"
                                [class.mjo-cd__banner--err]="Preview.Outcome === 'blocked'"
                                role="status">
                                <i
                                    class="fa-solid"
                                    [class.fa-circle-check]="Preview.Outcome === 'auto_approved_authority' || Preview.Outcome === 'auto_approved_role'"
                                    [class.fa-clock]="Preview.Outcome === 'needs_approval'"
                                    [class.fa-triangle-exclamation]="Preview.Outcome === 'blocked'"
                                    aria-hidden="true"></i>
                                <div>
                                    <div>{{ Preview.Message }}</div>
                                    @if (Preview.Breaches.length > 0) {
                                        <div class="mjo-cd__breaches">{{ Preview.Breaches.join(' · ') }}</div>
                                    }
                                </div>
                            </div>
                        } @else if (PreviewError) {
                            <div class="mjo-cd__banner mjo-cd__banner--warn" role="status">
                                <i class="fa-solid fa-circle-info" aria-hidden="true"></i>
                                <span>{{ PreviewError }}</span>
                            </div>
                        }

                        <label class="mjo-cd__field">
                            <span>Reason category <em class="mjo-cd__req" aria-hidden="true">*</em></span>
                            <select [(ngModel)]="ReasonCategory" [disabled]="Saving" aria-label="Reason category">
                                <option value="Retention">Retention</option>
                                <option value="Referral">Referral</option>
                                <option value="Dispute">Dispute</option>
                                <option value="Other">Other</option>
                            </select>
                        </label>

                        <label class="mjo-cd__field">
                            <span>Reason <em class="mjo-cd__req" aria-hidden="true">*</em></span>
                            <textarea
                                rows="3"
                                [(ngModel)]="Reason"
                                [disabled]="Saving"
                                placeholder="Explain why this concession is being granted."
                                aria-label="Concession reason"></textarea>
                        </label>

                        @if (SaveError) {
                            <div class="mjo-cd__banner mjo-cd__banner--err" role="alert">
                                <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                                <span>{{ SaveError }}</span>
                            </div>
                        }
                    </div>

                    <div class="mjo-cd__foot">
                        <button type="button" class="mjo-cd__btn mjo-cd__btn--ghost" [disabled]="Saving" (click)="Close()">
                            Cancel
                        </button>
                        <button
                            type="button"
                            class="mjo-cd__btn mjo-cd__btn--primary"
                            [disabled]="!CanSubmit"
                            (click)="Submit()">
                            {{ SubmitLabel }}
                        </button>
                    </div>
                </div>
            </div>
        }
    `,
    styles: [
        `
            .mjo-cd__backdrop {
                position: fixed;
                inset: 0;
                z-index: 1050;
                display: flex;
                align-items: center;
                justify-content: center;
                padding: var(--mj-space-4);
                background: color-mix(in srgb, var(--mj-text-primary) 45%, transparent);
            }
            .mjo-cd__modal {
                width: min(520px, 100%);
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-lg);
                box-shadow: var(--mj-shadow-lg, 0 12px 32px rgba(0, 0, 0, 0.2));
                display: flex;
                flex-direction: column;
                overflow: hidden;
            }
            .mjo-cd__head {
                display: flex;
                align-items: center;
                justify-content: space-between;
                padding: var(--mj-space-3) var(--mj-space-4);
                border-bottom: 1px solid var(--mj-border-subtle);
            }
            .mjo-cd__title {
                margin: 0;
                font-size: var(--mj-text-base);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
            }
            .mjo-cd__close {
                border: none;
                background: transparent;
                color: var(--mj-text-muted);
                cursor: pointer;
                padding: 4px 6px;
                border-radius: var(--mj-radius-sm);
            }
            .mjo-cd__close:hover {
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-primary);
            }
            .mjo-cd__body {
                padding: var(--mj-space-4);
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-3);
            }
            .mjo-cd__summary {
                padding: var(--mj-space-3);
                border: 1px solid var(--mj-border-subtle);
                border-radius: var(--mj-radius-md);
                background: var(--mj-bg-surface-sunken);
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-1);
            }
            .mjo-cd__meta {
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
                font-weight: var(--mj-font-medium);
            }
            .mjo-cd__line {
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-primary);
            }
            .mjo-cd__facts {
                display: flex;
                align-items: center;
                flex-wrap: wrap;
                gap: var(--mj-space-2);
                margin-top: var(--mj-space-1);
                font-size: var(--mj-text-xs);
            }
            .mjo-cd__pill {
                padding: 2px 8px;
                border-radius: var(--mj-radius-full, 999px);
                background: var(--mj-bg-surface);
                border: 1px solid var(--mj-border-default);
                font-weight: var(--mj-font-medium);
                color: var(--mj-text-primary);
            }
            .mjo-cd__value {
                font-weight: var(--mj-font-semibold);
                font-variant-numeric: tabular-nums;
                color: var(--mj-text-primary);
            }
            .mjo-cd__share {
                color: var(--mj-text-muted);
                font-variant-numeric: tabular-nums;
            }
            .mjo-cd__banner {
                display: flex;
                align-items: flex-start;
                gap: var(--mj-space-2);
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-md);
                border: 1px solid var(--mj-border-default);
                font-size: var(--mj-text-xs);
                line-height: 1.4;
            }
            .mjo-cd__banner i {
                margin-top: 2px;
                flex: none;
            }
            .mjo-cd__banner--neutral {
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-muted);
            }
            .mjo-cd__banner--ok {
                background: var(--mj-status-success-bg);
                border-color: var(--mj-status-success-border);
                color: var(--mj-status-success-text);
            }
            .mjo-cd__banner--warn {
                background: var(--mj-status-warning-bg);
                border-color: var(--mj-status-warning-border);
                color: var(--mj-status-warning-text);
            }
            .mjo-cd__banner--err {
                background: var(--mj-status-error-bg);
                border-color: var(--mj-status-error-border);
                color: var(--mj-status-error-text);
            }
            .mjo-cd__breaches {
                margin-top: 4px;
                opacity: 0.9;
            }
            .mjo-cd__field {
                display: flex;
                flex-direction: column;
                gap: 4px;
                font-size: var(--mj-text-xs);
                color: var(--mj-text-muted);
            }
            .mjo-cd__req {
                font-style: normal;
                color: var(--mj-status-error-text);
            }
            .mjo-cd__field select,
            .mjo-cd__field textarea {
                width: 100%;
                box-sizing: border-box;
                padding: 7px 10px;
                border: 1px solid var(--mj-border-strong);
                border-radius: var(--mj-radius-sm);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
                font: inherit;
                font-size: var(--mj-text-sm);
            }
            .mjo-cd__field textarea {
                resize: vertical;
                min-height: 72px;
            }
            .mjo-cd__foot {
                display: flex;
                justify-content: flex-end;
                gap: var(--mj-space-2);
                padding: var(--mj-space-3) var(--mj-space-4);
                border-top: 1px solid var(--mj-border-subtle);
                background: var(--mj-bg-surface-sunken);
            }
            .mjo-cd__btn {
                padding: 7px 14px;
                border-radius: var(--mj-radius-sm);
                font: inherit;
                font-size: var(--mj-text-sm);
                font-weight: var(--mj-font-medium);
                cursor: pointer;
                border: 1px solid var(--mj-border-strong);
            }
            .mjo-cd__btn--ghost {
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
            }
            .mjo-cd__btn--primary {
                background: var(--mj-brand-primary);
                border-color: var(--mj-brand-primary);
                color: var(--mj-text-inverse, #ffffff);
            }
            .mjo-cd__btn:disabled {
                opacity: 0.55;
                cursor: not-allowed;
            }
        `,
    ],
})
export class MJOConcessionRequestDialogComponent implements OnChanges {
    @Input() public Target: ConcessionDialogTarget | null = null;
    @Output() public Closed = new EventEmitter<void>();
    @Output() public Saved = new EventEmitter<void>();

    public Preview: LineConcessionPreview | null = null;
    public Loading = false;
    public PreviewError: string | null = null;
    public Saving = false;
    public SaveError: string | null = null;

    public ReasonCategory: OrderConcessionReasonCategory = 'Other';
    public Reason = '';

    private previewSeq = 0;
    private readonly cdr = inject(ChangeDetectorRef);

    @HostListener('document:keydown.escape')
    public OnEscape(): void {
        if (this.Target && !this.Saving) this.Close();
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (!changes['Target']) return;
        this.Preview = null;
        this.PreviewError = null;
        this.SaveError = null;
        this.ReasonCategory = 'Other';
        this.Reason = '';
        if (this.Target) {
            void this.loadPreview(this.Target);
        }
    }

    public get LineSummary(): string {
        if (this.Preview) return this.Preview.SummaryLine;
        if (!this.Target) return '';
        return FormatOrderLineOption({
            LineNumber: this.Target.Line.LineNumber,
            ProductName: this.Target.ProductName,
            Quantity: this.Target.Line.Quantity,
            UnitPrice: this.Target.Line.UnitPrice,
            LineTotalNet: this.Target.Line.LineTotalNet,
        });
    }

    public get ActiveDeliveryForm(): LineConcessionForm {
        return this.Preview?.DeliveryForm ?? this.Target?.DeliveryForm ?? 'Price';
    }

    public get ShareText(): string | null {
        if (!this.Preview || this.Preview.CumulativeShare == null) return null;
        return `${(this.Preview.CumulativeShare * 100).toFixed(1)}% of order`;
    }

    public get CanSubmit(): boolean {
        if (!this.Target || this.Saving || this.Loading) return false;
        if (this.Preview?.Outcome === 'blocked') return false;
        return this.Reason.trim().length > 0;
    }

    public get SubmitLabel(): string {
        if (this.Saving) return 'Saving…';
        if (this.Preview?.Outcome === 'auto_approved_authority' || this.Preview?.Outcome === 'auto_approved_role') {
            return 'Save & approve';
        }
        return 'Request concession';
    }

    public FormatMoney(amount: number): string {
        return FormatConcessionMoney(amount);
    }

    public OnBackdropClick(event: MouseEvent): void {
        if (event.target === event.currentTarget && !this.Saving) this.Close();
    }

    public Close(): void {
        this.Closed.emit();
    }

    public async Submit(): Promise<void> {
        if (!this.CanSubmit || !this.Target) return;
        this.Saving = true;
        this.SaveError = null;
        this.cdr.detectChanges();
        try {
            const md = new Metadata();
            const concession = await md.GetEntityObject<mjBizAppsOrdersOrderConcessionEntity>(ORDER_CONCESSION_ENTITY);
            concession.OrderHeaderID = this.Target.OrderHeaderID;
            concession.OrderLineID = this.Target.Line.ID;
            concession.DeliveryForm = this.ActiveDeliveryForm;
            concession.ReasonCategory = this.ReasonCategory;
            concession.Reason = this.Reason.trim();
            const ok = await concession.Save();
            if (!ok) {
                this.SaveError = concession.LatestResult?.CompleteMessage || 'Could not save this concession.';
                return;
            }
            this.Saved.emit();
        } catch (err) {
            this.SaveError = err instanceof Error ? err.message : String(err);
        } finally {
            this.Saving = false;
            this.cdr.detectChanges();
        }
    }

    private async loadPreview(target: ConcessionDialogTarget): Promise<void> {
        const seq = ++this.previewSeq;
        this.Loading = true;
        this.PreviewError = null;
        this.cdr.detectChanges();
        try {
            const md = new Metadata();
            const user = md.CurrentUser;
            if (!user) {
                this.PreviewError = 'Could not identify the signed-in user to preview approval routing.';
                return;
            }
            // Read here, not handed in: without the setting the preview would promise an approval the server escalates.
            const escalationTargets = await LoadConcessionEscalationTargets();
            const preview = await PreviewLineConcession(
                {
                    OrderHeaderID: target.OrderHeaderID,
                    OrderLineID: target.Line.ID,
                    LineNumber: Number(target.Line.LineNumber ?? 0),
                    ProductID: target.Line.ProductID,
                    ProductName: target.ProductName,
                    Quantity: Number(target.Line.Quantity ?? 0),
                    UnitPrice: Number(target.Line.UnitPrice ?? 0),
                    ExtendedAmount: target.Line.ExtendedAmount ?? null,
                    ProductPriceID: target.Line.ProductPriceID ?? null,
                    DiscountPct: target.Line.DiscountPct ?? null,
                    DiscountAmount: target.Line.DiscountAmount ?? null,
                    LineTotalNet: target.Line.LineTotalNet ?? null,
                    RenewsSubscriptionID: target.Line.RenewsSubscriptionID ?? null,
                    FallbackDeliveryForm: target.DeliveryForm,
                    SelfApprovalEscalationTargets: escalationTargets,
                },
                Metadata.Provider,
                user,
            );
            if (seq !== this.previewSeq) return;
            this.Preview = preview;
        } catch (err) {
            if (seq !== this.previewSeq) return;
            this.PreviewError =
                err instanceof Error
                    ? `Could not preview approval routing (${err.message}). Saving will still calculate and route it on the server.`
                    : 'Could not preview approval routing. Saving will still calculate and route it on the server.';
        } finally {
            if (seq === this.previewSeq) {
                this.Loading = false;
                this.cdr.detectChanges();
            }
        }
    }
}
