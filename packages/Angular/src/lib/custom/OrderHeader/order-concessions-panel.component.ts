/**
 * @fileoverview `mjo-order-concessions-panel` — compact list of concessions on an order, with
 * Approve / Decline for the people who decide a Pending concession, and Withdraw for the requester while
 * it is Pending, or Approved on an order not yet confirmed (golive #511 item 4).
 */
import { ChangeDetectorRef, Component, EventEmitter, Input, OnChanges, Output, SimpleChanges, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { Metadata } from '@memberjunction/core';
import { UUIDsEqual } from '@memberjunction/global';
import {
    FormatConcessionMoney,
    ConcessionActionsForUser,
    ProductRequiresSaleApproval,
    type PendingConcessionRuleFacts,
    type SelfApprovalEscalationResult,
    type mjBizAppsOrdersOrderConcessionEntity,
    type mjBizAppsOrdersOrderLineEntity,
} from '@mj-biz-apps/orders-entities';
import { FormatDate } from '../../panels/money-format';

const ORDER_CONCESSION_ENTITY = 'MJ_BizApps_Orders: Order Concessions';

export interface OrderConcessionRowView {
    Entity: mjBizAppsOrdersOrderConcessionEntity;
    LineLabel: string;
    Kind: string;
    ValueLabel: string;
    Status: string;
    DetailText: string;
    CanDecide: boolean;
    CanWithdraw: boolean;
}

@Component({
    standalone: true,
    selector: 'mjo-order-concessions-panel',
    imports: [CommonModule, FormsModule],
    template: `
        @if (Rows.length > 0 || LoadError) {
            <div class="mjo-ocp">
                @if (LoadError) {
                    <div class="mjo-ocp__err" role="alert">
                        <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                        <span>{{ LoadError }}</span>
                    </div>
                }
                @if (ActionError) {
                    <div class="mjo-ocp__err" role="alert">
                        <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                        <span>{{ ActionError }}</span>
                    </div>
                }
                @if (Rows.length > 0) {
                    <table class="mjo-ocp__table">
                        <thead>
                            <tr>
                                <th>Line</th>
                                <th>Kind</th>
                                <th class="is-num">Value</th>
                                <th>Status</th>
                                <th>Approval</th>
                                <th class="is-act">Actions</th>
                            </tr>
                        </thead>
                        <tbody>
                            @for (row of Rows; track row.Entity.ID) {
                                <tr>
                                    <td>{{ row.LineLabel }}</td>
                                    <td>{{ row.Kind }}</td>
                                    <td class="is-num">{{ row.ValueLabel }}</td>
                                    <td>
                                        <span
                                            class="mjo-ocp__badge"
                                            [class.is-approved]="row.Status === 'Approved'"
                                            [class.is-pending]="row.Status === 'Pending'"
                                            [class.is-rejected]="row.Status === 'Rejected'"
                                            [class.is-withdrawn]="row.Status === 'Withdrawn'">
                                            {{ row.Status }}
                                        </span>
                                    </td>
                                    <td class="mjo-ocp__detail">
                                        <div>{{ row.DetailText }}</div>
                                        @if (row.Entity.Reason) {
                                            <div class="mjo-ocp__reason">{{ row.Entity.ReasonCategory }}: {{ row.Entity.Reason }}</div>
                                        }
                                        @if (row.Entity.DecisionNotes) {
                                            <div class="mjo-ocp__note">Note: {{ row.Entity.DecisionNotes }}</div>
                                        }
                                        @if (DecliningID === row.Entity.ID) {
                                            <div class="mjo-ocp__decline-box">
                                                <input
                                                    type="text"
                                                    [(ngModel)]="DeclineNotes"
                                                    [disabled]="BusyID === row.Entity.ID"
                                                    placeholder="Optional note explaining why this was declined"
                                                    aria-label="Decline note">
                                                <button
                                                    type="button"
                                                    class="mjo-ocp__btn mjo-ocp__btn--danger"
                                                    [disabled]="BusyID === row.Entity.ID"
                                                    (click)="ConfirmDecline(row.Entity)">
                                                    {{ BusyID === row.Entity.ID ? 'Declining…' : 'Confirm decline' }}
                                                </button>
                                                <button
                                                    type="button"
                                                    class="mjo-ocp__btn"
                                                    [disabled]="BusyID === row.Entity.ID"
                                                    (click)="CancelDecline()">
                                                    Cancel
                                                </button>
                                            </div>
                                        }
                                        @if (WithdrawingID === row.Entity.ID) {
                                            <div class="mjo-ocp__decline-box">
                                                <span>{{ row.Status === 'Approved' ? 'Withdraw this approval? The line will need a new request.' : 'Withdraw this request?' }}</span>
                                                <button
                                                    type="button"
                                                    class="mjo-ocp__btn mjo-ocp__btn--danger"
                                                    [disabled]="BusyID === row.Entity.ID"
                                                    (click)="ConfirmWithdraw(row.Entity)">
                                                    {{ BusyID === row.Entity.ID ? 'Withdrawing…' : 'Confirm withdraw' }}
                                                </button>
                                                <button
                                                    type="button"
                                                    class="mjo-ocp__btn"
                                                    [disabled]="BusyID === row.Entity.ID"
                                                    (click)="CancelWithdraw()">
                                                    Cancel
                                                </button>
                                            </div>
                                        }
                                    </td>
                                    <td class="is-act">
                                        <div class="mjo-ocp__actions">
                                            @if (row.CanDecide && DecliningID !== row.Entity.ID && WithdrawingID !== row.Entity.ID) {
                                                <button
                                                    type="button"
                                                    class="mjo-ocp__btn mjo-ocp__btn--approve"
                                                    [disabled]="BusyID !== null"
                                                    (click)="Approve(row.Entity)">
                                                    {{ BusyID === row.Entity.ID ? 'Approving…' : 'Approve' }}
                                                </button>
                                                <button
                                                    type="button"
                                                    class="mjo-ocp__btn mjo-ocp__btn--danger"
                                                    [disabled]="BusyID !== null"
                                                    (click)="StartDecline(row.Entity)">
                                                    Decline
                                                </button>
                                            }
                                            @if (row.CanWithdraw && DecliningID !== row.Entity.ID && WithdrawingID !== row.Entity.ID) {
                                                <button
                                                    type="button"
                                                    class="mjo-ocp__btn"
                                                    [disabled]="BusyID !== null"
                                                    (click)="StartWithdraw(row.Entity)">
                                                    Withdraw
                                                </button>
                                            }
                                            <button
                                                type="button"
                                                class="mjo-ocp__open"
                                                title="Open concession record"
                                                aria-label="Open concession record"
                                                (click)="OpenRecord.emit(row.Entity.ID)">
                                                <i class="fa-solid fa-arrow-up-right-from-square" aria-hidden="true"></i>
                                            </button>
                                        </div>
                                    </td>
                                </tr>
                            }
                        </tbody>
                    </table>
                }
            </div>
        }
    `,
    styles: [
        `
            .mjo-ocp {
                display: flex;
                flex-direction: column;
                gap: var(--mj-space-2);
            }
            .mjo-ocp__err {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
                padding: var(--mj-space-2) var(--mj-space-3);
                border-radius: var(--mj-radius-sm);
                border: 1px solid var(--mj-status-error-border);
                background: var(--mj-status-error-bg);
                color: var(--mj-status-error-text);
                font-size: var(--mj-text-xs);
            }
            .mjo-ocp__table {
                width: 100%;
                border-collapse: collapse;
                font-size: var(--mj-text-xs);
            }
            .mjo-ocp__table th {
                text-align: left;
                font-weight: var(--mj-font-semibold);
                color: var(--mj-text-muted);
                padding: 6px 8px;
                border-bottom: 1px solid var(--mj-border-default);
            }
            .mjo-ocp__table td {
                padding: 8px;
                border-bottom: 1px solid var(--mj-border-subtle);
                vertical-align: top;
                color: var(--mj-text-primary);
            }
            .mjo-ocp__table .is-num {
                text-align: right;
                font-variant-numeric: tabular-nums;
                white-space: nowrap;
            }
            .mjo-ocp__table .is-act {
                text-align: right;
                white-space: nowrap;
            }
            .mjo-ocp__badge {
                display: inline-block;
                padding: 2px 8px;
                border-radius: var(--mj-radius-full, 999px);
                font-weight: var(--mj-font-semibold);
                border: 1px solid var(--mj-border-default);
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-muted);
            }
            .mjo-ocp__badge.is-approved {
                background: var(--mj-status-success-bg);
                border-color: var(--mj-status-success-border);
                color: var(--mj-status-success-text);
            }
            .mjo-ocp__badge.is-pending {
                background: var(--mj-status-warning-bg);
                border-color: var(--mj-status-warning-border);
                color: var(--mj-status-warning-text);
            }
            .mjo-ocp__badge.is-rejected {
                background: var(--mj-status-error-bg);
                border-color: var(--mj-status-error-border);
                color: var(--mj-status-error-text);
            }
            .mjo-ocp__detail {
                min-width: 180px;
            }
            .mjo-ocp__reason,
            .mjo-ocp__note {
                margin-top: 2px;
                color: var(--mj-text-muted);
            }
            .mjo-ocp__decline-box {
                display: flex;
                align-items: center;
                gap: var(--mj-space-2);
                margin-top: var(--mj-space-2);
            }
            .mjo-ocp__decline-box input {
                flex: 1 1 180px;
                padding: 4px 8px;
                border: 1px solid var(--mj-border-strong);
                border-radius: var(--mj-radius-sm);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
                font: inherit;
            }
            .mjo-ocp__actions {
                display: inline-flex;
                align-items: center;
                gap: 6px;
            }
            .mjo-ocp__btn {
                padding: 4px 10px;
                border-radius: var(--mj-radius-sm);
                border: 1px solid var(--mj-border-strong);
                background: var(--mj-bg-surface);
                color: var(--mj-text-primary);
                font: inherit;
                font-weight: var(--mj-font-medium);
                cursor: pointer;
            }
            .mjo-ocp__btn--approve {
                background: var(--mj-status-success-bg);
                border-color: var(--mj-status-success-border);
                color: var(--mj-status-success-text);
            }
            .mjo-ocp__btn--danger {
                background: var(--mj-status-error-bg);
                border-color: var(--mj-status-error-border);
                color: var(--mj-status-error-text);
            }
            .mjo-ocp__btn:disabled {
                opacity: 0.55;
                cursor: not-allowed;
            }
            .mjo-ocp__open {
                border: none;
                background: transparent;
                color: var(--mj-text-muted);
                cursor: pointer;
                padding: 4px 6px;
                border-radius: var(--mj-radius-sm);
            }
            .mjo-ocp__open:hover {
                background: var(--mj-bg-surface-sunken);
                color: var(--mj-text-primary);
            }
        `,
    ],
})
export class MJOOrderConcessionsPanelComponent implements OnChanges {
    /** Why the concessions, or who decides them, could not be read; null when they were. */
    @Input() public LoadError: string | null = null;
    @Input() public Concessions: readonly mjBizAppsOrdersOrderConcessionEntity[] = [];
    @Input() public Lines: readonly mjBizAppsOrdersOrderLineEntity[] = [];
    @Input() public ProductNames: ReadonlyMap<string, string> = new Map();
    @Input() public SalesRules: ReadonlyMap<string, PendingConcessionRuleFacts> = new Map();
    @Input() public CurrentUserID: string | null = null;
    @Input() public CurrentUserRoleIDs: ReadonlySet<string> = new Set();
    /** Who decides a self-requested concession instead of the role's holders, by lowercased concession ID. */
    @Input() public Escalations: ReadonlyMap<string, SelfApprovalEscalationResult> = new Map();
    /** The order is still a draft or a quote, so its requester may take back an approved concession. */
    @Input() public OrderIsEditable = false;

    @Output() public Changed = new EventEmitter<void>();
    @Output() public OpenRecord = new EventEmitter<string>();

    public Rows: OrderConcessionRowView[] = [];
    public BusyID: string | null = null;
    public DecliningID: string | null = null;
    public DeclineNotes = '';
    /** The concession whose withdrawal is waiting to be confirmed: an approval taken back has to be asked for again. */
    public WithdrawingID: string | null = null;
    public ActionError: string | null = null;

    private readonly cdr = inject(ChangeDetectorRef);

    public ngOnChanges(_changes: SimpleChanges): void {
        this.rebuildRows();
    }

    public StartDecline(concession: mjBizAppsOrdersOrderConcessionEntity): void {
        this.WithdrawingID = null;
        this.DecliningID = concession.ID;
        this.DeclineNotes = '';
        this.ActionError = null;
    }

    public CancelDecline(): void {
        this.DecliningID = null;
        this.DeclineNotes = '';
    }

    public async Approve(concession: mjBizAppsOrdersOrderConcessionEntity): Promise<void> {
        await this.applyStatus(concession, 'Approved', null);
    }

    public async ConfirmDecline(concession: mjBizAppsOrdersOrderConcessionEntity): Promise<void> {
        const note = this.DeclineNotes.trim() || null;
        const ok = await this.applyStatus(concession, 'Rejected', note);
        if (ok) {
            this.DecliningID = null;
            this.DeclineNotes = '';
        }
    }

    public StartWithdraw(concession: mjBizAppsOrdersOrderConcessionEntity): void {
        this.CancelDecline();
        this.WithdrawingID = concession.ID;
        this.ActionError = null;
    }

    public CancelWithdraw(): void {
        this.WithdrawingID = null;
    }

    public async ConfirmWithdraw(concession: mjBizAppsOrdersOrderConcessionEntity): Promise<void> {
        if (await this.applyStatus(concession, 'Withdrawn', null)) this.WithdrawingID = null;
    }

    private async applyStatus(
        concession: mjBizAppsOrdersOrderConcessionEntity,
        nextStatus: 'Approved' | 'Rejected' | 'Withdrawn',
        notes: string | null,
    ): Promise<boolean> {
        this.BusyID = concession.ID;
        this.ActionError = null;
        this.cdr.detectChanges();
        try {
            const md = new Metadata();
            const fresh = await md.GetEntityObject<mjBizAppsOrdersOrderConcessionEntity>(ORDER_CONCESSION_ENTITY);
            if (!(await fresh.Load(concession.ID))) {
                this.ActionError = 'Could not load this concession to update it.';
                return false;
            }
            fresh.Status = nextStatus;
            if (notes) fresh.DecisionNotes = notes;
            const ok = await fresh.Save();
            if (!ok) {
                this.ActionError = fresh.LatestResult?.CompleteMessage || `Could not mark concession as ${nextStatus}.`;
                return false;
            }
            this.Changed.emit();
            return true;
        } catch (err) {
            this.ActionError = err instanceof Error ? err.message : String(err);
            return false;
        } finally {
            this.BusyID = null;
            this.cdr.detectChanges();
        }
    }

    private rebuildRows(): void {
        this.Rows = this.Concessions.map((c) => {
            const rule = c.SalesRuleID ? (this.SalesRules.get(c.SalesRuleID.trim().toLowerCase()) ?? null) : null;
            const actions = ConcessionActionsForUser(
                {
                    Status: c.Status,
                    DeliveryForm: c.DeliveryForm,
                    RequestedByUserID: c.RequestedByUserID ?? null,
                    SalesRuleID: c.SalesRuleID ?? null,
                    SubscriptionTermID: c.SubscriptionTermID ?? null,
                    OrderIsEditable: this.OrderIsEditable,
                    OnSaleApprovalLine: this.onSaleApprovalLine(c),
                },
                this.CurrentUserID,
                this.CurrentUserRoleIDs,
                rule,
                this.Escalations.get(c.ID.toLowerCase()) ?? null,
            );
            return {
                Entity: c,
                LineLabel: this.lineLabel(c),
                Kind: c.DeliveryForm,
                ValueLabel: Number(c.ComputedValue ?? 0) > 0 ? FormatConcessionMoney(Number(c.ComputedValue)) : '—',
                Status: c.Status,
                DetailText: this.detailText(c, actions.WaitingOn),
                CanDecide: actions.CanDecide,
                CanWithdraw: actions.CanWithdraw,
            };
        });
    }

    /** A Price or Scope concession on a line whose product always needs approval, which its requester never decides. */
    private onSaleApprovalLine(c: mjBizAppsOrdersOrderConcessionEntity): boolean {
        if (c.DeliveryForm !== 'Price' && c.DeliveryForm !== 'Scope') return false;
        const line = this.Lines.find((l) => UUIDsEqual(l.ID, c.OrderLineID));
        return !!line?.ProductID && !line.RenewsSubscriptionID && ProductRequiresSaleApproval(line.ProductID);
    }

    private lineLabel(c: mjBizAppsOrdersOrderConcessionEntity): string {
        if (!c.OrderLineID) return 'Order';
        const line = this.Lines.find((l) => UUIDsEqual(l.ID, c.OrderLineID));
        if (!line) return 'Order line';
        const name = line.ProductID ? this.ProductNames.get(line.ProductID.trim().toLowerCase()) : null;
        return name ? `Line ${line.LineNumber} — ${name}` : `Line ${line.LineNumber}`;
    }

    private detailText(c: mjBizAppsOrdersOrderConcessionEntity, waitingOn: string | null): string {
        const who = (name: string | null | undefined) => (name?.trim() ? name.trim() : null);
        const day = (d: Date | string | null | undefined) => (d ? FormatDate(d, { Numeric: true }) : '');
        if (c.Status === 'Approved') {
            const approver = who(c.DecidedByUser);
            const when = day(c.DecidedAt);
            if (!c.SalesRuleID && c.AuthorizedBySalesAuthorityID) {
                return when ? `Approved on sales authority (${when})` : 'Approved on sales authority';
            }
            if (approver && when) return `Approved by ${approver} on ${when}`;
            if (approver) return `Approved by ${approver}`;
            return when ? `Approved on ${when}` : 'Approved';
        }
        if (c.Status === 'Rejected') {
            const decider = who(c.DecidedByUser);
            const when = day(c.DecidedAt);
            if (decider && when) return `Declined by ${decider} on ${when}`;
            if (decider) return `Declined by ${decider}`;
            return 'Declined';
        }
        if (c.Status === 'Withdrawn') {
            const by = who(c.WithdrawnByUser);
            const when = day(c.WithdrawnAt);
            if (by && when) return `Withdrawn by ${by} on ${when}`;
            return when ? `Withdrawn on ${when}` : 'Withdrawn';
        }
        const requester = who(c.RequestedByUser);
        const target = waitingOn ? `Waiting on ${waitingOn}` : 'Awaiting approval';
        return requester ? `${target} · requested by ${requester}` : target;
    }
}
