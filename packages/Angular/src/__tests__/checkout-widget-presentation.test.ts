// @vitest-environment jsdom
/**
 * The MJ Pages presentation inputs, rendered: the button label, compact mode, and the rule that the
 * widget only sets theme custom properties its own theme defines (so a Brand Kit on the page wins).
 */
import '@angular/compiler';
import { ElementRef, Renderer2, provideZonelessChangeDetection } from '@angular/core';
import { TestBed, getTestBed } from '@angular/core/testing';
import { BrowserTestingModule, platformBrowserTesting } from '@angular/platform-browser/testing';
import { readFileSync } from 'node:fs';
import path from 'node:path';
import { afterEach, beforeAll, describe, expect, it } from 'vitest';
import { MJCheckoutWidgetComponent, type CheckoutWidgetConfig } from '../lib/checkout-widget/checkout-widget.component';

beforeAll(() => {
    try {
        getTestBed().initTestEnvironment(BrowserTestingModule, platformBrowserTesting());
    } catch {
        // TestBed already initialized in this worker
    }
});

afterEach(() => {
    TestBed.resetTestingModule();
});

// esbuild emits no constructor parameter metadata, so JIT is told what the widget injects.
Object.defineProperty(MJCheckoutWidgetComponent, 'ctorParameters', {
    value: () => [{ type: ElementRef }, { type: Renderer2 }],
    configurable: true,
});

// Vitest runs from the repo root; JIT cannot fetch templateUrl, so the real template is inlined.
const TEMPLATE = readFileSync(path.join(process.cwd(), 'packages/Angular/src/lib/checkout-widget/checkout-widget.component.html'), 'utf8');

function render(config: CheckoutWidgetConfig, inputs: { buttonLabel?: string; compact?: boolean | string; isProcessing?: boolean } = {}) {
    TestBed.configureTestingModule({ providers: [provideZonelessChangeDetection()] });
    TestBed.overrideComponent(MJCheckoutWidgetComponent, { set: { template: TEMPLATE, templateUrl: undefined, styleUrls: [], styles: [] } });
    const fixture = TestBed.createComponent(MJCheckoutWidgetComponent);
    fixture.componentRef.setInput('config', config);
    for (const [name, value] of Object.entries(inputs)) fixture.componentRef.setInput(name, value);
    fixture.detectChanges();
    const el = fixture.nativeElement as HTMLElement;
    const container = el.querySelector<HTMLElement>('.mj-checkout-widget-container');
    const submit = el.querySelector<HTMLButtonElement>('button.mj-btn-submit');
    if (!container || !submit) throw new Error('widget did not render');
    return { fixture, container, submit };
}

describe('MJCheckoutWidgetComponent — rendered presentation inputs', () => {
    it('renders the block label with the priced total, and Processing... while paying', () => {
        const { fixture, submit } = render({ unitPrice: 25, currency: 'USD' }, { buttonLabel: 'Register' });
        expect(submit.textContent?.trim()).toBe('Register · $25.00');
        fixture.componentRef.setInput('isProcessing', true);
        fixture.detectChanges();
        expect(submit.textContent?.trim()).toBe('Processing...');
    });

    it('keeps the default wording without a label', () => {
        const { submit } = render({ unitPrice: 25, currency: 'USD' });
        expect(submit.textContent?.trim()).toBe('Pay $25.00');
    });

    it('applies is-compact only in compact mode', () => {
        expect(render({ unitPrice: 25 }, { compact: 'true' }).container.classList.contains('is-compact')).toBe(true);
        TestBed.resetTestingModule();
        expect(render({ unitPrice: 25 }).container.classList.contains('is-compact')).toBe(false);
    });

    it('sets no inline theme property the widget does not define, so inherited Brand Kit values apply', () => {
        const { container } = render({ unitPrice: 25 });
        for (const name of ['--mj-primary-color', '--mj-accent-color', '--mj-bg-color', '--mj-text-color', '--mj-font-family', '--mj-border-radius']) {
            expect(container.style.getPropertyValue(name), name).toBe('');
        }
        TestBed.resetTestingModule();
        const themed = render({ unitPrice: 25, customUI: { theme: { primaryColor: '#112233', borderRadius: '' } } });
        expect(themed.container.style.getPropertyValue('--mj-primary-color')).toBe('#112233');
        expect(themed.container.style.getPropertyValue('--mj-border-radius')).toBe('');
    });

    it('explicitly styles .mj-qty-btn color, margin, and padding so host-page button rules cannot hide +/-', () => {
        const css = readFileSync(
            path.join(process.cwd(), 'packages/Angular/src/lib/checkout-widget/checkout-widget.component.css'),
            'utf8',
        );
        const qtyBtnBlock = css.match(/\.mj-qty-btn\s*\{[^}]*\}/)?.[0] ?? '';
        expect(qtyBtnBlock).toMatch(/\bcolor\s*:/);
        expect(qtyBtnBlock).toMatch(/\bmargin\s*:\s*0\b/);
        expect(qtyBtnBlock).toMatch(/\bpadding\s*:\s*0\b/);
    });
});
