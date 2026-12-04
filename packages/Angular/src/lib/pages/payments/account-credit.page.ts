import { ChangeDetectorRef, Component, EventEmitter, OnInit, Output, ViewChild, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import { EntityViewerComponent, EntityViewerModule, type RecordSelectedEvent, type RecordOpenedEvent } from '@memberjunction/ng-entity-viewer';
import { Metadata, type EntityInfo } from '@memberjunction/core';
import { type MJUserViewEntityExtended } from '@memberjunction/core-entities';
import { PresetViewRef } from '../../data/preset-view';
import { OrdersApplyAccountCreditOperation, ORDER_REVERSE_AUTH, UserCanReverse, type mjBizAppsOrdersOrderHeaderEntity } from '@mj-biz-apps/orders-entities';
import { MJOStatedValueComponent } from '../../panels/chips.component';
import { MJOMoneyPipe, FormatMoney } from '../../panels/money-format';
import { CrossesLegalEntities } from '../../panels/allocation-math';
import { CREDITS_HELD_WHERE, CreditTargetFilter, OwnCreditTargets } from './credit-targets';
import { LegalEntityForHint } from '../../panels/legal-entity-hint';
import { MJO_ENTITIES } from '../../data/entity-names';
import { MJO_ORDER_HEADER_GRID_STATE } from '../../data/orders-grid-state';

import { MJAlertComponent, MJButtonDirective, MJDropdownComponent } from '@memberjunction/ng-ui-components';
import { GetOrders, RunOrdersPageLoad } from '../../data/orders-queries';

/**
 * `mjo-account-credit-page` — spend a credit a customer is holding.
 *
 * A CREDIT IS AN ORDER WITH A NEGATIVE BALANCE. There is no credit table, no
 * stored credit balance, no credit-memo record — because a second record holding
 * the same number is a second thing that can disagree with it. That single
 * decision is why this screen looks like a transfer between two orders rather
 * than like drawing down an account.
 *
 * SPENDING ONE WRITES A ZERO-AMOUNT PAYMENT with two offsetting lines: plus on
 * the credit order, minus on the target. No new cash entered the business, so
 * zero is the truth rather than a degenerate case — and the
 * payment-equals-its-lines rule is satisfied exactly.
 *
 * FINANCE MOVES CREDIT. Without MJ.BizApps.Orders.Order.Reverse (the Finance role) the page lists the
 * credits and does not offer to apply one; the operation refuses it anyway (bc-aidp-next-golive#454).
 *
 * THE LIST IS RE-READ when the page is shown again and when a selected row is not in it (golive
 * #475). The section caches this page, so a credit created by a return after the page first loaded
 * appeared in the grid but not in the list the panel reads, and selecting it showed nothing.
 *
 * When the two orders belong to different companies the intercompany legs are
 * REQUIRED rather than convenient: a single Dr A/R / Cr A/R spanning two legal
 * entities could not be booked at all, since a resolved account must belong to
 * its own company.
 *
 * ## Example
 *
 * ```html
 * <mjo-account-credit-page (Applied)="refresh()" />
 * ```
 */
@Component({
    selector: 'mjo-account-credit-page',
    standalone: true,
    imports: [MJButtonDirective, MJDropdownComponent, CommonModule, FormsModule, EntityViewerModule, MJOStatedValueComponent, MJOMoneyPipe, MJAlertComponent],
    template: `
        <mj-alert Variant="info" Icon="fa-solid fa-piggy-bank" class="mjo-cr__note">
                <strong>A credit is an order with a negative balance (the customer paid more than was owed).</strong>
                Applying a credit records a zero-amount payment that moves the credit to another order.
                No new cash is received.
        </mj-alert>

        <div class="mj-card mjo-cr__list">
            <div class="mj-card-head">
                <i class="fa-solid fa-hand-holding-dollar" aria-hidden="true"></i>
                <h3>Customer credits on account</h3>
                <span class="right small muted">{{ TotalDisplay }} across {{ Credits.length }}</span>
            </div>
            @if (SelectionNote) {
                <mj-alert Variant="warning" Icon="fa-solid fa-circle-info" class="mjo-cr__note">{{ SelectionNote }}</mj-alert>
            }
            <div class="mjo-cr__viewer-host">
                @if (OrderEntityInfo) {
                    <mj-view-workspace
                        [Entity]="OrderEntityInfo"
                        [SelectedView]="CreditOrdersView"
                        [AutoSaveView]="true"
                        (RecordSelected)="OnRecordSelected($event)"
                        (OpenRecordRequested)="OnRecordOpened($event)"
                        (CreateNewRecordRequested)="RecordCreateRequested.emit($event.Name)">
                    </mj-view-workspace>
                } @else {
                    <div class="small muted" style="padding: 24px;">Loading credits...</div>
                }
            </div>
        </div>

        @if (Source) {
            <div class="mjo-cr__flow">
                <div class="mj-card mjo-cr__side mjo-cr__side--from">
                    <div class="mj-card-pad">
                        <span class="mjo-chip mjo-chip--success">From (credit)</span>
                        <div class="mjo-cr__order">{{ Source.OrderNumber }}</div>
                        <mjo-stated-value Label="Available">
                            <b class="mj-money--credit">{{ Available | mjoMoney }}</b>
                        </mjo-stated-value>
                        <label class="mj-field mjo-cr__field">
                            <label>Amount to spend</label>
                            <input
                                class="mj-input is-num"
                                [value]="Amount"
                                (change)="SetAmount($any($event.target).value)"
                                aria-label="Amount to spend">
                        </label>
                    </div>
                </div>

                <i class="fa-solid fa-arrow-right mjo-cr__arrow" aria-hidden="true"></i>

                <div class="mj-card mjo-cr__side mjo-cr__side--to">
                    <div class="mj-card-pad">
                        <span class="mjo-chip mjo-chip--brand">To (open order)</span>
                        <label class="mj-field mjo-cr__field">
                            <label>Target order</label>
                            <mj-dropdown
                                [Data]="TargetOptions"
                                TextField="Label"
                                ValueField="ID"
                                [ValuePrimitive]="true"
                                [(ngModel)]="TargetID"
                                name="target" />
                        </label>
                        @if (Target) {
                            <mjo-stated-value Label="Balance now">{{ (Target.Balance ?? 0) | mjoMoney }}</mjo-stated-value>
                            <mjo-stated-value Label="After credit">{{ TargetAfter | mjoMoney }}</mjo-stated-value>
                            @if (IsCrossCompany) {
                                <mj-alert Variant="warning" Icon="fa-solid fa-building-columns" class="mjo-cr__cross">
                                        <strong>This crosses companies.</strong>
                                        Intercompany entries will be created.
                                </mj-alert>
                            }
                        }
                    </div>
                </div>
            </div>

            <div class="mjo-cr__actions">
                <mj-alert Variant="info" Icon="fa-solid fa-scale-balanced" class="mjo-cr__note">
                        <strong>What is recorded.</strong>
                        A zero-amount payment with two allocations: one reduces the credit, one pays
                        down the target order.
                </mj-alert>

                <button
                    type="button"
                    mjButton variant="primary"
                    [disabled]="!CanApply || Busy"
                    (click)="Apply()">
                    <i class="fa-solid fa-check" aria-hidden="true"></i>
                    {{ Busy ? 'Applying…' : 'Apply credit' }}
                </button>
                <span class="small muted">No cash changes hands.</span>
                @if (!MayReverse) {
                    <span class="small muted">Credits are moved by finance ({{ ReverseAuth }}).</span>
                }
                @if (Error) {
                    <span class="small mjo-cr__error">{{ Error }}</span>
                }
            </div>
        }
    `,
    styles: [
        `
            :host {
                display: block;
                height: 100%;
                overflow: auto;
                padding: var(--mj-space-6);
            }
            .mjo-cr__note { margin-bottom: var(--mj-space-4); }
            .mjo-cr__list {
                margin-bottom: var(--mj-space-6);
                display: flex;
                flex-direction: column;
                height: 520px;
                min-height: 450px;
            }
            .mjo-cr__viewer-host {
                flex: 1 1 auto;
                height: 100%;
                min-height: 380px;
                overflow: hidden;
                display: flex;
                flex-direction: column;
            }
            mj-view-workspace {
                display: flex;
                flex-direction: column;
                flex: 1 1 auto;
                height: 100%;
                width: 100%;
            }
            .mjo-cr__flow {
                display: grid;
                grid-template-columns: 1fr auto 1fr;
                gap: var(--mj-space-4);
                align-items: center;
            }
            .mjo-cr__side--from { border-color: color-mix(in srgb, var(--mj-status-success) 45%, transparent); }
            .mjo-cr__side--to { border-color: color-mix(in srgb, var(--mj-brand-primary) 45%, transparent); }
            .mjo-cr__order {
                font-family: var(--mj-font-family-mono);
                font-size: 15px;
                font-weight: var(--mj-font-bold);
                margin: var(--mj-space-2) 0;
            }
            .mjo-cr__field { margin-top: var(--mj-space-3); }
            .mjo-cr__arrow { color: var(--mj-text-muted); font-size: 20px; }
            .mjo-cr__cross { margin-top: var(--mj-space-3); }
            .mjo-cr__actions {
                display: flex;
                align-items: center;
                gap: var(--mj-space-3);
                margin-top: var(--mj-space-4);
                flex-wrap: wrap;
            }
            .mjo-cr__error { color: var(--mj-status-error-text); }

            @media (max-width: 900px) {
                .mjo-cr__flow { grid-template-columns: 1fr; }
                .mjo-cr__arrow { transform: rotate(90deg); justify-self: center; }
            }
            @media (max-width: 760px) {
                :host { padding: var(--mj-space-4); }
            }
        `,
    ],
})
export class MJOAccountCreditPageComponent implements OnInit {
    private readonly cdr = inject(ChangeDetectorRef);

    /** The credits grid, re-read alongside {@link Credits} when the page is shown again. */
    @ViewChild(EntityViewerComponent) private viewer?: EntityViewerComponent;

    /** The grid's New button: the section opens a blank form for this entity. */
    @Output() RecordCreateRequested = new EventEmitter<string>();
    /** A credit was applied. */
    @Output() Applied = new EventEmitter<void>();

    public OrderEntityInfo: EntityInfo | null = null;
    public readonly OrderGridState = MJO_ORDER_HEADER_GRID_STATE;
    public Credits: mjBizAppsOrdersOrderHeaderEntity[] = [];
    public Targets: mjBizAppsOrdersOrderHeaderEntity[] = [];

    private readonly creditOrdersView = new PresetViewRef();

    public get CreditOrdersView(): MJUserViewEntityExtended | null {
        if (!this.OrderEntityInfo) return null;
        return this.creditOrdersView.For(this.OrderEntityInfo.ID, () => ({
            EntityID: this.OrderEntityInfo!.ID,
            Entity: this.OrderEntityInfo!.Name,
            WhereClause: CREDITS_HELD_WHERE,
            GridState: JSON.stringify(MJO_ORDER_HEADER_GRID_STATE),
            ID: 'preset-credit-orders',
            Name: 'Credits Held'
        } as unknown as MJUserViewEntityExtended));
    }

    /**
     * The target list with its label precomputed.
     *
     * The `<option>` built its text inline (`{{ OrderNumber }} — {{ money(Balance) }}`), which a
     * data-driven dropdown cannot do. Projecting keeps the balance IN the choice — picking which
     * order to credit without seeing what is owed on it is the whole decision.
     */
    public get TargetOptions(): Array<{ ID: string; Label: string }> {
        return this.Targets.map((o) => ({ ID: o.ID, Label: `${o.OrderNumber} — ${this.money((o.Balance ?? 0))}` }));
    }
    public SourceID: string | null = null;
    public TargetID: string | null = null;
    public Amount = 0;
    public Busy = false;
    public Error: string | null = null;
    /** Why a selected row has no panel: it no longer holds a credit. Null otherwise. */
    public SelectionNote: string | null = null;
    /** Whether the viewer holds the finance reversal authorization (bc-aidp-next-golive#454). */
    public MayReverse = false;
    public readonly ReverseAuth = ORDER_REVERSE_AUTH;

    public async ngOnInit(): Promise<void> {
        const md = new Metadata();
        this.MayReverse = UserCanReverse(md.CurrentUser, md);
        this.OrderEntityInfo = md.Entities.find((e) => e.Name === MJO_ENTITIES.OrderHeader) || null;
        await this.load();
        this.cdr.detectChanges();
    }

    public OnRecordSelected(event: RecordSelectedEvent): void {
        const id = (event.compositeKey?.GetValueByFieldName('ID') ?? event.record?.['ID']) as string | undefined;
        if (id) void this.selectByID(id);
    }

    public OnRecordOpened(event: RecordOpenedEvent | { entity: EntityInfo; record: Record<string, unknown> }): void {
        const id = (('compositeKey' in event ? event.compositeKey?.GetValueByFieldName('ID') : undefined) ?? event.record?.['ID']) as string | undefined;
        if (id) void this.selectByID(id);
    }

    /**
     * The section shows this page again from its cache. Re-read the credits and the grid, since a
     * return or a payment made elsewhere since the last visit can have created or spent one.
     */
    public async OnShown(): Promise<void> {
        this.SelectionNote = null;
        this.viewer?.RefreshInPlace();
        await this.load();
        this.cdr.detectChanges();
    }

    /**
     * Select a credit by the grid row's ID.
     *
     * The grid reads the database itself, so it can list a credit {@link Credits} has never seen. The
     * panel reads `Credits`, so such a row selected and showed nothing (golive #475). A row missing
     * from the list re-reads it first; one still missing no longer holds a credit, and says so.
     */
    private async selectByID(id: string): Promise<void> {
        this.SelectionNote = null;
        const row = this.Credits.find((c) => c.ID === id);
        if (row) {
            await this.SelectSource(row);
            return;
        }
        // `load` keeps the selected credit, targets included, when the re-read finds it.
        this.SourceID = id;
        await this.load();
        if (this.SourceID !== id) {
            this.SourceID = null;
            this.Targets = [];
            this.TargetID = null;
            this.SelectionNote = 'That order no longer holds a credit. The list has been refreshed.';
        }
        this.cdr.detectChanges();
    }

    public get Source(): mjBizAppsOrdersOrderHeaderEntity | undefined {
        return this.Credits.find((c) => c.ID === this.SourceID);
    }

    public get Target(): mjBizAppsOrdersOrderHeaderEntity | undefined {
        return this.Targets.find((t) => t.ID === this.TargetID);
    }

    public get Available(): number {
        return Math.abs(this.Source?.Balance ?? 0);
    }

    public get TargetAfter(): number {
        return Math.round(((this.Target?.Balance ?? 0) - (this.Amount ?? 0)) * 100) / 100;
    }

    /** Intercompany entries are raised only between legal entities, not between a company and its Division. */
    public get IsCrossCompany(): boolean {
        return !!this.Source && !!this.Target && CrossesLegalEntities([this.Source.CompanyID, this.Target.CompanyID], LegalEntityForHint);
    }

    public get CanApply(): boolean {
        return this.MayReverse && !!this.Source && !!this.Target && (this.Amount ?? 0) > 0;
    }

    public get TotalDisplay(): string {
        return FormatMoney(this.Credits.reduce((s, c) => s + Math.abs((c.Balance ?? 0)), 0));
    }

    public async SelectSource(row: mjBizAppsOrdersOrderHeaderEntity): Promise<void> {
        await this.applySource(row);
        this.cdr.detectChanges();
    }

    /**
     * Select a credit WITHOUT rendering.
     *
     * The render is split out because the initial load selects the first credit
     * itself. Rendering inside that call put a DOM write between two assignments
     * of the same load, so the header total was written as $0.00 and then changed
     * to $1,784.32 before the load finished — NG0100, which aborts the update and
     * freezes the view. One load, one render.
     */
    private async applySource(row: mjBizAppsOrdersOrderHeaderEntity): Promise<void> {
        this.SourceID = row.ID;
        // Only this customer's open orders can receive it — a credit belongs to
        // whoever earned it (the server refuses any other: SameCustomerRefusal).
        let targets: mjBizAppsOrdersOrderHeaderEntity[] = [];
        const err = await RunOrdersPageLoad(async () => {
            targets = OwnCreditTargets(row, await GetOrders({ Preset: 'unpaid', ...CreditTargetFilter(row) }));
        });
        if (err) {
            this.Error = err;
            this.Targets = [];
        } else {
            this.Targets = targets;
        }
        this.TargetID = this.Targets[0]?.ID ?? null;
        // Default to the most that both sides allow — the common intent.
        this.Amount = Math.min(this.Available, this.Targets[0]?.Balance ?? 0);
        this.cdr.detectChanges();
    }

    public SetAmount(raw: string): void {
        const parsed = Number.parseFloat(String(raw).replace(/[^0-9.]/g, ''));
        const next = Number.isFinite(parsed) ? Math.round(parsed * 100) / 100 : 0;
        // Clamped by BOTH sides: you cannot spend credit you do not have, and you
        // cannot over-pay the target through this path — that is what taking a
        // payment is for.
        this.Amount = Math.min(next, this.Available, this.Target?.Balance ?? next);
    }

    public async Apply(): Promise<void> {
        if (!this.CanApply) return;
        this.Busy = true;
        this.Error = null;
        try {
            const op = new OrdersApplyAccountCreditOperation();
            const result = await op.Execute({
                SourceOrderHeaderID: this.SourceID!,
                TargetOrderHeaderID: this.TargetID!,
                Amount: (this.Amount ?? 0),
            });
            if (result.Success && result.Output?.Success) {
                this.Applied.emit();
                await this.load();
            } else {
                this.Error = result.Output?.Message ?? result.ErrorMessage ?? 'The credit could not be applied.';
            }
        } catch (e) {
            this.Error = e instanceof Error ? e.message : String(e);
        } finally {
            this.Busy = false;
        }
        this.cdr.detectChanges();
    }

    protected money(value: number): string {
        return FormatMoney(value);
    }

    /**
     * Load everything, THEN assign, then render once.
     *
     * The order matters. Assigning `Credits` and only afterwards awaiting the
     * targets leaves a window where a tick can run: the header total reads
     * $1,784.32 from the new data while the DOM still says $0.00 from before the
     * load, and dev mode aborts the update. Splitting the render out of
     * `applySource` was not enough on its own, because the ASSIGNMENT was still
     * straddling an await.
     *
     * Nothing is written to the component until every await has settled.
     */
    private async load(): Promise<void> {
        let credits: mjBizAppsOrdersOrderHeaderEntity[] = [];
        let targets: mjBizAppsOrdersOrderHeaderEntity[] = [];
        let source: mjBizAppsOrdersOrderHeaderEntity | undefined;
        const err = await RunOrdersPageLoad(async () => {
            credits = await GetOrders({ Preset: 'credits' });
            // Keep the credit already selected when it still holds one; otherwise the first. Its targets
            // are re-read either way, since their balances are as stale as the credits were.
            source = (this.SourceID ? credits.find((c) => c.ID === this.SourceID) : undefined) ?? credits[0];
            targets = source
                ? OwnCreditTargets(source, await GetOrders({ Preset: 'unpaid', ...CreditTargetFilter(source) }))
                : [];
        });
        if (err) {
            this.Error = err;
            this.Credits = [];
            this.Targets = [];
            this.cdr.detectChanges();
            return;
        }

        this.Credits = credits;
        this.SourceID = source?.ID ?? null;
        this.Targets = targets;
        const keptTarget = targets.find((t) => t.ID === this.TargetID);
        this.TargetID = (keptTarget ?? targets[0])?.ID ?? null;
        this.Amount = Math.min(this.Available, (keptTarget ?? targets[0])?.Balance ?? 0);
        this.cdr.detectChanges();
    }
}
