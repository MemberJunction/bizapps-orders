import { ChangeDetectorRef, Component, EventEmitter, Input, OnChanges, Output, inject } from '@angular/core';
import { SharedGenericModule } from '@memberjunction/ng-shared-generic';
import {
    AddScheduleRow,
    AllocatedTotal,
    AllocationGap,
    AllocationOf,
    LineLeftFor,
    LoadPaymentScheduleDraft,
    OrdersReplacePaymentScheduleOperation,
    ScheduleDraftProblems,
    ScheduleGap,
    SetAllocationAmount,
    SetAllocationPercent,
    SetAmountToAllocated,
    ToReplaceScheduleInput,
    type PaymentScheduleDraft,
    type ScheduleDraftLine,
    type ScheduleDraftRow,
} from '@mj-biz-apps/orders-entities';
import { FormatMoney } from '../../panels/money-format';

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
    imports: [SharedGenericModule],
    template: `
        <section class="mjo-pse" aria-label="Payment schedule editor">
            @if (LoadError) {
                <div class="mjo-pse__error" role="alert">{{ LoadError }}</div>
            } @else if (!Draft) {
                <mj-loading text="Loading payment schedule…" size="small"></mj-loading>
            } @else if (!Editing) {
                @if (SummaryRows.length) {
                    <table class="mjo-pse__table mjo-pse__table--summary">
                        <thead>
                            <tr><th>Installment</th><th>Bills</th><th>Invoice text</th></tr>
                        </thead>
                        <tbody>
                            @for (row of SummaryRows; track row.Key) {
                                <tr>
                                    <td>{{ row.InstallmentNumber }}</td>
                                    <td>{{ row.Allocations.length ? Summary(row) : 'What is left, pro rata' }}</td>
                                    <td>{{ row.InvoiceText ?? '' }}</td>
                                </tr>
                            }
                        </tbody>
                    </table>
                    @if (AllocatedRows.length && UnallocatedOpenCount > 0) {
                        <div class="mjo-pse__hint">{{ RestNote }}</div>
                    }
                }
                @if (Notice) {
                    <div class="mjo-pse__notice" role="status">{{ Notice }}</div>
                }
                @if (CanEdit) {
                    <button type="button" class="mjo-pse__btn" (click)="StartEditing()">Edit schedule</button>
                }
            } @else {
                <p class="mjo-pse__hint" id="mjo-pse-text-hint">
                    Description is for internal use only. Invoice text appears on the customer's invoice in place of the default wording. Leave it blank to use the default.
                    @if (Draft.Rows.length < 2) {
                        For orders with a single installment, add custom invoice text to the order lines directly.
                    }
                </p>
                <table class="mjo-pse__table" aria-describedby="mjo-pse-text-hint">
                    <thead>
                        <tr>
                            <th>#</th>
                            <th>Due</th>
                            <th class="is-num">Amount</th>
                            <th>Description</th>
                            <th>Invoice text</th>
                            <th>Bills</th>
                            <th></th>
                        </tr>
                    </thead>
                    <tbody>
                        @for (row of Draft.Rows; track row.Key; let i = $index) {
                            <tr [class.is-locked]="row.Locked">
                                <td>{{ i + 1 }}</td>
                                <td>
                                    <input type="date" class="mjo-pse__input" [value]="row.DueDate" [disabled]="row.Locked || Saving"
                                        [attr.aria-label]="'Due date of installment ' + (i + 1)" (change)="OnDueDate(row, $event)" />
                                </td>
                                <td class="is-num">
                                    <input type="number" step="0.01" min="0" class="mjo-pse__input mjo-pse__input--num" [value]="row.Amount ?? ''"
                                        [disabled]="row.Locked || Saving" [attr.aria-label]="'Amount of installment ' + (i + 1)" (change)="OnAmount(row, $event)" />
                                </td>
                                <td>
                                    <input type="text" maxlength="500" class="mjo-pse__input mjo-pse__input--wide" [value]="row.Description ?? ''"
                                        [disabled]="row.Locked || Saving" [attr.aria-label]="'Description of installment ' + (i + 1)" (change)="OnDescription(row, $event)" />
                                </td>
                                <td>
                                    <input type="text" maxlength="500" class="mjo-pse__input mjo-pse__input--wide" [value]="row.InvoiceText ?? ''"
                                        [attr.placeholder]="Draft.Rows.length < 2 ? 'Add on the order lines' : null"
                                        [disabled]="row.Locked || Saving || Draft.Rows.length < 2" [attr.aria-label]="'Invoice text of installment ' + (i + 1)"
                                        (change)="OnInvoiceText(row, $event)" />
                                </td>
                                <td>
                                    @if (row.Locked) {
                                        <span class="mjo-pse__dim">{{ row.Status }}{{ row.DocumentNumber ? ' as ' + row.DocumentNumber : '' }}</span>
                                    } @else {
                                        <button type="button" class="mjo-pse__linkbtn" [attr.aria-expanded]="IsOpen(row)" (click)="Toggle(row)">
                                            {{ row.Allocations.length ? Summary(row) : 'What is left, pro rata' }}
                                        </button>
                                        @if (Gap(row) !== 0) {
                                            <span class="mjo-pse__warn">{{ GapText(row) }}</span>
                                        }
                                    }
                                </td>
                                <td>
                                    @if (!row.Locked && row.AmountPaid === 0) {
                                        <button type="button" class="mjo-pse__linkbtn" [disabled]="Saving" (click)="Remove(row)"
                                            [attr.aria-label]="'Remove installment ' + (i + 1)">Remove</button>
                                    }
                                </td>
                            </tr>
                            @if (!row.Locked && IsOpen(row)) {
                                <tr class="mjo-pse__lines">
                                    <td></td>
                                    <td colspan="6">
                                        <table class="mjo-pse__table mjo-pse__table--lines">
                                            <thead>
                                                <tr>
                                                    <th>Line</th>
                                                    <th class="is-num">Line total</th>
                                                    <th class="is-num">Left to bill</th>
                                                    <th class="is-num">% of line</th>
                                                    <th class="is-num">Amount</th>
                                                </tr>
                                            </thead>
                                            <tbody>
                                                @for (line of Draft.Lines; track line.ID) {
                                                    <tr>
                                                        <td>{{ line.LineNumber }}. {{ line.Label }}</td>
                                                        <td class="is-num">{{ Money(line.Gross) }}</td>
                                                        <td class="is-num" [class.mjo-pse__warn]="Left(line, row) < 0">{{ Money(Left(line, row)) }}</td>
                                                        <td class="is-num">
                                                            <input type="number" step="0.01" min="0" max="100" class="mjo-pse__input mjo-pse__input--pct"
                                                                [value]="PercentOf(row, line)" [disabled]="Saving"
                                                                [attr.aria-label]="'Percent of line ' + line.LineNumber" (change)="OnPercent(row, line, $event)" />
                                                        </td>
                                                        <td class="is-num">
                                                            <input type="number" step="0.01" min="0" class="mjo-pse__input mjo-pse__input--num"
                                                                [value]="AmountOf(row, line)" [disabled]="Saving"
                                                                [attr.aria-label]="'Amount of line ' + line.LineNumber" (change)="OnLineAmount(row, line, $event)" />
                                                        </td>
                                                    </tr>
                                                }
                                            </tbody>
                                            <tfoot>
                                                <tr>
                                                    <td colspan="4">
                                                        Lines total
                                                        @if (row.Allocations.length) {
                                                            <button type="button" class="mjo-pse__linkbtn" [disabled]="Saving" (click)="UseLinesTotal(row)">Set the installment to this total</button>
                                                            <button type="button" class="mjo-pse__linkbtn" [disabled]="Saving" (click)="ClearLines(row)">Clear lines</button>
                                                        }
                                                    </td>
                                                    <td class="is-num">{{ Money(LinesTotal(row)) }}</td>
                                                </tr>
                                            </tfoot>
                                        </table>
                                    </td>
                                </tr>
                            }
                        }
                    </tbody>
                    <tfoot>
                        <tr>
                            <td colspan="2">Installments total</td>
                            <td class="is-num">{{ Money(ScheduledTotal) }}</td>
                            <td colspan="4">
                                @if (TotalGap === 0) {
                                    <span class="mjo-pse__dim">Matches the order total, {{ Money(Draft.OrderTotal) }}</span>
                                } @else {
                                    <span class="mjo-pse__warn">{{ TotalGapText }}</span>
                                }
                            </td>
                        </tr>
                    </tfoot>
                </table>
                @for (problem of Problems; track problem) {
                    <div class="mjo-pse__error" role="alert">{{ problem }}</div>
                }
                @if (SaveError) {
                    <div class="mjo-pse__error" role="alert">{{ SaveError }}</div>
                }
                <div class="mjo-pse__actions">
                    <button type="button" class="mjo-pse__btn" [disabled]="Saving" (click)="AddRow()">Add installment</button>
                    <span class="mjo-pse__spacer"></span>
                    <button type="button" class="mjo-pse__btn" [disabled]="Saving" (click)="Cancel()">Cancel</button>
                    <button type="button" class="mjo-pse__btn mjo-pse__btn--primary" [disabled]="Saving || Problems.length > 0" (click)="Save()">
                        {{ Saving ? 'Saving…' : 'Save schedule' }}
                    </button>
                </div>
            }
        </section>
    `,
    styles: [`
        .mjo-pse { margin-top: 8px; font-size: 13px; }
        .mjo-pse__table { border-collapse: collapse; width: 100%; }
        .mjo-pse__table th, .mjo-pse__table td { text-align: left; padding: 4px 8px; border-bottom: 1px solid var(--mj-border-default); vertical-align: middle; }
        .mjo-pse__table th { font-weight: 600; color: var(--mj-text-secondary); }
        .mjo-pse__table .is-num { text-align: right; font-variant-numeric: tabular-nums; }
        .mjo-pse__table tfoot td { font-weight: 600; border-bottom: none; }
        .mjo-pse__table--summary { width: auto; margin-bottom: 6px; }
        .mjo-pse__table--lines { margin: 4px 0 8px; background: var(--mj-bg-surface-card); }
        .mjo-pse__lines > td { border-bottom: 1px solid var(--mj-border-default); }
        .mjo-pse__input { font: inherit; padding: 3px 6px; border: 1px solid var(--mj-border-default); border-radius: 4px; background: var(--mj-bg-surface); color: var(--mj-text-primary); }
        .mjo-pse__input:disabled { opacity: 0.6; }
        .mjo-pse__input--num { width: 120px; text-align: right; }
        .mjo-pse__input--pct { width: 80px; text-align: right; }
        .mjo-pse__input--wide { width: 100%; min-width: 160px; box-sizing: border-box; }
        .mjo-pse__linkbtn { font: inherit; background: none; border: none; padding: 0; margin-right: 12px; color: var(--mj-brand-primary); cursor: pointer; text-align: left; }
        .mjo-pse__linkbtn:disabled { opacity: 0.6; cursor: default; }
        .mjo-pse__btn { font: inherit; padding: 5px 12px; border: 1px solid var(--mj-border-default); border-radius: 4px; background: var(--mj-bg-surface); color: var(--mj-text-primary); cursor: pointer; }
        .mjo-pse__btn--primary { background: var(--mj-brand-primary); border-color: var(--mj-brand-primary); color: var(--mj-text-inverse); }
        .mjo-pse__btn:disabled { opacity: 0.6; cursor: default; }
        .mjo-pse__actions { display: flex; gap: 8px; align-items: center; margin-top: 10px; }
        .mjo-pse__spacer { flex: 1; }
        .mjo-pse__dim, .mjo-pse__hint { color: var(--mj-text-secondary); }
        .mjo-pse__hint, .mjo-pse__notice { margin: 4px 0 8px; }
        .mjo-pse__notice { color: var(--mj-status-warning); }
        .mjo-pse__warn { color: var(--mj-status-warning); }
        .mjo-pse__error { color: var(--mj-status-error); margin-top: 6px; }
        tr.is-locked td { color: var(--mj-text-secondary); }
    `],
})
export class MJOPaymentScheduleEditorComponent implements OnChanges {
    private readonly cdr = inject(ChangeDetectorRef);

    @Input({ required: true }) public OrderHeaderID!: string;
    /** False where the host shows the schedule but does not let it change. */
    @Input() public Editable = true;
    /** Changes whenever the host knows the order's lines or schedule changed, so the editor reads them again. */
    @Input() public RefreshKey: unknown = null;
    /** Emits after the schedule was saved, so the host can refresh what it shows. */
    @Output() public readonly Saved = new EventEmitter<void>();

    public Draft: PaymentScheduleDraft | null = null;
    public LoadError: string | null = null;
    public SaveError: string | null = null;
    /** What the last save said still does not add up, on a draft or quoted order. */
    public Notice: string | null = null;
    public Editing = false;
    public Saving = false;
    private readonly open = new Set<string>();

    public async ngOnChanges(): Promise<void> {
        if (this.Editing) return;
        await this.load();
    }

    /** A voided order's schedule does not change. */
    public get CanEdit(): boolean {
        return this.Editable && !!this.Draft && this.Draft.OrderStatus !== 'Voided';
    }

    /** The rows worth showing when not editing: those tied to lines and those with invoice text. */
    public get SummaryRows(): ScheduleDraftRow[] {
        return (this.Draft?.Rows ?? []).filter((r) => r.Allocations.length > 0 || !!r.InvoiceText);
    }

    public get AllocatedRows(): ScheduleDraftRow[] {
        return (this.Draft?.Rows ?? []).filter((r) => r.Allocations.length > 0);
    }

    public get UnallocatedOpenCount(): number {
        return (this.Draft?.Rows ?? []).filter((r) => !r.Locked && r.Allocations.length === 0).length;
    }

    public get RestNote(): string {
        const n = this.UnallocatedOpenCount;
        return n === 1
            ? 'The other installment not yet invoiced bills what is left of the lines.'
            : `The other ${n} installments not yet invoiced share what is left of the lines, pro rata.`;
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

    public get TotalGapText(): string {
        const gap = this.TotalGap;
        const draft = this.Draft as PaymentScheduleDraft;
        const side = gap > 0 ? 'more than' : 'less than';
        const confirmNote = draft.OrderStatus === 'Draft' || draft.OrderStatus === 'Quoted' ? ' The order cannot be confirmed until they match.' : '';
        return `${FormatMoney(Math.abs(gap))} ${side} the order total, ${FormatMoney(draft.OrderTotal)}.${confirmNote}`;
    }

    public Money(value: number): string {
        return FormatMoney(value);
    }

    public Summary(row: ScheduleDraftRow): string {
        const lines = this.Draft?.Lines ?? [];
        return row.Allocations.map((a) => {
            const line = lines.find((l) => l.ID.toLowerCase() === a.OrderLineID.toLowerCase());
            const name = line ? `${line.LineNumber}. ${line.Label}` : 'A line no longer on the order';
            return `${name}: ${FormatMoney(a.Amount)}${a.Percent ? ` (${this.trim(a.Percent)}%)` : ''}`;
        }).join('; ');
    }

    public Gap(row: ScheduleDraftRow): number {
        return AllocationGap(row);
    }

    public GapText(row: ScheduleDraftRow): string {
        const gap = AllocationGap(row);
        return gap > 0 ? `${FormatMoney(gap)} of this installment has no line` : `Lines exceed this installment by ${FormatMoney(-gap)}`;
    }

    public LinesTotal(row: ScheduleDraftRow): number {
        return AllocatedTotal(row);
    }

    public Left(line: ScheduleDraftLine, row: ScheduleDraftRow): number {
        const draft = this.Draft as PaymentScheduleDraft;
        return LineLeftFor(draft, line.ID, row) - (AllocationOf(row, line.ID)?.Amount ?? 0);
    }

    public AmountOf(row: ScheduleDraftRow, line: ScheduleDraftLine): string {
        const a = AllocationOf(row, line.ID);
        return a ? a.Amount.toFixed(2) : '';
    }

    public PercentOf(row: ScheduleDraftRow, line: ScheduleDraftLine): string {
        const a = AllocationOf(row, line.ID);
        return a?.Percent ? this.trim(a.Percent) : '';
    }

    public IsOpen(row: ScheduleDraftRow): boolean {
        return this.open.has(row.Key);
    }

    public Toggle(row: ScheduleDraftRow): void {
        if (this.open.has(row.Key)) this.open.delete(row.Key);
        else this.open.add(row.Key);
    }

    public StartEditing(): void {
        this.Editing = true;
        this.SaveError = null;
        this.open.clear();
        for (const row of this.Draft?.Rows ?? []) {
            if (!row.Locked && row.Allocations.length) this.open.add(row.Key);
        }
    }

    public async Cancel(): Promise<void> {
        this.Editing = false;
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
        row.Amount = this.number(event);
    }

    public OnDescription(row: ScheduleDraftRow, event: Event): void {
        row.Description = (event.target as HTMLInputElement).value.trim() || null;
    }

    public OnInvoiceText(row: ScheduleDraftRow, event: Event): void {
        row.InvoiceText = (event.target as HTMLInputElement).value.replace(/\s+/g, ' ').trim() || null;
    }

    public OnLineAmount(row: ScheduleDraftRow, line: ScheduleDraftLine, event: Event): void {
        SetAllocationAmount(row, line.ID, this.number(event));
    }

    public OnPercent(row: ScheduleDraftRow, line: ScheduleDraftLine, event: Event): void {
        if (this.Draft) SetAllocationPercent(this.Draft, row, line.ID, this.number(event));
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
            this.Editing = false;
            await this.load();
            this.Saved.emit();
        } catch (err) {
            this.SaveError = err instanceof Error ? err.message : String(err);
        } finally {
            this.Saving = false;
            this.cdr.markForCheck();
        }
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
