import { ChangeDetectorRef, Component, EventEmitter, Input, OnChanges, OnDestroy, Output, inject } from '@angular/core';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import {
    AddScheduleRow,
    AllocatedTotal,
    AllocationGap,
    AllocationOf,
    AllocationPercent,
    LineLeftAfterSchedule,
    LoadPaymentScheduleDraft,
    OrdersReplacePaymentScheduleOperation,
    RemainingBalancePercentOf,
    RemainingBalanceShareOf,
    ScheduleDraftIssues,
    ScheduleDraftProblems,
    ScheduleGap,
    SetAllocationAmount,
    SetAllocationInvoiceText,
    SetAllocationPercent,
    SetAmountToAllocated,
    ToReplaceScheduleInput,
    type PaymentScheduleDraft,
    type ScheduleDraftAllocation,
    type ScheduleDraftLine,
    type ScheduleDraftRow,
} from '@mj-biz-apps/orders-entities';
import { FormatMoney, ParseMoneyInput } from '../../panels/money-format';
import { MJOMoneyInputDirective } from '../../panels/money-input.directive';

/**
 * The payment schedule editor (bc-aidp-next-golive#505, #507): an order's installments, and for each one
 * the order lines it bills when the contract ties the payment to specific products.
 *
 * The same component serves the order form and the deal form, which edits its order's schedule. It
 * works on a draft (`PaymentScheduleDraft` in orders-entities) and writes nothing until Save, which
 * sends the whole schedule to `Orders.ReplacePaymentSchedule`. That operation checks it and writes it
 * in one transaction, so the order never holds half a schedule.
 *
 * Until someone presses Edit it shows only what the read-only schedule table does not: which
 * installments are tied to lines.
 */
@Component({
    standalone: true,
    selector: 'mjo-payment-schedule-editor',
    imports: [SharedGenericModule, MJOMoneyInputDirective],
    template: `
        <section class="mjo-pse" aria-label="Payment schedule editor">
            @if (LoadError) {
                <div class="mjo-pse__alert mjo-pse__alert--error" role="alert">{{ LoadError }}</div>
            } @else if (!Draft) {
                <mj-loading text="Loading payment schedule…" size="small"></mj-loading>
            } @else if (!Editing) {
                @if (SummaryRows.length) {
                    <div class="mjo-pse__summary">
                        @for (row of SummaryRows; track row.Key) {
                            <div class="mjo-pse__summary-row">
                                <span class="mjo-pse__badge">{{ NumberOf(row) }}</span>
                                <div class="mjo-pse__summary-body">
                                    @if (row.Allocations.length) {
                                        @for (part of SummaryParts(row); track $index) {
                                            <div>{{ part }}</div>
                                        }
                                        @if (row.InvoiceText) {
                                            <div class="mjo-pse__muted">Invoice memo: {{ row.InvoiceText }}</div>
                                        }
                                    } @else {
                                        <div>Remaining balance</div>
                                        @if (row.InvoiceText) {
                                            <div class="mjo-pse__muted">Invoice text: {{ row.InvoiceText }}</div>
                                        } @else {
                                            <div class="mjo-pse__muted">Invoice text: {{ DefaultInvoiceText(row) }}</div>
                                        }
                                    }
                                </div>
                            </div>
                        }
                    </div>
                    @if (AllocatedRows.length && UnallocatedOpenCount > 0) {
                        <div class="mjo-pse__muted mjo-pse__rest">{{ RestNote }}</div>
                    }
                }
                @if (Notice) {
                    <div class="mjo-pse__alert mjo-pse__alert--warn" role="status">
                        <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i><span>{{ Notice }}</span>
                    </div>
                }
                @if (CanEdit) {
                    <button type="button" class="mjo-pse__btn" (click)="StartEditing()">
                        <i class="fa-solid fa-pen" aria-hidden="true"></i> Edit schedule
                    </button>
                }
            } @else {
                <div class="mjo-pse__panel">
                    <div class="mjo-pse__head">
                        <span class="mjo-pse__title">Edit payment schedule</span>
                        <span class="mjo-pse__meter" [class.is-off]="TotalGap !== 0" role="status">
                            <i class="fa-solid" [class.fa-circle-check]="TotalGap === 0" [class.fa-triangle-exclamation]="TotalGap !== 0" aria-hidden="true"></i>
                            {{ MeterText }}
                        </span>
                    </div>
                    <!-- Everything wrong with the schedule in one place, above the rows it is about. -->
                    @if (Issues.length) {
                        <div class="mjo-pse__issues" role="status">
                            <div class="mjo-pse__issues-title">
                                <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i>
                                {{ Problems.length ? 'Fix before saving' : 'Needs attention' }}
                            </div>
                            <ul>
                                @for (issue of Issues; track $index) {
                                    <li>
                                        {{ issue.Text }}
                                        @if (issue.Row; as row) {
                                            <button type="button" class="mjo-pse__linkbtn" [disabled]="Saving" (click)="UseLinesTotal(row)">Set the installment to {{ Money(LinesTotal(row)) }}</button>
                                        }
                                    </li>
                                }
                            </ul>
                        </div>
                    }

                    @if (Draft.Rows.length) {
                        <div class="mjo-pse__rows">
                            <div class="mjo-pse__row mjo-pse__row--head" aria-hidden="true">
                                <span>#</span>
                                <span>Due date</span>
                                <span class="is-num">Amount</span>
                                <span>Bills</span>
                                <span></span>
                                <span></span>
                            </div>
                            @for (row of Draft.Rows; track row.Key; let i = $index) {
                                <div class="mjo-pse__item" [class.is-open]="!row.Locked && IsOpen(row)" [class.is-locked]="row.Locked">
                                    <div class="mjo-pse__row">
                                        <span class="mjo-pse__badge">{{ i + 1 }}</span>
                                        <input type="date" class="mjo-pse__input" [value]="row.DueDate" [disabled]="row.Locked || Saving"
                                            [attr.aria-label]="'Due date of installment ' + (i + 1)" (change)="OnDueDate(row, $event)" />
                                        <input type="text" mjoMoneyInput class="mjo-pse__input is-num" [mjoMoneyValue]="row.Amount" placeholder="$0.00"
                                            [disabled]="row.Locked || Saving" [attr.aria-label]="'Amount of installment ' + (i + 1)" (input)="OnAmount(row, $event)" />
                                        @if (row.Locked) {
                                            <span class="mjo-pse__chip mjo-pse__chip--locked">
                                                <i class="fa-solid fa-lock" aria-hidden="true"></i>
                                                <span>{{ row.Status }}{{ row.DocumentNumber ? ' · ' + row.DocumentNumber : '' }}</span>
                                            </span>
                                        } @else {
                                            <button type="button" class="mjo-pse__chip" [class.is-set]="row.Allocations.length > 0" [class.is-off]="Gap(row) !== 0"
                                                [attr.aria-expanded]="IsOpen(row)" [attr.aria-label]="'Installment ' + (i + 1) + ' bills ' + BillsLabel(row) + '. Lines, note and invoice text'" (click)="Toggle(row)">
                                                <span>{{ BillsLabel(row) }}</span>
                                                <i class="fa-solid" [class.fa-chevron-down]="!IsOpen(row)" [class.fa-chevron-up]="IsOpen(row)" aria-hidden="true"></i>
                                            </button>
                                        }
                                        <span></span>
                                        @if (!row.Locked && row.AmountPaid === 0) {
                                            <button type="button" class="mjo-pse__iconbtn" [disabled]="Saving" (click)="Remove(row)"
                                                [attr.aria-label]="'Remove installment ' + (i + 1)" title="Remove installment">
                                                <i class="fa-regular fa-trash-can" aria-hidden="true"></i>
                                            </button>
                                        } @else {
                                            <span></span>
                                        }
                                    </div>
                                    @if (!row.Locked && Gap(row) !== 0) {
                                        <div class="mjo-pse__rowmsg mjo-pse__rowmsg--warn">
                                            <i class="fa-solid fa-triangle-exclamation" aria-hidden="true"></i> {{ GapText(row) }}
                                            @if (row.Allocations.length) {
                                                <button type="button" class="mjo-pse__linkbtn" [disabled]="Saving" (click)="UseLinesTotal(row)">Match installment to lines total</button>
                                            }
                                        </div>
                                    }
                                    @if (row.Description && (row.Locked || !IsOpen(row))) {
                                        <div class="mjo-pse__rowmsg">Internal note: {{ row.Description }}</div>
                                    }
                                    @if (row.InvoiceText && (row.Locked || !IsOpen(row))) {
                                        <div class="mjo-pse__rowmsg">{{ row.Allocations.length > 0 ? 'Invoice memo' : 'Invoice text' }}: {{ row.InvoiceText }}</div>
                                    }
                                    @if (!row.Locked && IsOpen(row)) {
                                        <div class="mjo-pse__detail">
                                            <div class="mjo-pse__detail-head">
                                                <span class="mjo-pse__detail-title">Bill specific lines</span>
                                                <span class="mjo-pse__muted">Leave all lines blank to bill the remaining balance of the order.</span>
                                            </div>
                                            <div class="mjo-pse__lines">
                                                <div class="mjo-pse__line mjo-pse__line--head" aria-hidden="true">
                                                    <span>Line</span>
                                                    <span class="is-num">Line total</span>
                                                    <span class="is-num">Left to bill</span>
                                                    <span class="is-num">% of line</span>
                                                    <span class="is-num">Amount</span>
                                                </div>
                                                @for (line of Draft.Lines; track line.ID) {
                                                    <div class="mjo-pse__line">
                                                        <span class="mjo-pse__line-name" [attr.title]="line.Label">{{ line.LineNumber }}. {{ line.Label }}</span>
                                                        <span class="is-num">{{ Money(line.Gross) }}</span>
                                                        <span class="is-num" [class.mjo-pse__warntext]="Left(line, row) < 0">{{ Money(Left(line, row)) }}</span>
                                                        <input type="number" step="0.01" min="0" max="100" class="mjo-pse__input is-num"
                                                            [value]="PercentOf(row, line)" [disabled]="Saving"
                                                            [attr.placeholder]="PercentPlaceholder(row, line)"
                                                            [attr.aria-label]="'Percent of line ' + line.LineNumber" (change)="OnPercent(row, line, $event)" />
                                                        <input type="text" mjoMoneyInput class="mjo-pse__input is-num"
                                                            [mjoMoneyValue]="AmountOf(row, line)" [disabled]="Saving"
                                                            [attr.placeholder]="AmountPlaceholder(row, line)"
                                                            [attr.aria-label]="'Amount of line ' + line.LineNumber" (input)="OnLineAmount(row, line, $event)" />
                                                    </div>
                                                    @if (Draft.Rows.length > 1 && AllocationFor(row, line); as alloc) {
                                                        <label class="mjo-pse__line-text">
                                                            <span class="mjo-pse__line-text-label">Line {{ line.LineNumber }} invoice text</span>
                                                            <input type="text" maxlength="500" class="mjo-pse__input"
                                                                [value]="alloc.InvoiceText ?? ''"
                                                                [attr.placeholder]="AllocationInvoiceTextPlaceholder(line)"
                                                                [disabled]="Saving"
                                                                [attr.aria-label]="'Invoice text for line ' + line.LineNumber + ' on installment ' + (i + 1)"
                                                                (change)="OnAllocationInvoiceText(row, line, $event)" />
                                                        </label>
                                                    }
                                                }
                                                <div class="mjo-pse__line mjo-pse__line--foot">
                                                    <span class="mjo-pse__line-actions">
                                                        <span>Lines total</span>
                                                        @if (row.Allocations.length) {
                                                            <button type="button" class="mjo-pse__linkbtn" [disabled]="Saving" (click)="UseLinesTotal(row)">Match installment to lines total</button>
                                                            <button type="button" class="mjo-pse__linkbtn" [disabled]="Saving" (click)="ClearLines(row)">Clear lines</button>
                                                        }
                                                    </span>
                                                    <span class="is-num">{{ Money(LinesTotal(row)) }}</span>
                                                </div>
                                            </div>
                                            <label class="mjo-pse__field">
                                                <span class="mjo-pse__field-label">Internal note</span>
                                                <input type="text" maxlength="500" class="mjo-pse__input" [value]="row.Description ?? ''" [disabled]="Saving"
                                                    [attr.aria-label]="'Internal note of installment ' + (i + 1)" (change)="OnDescription(row, $event)" />
                                            </label>
                                            <label class="mjo-pse__field">
                                                <span class="mjo-pse__field-label">{{ row.Allocations.length > 0 && Draft.Rows.length > 1 ? 'Invoice memo' : 'Invoice text' }}</span>
                                                <input type="text" maxlength="500" class="mjo-pse__input" [value]="row.InvoiceText ?? ''"
                                                    [attr.placeholder]="InvoiceTextPlaceholder(row)"
                                                    [disabled]="Saving || Draft.Rows.length === 1" [attr.aria-label]="'Invoice text of installment ' + (i + 1)"
                                                    (change)="OnInvoiceText(row, $event)" />
                                            </label>
                                        </div>
                                    }
                                </div>
                            }
                        </div>
                    } @else {
                        <div class="mjo-pse__empty">No installments yet. Add installments that total {{ Money(Draft.OrderTotal) }}.</div>
                    }

                    @if (SaveError) {
                        <div class="mjo-pse__alert mjo-pse__alert--error" role="alert">
                            <i class="fa-solid fa-circle-exclamation" aria-hidden="true"></i><span>{{ SaveError }}</span>
                        </div>
                    }

                    <div class="mjo-pse__actions">
                        <button type="button" class="mjo-pse__btn" [disabled]="Saving" (click)="AddRow()">
                            <i class="fa-solid fa-plus" aria-hidden="true"></i> Add installment
                        </button>
                        <span class="mjo-pse__spacer"></span>
                        <button type="button" class="mjo-pse__btn mjo-pse__btn--quiet" [disabled]="Saving" (click)="Cancel()">Cancel</button>
                        <button type="button" class="mjo-pse__btn mjo-pse__btn--primary" [disabled]="Saving || Problems.length > 0" (click)="Save()">
                            {{ Saving ? 'Saving…' : 'Save schedule' }}
                        </button>
                    </div>
                </div>
            }
        </section>
    `,
    styles: [`
        .mjo-pse { margin-top: var(--mj-space-2); font-size: var(--mj-text-sm); color: var(--mj-text-primary); }
        .mjo-pse *, .mjo-pse *::before, .mjo-pse *::after { box-sizing: border-box; }
        .mjo-pse .is-num { text-align: right; font-variant-numeric: tabular-nums; }
        .mjo-pse__muted { color: var(--mj-text-muted); }
        .mjo-pse__warntext { color: var(--mj-status-warning-text); }

        .mjo-pse__panel { border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-md); background: var(--mj-bg-surface); overflow: hidden; }
        .mjo-pse__head { display: flex; align-items: center; justify-content: space-between; gap: var(--mj-space-3); flex-wrap: wrap;
            padding: var(--mj-space-3) var(--mj-space-4); border-bottom: 1px solid var(--mj-border-default); }
        .mjo-pse__title { font-weight: var(--mj-font-semibold); }
        .mjo-pse__meter { display: inline-flex; align-items: center; gap: 6px; padding: 2px 10px; border-radius: var(--mj-radius-full);
            font-size: var(--mj-text-xs); font-weight: var(--mj-font-semibold); font-variant-numeric: tabular-nums;
            background: var(--mj-status-success-bg); color: var(--mj-status-success-text); }
        .mjo-pse__meter.is-off { background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); }

        .mjo-pse__rows { overflow-x: auto; }
        .mjo-pse__row { display: grid; grid-template-columns: 28px 150px 170px minmax(180px, 280px) 1fr 28px; align-items: center;
            gap: var(--mj-space-3); padding: var(--mj-space-2) var(--mj-space-4); min-width: 620px; }
        .mjo-pse__row--head { padding-top: var(--mj-space-2); padding-bottom: var(--mj-space-2); background: var(--mj-bg-surface-sunken);
            border-bottom: 1px solid var(--mj-border-default); font-size: var(--mj-text-xs); font-weight: var(--mj-font-semibold);
            color: var(--mj-text-secondary); text-transform: uppercase; letter-spacing: 0.04em; }
        .mjo-pse__item { border-bottom: 1px solid var(--mj-border-subtle); }
        .mjo-pse__item:last-child { border-bottom: none; }
        .mjo-pse__item.is-open { background: var(--mj-bg-surface-card); }
        .mjo-pse__item.is-locked .mjo-pse__input { border-color: transparent; background: transparent; color: var(--mj-text-secondary); opacity: 1; }
        .mjo-pse__badge { display: inline-flex; align-items: center; justify-content: center; width: 24px; height: 24px; flex: none;
            border-radius: var(--mj-radius-full); background: var(--mj-bg-surface-sunken); color: var(--mj-text-secondary);
            font-size: var(--mj-text-xs); font-weight: var(--mj-font-semibold); }

        .mjo-pse__input { font: inherit; width: 100%; min-width: 0; height: 32px; padding: 0 var(--mj-space-2);
            border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-sm); background: var(--mj-bg-surface); color: var(--mj-text-primary); }
        .mjo-pse__input::placeholder { color: var(--mj-text-muted); }
        .mjo-pse__input:focus { outline: none; border-color: var(--mj-border-focus); box-shadow: 0 0 0 2px color-mix(in srgb, var(--mj-border-focus) 20%, transparent); }
        .mjo-pse__input:disabled { opacity: 0.65; cursor: not-allowed; }

        .mjo-pse__chip { font: inherit; display: inline-flex; align-items: center; justify-content: space-between; gap: var(--mj-space-2);
            width: 100%; min-width: 0; height: 32px; padding: 0 var(--mj-space-3); border: 1px solid var(--mj-border-default);
            border-radius: var(--mj-radius-full); background: var(--mj-bg-surface); color: var(--mj-text-secondary); cursor: pointer; }
        .mjo-pse__chip > span { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
        .mjo-pse__chip > i { font-size: 10px; flex: none; }
        .mjo-pse__chip:hover { background: var(--mj-bg-surface-hover); }
        .mjo-pse__chip.is-set { border-color: var(--mj-brand-primary); color: var(--mj-brand-primary); font-weight: var(--mj-font-semibold); }
        .mjo-pse__chip.is-off { border-color: var(--mj-status-warning-border); background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); }
        .mjo-pse__chip--locked { cursor: default; justify-content: flex-start; background: var(--mj-bg-surface-sunken); border-color: transparent; }
        .mjo-pse__chip--locked:hover { background: var(--mj-bg-surface-sunken); }

        .mjo-pse__iconbtn { display: inline-flex; align-items: center; justify-content: center; width: 28px; height: 28px; padding: 0; border: none;
            border-radius: var(--mj-radius-sm); background: transparent; color: var(--mj-text-muted); cursor: pointer; }
        .mjo-pse__iconbtn:hover:not(:disabled) { background: var(--mj-status-error-bg); color: var(--mj-status-error-text); }
        .mjo-pse__iconbtn:disabled { opacity: 0.5; cursor: default; }

        .mjo-pse__rowmsg { padding: 0 var(--mj-space-4) var(--mj-space-2) calc(var(--mj-space-4) + 28px + var(--mj-space-3));
            font-size: var(--mj-text-xs); color: var(--mj-text-muted); overflow-wrap: anywhere; }
        .mjo-pse__rowmsg--warn { color: var(--mj-status-warning-text); }

        .mjo-pse__detail { margin: 0 var(--mj-space-4) var(--mj-space-3) calc(var(--mj-space-4) + 28px + var(--mj-space-3));
            padding: var(--mj-space-3); border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-md); background: var(--mj-bg-surface); }
        .mjo-pse__detail-head { display: flex; align-items: baseline; gap: var(--mj-space-3); flex-wrap: wrap; margin-bottom: var(--mj-space-2); }
        .mjo-pse__detail-title { font-weight: var(--mj-font-semibold); }
        .mjo-pse__detail-head .mjo-pse__muted { font-size: var(--mj-text-xs); }
        .mjo-pse__lines { overflow-x: auto; }
        .mjo-pse__line { display: grid; grid-template-columns: minmax(160px, 1fr) 120px 120px 84px 150px; align-items: center;
            gap: var(--mj-space-3); padding: 6px 0; border-bottom: 1px solid var(--mj-border-subtle); min-width: 560px; }
        .mjo-pse__line--head { padding-top: 0; font-size: var(--mj-text-xs); font-weight: var(--mj-font-semibold); color: var(--mj-text-secondary);
            text-transform: uppercase; letter-spacing: 0.04em; border-bottom-color: var(--mj-border-default); }
        .mjo-pse__line--foot { grid-template-columns: minmax(160px, 1fr) 150px; border-bottom: none; font-weight: var(--mj-font-semibold); padding-bottom: 0; }
        .mjo-pse__line-text { display: grid; grid-template-columns: 160px minmax(0, 1fr); align-items: center; gap: var(--mj-space-3);
            padding: 4px 0 8px 16px; border-bottom: 1px solid var(--mj-border-subtle); }
        .mjo-pse__line-text-label { font-size: var(--mj-text-xs); color: var(--mj-text-muted); white-space: nowrap; }
        .mjo-pse__line-name { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
        .mjo-pse__line-actions { display: flex; align-items: center; gap: var(--mj-space-4); flex-wrap: wrap; }
        .mjo-pse__linkbtn { font: inherit; font-weight: var(--mj-font-normal); background: none; border: none; padding: 0; color: var(--mj-text-link); cursor: pointer; }
        .mjo-pse__linkbtn:hover:not(:disabled) { text-decoration: underline; }
        .mjo-pse__linkbtn:disabled { opacity: 0.6; cursor: default; }
        .mjo-pse__field { display: block; margin-top: var(--mj-space-3); }
        .mjo-pse__field-label { display: block; margin-bottom: 4px; font-size: var(--mj-text-xs); font-weight: var(--mj-font-semibold); color: var(--mj-text-secondary); }

        .mjo-pse__issues { margin: var(--mj-space-3) var(--mj-space-4) 0; padding: var(--mj-space-2) var(--mj-space-3);
            border: 1px solid var(--mj-status-warning-border); border-radius: var(--mj-radius-sm);
            background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); }
        .mjo-pse__issues-title { display: flex; align-items: center; gap: 6px; font-weight: var(--mj-font-semibold); }
        .mjo-pse__issues ul { margin: 4px 0 0; padding-left: 22px; }
        .mjo-pse__issues li { margin: 2px 0; overflow-wrap: anywhere; }
        .mjo-pse__rows { margin-top: var(--mj-space-3); border-top: 1px solid var(--mj-border-default); }
        .mjo-pse__empty { padding: var(--mj-space-5) var(--mj-space-4); text-align: center; color: var(--mj-text-muted); }
        .mjo-pse__alert { display: flex; align-items: flex-start; gap: var(--mj-space-2); margin: var(--mj-space-2) var(--mj-space-4) 0;
            padding: var(--mj-space-2) var(--mj-space-3); border-radius: var(--mj-radius-sm); overflow-wrap: anywhere; }
        .mjo-pse__alert > i { margin-top: 2px; flex: none; }
        .mjo-pse__alert--warn { background: var(--mj-status-warning-bg); color: var(--mj-status-warning-text); }
        .mjo-pse__alert--error { background: var(--mj-status-error-bg); color: var(--mj-status-error-text); }
        .mjo-pse > .mjo-pse__alert { margin: 0 0 var(--mj-space-2); }

        .mjo-pse__actions { display: flex; gap: var(--mj-space-2); align-items: center; padding: var(--mj-space-3) var(--mj-space-4);
            margin-top: var(--mj-space-2); border-top: 1px solid var(--mj-border-default); background: var(--mj-bg-surface-sunken); }
        .mjo-pse__spacer { flex: 1; }
        .mjo-pse__btn { font: inherit; display: inline-flex; align-items: center; gap: 6px; height: 32px; padding: 0 var(--mj-space-3);
            border: 1px solid var(--mj-border-default); border-radius: var(--mj-radius-sm); background: var(--mj-bg-surface); color: var(--mj-text-primary);
            font-weight: var(--mj-font-medium); cursor: pointer; }
        .mjo-pse__btn:hover:not(:disabled) { background: var(--mj-bg-surface-hover); }
        .mjo-pse__btn--quiet { border-color: transparent; background: transparent; }
        .mjo-pse__btn--primary { background: var(--mj-brand-primary); border-color: var(--mj-brand-primary); color: var(--mj-text-inverse); }
        .mjo-pse__btn--primary:hover:not(:disabled) { background: var(--mj-brand-primary); filter: brightness(0.95); }
        .mjo-pse__btn:disabled { opacity: 0.55; cursor: default; }

        .mjo-pse__summary { display: flex; flex-direction: column; gap: var(--mj-space-2); margin-bottom: var(--mj-space-2); }
        .mjo-pse__summary-row { display: flex; align-items: flex-start; gap: var(--mj-space-3); }
        .mjo-pse__summary-body { min-width: 0; overflow-wrap: anywhere; }
        .mjo-pse__rest { margin-bottom: var(--mj-space-2); }

        @media (max-width: 768px) {
            .mjo-pse__head { padding: var(--mj-space-3); gap: var(--mj-space-2); }
            .mjo-pse__row--head { display: none; }
            .mjo-pse__row {
                grid-template-columns: 28px minmax(0, 1fr) auto;
                min-width: 0;
                gap: var(--mj-space-2);
                padding: var(--mj-space-3);
            }
            .mjo-pse__row > :nth-child(1) { grid-column: 1; grid-row: 1; }
            .mjo-pse__row > :nth-child(2) { grid-column: 2; grid-row: 1; }
            .mjo-pse__row > :nth-child(6) { grid-column: 3; grid-row: 1; }
            .mjo-pse__row > :nth-child(3) { grid-column: 2 / -1; }
            .mjo-pse__row > :nth-child(4) { grid-column: 2 / -1; }
            .mjo-pse__row > :nth-child(5) { display: none; }
            .mjo-pse__rowmsg { padding: 0 var(--mj-space-3) var(--mj-space-2); }
            .mjo-pse__detail { margin: 0 var(--mj-space-3) var(--mj-space-3); padding: var(--mj-space-3); }
            .mjo-pse__line {
                grid-template-columns: minmax(120px, 1fr) 88px 88px 72px 104px;
                gap: var(--mj-space-2);
                min-width: 480px;
            }
            .mjo-pse__line--foot { grid-template-columns: minmax(120px, 1fr) auto; min-width: 0; }
            .mjo-pse__line-text { grid-template-columns: 1fr; gap: 4px; padding-left: 8px; }
            .mjo-pse__line-actions { gap: var(--mj-space-2); }
            .mjo-pse__actions { flex-wrap: wrap; padding: var(--mj-space-3); }
            .mjo-pse__spacer { display: none; }
            .mjo-pse__btn { height: auto; min-height: 34px; padding: var(--mj-space-1) var(--mj-space-3); white-space: nowrap; }
        }
    `],
})
export class MJOPaymentScheduleEditorComponent implements OnChanges, OnDestroy {
    private readonly cdr = inject(ChangeDetectorRef);

    @Input({ required: true }) public OrderHeaderID!: string;
    /** False where the host shows the schedule but does not let it change. */
    @Input() public Editable = true;
    /** Changes whenever the host knows the order's lines or schedule changed, so the editor reads them again. */
    @Input() public RefreshKey: unknown = null;
    /** Emits after the schedule was saved, so the host can refresh what it shows. */
    @Output() public readonly Saved = new EventEmitter<void>();
    /** Emits when editing starts and ends, so the host can hide its own read-only schedule meanwhile. */
    @Output() public readonly EditingChange = new EventEmitter<boolean>();

    public Draft: PaymentScheduleDraft | null = null;
    public LoadError: string | null = null;
    public SaveError: string | null = null;
    /** What the last save said still does not add up, on a draft or quoted order. */
    public Notice: string | null = null;
    public Editing = false;
    public Saving = false;
    private readonly open = new Set<string>();

    /** A host that hides its own schedule while this one is being edited must hear that the editing ended with the editor. */
    public ngOnDestroy(): void {
        this.setEditing(false);
    }

    public async ngOnChanges(): Promise<void> {
        if (this.Editing) return;
        await this.load();
    }

    /** A voided order's schedule does not change. */
    public get CanEdit(): boolean {
        return this.Editable && !!this.Draft && this.Draft.OrderStatus !== 'Voided';
    }

    /**
     * The rows shown when not editing: every installment, once any of them is tied to lines or has
     * invoice text. A schedule with neither says nothing the table above it does not.
     */
    public get SummaryRows(): ScheduleDraftRow[] {
        const rows = this.Draft?.Rows ?? [];
        return rows.some((r) => r.Allocations.length > 0 || !!r.InvoiceText) ? rows : [];
    }

    /**
     * An installment's number: the one it is stored under, which is what its invoice prints, and its
     * place in the list for a row not saved yet.
     */
    public NumberOf(row: ScheduleDraftRow): number {
        return row.InstallmentNumber ?? (this.Draft?.Rows ?? []).indexOf(row) + 1;
    }

    public get AllocatedRows(): ScheduleDraftRow[] {
        return (this.Draft?.Rows ?? []).filter((r) => r.Allocations.length > 0);
    }

    public get UnallocatedOpenCount(): number {
        return (this.Draft?.Rows ?? []).filter((r) => !r.Locked && r.Allocations.length === 0).length;
    }

    public get RestNote(): string {
        return 'Installments marked remaining balance split the part of the order not assigned to specific lines.';
    }

    public get Problems(): string[] {
        return this.Draft ? ScheduleDraftProblems(this.Draft) : [];
    }

    public get ScheduledTotal(): number {
        return this.Draft ? this.Draft.OrderTotal + ScheduleGap(this.Draft) : 0;
    }

    public get TotalGap(): number {
        return this.Draft ? ScheduleGap(this.Draft) : 0;
    }

    /** The header pill: whether the installments add up to the order, and by how much they miss. */
    public get MeterText(): string {
        const draft = this.Draft as PaymentScheduleDraft;
        if (!draft.Rows.length) return 'No installments';
        const gap = this.TotalGap;
        if (gap === 0) return `Matches order total · ${FormatMoney(draft.OrderTotal)}`;
        return `${FormatMoney(Math.abs(gap))} ${gap > 0 ? 'over' : 'short of'} the order total`;
    }

    /**
     * What is wrong with the schedule, most general first: the total, then each installment and line.
     * An installment whose lines do not add up to it carries the row, so the list can offer the fix.
     */
    public get Issues(): Array<{ Text: string; Row: ScheduleDraftRow | null }> {
        const draft = this.Draft;
        if (!draft) return [];
        const total = draft.Rows.length && this.TotalGap !== 0 ? [{ Text: this.TotalGapText, Row: null }] : [];
        const rest = ScheduleDraftIssues(draft).map((issue) => {
            const row = issue.MismatchedRow === null ? undefined : draft.Rows[issue.MismatchedRow];
            return { Text: issue.Text, Row: row && row.Allocations.length ? row : null };
        });
        return [...total, ...rest];
    }

    public get TotalGapText(): string {
        const gap = this.TotalGap;
        const draft = this.Draft as PaymentScheduleDraft;
        if (!draft.Rows.length) return `No installments yet. Add installments that total ${FormatMoney(draft.OrderTotal)}.`;
        const side = gap > 0 ? 'more' : 'less';
        const confirmNote = draft.OrderStatus === 'Draft' || draft.OrderStatus === 'Quoted' ? ' The order cannot be confirmed until they match.' : '';
        return `The installments total ${FormatMoney(this.ScheduledTotal)}, ${FormatMoney(Math.abs(gap))} ${side} than the order total of ${FormatMoney(draft.OrderTotal)}.${confirmNote}`;
    }

    public Money(value: number): string {
        return FormatMoney(value);
    }

    /** What an installment bills, one entry per order line, in the order the lines appear on the order. */
    public SummaryParts(row: ScheduleDraftRow): string[] {
        const lines = this.Draft?.Lines ?? [];
        return row.Allocations.map((a) => ({ a, line: lines.find((l) => l.ID.toLowerCase() === a.OrderLineID.toLowerCase()) }))
            .sort((x, y) => (x.line?.LineNumber ?? Number.MAX_SAFE_INTEGER) - (y.line?.LineNumber ?? Number.MAX_SAFE_INTEGER))
            .map(({ a, line }) => {
                const name = line ? `${line.LineNumber}. ${line.Label}` : 'A line no longer on the order';
                const percent = this.Draft ? AllocationPercent(this.Draft, a) : null;
                const wording = a.InvoiceText ? ` — ${a.InvoiceText}` : '';
                return `${name}: ${FormatMoney(a.Amount)}${percent ? ` (${this.trim(percent)}%)` : ''}${wording}`;
            });
    }

    /** The short label of what an installment bills: its lines and their total, or the remaining balance. */
    public BillsLabel(row: ScheduleDraftRow): string {
        const n = row.Allocations.length;
        if (!n) return 'Remaining balance';
        return `${n} ${n === 1 ? 'line' : 'lines'} · ${FormatMoney(AllocatedTotal(row))}`;
    }

    /** What the invoice says when the box is left empty; a lone installment takes its text from the order lines. */
    public InvoiceTextPlaceholder(row: ScheduleDraftRow): string {
        const count = this.Draft?.Rows.length ?? 0;
        if (count === 1) return 'For orders with a single installment, add invoice text to the order lines.';
        if (row.Allocations.length > 0) return 'Optional invoice memo (each allocated line is itemized separately)';
        return `Default: ${this.DefaultInvoiceText(row)}`;
    }

    /** What an allocated line row prints when its per-allocation invoice text is left blank. */
    public AllocationInvoiceTextPlaceholder(line: ScheduleDraftLine): string {
        return `Default: ${line.InvoiceText || line.Label}`;
    }

    public AllocationFor(row: ScheduleDraftRow, line: ScheduleDraftLine): ScheduleDraftAllocation | null {
        return AllocationOf(row, line.ID);
    }

    /** The standard wording an installment's invoice prints when it has no invoice text of its own. */
    public DefaultInvoiceText(row: ScheduleDraftRow): string {
        const count = this.Draft?.Rows.length ?? 0;
        return count === 1 ? 'Set on the order lines' : `Installment ${this.NumberOf(row)} of ${count}`;
    }

    public Gap(row: ScheduleDraftRow): number {
        return AllocationGap(row);
    }

    public GapText(row: ScheduleDraftRow): string {
        const gap = AllocationGap(row);
        const lines = FormatMoney(AllocatedTotal(row));
        return gap > 0
            ? `Its lines total ${lines}, ${FormatMoney(gap)} less than the installment amount.`
            : `Its lines total ${lines}, ${FormatMoney(-gap)} more than the installment amount.`;
    }

    public LinesTotal(row: ScheduleDraftRow): number {
        return AllocatedTotal(row);
    }

    public Left(line: ScheduleDraftLine, _row: ScheduleDraftRow): number {
        const draft = this.Draft as PaymentScheduleDraft;
        return LineLeftAfterSchedule(draft, line.ID);
    }

    public AmountOf(row: ScheduleDraftRow, line: ScheduleDraftLine): number | null {
        return AllocationOf(row, line.ID)?.Amount ?? null;
    }

    public PercentOf(row: ScheduleDraftRow, line: ScheduleDraftLine): string {
        const a = AllocationOf(row, line.ID);
        const percent = a && this.Draft ? AllocationPercent(this.Draft, a) : null;
        return percent ? this.trim(percent) : '';
    }

    /** Muted preview of a Remaining balance installment's share of `line` (golive #513). */
    public AmountPlaceholder(row: ScheduleDraftRow, line: ScheduleDraftLine): string {
        if (!this.Draft || row.Allocations.length > 0) return '$0.00';
        const share = RemainingBalanceShareOf(this.Draft, row, line.ID);
        return share != null && share > 0 ? FormatMoney(share) : '$0.00';
    }

    /** Muted preview of a Remaining balance installment's percent of `line` (golive #513). */
    public PercentPlaceholder(row: ScheduleDraftRow, line: ScheduleDraftLine): string {
        if (!this.Draft || row.Allocations.length > 0) return '%';
        const pct = RemainingBalancePercentOf(this.Draft, row, line.ID);
        return pct != null && pct > 0 ? `${this.trim(pct)}%` : '%';
    }

    public IsOpen(row: ScheduleDraftRow): boolean {
        return this.open.has(row.Key);
    }

    public Toggle(row: ScheduleDraftRow): void {
        if (this.open.has(row.Key)) this.open.delete(row.Key);
        else this.open.add(row.Key);
    }

    public StartEditing(): void {
        this.setEditing(true);
        this.SaveError = null;
        this.open.clear();
        for (const row of this.Draft?.Rows ?? []) {
            if (!row.Locked && row.Allocations.length) this.open.add(row.Key);
        }
    }

    public async Cancel(): Promise<void> {
        this.setEditing(false);
        this.SaveError = null;
        await this.load();
    }

    public AddRow(): void {
        if (this.Draft) AddScheduleRow(this.Draft);
    }

    public Remove(row: ScheduleDraftRow): void {
        if (!this.Draft) return;
        this.Draft.Rows = this.Draft.Rows.filter((r) => r !== row);
        this.open.delete(row.Key);
    }

    public OnDueDate(row: ScheduleDraftRow, event: Event): void {
        row.DueDate = (event.target as HTMLInputElement).value;
    }

    public OnAmount(row: ScheduleDraftRow, event: Event): void {
        row.Amount = this.money(event);
    }

    public OnDescription(row: ScheduleDraftRow, event: Event): void {
        row.Description = (event.target as HTMLInputElement).value.trim() || null;
    }

    public OnInvoiceText(row: ScheduleDraftRow, event: Event): void {
        row.InvoiceText = (event.target as HTMLInputElement).value.replace(/\s+/g, ' ').trim() || null;
    }

    public OnLineAmount(row: ScheduleDraftRow, line: ScheduleDraftLine, event: Event): void {
        SetAllocationAmount(row, line.ID, this.money(event));
    }

    public OnAllocationInvoiceText(row: ScheduleDraftRow, line: ScheduleDraftLine, event: Event): void {
        SetAllocationInvoiceText(row, line.ID, (event.target as HTMLInputElement).value);
        (event.target as HTMLInputElement).value = AllocationOf(row, line.ID)?.InvoiceText ?? '';
    }

    public OnPercent(row: ScheduleDraftRow, line: ScheduleDraftLine, event: Event): void {
        if (!this.Draft) return;
        SetAllocationPercent(this.Draft, row, line.ID, this.number(event));
        // Show what was stored: 150 is kept as 100 and 0 takes the line off, and the box must say so.
        (event.target as HTMLInputElement).value = this.PercentOf(row, line);
    }

    public UseLinesTotal(row: ScheduleDraftRow): void {
        SetAmountToAllocated(row);
    }

    public ClearLines(row: ScheduleDraftRow): void {
        row.Allocations = [];
    }

    public async Save(): Promise<void> {
        if (!this.Draft || this.Saving || this.Problems.length) return;
        this.Saving = true;
        this.SaveError = null;
        this.cdr.markForCheck();
        try {
            const result = await new OrdersReplacePaymentScheduleOperation().Execute(ToReplaceScheduleInput(this.Draft));
            const output = result.Output;
            if (!result.Success || !output?.Success) {
                this.SaveError = output?.Message?.trim() || result.ErrorMessage?.trim() || 'The payment schedule could not be saved.';
                return;
            }
            this.Notice = output.Warning?.trim() || null;
            this.setEditing(false);
            await this.load();
            this.Saved.emit();
        } catch (err) {
            this.SaveError = err instanceof Error ? err.message : String(err);
        } finally {
            this.Saving = false;
            this.cdr.markForCheck();
        }
    }

    private setEditing(editing: boolean): void {
        if (this.Editing === editing) return;
        this.Editing = editing;
        this.EditingChange.emit(editing);
    }

    private loadSequence = 0;

    private async load(): Promise<void> {
        if (!this.OrderHeaderID) return;
        // The form reloads its instalments more than once while it opens; only the newest read is shown.
        const mine = ++this.loadSequence;
        let draft: PaymentScheduleDraft | null = null;
        let error: string | null = null;
        try {
            draft = await LoadPaymentScheduleDraft(this.OrderHeaderID);
        } catch (err) {
            error = err instanceof Error ? err.message : 'Could not read this order’s payment schedule.';
        }
        if (mine !== this.loadSequence || this.Editing) return;
        this.Draft = draft;
        this.LoadError = error;
        this.cdr.markForCheck();
    }

    private money(event: Event): number | null {
        return ParseMoneyInput((event.target as HTMLInputElement).value);
    }

    private number(event: Event): number | null {
        const raw = (event.target as HTMLInputElement).value.trim();
        if (!raw) return null;
        const value = Number(raw);
        return Number.isFinite(value) ? value : null;
    }

    /** A percent without trailing zeroes: 50, 33.3333. */
    private trim(percent: number): string {
        return String(Math.round(percent * 10000) / 10000);
    }
}
