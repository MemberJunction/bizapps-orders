import { ChangeDetectorRef, Component, EventEmitter, Input, Output, inject } from '@angular/core';
import { CommonModule } from '@angular/common';
import type { IMetadataProvider } from '@memberjunction/core';
import { MJAlertComponent, MJButtonDirective, MJDialogActionsComponent, MJDialogComponent } from '@memberjunction/ng-ui-components';
import { BOOKED_IN_ERROR_RETURN_REASON, type mjBizAppsOrdersSubscriptionEntity, type OrderHeaderEntity } from '@mj-biz-apps/orders-entities';
import { MJOReturnPageComponent } from '../../pages/orders/return.page';
import { MJOSubscriptionCancelComponent } from '../../form-panels/subscription-cancel.component';

/** Where the dialog is: choosing what happened, or carrying it out one of the two ways. */
export type MJOCancelOrderStep = 'choose' | 'error' | 'forward';

/**
 * `mjo-cancel-order-dialog` — cancel a booked order (golive #380).
 *
 * A booked order is never edited; it is undone by an order that reverses it, or its subscription is
 * ended. The two things a person means by "cancel" call for different money, so the dialog asks first:
 *   · BOOKED IN ERROR — reverse everything, revenue already recognised included. Hosts the Returns page
 *     for this order with every line at its full returnable quantity and the "Booked in error" reason.
 *   · ENDED GOING FORWARD — keep what was earned and end the subscription on a date. Hosts each of the
 *     order's subscriptions' own Cancel panel, starting on "Immediately"; the subscription type's
 *     refund rule and the person's refund choice decide what is given back, as from the subscription.
 * Both are the flows that already exist; this adds no third way of booking a reversal.
 *
 * ## Example
 *
 * ```html
 * <mjo-cancel-order-dialog [Order]="record" [Provider]="ProviderToUse" [Visible]="open" (Closed)="open = false" (Done)="reload()" />
 * ```
 */
@Component({
    selector: 'mjo-cancel-order-dialog',
    standalone: true,
    imports: [CommonModule, MJAlertComponent, MJButtonDirective, MJDialogComponent, MJDialogActionsComponent, MJOReturnPageComponent, MJOSubscriptionCancelComponent],
    template: `
        <mj-dialog [Visible]="Visible" [Title]="'Cancel ' + (Order?.OrderNumber ?? 'order')" Size="lg" (Close)="Close()">
            @switch (Step) {
                @case ('choose') {
                    <p class="mjo-co__lede">A booked order is not edited. Choose what happened, and the order is undone the matching way.</p>
                    <div class="mjo-co__choices">
                        <button type="button" class="mjo-co__choice" (click)="Choose('error')">
                            <i class="fa-solid fa-rotate-left" aria-hidden="true"></i>
                            <span>
                                <strong>Booked in error</strong>
                                <span class="mjo-co__hint">Reverse everything, including revenue already recognised. Opens a return for the whole order.</span>
                            </span>
                        </button>
                        <button type="button" class="mjo-co__choice" [disabled]="Loading || !Subscriptions.length" (click)="Choose('forward')">
                            <i class="fa-solid fa-calendar-xmark" aria-hidden="true"></i>
                            <span>
                                <strong>Ended going forward</strong>
                                <span class="mjo-co__hint">
                                    @if (Loading) {
                                        Reading this order's subscriptions…
                                    } @else if (Subscriptions.length) {
                                        Keep what was earned and end the subscription on a date. What is given back follows the subscription's refund rule.
                                    } @else {
                                        This order has no subscription that can still be ended.
                                    }
                                </span>
                            </span>
                        </button>
                    </div>
                    @if (Error) {
                        <mj-alert Variant="warning">{{ Error }}</mj-alert>
                    }
                }
                @case ('error') {
                    <mjo-return-page [OriginOrderID]="Order.ID" [PresetReason]="BookedInError" [ReturnAll]="true" (ReturnCreated)="Finished()"></mjo-return-page>
                }
                @case ('forward') {
                    @for (sub of Subscriptions; track sub.ID) {
                        <section class="mjo-co__sub">
                            <h4>{{ sub.SubscriptionNumber }} · {{ sub.Product }}</h4>
                            @if (Ended.has(sub.ID)) {
                                <mj-alert Variant="success">Canceled.</mj-alert>
                            } @else {
                                <mjo-subscription-cancel [Record]="sub" [Provider]="Provider" [StartOpen]="true" InitialTiming="Immediate" (Canceled)="SubscriptionEnded(sub)"></mjo-subscription-cancel>
                            }
                        </section>
                    }
                }
            }
            <mj-dialog-actions>
                @if (Step !== 'choose') {
                    <button type="button" mjButton variant="outline" (click)="Choose('choose')">Back</button>
                }
                <button type="button" mjButton variant="outline" (click)="Close()">Close</button>
            </mj-dialog-actions>
        </mj-dialog>
    `,
    styles: [
        `
            .mjo-co__lede { margin: 0 0 var(--mj-space-3); }
            .mjo-co__choices { display: grid; gap: var(--mj-space-3); }
            .mjo-co__choice {
                display: flex; gap: var(--mj-space-3); align-items: flex-start; text-align: left; width: 100%;
                padding: var(--mj-space-3) var(--mj-space-4); border: 1px solid var(--mj-border-default);
                border-radius: var(--mj-radius-md); background: var(--mj-bg-surface); color: var(--mj-text-primary); cursor: pointer; font: inherit;
            }
            .mjo-co__choice:hover:not(:disabled) { border-color: var(--mj-brand-primary); }
            .mjo-co__choice:disabled { opacity: 0.6; cursor: default; }
            .mjo-co__choice i { margin-top: 3px; color: var(--mj-brand-primary); }
            .mjo-co__choice > span { display: flex; flex-direction: column; gap: 2px; }
            .mjo-co__hint { color: var(--mj-text-secondary); font-size: 0.9rem; }
            .mjo-co__sub { margin-bottom: var(--mj-space-4); }
            .mjo-co__sub h4 { margin: 0 0 var(--mj-space-2); }
        `,
    ],
})
export class MJOCancelOrderDialogComponent {
    private readonly cdr = inject(ChangeDetectorRef);

    @Input({ required: true }) Order!: OrderHeaderEntity;
    @Input({ required: true }) Provider!: IMetadataProvider;
    @Input() set Visible(value: boolean) {
        const opening = value && !this._visible;
        this._visible = value;
        if (opening) void this.open();
    }
    public get Visible(): boolean {
        return this._visible;
    }
    private _visible = false;

    /** The dialog was closed, by the person or after finishing. */
    @Output() Closed = new EventEmitter<void>();
    /** Something was booked or cancelled; the host reloads the order. */
    @Output() Done = new EventEmitter<void>();

    public readonly BookedInError = BOOKED_IN_ERROR_RETURN_REASON;
    public Step: MJOCancelOrderStep = 'choose';
    public Subscriptions: mjBizAppsOrdersSubscriptionEntity[] = [];
    public Ended = new Set<string>();
    public Loading = false;
    public Error: string | null = null;

    public Choose(step: MJOCancelOrderStep): void {
        this.Step = step;
    }

    public Close(): void {
        this._visible = false;
        this.Closed.emit();
    }

    /** A return was booked: the order is undone, so the dialog closes and the host reloads. */
    public Finished(): void {
        this.Done.emit();
        this.Close();
    }

    /** One subscription ended; the others stay on screen until each is done. */
    public SubscriptionEnded(sub: mjBizAppsOrdersSubscriptionEntity): void {
        this.Ended = new Set([...this.Ended, sub.ID]);
        this.Done.emit();
        this.cdr.detectChanges();
    }

    private async open(): Promise<void> {
        this.Step = 'choose';
        this.Ended = new Set();
        this.Error = null;
        this.Loading = true;
        try {
            this.Subscriptions = await this.Order.LoadCancellableSubscriptions();
        } catch (err) {
            this.Subscriptions = [];
            this.Error = err instanceof Error ? err.message : String(err);
        } finally {
            this.Loading = false;
            this.cdr.detectChanges();
        }
    }
}
