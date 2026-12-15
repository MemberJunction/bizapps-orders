/**
 * @fileoverview Generic Adaptive Checkout Widget Component
 *
 * Provides a responsive, embeddable checkout surface for single-item, multi-unit
 * extended products, zero-dollar registrations, and custom domain extensions
 * with dynamic metadata-driven field generation, customUI JSON configuration,
 * CSS theming, and custom JS lifecycle hooks.
 *
 * @module @mj-biz-apps/orders-angular/checkout-widget
 */

import {
    Component,
    Input,
    Output,
    EventEmitter,
    OnInit,
    OnChanges,
    OnDestroy,
    SimpleChanges,
    ElementRef,
    Renderer2,
    inject,
    signal,
    computed,
    ChangeDetectionStrategy
} from '@angular/core';
import { CommonModule } from '@angular/common';
import { FormsModule } from '@angular/forms';
import type {
    CustomUIConfiguration,
    CustomUIThemeConfiguration,
    CheckoutWidgetConfiguration
} from '@mj-biz-apps/orders-entities';
// Deep import on purpose: this module has no dependencies, while the package root would pull every
// entity class into the public checkout bundle. The server checks the same lists.
import {
    BILLING_COUNTRIES,
    BillingPostalCodeRequired,
    BillingSubdivisionsFor,
    CheckBillingLocation,
    type LocationOption
} from '@mj-biz-apps/orders-entities/dist/billing-location.js';
// Same reason: a dependency-free module the server also runs.
import {
    CheckAnswersAgainstQuestions,
    CheckoutAnswerMaxLength,
    CheckoutQuestionOptionLabel,
    CheckoutQuestionOptionValue,
    ReadCheckoutQuestions,
    type CheckoutAnswerInput,
    type CheckoutAnswersInput,
    type CheckoutQuestion
} from '@mj-biz-apps/orders-entities/dist/checkout-questions.js';
// Same reason: a dependency-free module the server also runs.
import {
    CheckChoicesAgainstGroups,
    CheckoutChoiceOptionLabel,
    CheckoutChoiceOptionValue,
    DescribeChoiceCount,
    ReadCheckoutChoiceGroups,
    type CheckoutChoiceGroup,
    type CheckoutChoicesInput
} from '@mj-biz-apps/orders-entities/dist/checkout-choices.js';

export interface CheckoutWidgetTheme extends CustomUIThemeConfiguration {
    primaryColor?: string;
    accentColor?: string;
    borderRadius?: string;
    fontFamily?: string;
    backgroundColor?: string;
    textColor?: string;
}

export interface ExtensionFieldDef {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    name: string;
    label: string;
    type: 'text' | 'textarea' | 'number' | 'date' | 'boolean' | 'select';
    required?: boolean;
    placeholder?: string;
    defaultValue?: unknown;
    options?: Array<{ label: string; value: string | number }>;
    /**
     * True when the field identifies one attendee (an e-mail, a name, an ID), so "Copy primary info
     * to all" leaves it alone; false when it is shared detail it should copy. Unset, the field name
     * decides: see {@link IsPerPersonCheckoutField}.
     */
    perPerson?: boolean;
}

/**
 * Whether a unit field identifies one attendee and must not be copied from the first attendee to
 * the others (#780). A field definition's `perPerson` decides when set; otherwise a name that holds
 * "email" or "name", or ends in "id" (`attendeeEmail`, `badgeName`, `studentId`), is per person.
 * Shared detail such as company or dietary needs is copied.
 */
export function IsPerPersonCheckoutField(key: string, defs: ReadonlyArray<Pick<ExtensionFieldDef, 'name' | 'perPerson'>>): boolean {
    const def = defs.find((d) => d.name.toLowerCase() === key.toLowerCase());
    if (typeof def?.perPerson === 'boolean') {
        return def.perPerson;
    }
    const lower = key.toLowerCase();
    return lower.includes('email') || lower.includes('name') || lower.endsWith('id');
}

export interface CheckoutAttendee {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    firstName: string;
    lastName: string;
    email: string;
    company?: string;
    title?: string;
    [key: string]: unknown;
}

export interface CheckoutWidgetConfig extends CheckoutWidgetConfiguration {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    title?: string;
    description?: string;
    productId?: string;
    productName?: string;
    unitPrice?: number;
    currency?: string;
    unitMode?: 'perUnit' | 'perLine';
    allowQuantity?: boolean;
    maxQuantity?: number;
    stripePublishableKey?: string;
    theme?: CheckoutWidgetTheme;
    customCSS?: string;
    customJS?: string;
    customUI?: CustomUIConfiguration;
    successMessage?: string;
    redirectUrl?: string;
    extensionEntityName?: string;
    extensionFields?: ExtensionFieldDef[];
    isEvent?: boolean;
}

/** Codes only — Country is ISO 3166-1 alpha-2, StateProvince an ISO 3166-2 subdivision code. */
export interface CheckoutBillingAddress {
    Country: string;
    StateProvince?: string;
    PostalCode?: string;
}

export interface CheckoutSubmissionEvent {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    email: string;
    quantity: number;
    billingAddress: CheckoutBillingAddress;
    attendees: CheckoutAttendee[];
    extensionData: {
        entityName?: string;
        fields?: Record<string, unknown>;
        units?: Array<Record<string, unknown>>;
    };
    totalGross: number;
    /** Answers to the widget's `questions`, keyed by question key. */
    answers: CheckoutAnswersInput;
    /** Options chosen from the widget's `choiceGroups`, keyed by group key. */
    choices: CheckoutChoicesInput;
    paymentToken?: string;
    stripePaymentMethodId?: string;
    stripePaymentIntentId?: string;
    sessionKey: string;
    /** True when the buyer ticked the automatic-renewal agreement (`autoRenewConsentText`). */
    autoRenewConsent?: boolean;
    /** The promotion code the buyer entered or applied, when the widget takes codes. */
    promotionCode?: string;
}

/** The total the server priced a draft at, as the host reports it back to the widget. */
export interface CheckoutServerPricedTotal {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    /** The order total, in major units. */
    total: number;
    /** The quantity the total was priced at — a quantity change invalidates it. */
    quantity: number;
}

/** A promotion code the server priced, as the host reports it back to the widget. */
export interface CheckoutAppliedPromotion {  // case-violation-ok-legacy-back-compat: Legacy exported type contract (>14d) — renaming breaks consumers
    code: string;
    /** What the code took off, in major units. */
    discount: number;
    /** The order total after the discount, in major units. */
    total: number;
    /** The quantity the code was priced at — a quantity change invalidates it. */
    quantity: number;
}

/** Lifecycle hooks by name: `onInit`, `onValidate`, `onQuantityChange`, `onBeforeSubmit`, `onDestroy`. */
export type CheckoutHookRegistry = Record<string, (arg1?: unknown, arg2?: unknown) => unknown>;

declare global {
    interface Window {
        /** Host-level hooks, set by the host page's own script; every widget on the page falls back to them. */
        MJCheckoutHooks?: CheckoutHookRegistry;
    }
}

@Component({
    selector: 'mj-checkout-widget',
    standalone: true,
    imports: [CommonModule, FormsModule],
    templateUrl: './checkout-widget.component.html',
    styleUrls: ['./checkout-widget.component.css'],
    changeDetection: ChangeDetectionStrategy.OnPush
})
export class MJCheckoutWidgetComponent implements OnInit, OnChanges, OnDestroy {
    public readonly widgetInstanceId: string = 'mj-cw-' + (typeof crypto !== 'undefined' && crypto.randomUUID ? crypto.randomUUID().slice(0, 8) : Math.random().toString(36).slice(2, 9));  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    private _fallbackSessionKey: string = typeof crypto !== 'undefined' && crypto.randomUUID ? crypto.randomUUID() : 'ck_sess_' + Math.random().toString(36).substring(2, 15);
    private _config = signal<CheckoutWidgetConfig | null>(null);
    private _lastMountedJS: string | null = null;
    /** Hooks this widget's own `customUI.js` registered; cleared on destroy (#779). */
    private _instanceHooks: CheckoutHookRegistry = {};
    private _customStyleEl: HTMLStyleElement | null = null;

    constructor(
        private el?: ElementRef,
        private renderer?: Renderer2
    ) {}

    @Input()
    public set config(val: CheckoutWidgetConfig | null) {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._config.set(val);
        this.syncUnits();
    }
    public get config(): CheckoutWidgetConfig | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._config();
    }

    @Input() public distributionSlug: string = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public sessionKey: string = '';  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public isProcessing: boolean = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    
    private _errorMessage = signal<string | null>(null);
    @Input()
    public set errorMessage(val: string | null) {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._errorMessage.set(val);
    }
    public get errorMessage(): string | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._errorMessage();
    }

    private _noticeMessage = signal<string | null>(null);
    /**
     * Information for the buyer that is not a failure, such as the total including tax before the
     * second press of Pay (#819). Shown in the notice style, and only while no error shows.
     */
    @Input()
    public set noticeMessage(val: string | null) {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._noticeMessage.set(val);
    }
    public get noticeMessage(): string | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._noticeMessage();
    }
    public displayNoticeMessage = computed<string | null>(() => (this.displayErrorMessage() ? null : this._noticeMessage()));  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    @Input() public isPaymentReady: boolean = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Input() public stripePaymentMethodId: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** An e-mail the embedding host already knows. Fills the field only while it is empty. */
    @Input() public prefillEmail: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    private _appliedPromotion = signal<CheckoutAppliedPromotion | null>(null);
    /** The code the server last priced for this checkout, or null. Set by the host after an Apply. */
    @Input()
    public set appliedPromotion(val: CheckoutAppliedPromotion | null) {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._appliedPromotion.set(val);
    }
    public get appliedPromotion(): CheckoutAppliedPromotion | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._appliedPromotion();
    }
    /** Why the last code could not be used, in the server's words. Set by the host. */
    @Input() public promotionError: string | null = null;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    private _memberDiscount = signal<CheckoutAppliedPromotion | null>(null);
    /**
     * The verified member's discount the server priced this checkout with, or null (#919). Set by the
     * host from a draft. While it holds, the widget shows it as a discount line and hides the
     * promo-code box: the member code is the one the order carries, as it was on CDP's checkout.
     */
    @Input()
    public set memberDiscount(val: CheckoutAppliedPromotion | null) {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._memberDiscount.set(val);
    }
    public get memberDiscount(): CheckoutAppliedPromotion | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._memberDiscount();
    }

    /**
     * True when the e-mail is the one a member token was signed for (#919). The field is read-only,
     * since the discount is bound to that address and a changed one would price at full rate.
     */
    @Input() public lockEmail: boolean = false;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    private _serverPricedTotal = signal<CheckoutServerPricedTotal | null>(null);
    /**
     * The total the server last priced this checkout at, or null. Set by the host after a draft, so a
     * discount the widget cannot see (a verified member's) shows in the total and the Pay button.
     */
    @Input()
    public set serverPricedTotal(val: CheckoutServerPricedTotal | null) {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._serverPricedTotal.set(val);
    }
    public get serverPricedTotal(): CheckoutServerPricedTotal | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._serverPricedTotal();
    }

    /**
     * The server's priced total and tax for the current details, once the host has drafted them.
     * Tax depends on the billing location, so the client cannot compute it; while no quote is set
     * the widget shows the pre-tax subtotal.
     */
    private _quotedTotal = signal<number | null>(null);
    private _quotedTax = signal<number | null>(null);
    @Input()
    public set quotedTotal(val: number | null) {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._quotedTotal.set(val);
    }
    public get quotedTotal(): number | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._quotedTotal();
    }
    @Input()
    public set quotedTax(val: number | null) {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this._quotedTax.set(val);
    }
    public get quotedTax(): number | null {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this._quotedTax();
    }

    @Output() public submitted = new EventEmitter<CheckoutSubmissionEvent>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** The buyer pressed Apply: the current form, with the code to price. The host asks the server. */
    @Output() public promotionCodeApplied = new EventEmitter<CheckoutSubmissionEvent>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    @Output() public cancelled = new EventEmitter<void>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** Emitted when an input that changes the price (quantity, location) changes, so the host drops its quote. */
    @Output() public quoteInvalidated = new EventEmitter<void>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /**
     * The form as it stands, with no typed code, each time a price input changes while the e-mail
     * and billing location are complete (#919). A host with a member token prices it in the
     * background so the buyer sees the member discount before Pay; other hosts ignore it.
     */
    @Output() public quoteRequested = new EventEmitter<CheckoutSubmissionEvent>();  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    // Internal error message for client-side validation failures
    public internalErrorMessage = signal<string | null>(null);  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public displayErrorMessage = computed<string | null>(() => this._errorMessage() || this.internalErrorMessage());  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    /** The widget's questions. A malformed list shows none here; the server refuses the checkout. */
    public questions = computed<CheckoutQuestion[]>(() => ReadCheckoutQuestions(this._config()?.questions).Questions);
    public answers = signal<CheckoutAnswersInput>({});  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public readonly optionValue = CheckoutQuestionOptionValue;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public readonly optionLabel = CheckoutQuestionOptionLabel;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public readonly answerMaxLength = CheckoutAnswerMaxLength;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    public answerFor(key: string): CheckoutAnswerInput {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.answers()[key] ?? {};
    }

    public updateAnswer(key: string, patch: CheckoutAnswerInput): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.answers.update((current) => ({ ...current, [key]: { ...current[key], ...patch } }));
    }

    /** True when the buyer chose the question's "Other" option, which needs a text answer. */
    public isOtherChosen(question: CheckoutQuestion): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return question.otherOptionKey !== undefined && this.answerFor(question.key).Value === question.otherOptionKey;
    }

    private answersAreComplete(): boolean {
        return !CheckAnswersAgainstQuestions(this.questions(), this.answers()).Error;
    }

    /** The widget's choice groups. A malformed list shows none here; the server refuses the checkout. */
    public choiceGroups = computed<CheckoutChoiceGroup[]>(() => ReadCheckoutChoiceGroups(this._config()?.choiceGroups).Groups);
    public choices = signal<CheckoutChoicesInput>({});  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public readonly choiceValue = CheckoutChoiceOptionValue;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public readonly choiceLabel = CheckoutChoiceOptionLabel;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public readonly choiceCount = DescribeChoiceCount;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    public isChosen(groupKey: string, value: string): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return (this.choices()[groupKey] ?? []).includes(value);
    }

    /**
     * Pick or unpick an option. A group of one swaps the pick, as a radio would; a larger group
     * stops at its maximum, and the template disables the rest until one is unpicked.
     */
    public toggleChoice(group: CheckoutChoiceGroup, value: string): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.choices.update((current) => {
            const picked = current[group.key] ?? [];
            if (picked.includes(value)) return { ...current, [group.key]: picked.filter((v) => v !== value) };
            if (group.max === 1) return { ...current, [group.key]: [value] };
            if (picked.length >= group.max) return current;
            return { ...current, [group.key]: [...picked, value] };
        });
    }

    /** True when the group is full, so its unpicked options are disabled. */
    public isGroupFull(group: CheckoutChoiceGroup): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return group.max > 1 && (this.choices()[group.key] ?? []).length >= group.max;
    }

    private choicesAreComplete(): boolean {
        return !CheckChoicesAgainstGroups(this.choiceGroups(), this.choices()).Error;
    }

    // Form state signals
    public email = signal<string>('');  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public firstName = signal<string>('');  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public lastName = signal<string>('');  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public company = signal<string>('');  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public title = signal<string>('');
    public quantity = signal<number>(1);  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** The buyer's tick on the automatic-renewal agreement, when the widget asks for one. */
    public autoRenewConsent = signal<boolean>(false);  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** What the buyer has typed in the promotion-code field. */
    public promotionCodeInput = signal<string>('');  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    // Billing location — required before payment so the sale can be placed in a tax jurisdiction
    public readonly billingCountries: ReadonlyArray<LocationOption> = BILLING_COUNTRIES;  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public billingCountry = signal<string>('');  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public billingRegion = signal<string>('');  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public billingPostalCode = signal<string>('');  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public billingRegions = computed<ReadonlyArray<LocationOption>>(() => BillingSubdivisionsFor(this.billingCountry()));  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public billingPostalRequired = computed<boolean>(() => BillingPostalCodeRequired(this.billingCountry()));  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public billingAddress = computed<CheckoutBillingAddress>(() => ({  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        Country: this.billingCountry(),
        StateProvince: this.billingRegion() || undefined,
        PostalCode: this.billingPostalCode().trim() || undefined
    }));
    public isBillingLocationValid = computed<boolean>(() => CheckBillingLocation(this.billingAddress()).Valid);  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    // Generic units array holding field maps for each unit
    public units = signal<Array<Record<string, unknown>>>([]);  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    // Backward-compatibility signal for legacy attendees
    public attendees = computed<CheckoutAttendee[]>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.units().map(u => ({
            firstName: String(u['firstName'] || u['FirstName'] || ''),
            lastName: String(u['lastName'] || u['LastName'] || ''),
            email: String(u['email'] || u['Email'] || ''),
            company: u['company'] ? String(u['company']) : (u['Company'] ? String(u['Company']) : undefined),
            title: u['title'] ? String(u['title']) : (u['Title'] ? String(u['Title']) : undefined),
            ...u
        }));
    });

    // Unified customUI computed values
    public activeCSS = computed<string>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const cfg = this._config();
        return cfg?.customUI?.css || cfg?.customCSS || '';
    });

    public activeJS = computed<string>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const cfg = this._config();
        return cfg?.customUI?.js || cfg?.customJS || '';
    });

    public activeTheme = computed<CustomUIThemeConfiguration | null>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const cfg = this._config();
        return cfg?.customUI?.theme || cfg?.theme || null;
    });

    public activeComponentOverrideKey = computed<string | null>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const cfg = this._config();
        return cfg?.customUI?.componentOverrideKey || null;
    });

    // Active field definitions
    public activeFieldDefs = computed<ExtensionFieldDef[]>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const customFields = this._config()?.extensionFields;
        if (customFields && Array.isArray(customFields) && customFields.length > 0) {
            return customFields;
        }
        // Default standard attendee fields
        return [
            { name: 'firstName', label: 'First Name', type: 'text', required: true, placeholder: 'Jane' },
            { name: 'lastName', label: 'Last Name', type: 'text', required: true, placeholder: 'Doe' },
            { name: 'email', label: 'Email Address', type: 'text', required: true, placeholder: 'jane.doe@example.com' },
            { name: 'company', label: 'Company / Organization', type: 'text', required: false, placeholder: 'Acme Corp' },
            { name: 'title', label: 'Job Title', type: 'text', required: false, placeholder: 'Director' }
        ];
    });

    // Computed properties
    public isFree = computed(() => (this._config()?.unitPrice ?? 0) <= 0);  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    /** The agreement text, when this widget sells something that renews on its own and must say so. */
    public autoRenewConsentText = computed<string | null>(() => {
        const text = this._config()?.autoRenewConsentText;
        return typeof text === 'string' && text.trim() && !this.isFree() ? text.trim() : null;
    });
    public isPerUnit = computed(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const cfg = this._config();
        return cfg?.unitMode === 'perUnit' || Boolean(cfg?.isEvent);
    });
    public isSingleUnit = computed(() => !this.isPerUnit() || this.quantity() === 1);  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
    public isMultiUnit = computed(() => this.isPerUnit() && this.quantity() > 1);  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility

    public subtotal = computed(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const price = this._config()?.unitPrice ?? 0;
        return price * this.quantity();
    });

    /** The member discount, when it was priced for the current quantity; a stale one is ignored. */
    public activeMemberDiscount = computed<CheckoutAppliedPromotion | null>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const discount = this._memberDiscount();
        return discount && discount.quantity === this.quantity() ? discount : null;
    });

    /**
     * Whether this widget takes promotion codes — only for a paid checkout whose configuration invites
     * them, and not while a verified member's discount applies (#919).
     */
    public allowsPromotionCodes = computed(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        () => this._config()?.allowCoupons === true && !this.isFree() && !this.activeMemberDiscount()
    );

    /** The applied promotion, when it was priced for the current quantity; a stale one is ignored. */
    public activePromotion = computed<CheckoutAppliedPromotion | null>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const applied = this._appliedPromotion();
        return applied && applied.quantity === this.quantity() ? applied : null;
    });

    /** The server's last priced total, while the quantity it was priced at still holds. */
    public activeServerTotal = computed<number | null>(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const priced = this._serverPricedTotal();
        return priced && priced.quantity === this.quantity() ? priced.total : null;
    });

    public totalGross = computed(  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        () => this.activePromotion()?.total ?? this.activeServerTotal() ?? this._quotedTotal() ?? this.subtotal()
    );

    public currencySymbol = computed(() => {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const c = this._config()?.currency?.toUpperCase() ?? 'USD';
        switch (c) {
            case 'EUR': return '€';
            case 'GBP': return '£';
            default: return '$';
        }
    });

    public ngOnInit(): void {
        this.applyPrefillEmail();
        this.syncUnits();
        this.applyCustomCSS(this.activeCSS());
        if (this.activeJS() && this.activeJS() !== this._lastMountedJS) {
            this.mountCustomJS(this.activeJS());
        }
        this.executeLifecycleHook('onInit', {
            config: this.config,
            distributionSlug: this.distributionSlug
        });
    }

    private applyPrefillEmail(): void {
        const prefill = (this.prefillEmail ?? '').trim();
        if (prefill && !this.email().trim()) {
            this.email.set(prefill);
        }
    }

    public ngOnChanges(changes: SimpleChanges): void {
        if (changes['prefillEmail']) {
            this.applyPrefillEmail();
        }
        if (changes['config']) {
            this.syncUnits();
            this.applyCustomCSS(this.activeCSS());
            if (this.activeJS() && this.activeJS() !== this._lastMountedJS) {
                this.mountCustomJS(this.activeJS());
            }
        }
    }

    public ngOnDestroy(): void {
        this.executeLifecycleHook('onDestroy', { component: this });
        // A destroyed widget's hooks must not run for the next widget on the page (#779).
        this._instanceHooks = {};
        this._lastMountedJS = null;
        if (this._customStyleEl && this._customStyleEl.parentNode) {
            this._customStyleEl.parentNode.removeChild(this._customStyleEl);
            this._customStyleEl = null;
        }
    }

    private applyCustomCSS(cssContent: string): void {
        if (typeof document === 'undefined') return;

        if (!cssContent) {
            if (this._customStyleEl && this._customStyleEl.parentNode) {
                this._customStyleEl.parentNode.removeChild(this._customStyleEl);
                this._customStyleEl = null;
            }
            return;
        }

        const styleId = `mj-checkout-custom-css-${this.widgetInstanceId}`;
        const nonce = this.readCspNonce();
        if (!this._customStyleEl) {
            if (this.renderer && this.el) {
                this._customStyleEl = this.renderer.createElement('style');
                this.renderer.setAttribute(this._customStyleEl, 'type', 'text/css');
                this.renderer.setAttribute(this._customStyleEl, 'id', styleId);
                if (nonce) {
                    this.renderer.setAttribute(this._customStyleEl, 'nonce', nonce);
                }
                this.renderer.appendChild(this.el.nativeElement, this._customStyleEl);
            } else {
                this._customStyleEl = document.createElement('style');
                this._customStyleEl.type = 'text/css';
                this._customStyleEl.id = styleId;
                if (nonce) {
                    this._customStyleEl.setAttribute('nonce', nonce);
                }
                document.head.appendChild(this._customStyleEl);
            }
        }

        if (this._customStyleEl) {
            this._customStyleEl.textContent = cssContent;
        }
    }

    private readCspNonce(): string {
        if (typeof document === 'undefined') {
            return '';
        }
        const host = this.el?.nativeElement?.closest?.('mj-orders-checkout') as HTMLElement | null;
        const fromHost = host?.getAttribute('csp-nonce');
        if (fromHost) {
            return fromHost;
        }
        const tagged = document.querySelector<HTMLElement>('script[nonce], style[nonce]');
        return tagged?.nonce || tagged?.getAttribute('nonce') || '';
    }

    /**
     * Runs the widget's `customUI.js`. Its hooks belong to this widget alone (#779): the script
     * registers them on `widgetContext.hooks`. A script written for the page-wide
     * `window.MJCheckoutHooks` still works: whatever it assigns there while it runs is moved to this
     * widget's registry and the page-wide object is put back, so two widgets never call each other's
     * hooks.
     */
    private mountCustomJS(scriptContent: string): void {
        if (!scriptContent || typeof window === 'undefined') return;
        this._lastMountedJS = scriptContent;
        const hooks: CheckoutHookRegistry = {};
        this._instanceHooks = hooks;
        const pageHooks = window.MJCheckoutHooks;
        const pageHookEntries = pageHooks ? { ...pageHooks } : undefined;
        try {
            const runner = new Function('widgetContext', scriptContent);
            runner({ component: this, config: this.config, hooks });
        } catch (err) {
            console.warn('[MJCheckoutWidget] CustomJS evaluation notice:', err);
            this.internalErrorMessage.set('Notice: Custom widget scripts could not be evaluated under current security policy.');
        } finally {
            const after = window.MJCheckoutHooks;
            if (after && (after !== pageHooks || !this.sameHooks(after, pageHookEntries))) {
                for (const [name, fn] of Object.entries(after)) {
                    if (typeof fn === 'function' && pageHookEntries?.[name] !== fn && !(name in hooks)) {
                        hooks[name] = fn;
                    }
                }
                if (pageHooks) {
                    for (const key of Object.keys(pageHooks)) delete pageHooks[key];
                    Object.assign(pageHooks, pageHookEntries);
                    window.MJCheckoutHooks = pageHooks;
                } else {
                    delete window.MJCheckoutHooks;
                }
            }
        }
    }

    private sameHooks(a: CheckoutHookRegistry, b: CheckoutHookRegistry | undefined): boolean {
        const keysA = Object.keys(a);
        return !!b && keysA.length === Object.keys(b).length && keysA.every((k) => a[k] === b[k]);
    }

    /** This widget's hook, else the host page's `window.MJCheckoutHooks` hook. */
    private resolveHook(hookName: string): ((arg1?: unknown, arg2?: unknown) => unknown) | null {
        const own = this._instanceHooks[hookName];
        if (typeof own === 'function') return own;
        const page = typeof window !== 'undefined' ? window.MJCheckoutHooks?.[hookName] : undefined;
        return typeof page === 'function' ? page : null;
    }

    public executeLifecycleHook(hookName: string, payload?: unknown): unknown {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (typeof window === 'undefined') return undefined;
        try {
            const hook = this.resolveHook(hookName);
            if (hook) {
                return hook(payload, { component: this, config: this.config });
            }
        } catch (err) {
            console.warn(`[MJCheckoutWidget] Hook error in ${hookName}:`, err);
            if (hookName === 'onValidate') {
                // Fail closed on validation errors
                return 'Validation hook encountered an internal error.';
            }
        }
        return undefined;
    }

    public onQuantityChange(newQty: number): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const clamped = Math.max(1, Math.min(newQty, this.config?.maxQuantity ?? 50));
        this.quantity.set(clamped);
        this.syncUnits();
        this.quoteInvalidated.emit();
        this.requestQuote();
        this.executeLifecycleHook('onQuantityChange', { quantity: clamped });
    }

    public onBillingCountryChange(country: string): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.billingCountry.set(country ?? '');
        // A region belongs to one country; keeping it across a change would submit a wrong pairing.
        this.billingRegion.set('');
        this.quoteInvalidated.emit();
        this.requestQuote();
    }

    public onBillingRegionChange(region: string): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.billingRegion.set(region ?? '');
        this.quoteInvalidated.emit();
        this.requestQuote();
    }

    public onBillingPostalCodeChange(postalCode: string): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.billingPostalCode.set(postalCode ?? '');
        this.quoteInvalidated.emit();
        this.requestQuote();
    }

    /** The buyer's e-mail looks complete: the same check `isFormValid` makes. */
    private hasValidEmail(): boolean {
        const em = String(this.units()[0]?.['email'] || this.email()).trim();
        return em.includes('@');
    }

    /**
     * Ask the host for a background price once the e-mail and the billing location are complete
     * (#919). Never blocks the form; the host decides whether to price at all.
     */
    private requestQuote(): void {
        if (!this.hasValidEmail() || !this.isBillingLocationValid()) return;
        this.quoteRequested.emit({ ...this.buildSubmission(), promotionCode: undefined });
    }

    public syncUnits(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const currentQty = this.quantity();
        const currentUnits = this.units();
        const updated: Array<Record<string, unknown>> = [];
        const fields = this.activeFieldDefs();

        for (let i = 0; i < currentQty; i++) {
            if (i === 0) {
                const primary = currentUnits[0] || {};
                const unit0: Record<string, unknown> = { ...primary };
                for (const field of fields) {
                    if (unit0[field.name] === undefined) {
                        unit0[field.name] = field.defaultValue ?? '';
                    }
                }
                if (this.firstName()) unit0['firstName'] = this.firstName();
                if (this.lastName()) unit0['lastName'] = this.lastName();
                if (this.email()) unit0['email'] = this.email();
                if (this.company()) unit0['company'] = this.company();
                if (this.title()) unit0['title'] = this.title();
                updated.push(unit0);
            } else if (currentUnits[i]) {
                updated.push({ ...currentUnits[i] });
            } else {
                const initial: Record<string, unknown> = {};
                for (const field of fields) {
                    initial[field.name] = field.defaultValue ?? '';
                }
                if (this.company()) {
                    initial['company'] = this.company();
                }
                updated.push(initial);
            }
        }

        this.units.set(updated);
    }

    public updateUnitField(index: number, fieldName: string, value: unknown): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const list = [...this.units()];
        if (list[index]) {
            list[index] = { ...list[index], [fieldName]: value };
            if (index === 0) {
                if (fieldName === 'firstName') this.firstName.set(String(value ?? ''));
                if (fieldName === 'lastName') this.lastName.set(String(value ?? ''));
                if (fieldName === 'email') this.email.set(String(value ?? ''));
                if (fieldName === 'company') this.company.set(String(value ?? ''));
                if (fieldName === 'title') this.title.set(String(value ?? ''));
            }
            this.units.set(list);
            if (index === 0 && fieldName === 'email') {
                // A member discount is bound to the e-mail, so a changed one drops it and prices again (#919).
                if (this._memberDiscount()) this.quoteInvalidated.emit();
                this.requestQuote();
            }
        }
    }

    /** True for the first unit's e-mail field while it is locked to a member token's address (#919). */
    public isLockedEmail(index: number, fieldName: string): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        return this.lockEmail && index === 0 && fieldName.toLowerCase() === 'email';
    }

    public updateAttendee(index: number, field: keyof CheckoutAttendee, value: string): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        this.updateUnitField(index, field as string, value);
    }

    public copyPrimaryToAll(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const primary = this.units()[0];
        if (!primary) return;
        const list = this.units().map((unit, i) => {
            if (i === 0) return unit;
            const copied: Record<string, unknown> = { ...unit };
            const defs = this.activeFieldDefs();
            for (const [key, val] of Object.entries(primary)) {
                if (!IsPerPersonCheckoutField(key, defs)) {
                    copied[key] = val;
                }
            }
            return copied;
        });
        this.units.set(list);
    }

    public isFormValid(): boolean {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (this.autoRenewConsentText() && !this.autoRenewConsent()) return false;
        const currentUnits = this.units();
        const fields = this.activeFieldDefs();

        if (!this.isBillingLocationValid()) {
            return false;
        }

        if (!currentUnits || currentUnits.length === 0) {
            const em = this.email().trim();
            const fn = this.firstName().trim();
            const ln = this.lastName().trim();
            if (!em || !em.includes('@') || !fn || !ln) return false;
            if (!this.answersAreComplete()) return false;
            if (!this.choicesAreComplete()) return false;
            if (!this.isFree() && !this.isPaymentReady) return false;
            return true;
        }

        const unitsToValidate = this.isPerUnit() ? currentUnits : currentUnits.slice(0, 1);
        for (let i = 0; i < unitsToValidate.length; i++) {
            const unit = unitsToValidate[i];
            for (const field of fields) {
                let val = unit[field.name];
                if (i === 0) {
                    if (field.name === 'firstName' && this.firstName()) val = this.firstName();
                    if (field.name === 'lastName' && this.lastName()) val = this.lastName();
                    if (field.name === 'email' && this.email()) val = this.email();
                    if (field.name === 'company' && this.company()) val = this.company();
                    if (field.name === 'title' && this.title()) val = this.title();
                }
                if (field.required) {
                    if (val === undefined || val === null || String(val).trim() === '') {
                        return false;
                    }
                }
                if (field.name.toLowerCase().includes('email')) {
                    const emVal = String(val || '').trim();
                    if (field.required && (!emVal || !emVal.includes('@'))) {
                        return false;
                    }
                    if (emVal && !emVal.includes('@')) {
                        return false;
                    }
                }
            }
        }

        if (!this.answersAreComplete() || !this.choicesAreComplete()) {
            return false;
        }

        if (!this.isFree() && !this.isPaymentReady) {
            return false;
        }

        return true;
    }

    /** Ask the host to price the typed code against the form as it stands. */
    public applyPromotionCode(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        const code = this.promotionCodeInput().trim();
        if (!code || this.isProcessing) return;
        this.promotionCodeApplied.emit({ ...this.buildSubmission(), promotionCode: code });
    }

    public handleSubmit(): void {  // case-violation-ok-legacy-back-compat: Legacy public API (>14d) — preserved for backwards compatibility
        if (!this.isFormValid() || this.isProcessing) return;
        this.internalErrorMessage.set(null);

        const submission = this.buildSubmission();

        // Execute custom validation hook if present (fails closed)
        try {
            const customValidationResult = this.executeLifecycleHook('onValidate', submission);
            if (customValidationResult === false || typeof customValidationResult === 'string') {
                this.internalErrorMessage.set(typeof customValidationResult === 'string' ? customValidationResult : 'Submission validation rejected.');
                return;
            }
        } catch (hookErr) {
            this.internalErrorMessage.set('Validation failed: ' + (hookErr instanceof Error ? hookErr.message : String(hookErr)));
            return;
        }

        // Execute pre-submit enrichment hook
        this.executeLifecycleHook('onBeforeSubmit', submission);

        this.submitted.emit(submission);
    }

    private buildSubmission(): CheckoutSubmissionEvent {
        const currentUnits = this.units();
        const isPerUnit = this.isPerUnit();
        const finalSessionKey = this.sessionKey || this._fallbackSessionKey;
        const typedCode = this.promotionCodeInput().trim();

        return {
            email: String(currentUnits[0]?.['email'] || this.email()).trim().toLowerCase(),
            quantity: this.quantity(),
            billingAddress: this.billingAddress(),
            attendees: isPerUnit ? this.attendees() : [],
            extensionData: {
                entityName: this.config?.extensionEntityName,
                fields: currentUnits[0] || {},
                units: isPerUnit ? currentUnits : undefined
            },
            totalGross: this.totalGross(),
            answers: this.answers(),
            choices: this.choices(),
            stripePaymentMethodId: this.isFree() ? undefined : (this.stripePaymentMethodId ?? undefined),
            sessionKey: finalSessionKey,
            autoRenewConsent: this.autoRenewConsentText() ? this.autoRenewConsent() : undefined,
            // allowsPromotionCodes is false while a member discount applies: the box is hidden, so a
            // code typed before it appeared is not sent behind the buyer's back.
            promotionCode: this.allowsPromotionCodes() && typedCode ? typedCode : undefined
        };
    }
}
