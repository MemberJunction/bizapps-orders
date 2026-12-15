/**
 * Public host for `<mj-checkout-widget>`: loads widget Configuration from the
 * anonymous checkout edge, mounts Stripe when the SKU is paid, and drives
 * initialize → draft → payment-intent → complete.
 *
 * Registered as the Angular Element `<mj-orders-checkout>` for GET /checkout/:slug
 * (and usable as a normal Angular component in Explorer or any host app).
 */
import {
    AfterViewChecked,
    ChangeDetectorRef,
    Component,
    ElementRef,
    EventEmitter,
    Input,
    OnDestroy,
    OnInit,
    Output,
    inject,
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { WithOrderReference } from './checkout-redirect';
import {
    ACCOUNT_STEP_FAILED,
    AccountMessage,
    CheckPasswordEntry,
    ConfirmationMessage,
    IsAccountSettled,
    MayRedirect,
    ReadCheckoutAccount,
    ReadCheckoutConfirmation,
    VerificationNote,
    type CheckoutAccountView,
} from './checkout-account';
import {
    BuildCheckoutCompleteDetail,
    CHECKOUT_CANCEL_EVENT,
    CHECKOUT_CLOSE_EVENT,
    CHECKOUT_RESET_REFUSED_EVENT,
    CHECKOUT_RESET_REQUEST_EVENT,
    CHECKOUT_COMPLETE_EVENT,
    CHECKOUT_ERROR_EVENT,
    CHECKOUT_STATE_CHANGE_EVENT,
    CheckoutElementEvent,
    type CheckoutElementState,
    type CheckoutErrorDetail,
    type CheckoutErrorStage,
} from './checkout-events';
import {
    ACCESS_POLL_INTERVAL_MS,
    ACCESS_POLL_TIMEOUT_MS,
    AccessMessage,
    CHECKOUT_ACCESS_STATE_EVENT,
    IsFinalAccessState,
    ReadAccessState,
    type CheckoutAccessState,
} from './checkout-access';
import {
    MJCheckoutWidgetComponent,
    type CheckoutAppliedPromotion,
    type CheckoutServerPricedTotal,
    type CheckoutSubmissionEvent,
    type CheckoutWidgetConfig,
} from './checkout-widget.component';
import {
    alreadySubscribedDetail,
    buildCheckoutDraftLine,
    formatStripeError,
    type CheckoutAlreadySubscribedDetail,
    intentAlreadyCollected,
    memberDiscountFromDraft,
    memberDiscountNotice,
    stripeConfirmAlreadyCollected,
} from './checkout-draft-line';
import { PostWithTurnstile, TurnstileError, TurnstileWidget, type TurnstileState } from './checkout-turnstile';
// Deep import on purpose: a dependency-free module the server also runs (see checkout-widget.component.ts).
import { ParseCaptureCookieNames, ReadNamedCookies } from '@mj-biz-apps/orders-entities/dist/checkout-tracking.js';
import {
    CheckoutTransportError,
    COMPLETE_DELAYED_MESSAGE,
    COMPLETE_FINISHING_MESSAGE,
    COMPLETE_RETRY_INTERVAL_MS,
    COMPLETE_RETRY_TIMEOUT_MS,
    CompleteWithRetry,
    ReadCheckoutReply,
} from './checkout-complete';

import { FormatRenewalAmount, ReadRenewalPayment, RenewalPaidMessage, type CheckoutRenewalPaymentView } from './checkout-renewal';

export { buildCheckoutDraftLine } from './checkout-draft-line';

interface StripeCard {
    mount(target: string | HTMLElement): void;
    on(event: string, handler: (ev: { complete?: boolean }) => void): void;
    unmount?(): void;
    destroy?(): void;
}

interface StripeInstance {
    elements(): { create(type: string): StripeCard };
    confirmCardPayment(
        clientSecret: string,
        opts: {
            payment_method: {
                card: StripeCard;
                billing_details?: {
                    email?: string;
                    address?: { country?: string; state?: string; postal_code?: string };
                };
            };
        }
    ): Promise<{ error?: { message?: string }; paymentIntent?: { status?: string } }>;
}

declare global {
    interface Window {
        Stripe?: (publishableKey: string) => StripeInstance;
    }
}

@Component({
    selector: 'mj-orders-checkout',
    standalone: true,
    imports: [CommonModule, MJCheckoutWidgetComponent],
    templateUrl: './checkout-public-host.component.html',
    styleUrls: ['./checkout-public-host.component.css'],
})
export class CheckoutPublicHostComponent implements OnInit, AfterViewChecked, OnDestroy {
    private readonly hostEl = inject(ElementRef, { optional: true });
    private readonly changeDetector = inject(ChangeDetectorRef);
    /**
     * Every redraw goes through here, so none runs once the host has removed the element: the async
     * paths (a payment, `/complete`, the access poll) resume after it and would draw a dead view.
     */
    private readonly cdr = { detectChanges: (): void => (this.destroyed ? undefined : this.changeDetector.detectChanges()) };

    @Input() public slug = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public apiRoot = '/checkout';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** A host-signed membership token, verified server-side on /draft and never stored (#324). */
    @Input() public memberToken = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /**
     * A signed update-card link token (#289). Set, the checkout pays the open renewal order the token
     * names — no product, no re-pricing — and keeps the card it is paid with for future renewals.
     */
    @Input() public renewalToken = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    /** The renewal order being paid, in the pay-renewal mode; null for an ordinary checkout. */
    public renewal: CheckoutRenewalPaymentView | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    /** The renewal's amount as the page shows it. */
    public get renewalAmount(): string {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.renewal ? FormatRenewalAmount(this.renewal.Amount, this.config?.currency) : '';
    }

    /**
     * The buyer already subscribes to what they tried to buy (#323). As the `<mj-orders-checkout>`
     * element this is a DOM `CustomEvent` of the same name, with the detail as `event.detail`.
     */
    @Output('checkout-already-subscribed') public alreadySubscribed = new EventEmitter<CheckoutAlreadySubscribedDetail>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    public config: CheckoutWidgetConfig | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public sessionKey = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public sessionId = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public processing = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public isPaymentReady = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public stripePaymentMethodId: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public errorMessage: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** Information that is not a failure, shown in the notice style (#819). */
    public noticeMessage: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public loadError: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public successMessage: string | null = null;
    public orderNumber: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** The code the server last priced, fed back to the widget so it shows the discounted total. */
    public appliedPromotion: CheckoutAppliedPromotion | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** Why the last code could not be used. */
    public promotionError: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** The total the server last priced the draft at, fed back so the widget charges what it shows. */
    public serverPricedTotal: CheckoutServerPricedTotal | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** The server's total and tax for the details last drafted — shown before the buyer is charged. */
    public quotedTotal: number | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public quotedTax: number | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** The verified member's discount the server last priced, shown before Pay (#919). */
    public memberDiscount: CheckoutAppliedPromotion | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** How long the form must be still before a member's price is asked for. A field so a test can shorten it. */
    public quoteDebounceMs = 400;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    private quoteTimer: ReturnType<typeof setTimeout> | null = null;
    /** Bumped by every price change; a background answer for an older generation is dropped. */
    private quoteGeneration = 0;
    /**
     * Every background draft still in flight. Pay and Apply wait for all of them, not only the latest: an older
     * one that lands after Pay's own draft would replace it on the session, and `/payment-intent` charges the
     * total the session's last draft saved.
     */
    private readonly backgroundQuotes = new Set<Promise<void>>();

    /**
     * The e-mail is locked while a member token is attached and the host supplied the address (#919):
     * the discount is bound to it. Without a prefilled address the buyer must still be able to type one.
     */
    public get emailLocked(): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return !!this.memberToken && !!this.prefillEmail?.trim();
    }

    /** The post-payment account step, when the host registered one (#292). */
    public account: CheckoutAccountView | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public password = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public passwordConfirmation = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public passwordError: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public passwordBusy = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public passwordSet = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** True while the account step is being asked for. */
    public accountLoading = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** The buyer chose to leave a failed account step. */
    private accountDismissed = false;
    /** The widget's redirect as `/account` reported it, when a reload resumed the account step. */
    private resumedRedirectUrl: string | null = null;

    public get accountMessage(): string | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.account ? AccountMessage(this.account, this.passwordSet) : null;
    }

    public get verificationNote(): string | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return VerificationNote(this.account);
    }

    /** Whether the buyer's access is ready (#325); null while nothing is tracked. */
    public accessState: CheckoutAccessState | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** How often, and for how long, the success screen asks. Fields so a test can shorten them. */
    public accessPollIntervalMs = ACCESS_POLL_INTERVAL_MS;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public accessPollTimeoutMs = ACCESS_POLL_TIMEOUT_MS;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** True while access is being asked for; the redirect waits on it. */
    private accessTracking = false;

    /**
     * Shown in place of the form once the buyer has paid and `/complete` has not given a final
     * answer (the reply was a gateway error page, or the session is still Processing).
     */
    public finishingMessage: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** How often, and for how long, `/complete` is asked again. Fields so a test can shorten them. */
    public completeRetryIntervalMs = COMPLETE_RETRY_INTERVAL_MS;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public completeRetryTimeoutMs = COMPLETE_RETRY_TIMEOUT_MS;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    public get accessMessage(): string | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return AccessMessage(this.accessState, this.config?.accessMessages);
    }

    private stripe: StripeInstance | null = null;
    /** Turnstile for a widget that sets `requireTurnstile` (#592); idle until the edge asks for it. */
    private readonly turnstile = new TurnstileWidget(() => this.turnstileContainer());
    private readonly turnstileState: TurnstileState = { siteKey: null };
    private card: StripeCard | null = null;
    private cardMounted = false;
    private destroyed = false;
    private memberNoticeShown = false;
    private state: CheckoutElementState | null = null;
    /** Bumped by Cancel: the template re-creates the widget, which clears everything the buyer entered. */
    public formGeneration = 0;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    /** From the element's attributes, for a host that embeds the checkout in its own panel. */
    public prefillEmail: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    private attributionSource: string | null = null;
    private attributionReference: string | null = null;
    /** Cookies the host asked to capture with `capture-cookies`, read at each draft. */
    private captureCookieNames: string[] = [];
    private readonly onResetRequested = (): void => this.resetRequested();

    public get isFree(): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return (this.config?.unitPrice ?? 0) <= 0;
    }

    public async ngOnInit(): Promise<void> {
        // A reset runs this again: a failure from the previous attempt must not outlive it.
        this.loadError = null;
        this.readHostAttributes();
        // These return before the try below, so they report the error themselves (#859).
        if (!this.slug) {
            this.loadError = 'This checkout link is missing its reference.';
            this.reportError('initialize', this.loadError);
            return;
        }
        this.sessionKey = this.clientKey();
        if (!this.sessionKey) {
            this.loadError = 'Checkout requires a secure random source. Open this page over HTTPS.';
            this.reportError('initialize', this.loadError);
            return;
        }
        if (!this.renewalToken && (await this.resumeAccountStep())) {
            return;
        }
        this.setState('LOADING');
        try {
            const init = await this.postGated('/initialize', {
                slug: this.slug,
                clientSessionKey: this.sessionKey,
                ...(this.renewalToken ? { renewalToken: this.renewalToken } : {}),
            });
            if (!init?.Success) {
                this.loadError = this.str(init?.ErrorMessage, 'This checkout is not available.');
                return;
            }
            this.sessionId = this.str(init.SessionID);
            const cfg = (init.Configuration || {}) as CheckoutWidgetConfig;
            if (typeof init.CustomCSS === 'string' && init.CustomCSS && !cfg.customUI?.css) {
                cfg.customUI = { ...(cfg.customUI || {}), css: init.CustomCSS };
            }
            if (typeof init.CustomJS === 'string' && init.CustomJS && !cfg.customUI?.js) {
                cfg.customUI = { ...(cfg.customUI || {}), js: init.CustomJS };
            }
            if (this.renewalToken) {
                this.renewal = ReadRenewalPayment(init);
                if (!this.renewal) {
                    this.loadError = 'This renewal cannot be paid here.';
                    return;
                }
            } else if (!cfg.productId) {
                this.loadError = 'This checkout is not configured with a product.';
                return;
            }
            this.config = cfg;
            this.setState('CHECKOUT');
        } catch (err) {
            this.loadError = err instanceof TurnstileError ? err.message : 'Checkout is temporarily unavailable. Please try again.';
        } finally {
            if (this.loadError) this.reportError('initialize', this.loadError);
            this.cdr.detectChanges();
        }
    }

    public ngAfterViewChecked(): void {
        if (this.destroyed || this.cardMounted || !this.config) {
            return;
        }
        if (!this.config.stripePublishableKey) {
            this.isPaymentReady = true;
            return;
        }
        const mount = document.getElementById('stripe-card-element');
        if (mount) {
            void this.mountStripe(mount);
        }
    }

    /**
     * The host removed the element. A payment or `/complete` already in flight is left to finish, so a
     * charged card still completes on the server, and the session-storage marker that lets a reload
     * resume the account step is still kept. Everything that speaks to the page stops: no events, no
     * state, no redraws, no access polling, no account step and no redirect.
     */
    public ngOnDestroy(): void {
        this.destroyed = true;
        this.cancelBackgroundQuote();
        this.turnstile.Destroy();
        (this.hostEl?.nativeElement as HTMLElement | undefined)?.removeEventListener?.(CHECKOUT_RESET_REQUEST_EVENT, this.onResetRequested);
        try {
            this.card?.unmount?.();
        } catch {
            /* already gone */
        }
    }

    /** The buyer pressed Apply: price the form with the code and show what it does. */
    public async onPromotionCodeApplied(event: CheckoutSubmissionEvent): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.processing || !this.config?.productId || !event.promotionCode) {
            return;
        }
        this.processing = true;
        this.promotionError = null;
        try {
            await this.settleBackgroundQuote();
            const draft = await this.post('/draft', this.draftBody(this.config.productId, event, [event.promotionCode]));
            this.applyPromotionOutcome(draft, event);
        } catch {
            this.promotionError = 'The code could not be checked. Please try again.';
        } finally {
            this.processing = false;
            this.cdr.detectChanges();
        }
    }

    /**
     * Read a draft's verdict on the buyer's code into the widget's inputs. Returns true when the
     * draft priced the code (or no code was sent), false when the code was refused.
     */
    private applyPromotionOutcome(draft: Record<string, unknown> | null | undefined, event: CheckoutSubmissionEvent): boolean {
        if (!event.promotionCode) {
            this.appliedPromotion = null;
            return true;
        }
        if (!draft?.Success) {
            this.appliedPromotion = null;
            this.promotionError = this.str(draft?.ErrorMessage, 'That code could not be applied.');
            return false;
        }
        const unusable = Array.isArray(draft.UnusablePromotionCodes)
            ? (draft.UnusablePromotionCodes as Array<{ Code?: unknown; Reason?: unknown }>)
            : [];
        if (unusable.length > 0) {
            this.appliedPromotion = null;
            this.promotionError = `${this.str(unusable[0].Code, event.promotionCode)} can't be used: ${this.str(unusable[0].Reason, 'not valid for this order')}.`;
            return false;
        }
        const applied = Array.isArray(draft.AppliedPromotionCodes) ? (draft.AppliedPromotionCodes as unknown[]) : [];
        this.appliedPromotion = {
            code: this.str(applied[0], event.promotionCode),
            discount: Number(draft.Discount ?? 0),
            total: Number(draft.TotalGross ?? 0),
            quantity: event.quantity,
        };
        return true;
    }

    /**
     * Cancel resets the checkout to a blank form and tells the host page, which may close the modal
     * the checkout sits in. The widget is re-created, so every field the buyer filled in is cleared,
     * and the card field is mounted again on the new form. The session stays open for the next try.
     */
    public onCancelled(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.processing) {
            return;
        }
        this.resetForm();
        this.setState('CHECKOUT');
        this.dispatch(CHECKOUT_CANCEL_EVENT, {});
        this.dispatch(CHECKOUT_CLOSE_EVENT, {});
        this.cdr.detectChanges();
    }

    /**
     * A reset the embedding host asked for, by dispatching `checkout-reset` on the element (a voice
     * or chat agent closing its panel, say). Refused while a payment is in flight — resetting then
     * would strand a charge the buyer cannot see. Unlike Cancel it sends no `checkout-cancel` or
     * `checkout-close`: the host started it. Also refused while the account step after a sale is
     * unsettled, since the buyer could not come back to it.
     *
     * A reset always starts a new session, before a sale as well as after one: the server matches
     * the buyer's person record once per session, so a kept session would carry the previous
     * conversation's buyer into the next. The e-mail, attribution and cookie list are read again, so
     * a host starting a new conversation sets them on the element before it dispatches the reset.
     */
    private resetRequested(): void {
        if (this.processing || this.accountUnsettled) {
            this.dispatch(CHECKOUT_RESET_REFUSED_EVENT, { state: this.state });
            return;
        }
        this.successMessage = null;
        this.orderNumber = null;
        this.resumedRedirectUrl = null;
        this.account = null;
        this.accountDismissed = false;
        this.password = '';
        this.passwordConfirmation = '';
        this.passwordError = null;
        this.passwordSet = false;
        this.config = null;
        this.sessionId = '';
        this.forgetClientKey();
        this.forgetCompleting();
        this.resetForm();
        void this.ngOnInit();
    }

    /** The account step is still asking the buyer for something, and the buyer has not left it. */
    private get accountUnsettled(): boolean {
        return this.accountLoading || this.passwordBusy || (!this.accountDismissed && !IsAccountSettled(this.account));
    }

    /**
     * Back to a blank form: every field, the error banner and the card entry. The session stays open.
     * The caller reports the state, since a host reset reports `LOADING` next, not `CHECKOUT`.
     */
    private resetForm(): void {
        this.errorMessage = null;
        this.noticeMessage = null;
        this.stripePaymentMethodId = null;
        this.serverPricedTotal = null;
        this.memberDiscount = null;
        this.cancelBackgroundQuote();
        try {
            this.card?.destroy?.();
        } catch {
            /* already gone */
        }
        this.card = null;
        this.cardMounted = false;
        this.isPaymentReady = !this.config?.stripePublishableKey;
        this.formGeneration++;
    }

    /** A price input changed: every total the server priced for the old inputs is stale, tax included. */
    public onQuoteInvalidated(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        // A total announced for the old inputs no longer holds.
        this.noticeMessage = null;
        this.quotedTotal = null;
        this.quotedTax = null;
        this.serverPricedTotal = null;
        this.appliedPromotion = null;
        this.memberDiscount = null;
        this.cancelBackgroundQuote();
    }

    /**
     * The widget's e-mail and billing location are complete and a price input changed (#919). With a
     * member token, the form is drafted in the background once it has been still for
     * `quoteDebounceMs`, so a verified member sees the discount, the total and the Pay button at the
     * member price before pressing Pay, and one press pays. Without a token nothing is sent.
     */
    public onQuoteRequested(event: CheckoutSubmissionEvent): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (!this.memberToken || this.renewalToken || !this.config?.productId) {
            return;
        }
        this.cancelBackgroundQuote();
        const generation = this.quoteGeneration;
        this.quoteTimer = setTimeout(() => {
            this.quoteTimer = null;
            const run = this.priceInBackground(event, generation);
            this.backgroundQuotes.add(run);
            void run.finally(() => this.backgroundQuotes.delete(run));
        }, this.quoteDebounceMs);
    }

    /**
     * Drafts the form with the member token and no typed code. Never blocks the form and never
     * reports an error: on any failure the price stays as it is, and Pay drafts it again. An answer
     * for an older generation, or one that arrives while Pay is being processed, is dropped. A token
     * that earned nothing changes nothing here; Pay shows its notice as before.
     */
    private async priceInBackground(event: CheckoutSubmissionEvent, generation: number): Promise<void> {
        const productId = this.config?.productId;
        if (!productId || this.processing || this.destroyed) {
            return;
        }
        let draft: Record<string, unknown>;
        try {
            draft = await this.post('/draft', this.draftBody(productId, event, []));
        } catch {
            return;
        }
        if (generation !== this.quoteGeneration || this.processing || this.destroyed) {
            return;
        }
        this.memberDiscount = memberDiscountFromDraft(draft, event.quantity);
        if (this.memberDiscount) {
            const tax = typeof draft.Tax === 'number' ? draft.Tax : 0;
            this.serverPricedTotal = { total: this.memberDiscount.total, quantity: event.quantity };
            this.quotedTotal = this.memberDiscount.total;
            this.quotedTax = tax > 0 ? tax : null;
        }
        this.cdr.detectChanges();
    }

    /** Drops a pending background draft and makes any answer already on its way stale. */
    private cancelBackgroundQuote(): void {
        if (this.quoteTimer) {
            clearTimeout(this.quoteTimer);
            this.quoteTimer = null;
        }
        this.quoteGeneration++;
    }

    /**
     * Before Pay or Apply drafts: no background draft may start after it, and every one already sent is
     * waited for, so the server's session holds the buyer's draft rather than a background one.
     */
    private async settleBackgroundQuote(): Promise<void> {
        this.cancelBackgroundQuote();
        await Promise.all([...this.backgroundQuotes]);
    }

    /** The `/draft` body for a widget submission, priced with the given typed codes. */
    private draftBody(productId: string, event: CheckoutSubmissionEvent, promotionCodes: string[]): Record<string, unknown> {
        return {
            sessionId: this.sessionId,
            clientSessionKey: this.sessionKey,
            email: event.email,
            lines: [buildCheckoutDraftLine(productId, event)],
            billingAddress: event.billingAddress,
            answers: event.answers,
            ...(this.attributionSource
                ? { attribution: { source: this.attributionSource, reference: this.attributionReference } }
                : {}),
            tracking: this.readTracking(),
            choices: event.choices,
            ...(this.memberToken ? { memberToken: this.memberToken } : {}),
            promotionCodes,
        };
    }

    public async onSubmitted(event: CheckoutSubmissionEvent): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.processing || !this.config?.productId) {
            return;
        }
        this.processing = true;
        this.errorMessage = null;
        this.noticeMessage = null;
        this.setState('PROCESSING');
        let stage: CheckoutErrorStage = 'draft';
        try {
            await this.settleBackgroundQuote();
            const draft = await this.post(
                '/draft',
                this.draftBody(this.config.productId, event, event.promotionCode ? [event.promotionCode] : [])
            );
            if (!this.applyPromotionOutcome(draft, event)) {
                // The code was refused: say why and stop before any payment, so the buyer can remove
                // it or try another rather than pay a price they did not expect.
                return;
            }
            if (!draft?.Success) {
                this.emitIfAlreadySubscribed(draft);
                throw new Error(this.str(draft?.ErrorMessage, 'Could not price this checkout.'));
            }
            // The widget cannot price a member discount itself, so it is told the server's total. The
            // background draft (#919) usually did this already, so the total shown is the one charged;
            // otherwise a second press of Pay carries that total and passes the check below.
            this.serverPricedTotal = { total: Number(draft.TotalGross ?? 0), quantity: event.quantity };
            if (this.memberToken) {
                this.memberDiscount = memberDiscountFromDraft(draft, event.quantity);
            }
            const notice = memberDiscountNotice(draft, this.memberNoticeShown);
            if (notice) {
                this.memberNoticeShown = true;
                this.noticeMessage = notice;
                this.setState('CHECKOUT');
                return;
            }
            if (!draft.RequiresPayment) {
                stage = 'complete';
                await this.finish();
                return;
            }
            // The server's total is the one charged. If it differs from what the buyer was shown
            // (tax for the location, a code typed but never applied, or a price that changed), show
            // it and ask for a second press rather than charge a different amount than the button said.
            if (this.quoteChanged(draft, event.totalGross)) {
                this.setState('CHECKOUT');
                return;
            }
            stage = 'payment';
            const intent = await this.post('/payment-intent', {
                sessionId: this.sessionId,
                clientSessionKey: this.sessionKey,
                autoRenewConsent: event.autoRenewConsent === true,
            });
            if (!intent?.Success) {
                this.emitIfAlreadySubscribed(intent);
                throw new Error(this.str(intent?.ErrorMessage, 'Could not start payment.'));
            }
            if (intentAlreadyCollected(intent.Status)) {
                stage = 'complete';
                await this.finish();
                return;
            }
            if (!intent.ClientSecret) {
                throw new Error(this.str(intent?.ErrorMessage, 'Could not start payment.'));
            }
            if (!this.stripe || !this.card) {
                throw new Error('Card entry is not ready.');
            }
            const result = await this.stripe.confirmCardPayment(String(intent.ClientSecret), {
                payment_method: {
                    card: this.card,
                    billing_details: {
                        email: event.email,
                        address: {
                            country: event.billingAddress.Country,
                            state: event.billingAddress.StateProvince,
                            postal_code: event.billingAddress.PostalCode,
                        },
                    },
                },
            });
            if (result.error) {
                console.warn('[mj-orders-checkout] Stripe confirmCardPayment', result.error);
                if (!stripeConfirmAlreadyCollected(result.error)) {
                    throw new Error(formatStripeError(result.error));
                }
            } else {
                const stripeStatus = (result.paymentIntent?.status || '').toLowerCase();
                if (stripeStatus && stripeStatus !== 'succeeded' && stripeStatus !== 'processing') {
                    throw new Error(`Payment was not confirmed (Stripe status: ${result.paymentIntent?.status}).`);
                }
            }
            stage = 'complete';
            await this.finish();
        } catch (err) {
            this.errorMessage = err instanceof Error ? err.message : 'Checkout failed.';
            this.reportError(stage, this.errorMessage);
        } finally {
            this.processing = false;
            this.cdr.detectChanges();
        }
    }

    /**
     * Pay the open renewal order (#289): an intent for its balance, confirmed with the card entered
     * here, then `/complete`, which books the payment against the renewal order and makes this card
     * the subscription's renewal card.
     */
    public async payRenewal(): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.processing || !this.renewal) {
            return;
        }
        this.processing = true;
        this.errorMessage = null;
        this.setState('PROCESSING');
        let stage: CheckoutErrorStage = 'payment';
        try {
            const intent = await this.post('/payment-intent', {
                sessionId: this.sessionId,
                clientSessionKey: this.sessionKey,
            });
            if (!intent?.Success) {
                throw new Error(this.str(intent?.ErrorMessage, 'Could not start payment.'));
            }
            if (!intentAlreadyCollected(intent.Status)) {
                if (!intent.ClientSecret) {
                    throw new Error('Could not start payment.');
                }
                if (!this.stripe || !this.card) {
                    throw new Error('Card entry is not ready.');
                }
                const result = await this.stripe.confirmCardPayment(String(intent.ClientSecret), {
                    payment_method: { card: this.card },
                });
                if (result.error) {
                    if (!stripeConfirmAlreadyCollected(result.error)) {
                        throw new Error(formatStripeError(result.error));
                    }
                } else {
                    const stripeStatus = (result.paymentIntent?.status || '').toLowerCase();
                    if (stripeStatus && stripeStatus !== 'succeeded' && stripeStatus !== 'processing') {
                        throw new Error(`Payment was not confirmed (Stripe status: ${result.paymentIntent?.status}).`);
                    }
                }
            }
            stage = 'complete';
            const done = await this.completeAfterPayment(() =>
                this.post('/complete', {
                    sessionId: this.sessionId,
                    clientSessionKey: this.sessionKey,
                })
            );
            if (!done) {
                return;
            }
            if (!done.Success) {
                throw new Error(this.str(done.ErrorMessage, 'Could not complete the payment.'));
            }
            this.orderNumber = this.renewal.OrderNumber;
            this.successMessage = RenewalPaidMessage(this.renewal);
            this.setState('SUCCESS');
            this.dispatch(
                CHECKOUT_COMPLETE_EVENT,
                BuildCheckoutCompleteDetail({
                    sessionId: this.sessionId,
                    productName: this.renewal.Description,
                    productId: undefined,
                    totalGross: this.renewal.Amount,
                    currency: this.config?.currency,
                    coupon: null,
                })
            );
        } catch (err) {
            this.errorMessage = err instanceof Error ? err.message : 'Payment failed.';
            this.reportError(stage, this.errorMessage);
        } finally {
            this.processing = false;
            this.cdr.detectChanges();
        }
    }

    private emitIfAlreadySubscribed(response: Record<string, unknown> | null | undefined): void {
        const detail = alreadySubscribedDetail(response);
        if (detail) {
            this.alreadySubscribed.emit(detail);
        }
    }

    /**
     * Stop before charging when the server's total differs from what the buyer was shown. Tax
     * depends on the billing location, so the first press of Pay is also the first time the total
     * including tax is known; the buyer sees it and presses Pay again.
     */
    private quoteChanged(draft: Record<string, unknown>, shownTotal: number): boolean {
        const total = typeof draft.TotalGross === 'number' ? draft.TotalGross : 0;
        const tax = typeof draft.Tax === 'number' ? draft.Tax : 0;
        if (Math.abs(total - shownTotal) <= 0.005) {
            return false;
        }
        this.quotedTotal = total;
        this.quotedTax = tax > 0 ? tax : null;
        this.noticeMessage = tax > 0
            ? `The total is ${total.toFixed(2)}, including ${tax.toFixed(2)} sales tax. Review it and press Pay again.`
            : `The total is ${total.toFixed(2)}. Review it and press Pay again.`;
        return true;
    }

    private async finish(): Promise<void> {
        // Remembered before completing, so a reload after payment returns to the account step.
        this.rememberCompleting(this.sessionId);
        const done = await this.completeAfterPayment(() =>
            this.postGated('/complete', {
                sessionId: this.sessionId,
                clientSessionKey: this.sessionKey,
            })
        );
        if (!done) {
            return;
        }
        if (!done.Success) {
            throw new Error(this.str(done.ErrorMessage, 'Could not complete checkout.'));
        }
        this.orderNumber = done.OrderNumber ? String(done.OrderNumber) : null;
        this.successMessage = ConfirmationMessage(this.config?.successMessage, this.orderNumber);
        // Dispatched before any redirect, so a host listener sees the sale on this page.
        this.setState('SUCCESS');
        this.dispatch(
            CHECKOUT_COMPLETE_EVENT,
            BuildCheckoutCompleteDetail({
                sessionId: this.sessionId,
                productName: this.config?.productName ?? this.config?.title,
                productId: this.config?.productId,
                totalGross: done.TotalGross,
                currency: this.config?.currency,
                coupon: this.appliedPromotion?.code ?? null,
            })
        );
        this.cdr.detectChanges();
        // Access is tracked alongside the account step. A redirect waits for both, so the buyer sees
        // "ready" (or the support text) before leaving. With nothing tracked the first answer ends the wait.
        const access = this.trackAccess();
        if (done.AccountStep === true) {
            await this.loadAccount();
        } else {
            this.forgetCompleting();
            this.leaveIfDone();
        }
        await access;
        this.cdr.detectChanges();
    }

    /**
     * Asks whether the order's access is ready until it is, it has failed, or the wait runs out.
     * Never throws: a status that cannot be read leaves the confirmation as it is. Holds the
     * redirect while it runs, and follows it once it ends if nothing else is left to do.
     */
    private async trackAccess(): Promise<void> {
        this.accessTracking = true;
        try {
            const deadline = Date.now() + this.accessPollTimeoutMs;
            for (;;) {
                // Before each poll, which is also after each wait.
                if (this.destroyed) return;
                let state: CheckoutAccessState | null = null;
                try {
                    state = ReadAccessState(
                        await this.post('/access-status', { sessionId: this.sessionId, clientSessionKey: this.sessionKey })
                    );
                } catch {
                    return;
                }
                if (state === null || state === 'NotTracked') return;
                if (state !== this.accessState) {
                    this.accessState = state;
                    this.dispatch(CHECKOUT_ACCESS_STATE_EVENT, { state });
                    this.cdr.detectChanges();
                }
                if (IsFinalAccessState(state) || Date.now() >= deadline) return;
                await new Promise((resolve) => setTimeout(resolve, this.accessPollIntervalMs));
            }
        } finally {
            this.accessTracking = false;
            this.leaveIfDone();
        }
    }

    /** Asks for the account step of the completed checkout. The host is asked again only after a failure. */
    private async loadAccount(): Promise<void> {
        if (this.destroyed) return;
        this.accountLoading = true;
        this.cdr.detectChanges();
        try {
            const res = await this.post('/account', {
                sessionId: this.sessionId,
                clientSessionKey: this.sessionKey,
            });
            this.account = res.Success ? ReadCheckoutAccount(res.Account) : ACCOUNT_STEP_FAILED;
        } catch {
            this.account = ACCOUNT_STEP_FAILED;
        } finally {
            this.accountLoading = false;
        }
        if (IsAccountSettled(this.account)) this.forgetCompleting();
        this.syncAccountState();
        this.leaveIfDone();
        this.cdr.detectChanges();
    }

    /** Asks the host again after the account step failed. */
    public async retryAccount(): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.accountLoading) return;
        await this.loadAccount();
    }

    /** Leaves a failed account step. A reload of this checkout in the same tab offers it again. */
    public dismissAccount(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.accountDismissed = true;
        this.leaveIfDone();
    }

    /**
     * A reload after payment: when this tab completed a checkout whose account step is not settled,
     * shows the confirmation and the account step instead of a new checkout.
     */
    private async resumeAccountStep(): Promise<boolean> {
        const sessionId = this.completingSession();
        if (!sessionId) return false;
        try {
            const res = await this.post('/account', { sessionId, clientSessionKey: this.sessionKey });
            const account = res.Success ? ReadCheckoutAccount(res.Account) : null;
            if (!account) {
                this.forgetCompleting();
                return false;
            }
            this.sessionId = sessionId;
            // A reload skips /initialize, so the order number and the widget's redirect come with
            // the account step (#858).
            const confirmation = ReadCheckoutConfirmation(res.Confirmation);
            this.orderNumber = confirmation?.OrderNumber ?? null;
            this.resumedRedirectUrl = confirmation?.RedirectUrl ?? null;
            this.successMessage = ConfirmationMessage(confirmation?.SuccessMessage, this.orderNumber);
            this.account = account;
            if (IsAccountSettled(account)) this.forgetCompleting();
            this.syncAccountState();
            return true;
        } catch {
            return false;
        } finally {
            this.cdr.detectChanges();
        }
    }

    /** Sends the new account's password. The host's policy decides; its message is shown when it refuses. */
    public async submitPassword(): Promise<void> {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const problem = CheckPasswordEntry(this.password, this.passwordConfirmation);
        if (problem) {
            this.passwordError = problem;
            return;
        }
        this.passwordBusy = true;
        this.passwordError = null;
        try {
            const res = await this.post('/account/password', {
                sessionId: this.sessionId,
                clientSessionKey: this.sessionKey,
                password: this.password,
            });
            this.account = ReadCheckoutAccount(res.Account) ?? this.account;
            if (IsAccountSettled(this.account)) this.forgetCompleting();
            this.syncAccountState();
            if (res.Success) {
                this.passwordSet = true;
                this.password = '';
                this.passwordConfirmation = '';
                this.leaveIfDone();
            } else {
                this.passwordError = this.str(res.ErrorMessage, 'That password could not be set. Please try another.');
            }
        } catch {
            this.passwordError = 'That password could not be set right now. Please try again.';
        } finally {
            this.passwordBusy = false;
            this.cdr.detectChanges();
        }
    }

    /** Leaves the password for later: the buyer can reset it at sign-in. */
    public skipPassword(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.account) this.account = { ...this.account, CanSetPassword: false };
        this.forgetCompleting();
        this.syncAccountState();
        this.leaveIfDone();
    }

    /**
     * `PASSWORD` while the account step's password form shows, and `SUCCESS` once it no longer does.
     * Nothing is sent when the form never showed: `finish()` has already reported `SUCCESS`, and a
     * reload that resumes a settled step should not report a second sale.
     */
    private syncAccountState(): void {
        if (this.account?.CanSetPassword) {
            this.setState('PASSWORD');
        } else if (this.state === 'PASSWORD') {
            this.setState('SUCCESS');
        }
    }

    /** The widget's redirect: from its configuration, or from `/account` after a reload (#858). */
    public get redirectUrl(): string | null {
        return this.config?.redirectUrl || this.resumedRedirectUrl;
    }

    /** Follows the widget's redirect once nothing is left for the buyer to do here. */
    private leaveIfDone(): void {
        if (this.destroyed) return;
        const redirectUrl = this.redirectUrl;
        if (redirectUrl && !this.accountLoading && !this.accessTracking && MayRedirect(this.account, this.accountDismissed)) {
            // The landing page learns which order completed from `?order=` (#295).
            window.location.href = WithOrderReference(redirectUrl, this.orderNumber, window.location.href);
        }
    }

    /** Reports a state the host page can track; repeats of the same state are not re-sent. */
    private setState(state: CheckoutElementState): void {
        if (this.destroyed || this.state === state) return;
        this.state = state;
        this.dispatch(CHECKOUT_STATE_CHANGE_EVENT, { state });
    }

    private reportError(stage: CheckoutErrorStage, message: string): void {
        this.setState('ERROR');
        this.dispatch<CheckoutErrorDetail>(CHECKOUT_ERROR_EVENT, { stage, message });
    }

    /** Dispatches on the `<mj-orders-checkout>` element; bubbling and composed, so `document` hears it too. Nothing once it is removed. */
    private dispatch<T>(name: string, detail: T): void {
        if (this.destroyed) return;
        const el = this.hostEl?.nativeElement as HTMLElement | undefined;
        el?.dispatchEvent(CheckoutElementEvent(name, detail));
    }

    private async mountStripe(mount: HTMLElement): Promise<void> {
        const pk = this.config?.stripePublishableKey;
        if (!pk) {
            this.isPaymentReady = true;
            return;
        }
        this.cardMounted = true;
        try {
            this.stripe = await this.loadStripe(pk);
            this.card = this.stripe.elements().create('card');
            this.card.mount(mount);
            this.card.on('change', (ev) => {
                this.isPaymentReady = !!ev.complete;
            });
        } catch (err) {
            this.cardMounted = false;
            this.errorMessage = err instanceof Error ? err.message : 'Could not load card entry.';
            this.reportError('card', this.errorMessage);
        }
    }

    private loadStripe(pk: string): Promise<StripeInstance> {
        if (this.stripe) {
            return Promise.resolve(this.stripe);
        }
        return new Promise((resolve, reject) => {
            const inst = () => {
                if (!window.Stripe) {
                    reject(new Error('Stripe.js did not load'));
                    return;
                }
                resolve(window.Stripe(pk));
            };
            if (window.Stripe) {
                inst();
                return;
            }
            const s = document.createElement('script');
            s.src = 'https://js.stripe.com/v3/';
            s.onload = () => inst();
            s.onerror = () => reject(new Error('Could not load Stripe.js'));
            document.head.appendChild(s);
        });
    }

    private readHostAttributes(): void {
        const el = this.hostEl?.nativeElement as HTMLElement | undefined;
        if (!el) {
            return;
        }
        const slug = el.getAttribute('slug') || el.getAttribute('data-slug');
        if (slug) {
            this.slug = slug;
        }
        const apiRoot = el.getAttribute('api-root') || el.getAttribute('data-api-root');
        if (apiRoot) {
            this.apiRoot = apiRoot.replace(/\/+$/, '');
        }
        const memberToken = el.getAttribute('member-token') || el.getAttribute('data-member-token');
        if (memberToken) {
            this.memberToken = memberToken;
        }
        const renewalToken = el.getAttribute('renewal-token') || el.getAttribute('data-renewal-token');
        if (renewalToken) {
            this.renewalToken = renewalToken;
        }
        this.readConversationAttributes();
        el.addEventListener?.(CHECKOUT_RESET_REQUEST_EVENT, this.onResetRequested);
    }

    /**
     * For a host that embeds the checkout in its own panel: an e-mail it already knows, and where the
     * checkout came from. The server keeps the attribution only if it reads as one.
     */
    private readConversationAttributes(): void {
        const el = this.hostEl?.nativeElement as HTMLElement | undefined;
        if (!el) {
            return;
        }
        this.prefillEmail = el.getAttribute('email') || el.getAttribute('data-email') || null;
        this.attributionSource = el.getAttribute('source') || el.getAttribute('data-source') || null;
        this.attributionReference = el.getAttribute('source-ref') || el.getAttribute('data-source-ref') || null;
        this.captureCookieNames = ParseCaptureCookieNames(el.getAttribute('capture-cookies') || el.getAttribute('data-capture-cookies'));
    }

    /**
     * The page the checkout is embedded on, the page that linked to it, and the cookies the host named.
     * Read at each draft rather than once at start, because a tracker on the page can set its cookie
     * after the element loads. The server keeps only what attribution needs (see checkout-tracking.ts).
     */
    private readTracking(): { pageUrl: string | null; referrer: string | null; cookies: Record<string, string> } {
        let pageUrl: string | null = null;
        let referrer: string | null = null;
        let cookies: Record<string, string> = {};
        try {
            pageUrl = window.location.href;
            referrer = document.referrer || null;
            if (this.captureCookieNames.length > 0) {
                cookies = ReadNamedCookies(document.cookie, this.captureCookieNames);
            }
        } catch {
            /* no window (server render) or cookies blocked */
        }
        return { pageUrl, referrer, cookies };
    }

    /** Session storage is scoped per slug, and apart for the pay-renewal mode so the two never share a session. */
    private get storageScope(): string {
        return this.renewalToken ? `renew:${this.slug}` : this.slug;
    }

    private forgetClientKey(): void {
        try {
            sessionStorage.removeItem(`mj-checkout-key:${this.storageScope}`);
        } catch {
            /* private mode */
        }
    }

    private clientKey(): string {
        const storageKey = `mj-checkout-key:${this.storageScope}`;
        try {
            const existing = sessionStorage.getItem(storageKey);
            if (existing) {
                return existing;
            }
        } catch {
            /* private mode */
        }
        let key = '';
        if (typeof crypto !== 'undefined' && crypto.randomUUID) {
            key = crypto.randomUUID();
        } else if (typeof crypto !== 'undefined' && crypto.getRandomValues) {
            const b = new Uint8Array(16);
            crypto.getRandomValues(b);
            b[6] = (b[6] & 0x0f) | 0x40;
            b[8] = (b[8] & 0x3f) | 0x80;
            const hex = Array.from(b, (n) => n.toString(16).padStart(2, '0'));
            key = `${hex.slice(0, 4).join('')}-${hex.slice(4, 6).join('')}-${hex.slice(6, 8).join('')}-${hex.slice(8, 10).join('')}-${hex.slice(10, 16).join('')}`;
        }
        if (key) {
            try {
                sessionStorage.setItem(storageKey, key);
            } catch {
                /* ignore */
            }
        }
        return key;
    }

    private get completingKey(): string {
        return `mj-checkout-completing:${this.storageScope}`;
    }

    private rememberCompleting(sessionId: string): void {
        try {
            sessionStorage.setItem(this.completingKey, sessionId);
        } catch {
            /* private mode */
        }
    }

    private forgetCompleting(): void {
        try {
            sessionStorage.removeItem(this.completingKey);
        } catch {
            /* private mode */
        }
    }

    private completingSession(): string | null {
        try {
            return sessionStorage.getItem(this.completingKey);
        } catch {
            return null;
        }
    }

    /**
     * Sends `/complete` for a checkout the buyer has paid for, asking again while the server may
     * still be finishing. Returns the server's final answer, or null when the wait ran out; the
     * buyer then sees that the payment went through, never a failure.
     */
    private async completeAfterPayment(send: () => Promise<Record<string, unknown>>): Promise<Record<string, unknown> | null> {
        const done = await CompleteWithRetry(send, {
            intervalMs: this.completeRetryIntervalMs,
            timeoutMs: this.completeRetryTimeoutMs,
            onWaiting: () => {
                this.finishingMessage = COMPLETE_FINISHING_MESSAGE;
                this.cdr.detectChanges();
            },
        });
        this.finishingMessage = done ? null : COMPLETE_DELAYED_MESSAGE;
        return done;
    }

    /** Throws {@link CheckoutTransportError}, whose message is written for the buyer, when no JSON reply arrives. */
    private async post(path: string, body: unknown): Promise<Record<string, unknown>> {
        let res: Response;
        try {
            res = await fetch(`${this.apiRoot}${path}`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                credentials: 'same-origin',
                body: JSON.stringify(body),
            });
        } catch {
            throw new CheckoutTransportError(null);
        }
        return ReadCheckoutReply(res);
    }

    /** `/initialize` and `/complete`: sends a Turnstile token when the widget requires one. */
    private postGated(path: string, body: Record<string, unknown>): Promise<Record<string, unknown>> {
        return PostWithTurnstile(
            (p, b) => this.post(p, b),
            path,
            body,
            (siteKey) => this.turnstile.Token(siteKey),
            this.turnstileState,
        );
    }

    /** Where Turnstile renders: outside the template's state branches, so it survives every redraw. */
    private turnstileContainer(): HTMLElement | null {
        const el = this.hostEl?.nativeElement as HTMLElement | undefined;
        if (!el) {
            return null;
        }
        const existing = el.querySelector<HTMLElement>('.mj-checkout-public__turnstile');
        if (existing) {
            return existing;
        }
        const created = document.createElement('div');
        created.className = 'mj-checkout-public__turnstile';
        el.appendChild(created);
        return created;
    }

    private str(value: unknown, fallback = ''): string {
        return typeof value === 'string' && value ? value : fallback;
    }
}
