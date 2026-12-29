/**
 * Unit tests for MJCheckoutWidgetComponent
 */
import '@angular/compiler';
import { describe, it, expect, beforeEach, vi } from 'vitest';
import { IsPerPersonCheckoutField, MJCheckoutWidgetComponent, type CheckoutWidgetConfig } from '../lib/checkout-widget/checkout-widget.component';

// Setup window polyfill for Node.js test runner
if (typeof globalThis.window === 'undefined') {
    (globalThis as unknown as { window: Record<string, unknown> }).window = globalThis as unknown as Record<string, unknown>;
}

/** A complete billing location — required before the form is valid. */
function fillLocation(c: MJCheckoutWidgetComponent): void {
    c.onBillingCountryChange('US');
    c.onBillingRegionChange('IL');
    c.onBillingPostalCodeChange('60601');
}

describe('MJCheckoutWidgetComponent', () => {
    let component: MJCheckoutWidgetComponent;

    beforeEach(() => {
        component = new MJCheckoutWidgetComponent();
        if (typeof window !== 'undefined') {
            delete window.MJCheckoutHooks;
        }
    });

    describe('computed properties', () => {
        it('detects free SKU when unitPrice is 0 or negative', () => {
            component.config = { unitPrice: 0 } as CheckoutWidgetConfig;
            expect(component.isFree()).toBe(true);

            component.config = { unitPrice: 49.99 } as CheckoutWidgetConfig;
            expect(component.isFree()).toBe(false);
        });

        it('computes subtotal and total gross based on quantity', () => {
            component.config = { unitPrice: 100 } as CheckoutWidgetConfig;
            component.quantity.set(3);
            expect(component.subtotal()).toBe(300);
            expect(component.totalGross()).toBe(300);
        });

        it('detects single event vs multi-unit registration mode', () => {
            component.config = { isEvent: true, unitPrice: 50 } as CheckoutWidgetConfig;
            component.quantity.set(1);
            expect(component.isSingleUnit()).toBe(true);
            expect(component.isMultiUnit()).toBe(false);

            component.quantity.set(3);
            expect(component.isSingleUnit()).toBe(false);
            expect(component.isMultiUnit()).toBe(true);
        });
    });

    describe('presentation inputs from an MJ Pages block', () => {
        it('relabels the paid button but keeps the priced total, and relabels the free one outright', () => {
            component.config = { unitPrice: 49.5, currency: 'USD' } as CheckoutWidgetConfig;
            expect(component.submitButtonLabel()).toBe('Pay $49.50');
            component.buttonLabel = '  Register now  ';
            expect(component.submitButtonLabel()).toBe('Register now · $49.50');
            component.config = { unitPrice: 0 } as CheckoutWidgetConfig;
            expect(component.submitButtonLabel()).toBe('Register now');
            component.buttonLabel = '';
            expect(component.submitButtonLabel()).toBe('Complete Free Registration');
            component.buttonLabel = 'x'.repeat(200);
            expect(component.buttonLabel).toHaveLength(80);
        });

        it('coerces compact from boolean-attribute forms', () => {
            for (const [value, expected] of [[true, true], ['', true], ['true', true], [false, false], ['false', false], [null, false], [undefined, false]] as const) {
                component.compact = value;
                expect(component.isCompact()).toBe(expected);
            }
        });

        it('sets only the theme properties the widget actually defines, so a Brand Kit is inherited otherwise', () => {
            component.config = { unitPrice: 10 } as CheckoutWidgetConfig;
            expect(component.themeStyles()).toEqual({
                primaryColor: null, accentColor: null, borderRadius: null, backgroundColor: null, textColor: null, fontFamily: null,
            });
            component.config = { unitPrice: 10, customUI: { theme: { primaryColor: ' #112233 ', textColor: '', fontFamily: '   ' } } } as CheckoutWidgetConfig;
            expect(component.themeStyles()).toEqual({
                primaryColor: '#112233', accentColor: null, borderRadius: null, backgroundColor: null, textColor: null, fontFamily: null,
            });
        });
    });

    describe('customUI configuration and theming', () => {
        it('prefers customUI.css and customUI.js over legacy top-level properties', () => {
            component.config = {
                unitPrice: 25,
                customCSS: '.legacy { color: blue; }',
                customJS: 'console.log("legacy");',
                theme: { primaryColor: '#000000' },
                customUI: {
                    css: '.modern { color: red; }',
                    js: 'console.log("modern");',
                    theme: { primaryColor: '#ff0000' },
                    componentOverrideKey: 'CustomDonationSlider'
                }
            } as CheckoutWidgetConfig;

            expect(component.activeCSS()).toBe('.modern { color: red; }');
            expect(component.activeJS()).toBe('console.log("modern");');
            expect(component.activeTheme()?.primaryColor).toBe('#ff0000');
            expect(component.activeComponentOverrideKey()).toBe('CustomDonationSlider');
        });

        it('falls back to top-level customCSS and customJS when customUI is omitted', () => {
            component.config = {
                unitPrice: 25,
                customCSS: '.legacy { color: blue; }',
                customJS: 'console.log("legacy");',
                theme: { primaryColor: '#000000' }
            } as CheckoutWidgetConfig;

            expect(component.activeCSS()).toBe('.legacy { color: blue; }');
            expect(component.activeJS()).toBe('console.log("legacy");');
            expect(component.activeTheme()?.primaryColor).toBe('#000000');
            expect(component.activeComponentOverrideKey()).toBeNull();
        });
    });

    describe('dynamic extension fields and unit synchronization', () => {
        it('uses default attendee fields when no custom fields provided', () => {
            component.config = { unitPrice: 50 } as CheckoutWidgetConfig;
            const defs = component.activeFieldDefs();
            expect(defs.map(d => d.name)).toContain('firstName');
            expect(defs.map(d => d.name)).toContain('email');
        });

        it('supports custom dynamic extension fields', () => {
            component.config = {
                unitPrice: 50,
                extensionFields: [
                    { name: 'studentId', label: 'Student ID', type: 'text', required: true },
                    { name: 'cohort', label: 'Cohort Year', type: 'number', required: false },
                    { name: 'track', label: 'Specialization Track', type: 'select', options: [{ label: 'AI', value: 'ai' }] }
                ]
            } as CheckoutWidgetConfig;

            const defs = component.activeFieldDefs();
            expect(defs).toHaveLength(3);
            expect(defs[0].name).toBe('studentId');
            expect(defs[2].type).toBe('select');
        });

        it('syncs units array length when quantity increases', () => {
            component.config = { isEvent: true } as CheckoutWidgetConfig;
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            component.email.set('jane@example.com');
            component.company.set('Acme');

            component.onQuantityChange(3);

            expect(component.units()).toHaveLength(3);
            expect(component.units()[0]['firstName']).toBe('Jane');
            expect(component.units()[0]['email']).toBe('jane@example.com');
            expect(component.units()[1]['company']).toBe('Acme');
        });

        it('copies primary company to all units', () => {
            component.config = { isEvent: true } as CheckoutWidgetConfig;
            component.onQuantityChange(2);
            component.updateUnitField(0, 'company', 'Global Enterprises');

            component.copyPrimaryToAll();

            expect(component.units()[0]['company']).toBe('Global Enterprises');
            expect(component.units()[1]['company']).toBe('Global Enterprises');
        });
    });

    describe('notice banner (#819)', () => {
        it('shows a notice only while no error shows', () => {
            component.noticeMessage = 'The total is 107.50, including 7.50 sales tax. Review it and press Pay again.';
            expect(component.displayNoticeMessage()).toContain('107.50');
            component.errorMessage = 'Your card was declined.';
            expect(component.displayNoticeMessage()).toBeNull();
            expect(component.displayErrorMessage()).toBe('Your card was declined.');
        });
    });

    describe('copy primary info to all (#780)', () => {
        it('leaves per-person custom fields alone and copies shared detail', () => {
            component.config = {
                isEvent: true,
                extensionFields: [
                    { name: 'attendeeEmail', label: 'Attendee email', type: 'text' },
                    { name: 'badgeName', label: 'Badge name', type: 'text' },
                    { name: 'studentId', label: 'Student ID', type: 'text' },
                    { name: 'dietaryPreferences', label: 'Dietary needs', type: 'text' },
                    { name: 'seatSection', label: 'Seat section', type: 'text', perPerson: true },
                ],
            } as CheckoutWidgetConfig;
            component.onQuantityChange(2);
            for (const [field, value] of Object.entries({
                attendeeEmail: 'a@example.com', badgeName: 'Al', studentId: 'S1', dietaryPreferences: 'Vegan', seatSection: 'B',
            })) {
                component.updateUnitField(0, field, value);
            }

            component.copyPrimaryToAll();

            const second = component.units()[1];
            expect(second['dietaryPreferences']).toBe('Vegan');
            expect(second['attendeeEmail']).toBe('');
            expect(second['badgeName']).toBe('');
            expect(second['studentId']).toBe('');
            expect(second['seatSection']).toBe('');
        });

        it('lets a field definition override the name rule', () => {
            expect(IsPerPersonCheckoutField('companyName', [{ name: 'companyName', perPerson: false }])).toBe(false);
            expect(IsPerPersonCheckoutField('companyName', [])).toBe(true);
            expect(IsPerPersonCheckoutField('company', [])).toBe(false);
            expect(IsPerPersonCheckoutField('FirstName', [])).toBe(true);
        });
    });

    describe('custom JS lifecycle hooks and validation', () => {
        it('executes onValidate hook and blocks submission if hook returns false or error message', () => {
            window.MJCheckoutHooks = {
                onValidate: vi.fn().mockReturnValue('Domain @competitor.com is not allowed.')
            };

            component.config = { unitPrice: 0 } as CheckoutWidgetConfig;
            component.email.set('test@competitor.com');
            component.firstName.set('John');
            component.lastName.set('Doe');
            fillLocation(component);
            component.syncUnits();

            const emitSpy = vi.spyOn(component.submitted, 'emit');
            component.handleSubmit();

            expect(emitSpy).not.toHaveBeenCalled();
            expect(component.displayErrorMessage()).toBe('Domain @competitor.com is not allowed.');
        });

        it('keeps each widget’s customUI.js hooks to that widget, and drops them on destroy (#779)', () => {
            const first = new MJCheckoutWidgetComponent();
            first.config = { unitPrice: 0, customJS: 'window.MJCheckoutHooks = { onValidate: () => "first" };' } as CheckoutWidgetConfig;
            first.ngOnInit();
            const second = new MJCheckoutWidgetComponent();
            second.config = { unitPrice: 0, customJS: 'widgetContext.hooks.onValidate = () => "second";' } as CheckoutWidgetConfig;
            second.ngOnInit();

            // A legacy page-wide assignment is moved to its widget; the page-wide object is untouched.
            expect(window.MJCheckoutHooks).toBeUndefined();
            expect(first.executeLifecycleHook('onValidate', {})).toBe('first');
            expect(second.executeLifecycleHook('onValidate', {})).toBe('second');

            first.ngOnDestroy();
            expect(first.executeLifecycleHook('onValidate', {})).toBeUndefined();
            expect(second.executeLifecycleHook('onValidate', {})).toBe('second');
        });

        it('falls back to the host page’s own hooks and leaves them in place', () => {
            const hostHook = vi.fn().mockReturnValue('host');
            window.MJCheckoutHooks = { onValidate: hostHook };
            const widget = new MJCheckoutWidgetComponent();
            widget.config = { unitPrice: 0, customJS: 'window.MJCheckoutHooks.onQuantityChange = () => "mine";' } as CheckoutWidgetConfig;
            widget.ngOnInit();

            expect(window.MJCheckoutHooks).toEqual({ onValidate: hostHook });
            expect(widget.executeLifecycleHook('onValidate', {})).toBe('host');
            expect(widget.executeLifecycleHook('onQuantityChange', {})).toBe('mine');
            expect(new MJCheckoutWidgetComponent().executeLifecycleHook('onQuantityChange', {})).toBeUndefined();
        });

        it('executes onBeforeSubmit hook to enrich payload before emission', () => {
            window.MJCheckoutHooks = {
                onBeforeSubmit: vi.fn().mockImplementation((payload: Record<string, unknown>) => {
                    payload['enrichedTracking'] = 'campaign-abc';
                })
            };

            component.config = { unitPrice: 0 } as CheckoutWidgetConfig;
            component.email.set('jane@example.com');
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            fillLocation(component);
            component.syncUnits();

            const emitSpy = vi.spyOn(component.submitted, 'emit');
            component.handleSubmit();

            expect(emitSpy).toHaveBeenCalledWith(expect.objectContaining({
                email: 'jane@example.com',
                enrichedTracking: 'campaign-abc'
            }));
        });
    });

    describe('form validation and submission', () => {
        it('validates free registration without requiring card details', () => {
            component.config = { unitPrice: 0, isEvent: false } as CheckoutWidgetConfig;
            component.email.set('jane@example.com');
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            fillLocation(component);

            expect(component.isFormValid()).toBe(true);
        });

        it('requires payment readiness when total is greater than 0', () => {
            component.config = { unitPrice: 100, isEvent: false } as CheckoutWidgetConfig;
            component.email.set('jane@example.com');
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            fillLocation(component);
            component.isPaymentReady = false;

            expect(component.isFormValid()).toBe(false);

            component.isPaymentReady = true;

            expect(component.isFormValid()).toBe(true);
        });

        it('asks for no card once a code brings a paid total to zero, and asks again when the code stops applying', () => {
            component.config = {
                unitPrice: 399,
                allowCoupons: true,
                allowQuantity: true,
                autoRenewConsentText: 'Renews every year until cancelled.'
            } as CheckoutWidgetConfig;
            component.email.set('jane@example.com');
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            fillLocation(component);
            component.isPaymentReady = false;
            component.appliedPromotion = { code: 'FULL100', discount: 399, total: 0, quantity: 1 };

            expect(component.isFree()).toBe(false);
            expect(component.allowsPromotionCodes()).toBe(true);
            expect(component.nothingDue()).toBe(true);
            // Nothing due saves no card, so nothing renews on its own and there is nothing to agree to.
            expect(component.autoRenewConsentText()).toBeNull();
            expect(component.isFormValid()).toBe(true);

            const emitSpy = vi.spyOn(component.submitted, 'emit');
            component.stripePaymentMethodId = 'pm_typed_anyway';
            component.handleSubmit();
            expect(emitSpy.mock.calls[0][0].stripePaymentMethodId).toBeUndefined();
            expect(emitSpy.mock.calls[0][0].autoRenewConsent).toBeUndefined();

            component.quantity.set(2);
            expect(component.nothingDue()).toBe(false);
            expect(component.isFormValid()).toBe(false);
        });

        it('holds Pay until the buyer ticks the automatic-renewal agreement, and reports the tick', () => {
            component.config = { unitPrice: 599, autoRenewConsentText: 'Renews every year until cancelled.' } as CheckoutWidgetConfig;
            component.email.set('jane@example.com');
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            fillLocation(component);
            component.isPaymentReady = true;

            expect(component.autoRenewConsentText()).toBe('Renews every year until cancelled.');
            expect(component.isFormValid()).toBe(false);

            component.autoRenewConsent.set(true);
            expect(component.isFormValid()).toBe(true);

            const emitSpy = vi.spyOn(component.submitted, 'emit');
            component.handleSubmit();
            expect(emitSpy.mock.calls[0][0].autoRenewConsent).toBe(true);
        });

        it('shows no agreement for a free checkout or when the widget sets no wording', () => {
            component.config = { unitPrice: 0, autoRenewConsentText: 'Renews every year.' } as CheckoutWidgetConfig;
            expect(component.autoRenewConsentText()).toBeNull();
            component.config = { unitPrice: 599 } as CheckoutWidgetConfig;
            expect(component.autoRenewConsentText()).toBeNull();
        });

        it('offers a promotion-code field only on a paid widget that takes codes', () => {
            component.config = { unitPrice: 599, allowCoupons: true } as CheckoutWidgetConfig;
            expect(component.allowsPromotionCodes()).toBe(true);
            component.config = { unitPrice: 599 } as CheckoutWidgetConfig;
            expect(component.allowsPromotionCodes()).toBe(false);
            component.config = { unitPrice: 0, allowCoupons: true } as CheckoutWidgetConfig;
            expect(component.allowsPromotionCodes()).toBe(false);
        });

        it('Apply sends the form with the typed code, and ignores an empty field', () => {
            component.config = { unitPrice: 599, allowCoupons: true } as CheckoutWidgetConfig;
            component.email.set('jane@example.com');
            const spy = vi.spyOn(component.promotionCodeApplied, 'emit');

            component.applyPromotionCode();
            expect(spy).not.toHaveBeenCalled();

            component.promotionCodeInput.set('  SAVE10 ');
            component.applyPromotionCode();
            expect(spy).toHaveBeenCalledTimes(1);
            expect(spy.mock.calls[0][0].promotionCode).toBe('SAVE10');
            expect(spy.mock.calls[0][0].email).toBe('jane@example.com');
        });

        it('shows the server-priced total while the quantity matches, and drops it when the quantity changes', () => {
            component.config = { unitPrice: 599, allowCoupons: true, allowQuantity: true } as CheckoutWidgetConfig;
            component.appliedPromotion = { code: 'SAVE10', discount: 59.9, total: 539.1, quantity: 1 };
            expect(component.totalGross()).toBe(539.1);

            component.quantity.set(2);
            expect(component.activePromotion()).toBeNull();
            expect(component.totalGross()).toBe(1198);
        });

        it('shows the total the server priced (a member discount) while the quantity matches', () => {
            component.config = { unitPrice: 599, allowQuantity: true } as CheckoutWidgetConfig;
            component.serverPricedTotal = { total: 499, quantity: 1 };
            expect(component.totalGross()).toBe(499);

            component.quantity.set(2);
            expect(component.totalGross()).toBe(1198);
        });

        it('carries the typed code on submission only when the widget takes codes', () => {
            component.config = { unitPrice: 0 } as CheckoutWidgetConfig;
            component.email.set('jane@example.com');
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            fillLocation(component);
            component.promotionCodeInput.set('SAVE10');
            const spy = vi.spyOn(component.submitted, 'emit');
            component.handleSubmit();
            expect(spy.mock.calls[0][0].promotionCode).toBeUndefined();
        });

        it('mounts custom JS exactly once during component initialization and ngOnChanges cycle', () => {
            let evalCount = 0;
            // Define global counter incremented by script execution
            (window as unknown as { __testScriptRunCount: number }).__testScriptRunCount = 0;
            
            const script = `window.__testScriptRunCount = (window.__testScriptRunCount || 0) + 1;`;
            component.config = { customJS: script } as CheckoutWidgetConfig;
            component.ngOnChanges({
                config: {
                    currentValue: component.config,
                    previousValue: null,
                    firstChange: true,
                    isFirstChange: () => true
                }
            });
            component.ngOnInit();

            expect((window as unknown as { __testScriptRunCount: number }).__testScriptRunCount).toBe(1);
        });

        it('caches generated fallback sessionKey across multiple submit retries', () => {
            component.config = { unitPrice: 0 } as CheckoutWidgetConfig;
            component.email.set('jane@example.com');
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            fillLocation(component);

            const emitSpy = vi.spyOn(component.submitted, 'emit');
            
            component.handleSubmit();
            const firstSessionKey = emitSpy.mock.calls[0][0].sessionKey;
            expect(firstSessionKey).toBeDefined();

            component.handleSubmit();
            const secondSessionKey = emitSpy.mock.calls[1][0].sessionKey;
            expect(secondSessionKey).toBe(firstSessionKey);
        });

        describe('questions (#322)', () => {
            const QUESTIONS = [
                {
                    key: 'source',
                    label: 'How did you hear about us?',
                    type: 'select' as const,
                    options: ['Search', 'Other'],
                    required: true,
                    otherOptionKey: 'Other',
                },
            ];
            const fillBuyer = () => {
                component.config = { unitPrice: 0, questions: QUESTIONS } as CheckoutWidgetConfig;
                component.email.set('jane@example.com');
                component.firstName.set('Jane');
                component.lastName.set('Doe');
                fillLocation(component);
            };

            it('keeps Pay disabled until a required question is answered', () => {
                fillBuyer();
                expect(component.isFormValid()).toBe(false);
                component.updateAnswer('source', { Value: 'Search' });
                expect(component.isFormValid()).toBe(true);
            });

            it('requires the text answer when Other is chosen', () => {
                fillBuyer();
                component.updateAnswer('source', { Value: 'Other' });
                expect(component.isOtherChosen(QUESTIONS[0])).toBe(true);
                expect(component.isFormValid()).toBe(false);
                component.updateAnswer('source', { OtherText: 'A podcast' });
                expect(component.isFormValid()).toBe(true);
            });

            it('sends the answers with the submission', () => {
                fillBuyer();
                component.updateAnswer('source', { Value: 'Search' });
                const emitSpy = vi.spyOn(component.submitted, 'emit');
                component.handleSubmit();
                expect(emitSpy.mock.calls[0][0].answers).toEqual({ source: { Value: 'Search' } });
            });
        });

        describe('choice groups (#291)', () => {
            const DEPARTMENTS = {
                key: 'department',
                label: 'Choose your departments',
                options: ['Marketing', 'Membership', 'Finance'],
                min: 2,
                max: 2,
            };
            const TRACK = { key: 'track', label: 'Choose a track', options: ['Online', 'In person'], min: 1, max: 1 };
            const fillBuyer = (choiceGroups: unknown[]) => {
                component.config = { unitPrice: 0, choiceGroups } as CheckoutWidgetConfig;
                component.email.set('jane@example.com');
                component.firstName.set('Jane');
                component.lastName.set('Doe');
                fillLocation(component);
            };

            it('keeps Pay disabled until each group has its minimum', () => {
                fillBuyer([DEPARTMENTS]);
                expect(component.isFormValid()).toBe(false);
                component.toggleChoice(DEPARTMENTS, 'Marketing');
                expect(component.isFormValid()).toBe(false);
                component.toggleChoice(DEPARTMENTS, 'Finance');
                expect(component.isFormValid()).toBe(true);
            });

            it('stops a group at its maximum and disables the rest until one is unpicked', () => {
                fillBuyer([DEPARTMENTS]);
                component.toggleChoice(DEPARTMENTS, 'Marketing');
                component.toggleChoice(DEPARTMENTS, 'Finance');
                component.toggleChoice(DEPARTMENTS, 'Membership');
                expect(component.choices()).toEqual({ department: ['Marketing', 'Finance'] });
                expect(component.isGroupFull(DEPARTMENTS)).toBe(true);
                component.toggleChoice(DEPARTMENTS, 'Marketing');
                expect(component.choices()).toEqual({ department: ['Finance'] });
                expect(component.isGroupFull(DEPARTMENTS)).toBe(false);
            });

            it('swaps the pick in a group of one', () => {
                fillBuyer([TRACK]);
                component.toggleChoice(TRACK, 'Online');
                component.toggleChoice(TRACK, 'In person');
                expect(component.choices()).toEqual({ track: ['In person'] });
                expect(component.isFormValid()).toBe(true);
            });

            it('sends the picks with the submission', () => {
                fillBuyer([DEPARTMENTS]);
                component.toggleChoice(DEPARTMENTS, 'Membership');
                component.toggleChoice(DEPARTMENTS, 'Finance');
                const emitSpy = vi.spyOn(component.submitted, 'emit');
                component.handleSubmit();
                expect(emitSpy.mock.calls[0][0].choices).toEqual({ department: ['Membership', 'Finance'] });
            });
        });

        it('generates a unique per-instance widgetInstanceId', () => {
            const comp1 = new MJCheckoutWidgetComponent();
            const comp2 = new MJCheckoutWidgetComponent();
            expect(comp1.widgetInstanceId).toBeDefined();
            expect(comp2.widgetInstanceId).toBeDefined();
            expect(comp1.widgetInstanceId).not.toBe(comp2.widgetInstanceId);
        });
    });

    describe('billing location (bc-aidp-next-golive#264)', () => {
        const fillBuyer = (c: MJCheckoutWidgetComponent) => {
            c.config = { unitPrice: 0, isEvent: false } as CheckoutWidgetConfig;
            c.email.set('jane@example.com');
            c.firstName.set('Jane');
            c.lastName.set('Doe');
        };

        it('is invalid without a country, and for the US without a state', () => {
            fillBuyer(component);
            expect(component.isFormValid()).toBe(false);

            component.onBillingCountryChange('US');
            component.onBillingPostalCodeChange('60601');
            expect(component.isFormValid()).toBe(false);

            component.onBillingRegionChange('IL');
            expect(component.isFormValid()).toBe(true);
        });

        it('offers subdivisions only for countries that require one', () => {
            component.onBillingCountryChange('CA');
            expect(component.billingRegions().map((r) => r.Code)).toContain('ON');
            component.onBillingCountryChange('GB');
            expect(component.billingRegions()).toHaveLength(0);
            expect(component.billingPostalRequired()).toBe(false);
        });

        it('clears the region when the country changes, and tells the host its quote is stale', () => {
            const invalidated = vi.spyOn(component.quoteInvalidated, 'emit');
            component.onBillingCountryChange('US');
            component.onBillingRegionChange('WA');
            component.onBillingCountryChange('CA');
            expect(component.billingRegion()).toBe('');
            expect(invalidated).toHaveBeenCalledTimes(3);
        });

        it('submits the location as codes', () => {
            fillBuyer(component);
            fillLocation(component);
            const emitSpy = vi.spyOn(component.submitted, 'emit');
            component.handleSubmit();
            expect(emitSpy).toHaveBeenCalledWith(expect.objectContaining({
                billingAddress: { Country: 'US', StateProvince: 'IL', PostalCode: '60601' }
            }));
        });

        it('shows the server-quoted total, including tax, in place of the pre-tax subtotal', () => {
            component.config = { unitPrice: 100 } as CheckoutWidgetConfig;
            expect(component.totalGross()).toBe(100);
            component.quotedTotal = 107.25;
            component.quotedTax = 7.25;
            expect(component.totalGross()).toBe(107.25);
            component.quotedTotal = null;
            expect(component.totalGross()).toBe(100);
        });
    });

    describe('prefilled e-mail', () => {
        it('fills an empty e-mail field, and never overwrites what the buyer typed', () => {
            component.prefillEmail = 'known@example.com';
            component.ngOnInit();
            expect(component.email()).toBe('known@example.com');

            const other = new MJCheckoutWidgetComponent();
            other.email.set('typed@example.com');
            other.prefillEmail = 'known@example.com';
            other.ngOnInit();
            expect(other.email()).toBe('typed@example.com');
        });
    });

    describe('member discount before Pay (#919)', () => {
        const ASAE10 = { code: 'ASAE10', discount: 59.9, total: 539.1, quantity: 1 };

        it('asks for a quote only once the e-mail and the billing location are complete', () => {
            component.config = { unitPrice: 599 } as CheckoutWidgetConfig;
            const requested = vi.spyOn(component.quoteRequested, 'emit');

            component.onBillingCountryChange('US');
            component.onBillingRegionChange('IL');
            component.onBillingPostalCodeChange('60601');
            expect(requested).not.toHaveBeenCalled();

            component.updateUnitField(0, 'email', 'jane@example.com');
            expect(requested).toHaveBeenCalledTimes(1);
            expect(requested.mock.calls[0][0]).toEqual(expect.objectContaining({
                email: 'jane@example.com',
                quantity: 1,
                billingAddress: { Country: 'US', StateProvince: 'IL', PostalCode: '60601' },
                promotionCode: undefined
            }));
        });

        it('asks again when the location or quantity changes, but not for an incomplete location', () => {
            component.config = { unitPrice: 599, allowQuantity: true } as CheckoutWidgetConfig;
            component.updateUnitField(0, 'email', 'jane@example.com');
            const requested = vi.spyOn(component.quoteRequested, 'emit');

            component.onBillingCountryChange('US');
            expect(requested).not.toHaveBeenCalled();
            component.onBillingRegionChange('IL');
            component.onBillingPostalCodeChange('60601');
            expect(requested).toHaveBeenCalledTimes(1);

            component.onQuantityChange(2);
            expect(requested).toHaveBeenCalledTimes(2);
            expect(requested.mock.calls[1][0].quantity).toBe(2);
        });

        it('never sends a typed code with the background quote', () => {
            component.config = { unitPrice: 599, allowCoupons: true } as CheckoutWidgetConfig;
            component.updateUnitField(0, 'email', 'jane@example.com');
            component.promotionCodeInput.set('SAVE10');
            const requested = vi.spyOn(component.quoteRequested, 'emit');
            fillLocation(component);
            expect(requested.mock.calls.at(-1)?.[0].promotionCode).toBeUndefined();
        });

        it('shows the discount, hides the promo box and prices the total while a member discount applies', () => {
            component.config = { unitPrice: 599, allowCoupons: true } as CheckoutWidgetConfig;
            expect(component.allowsPromotionCodes()).toBe(true);

            component.memberDiscount = ASAE10;
            component.serverPricedTotal = { total: 539.1, quantity: 1 };
            expect(component.activeMemberDiscount()).toEqual(ASAE10);
            expect(component.allowsPromotionCodes()).toBe(false);
            expect(component.totalGross()).toBe(539.1);
        });

        it('does not send a code typed before the promo box was hidden', () => {
            component.config = { unitPrice: 599, allowCoupons: true } as CheckoutWidgetConfig;
            component.isPaymentReady = true;
            component.firstName.set('Jane');
            component.lastName.set('Doe');
            component.email.set('jane@example.com');
            component.syncUnits();
            fillLocation(component);
            component.promotionCodeInput.set('SAVE10');
            component.memberDiscount = ASAE10;
            const submitted = vi.spyOn(component.submitted, 'emit');
            component.handleSubmit();
            expect(submitted.mock.calls[0][0].promotionCode).toBeUndefined();
        });

        it('ignores a member discount priced at another quantity', () => {
            component.config = { unitPrice: 599, allowCoupons: true, allowQuantity: true } as CheckoutWidgetConfig;
            component.memberDiscount = ASAE10;
            component.onQuantityChange(2);
            expect(component.activeMemberDiscount()).toBeNull();
            expect(component.allowsPromotionCodes()).toBe(true);
        });

        it('drops the quote when the e-mail a member discount was priced for changes', () => {
            component.config = { unitPrice: 599 } as CheckoutWidgetConfig;
            component.memberDiscount = ASAE10;
            const invalidated = vi.spyOn(component.quoteInvalidated, 'emit');
            component.updateUnitField(0, 'email', 'other@example.com');
            expect(invalidated).toHaveBeenCalledTimes(1);
        });

        it('locks only the first e-mail field, and only when asked to', () => {
            expect(component.isLockedEmail(0, 'email')).toBe(false);
            component.lockEmail = true;
            expect(component.isLockedEmail(0, 'email')).toBe(true);
            expect(component.isLockedEmail(0, 'Email')).toBe(true);
            expect(component.isLockedEmail(0, 'firstName')).toBe(false);
            expect(component.isLockedEmail(1, 'email')).toBe(false);
        });
    });

    describe('event registration UX and 100% comp discounts', () => {
        it('bypasses payment readiness when a 100% promo code reduces totalGross to 0', () => {
            component.config = { unitPrice: 275, allowCoupons: true, allowQuantity: true } as CheckoutWidgetConfig;
            component.email.set('speaker@example.com');
            component.firstName.set('Alex');
            component.lastName.set('Speaker');
            component.syncUnits();
            fillLocation(component);
            component.isPaymentReady = false;

            // Before promo code: payment is required
            expect(component.isFree()).toBe(false);
            expect(component.requiresPayment()).toBe(true);
            expect(component.isFormValid()).toBe(false);

            // Apply 100% comp code: total drops to 0, card no longer blocks submit
            component.appliedPromotion = { code: 'SPEAKER100', discount: 275, total: 0, quantity: 1 };
            expect(component.isFree()).toBe(false);
            expect(component.allowsPromotionCodes()).toBe(true);
            expect(component.totalGross()).toBe(0);
            expect(component.requiresPayment()).toBe(false);
            expect(component.submitButtonLabel()).toBe('Complete Registration');
            expect(component.isFormValid()).toBe(true);

            const submitted = vi.spyOn(component.submitted, 'emit');
            component.handleSubmit();
            expect(submitted).toHaveBeenCalledTimes(1);
            expect(submitted.mock.calls[0][0].totalGross).toBe(0);
            expect(submitted.mock.calls[0][0].stripePaymentMethodId).toBeUndefined();

            // Changing quantity invalidates the comp code and re-enables payment requirement
            component.onQuantityChange(2);
            expect(component.requiresPayment()).toBe(true);
            expect(component.isFormValid()).toBe(false);
        });

        it('uses event-aware unit labels by default and honors explicit unitLabel', () => {
            component.config = { unitPrice: 50 } as CheckoutWidgetConfig;
            expect(component.isEventWidget()).toBe(false);
            expect(component.unitLabel()).toBe('Item');
            expect(component.singleUnitSectionTitle()).toBe('Details');

            component.config = { unitPrice: 275, extensionEntityName: 'MJ_BizApps_Orders: Event Order Lines' } as CheckoutWidgetConfig;
            expect(component.isEventWidget()).toBe(true);
            expect(component.unitLabel()).toBe('Attendee');
            expect(component.singleUnitSectionTitle()).toBe('Attendee Details');

            component.config = { unitPrice: 275, isEvent: true, unitLabel: 'Participant' } as CheckoutWidgetConfig;
            expect(component.unitLabel()).toBe('Participant');
            expect(component.singleUnitSectionTitle()).toBe('Participant Details');
        });

        it('supports registering on behalf of someone else with a separate billing contact', () => {
            component.config = { unitPrice: 0, isEvent: true, allowDifferentBuyer: true } as CheckoutWidgetConfig;
            component.updateUnitField(0, 'firstName', 'Taylor');
            component.updateUnitField(0, 'lastName', 'Exec');
            component.updateUnitField(0, 'email', 'ceo@example.com');
            fillLocation(component);

            expect(component.isFormValid()).toBe(true);

            // Toggle separate billing contact on: incomplete buyer fields block submission
            component.onDifferentBuyerChange(true);
            expect(component.isFormValid()).toBe(false);

            component.buyerFirstName.set('Morgan');
            component.buyerLastName.set('Assistant');
            component.onBuyerEmailChange('ea@example.com');
            expect(component.isFormValid()).toBe(true);

            const submitted = vi.spyOn(component.submitted, 'emit');
            component.handleSubmit();
            expect(submitted).toHaveBeenCalledTimes(1);
            const payload = submitted.mock.calls[0][0];
            expect(payload.email).toBe('ea@example.com');
            expect(payload.buyerContact).toEqual({
                firstName: 'Morgan',
                lastName: 'Assistant',
                email: 'ea@example.com',
            });
            expect(payload.extensionData.units?.[0]?.['email']).toBe('ceo@example.com');
        });
    });
});
