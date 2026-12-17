// @vitest-environment jsdom
import { afterEach, describe, expect, it } from 'vitest';
import { renderCheckoutHostPage } from '../checkout-host-page.js';

/** What the bridge posts to its parent. */
interface BridgeMessage {
    source?: string;
    type?: string;
    slug?: string;
    height?: number;
    orderId?: string | null;
    sessionId?: string | null;
    currency?: string | null;
}

/** The bridge script of an embedded host page. */
function bridgeSource(elementSrc: string | undefined): string {
    const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', cspNonce: 'n', elementSrc, embed: true });
    const start = html.lastIndexOf('<script nonce="n">');
    return html.slice(html.indexOf('>', start) + 1, html.indexOf('</script>', start));
}

/**
 * Runs the bridge against this jsdom document, with a fake parent window and observers whose
 * callbacks the test can fire. `doc.body` can be pulled away afterwards to model a torn-down frame.
 */
function runBridge(mode: 'element' | 'fallback') {
    const main = document.createElement('main');
    main.className = 'mj-co';
    let element: HTMLElement | null = null;
    if (mode === 'element') {
        element = document.createElement('mj-orders-checkout');
        element.setAttribute('slug', 'summit-2027');
        main.appendChild(element);
    } else {
        main.id = 'mj-co';
        main.setAttribute('data-slug', 'summit-2027');
        const form = document.createElement('form');
        const input = document.createElement('input');
        const submit = document.createElement('button');
        submit.type = 'submit';
        submit.className = 'mj-co__submit';
        submit.textContent = 'Continue';
        form.append(input, submit);
        main.appendChild(form);
    }
    document.body.appendChild(main);

    const posted: Array<{ message: BridgeMessage; target: string }> = [];
    const parent = { postMessage: (message: BridgeMessage, target: string) => posted.push({ message: { ...message }, target }) };
    const observerCallbacks: Array<() => void> = [];
    class FakeObserver {
        constructor(callback: () => void) { observerCallbacks.push(callback); }
        observe(): void { /* fired by hand */ }
    }
    const messageHandlers: Array<(ev: { origin: string; source: object | null; data: object | null }) => void> = [];
    const fakeWindow = {
        parent,
        location: { origin: 'https://pages.example' },
        ResizeObserver: FakeObserver,
        MutationObserver: FakeObserver,
        addEventListener: (type: string, handler: (ev: { origin: string; source: object | null; data: object | null }) => void) => {
            if (type === 'message') messageHandlers.push(handler);
        },
    };
    const doc = {
        body: document.body as HTMLElement | undefined,
        documentElement: document.documentElement as HTMLElement | undefined,
        querySelector: (selector: string) => document.querySelector(selector),
        getElementById: (id: string) => document.getElementById(id),
        addEventListener: (type: string, handler: EventListener, capture: boolean) => document.addEventListener(type, handler, capture),
    };
    new Function('window', 'document', 'ResizeObserver', 'MutationObserver', bridgeSource(mode === 'element' ? '/checkout/element/main.js' : undefined))(
        fakeWindow, doc, FakeObserver, FakeObserver,
    );
    const sendToBridge = (data: object | null, overrides: { origin?: string; source?: object | null } = {}): void => {
        for (const handler of messageHandlers) {
            handler({ origin: overrides.origin ?? 'https://pages.example', source: overrides.source === undefined ? parent : overrides.source, data });
        }
    };
    return { main, element, posted, observerCallbacks, doc, parent, sendToBridge };
}

const ofType = (posted: Array<{ message: BridgeMessage }>, type: string): BridgeMessage[] => posted.map((p) => p.message).filter((m) => m.type === type);

afterEach(() => {
    document.body.replaceChildren();
});

describe('the ?embed=1 bridge, executed', () => {
    it('posts only to its own origin', () => {
        const { posted, main } = runBridge('fallback');
        main.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
        expect(posted.length).toBeGreaterThan(0);
        expect(new Set(posted.map((p) => p.target))).toEqual(new Set(['https://pages.example']));
    });

    it('never throws from an observer callback once the frame document is torn down', () => {
        const { observerCallbacks, doc } = runBridge('element');
        expect(observerCallbacks.length).toBeGreaterThan(0);
        doc.body = undefined;
        for (const callback of observerCallbacks) expect(() => callback()).not.toThrow();
        doc.body = document.body;
        doc.documentElement = undefined;
        for (const callback of observerCallbacks) expect(() => callback()).not.toThrow();
    });

    for (const mode of ['element', 'fallback'] as const) {
        it(`starts the funnel on the first focus inside the checkout, once, and on submit when not focused (${mode})`, () => {
            const run = runBridge(mode);
            const target = run.element ?? run.main.querySelector('input');
            target?.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
            target?.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
            run.main.dispatchEvent(new CustomEvent('checkout-state-change', { bubbles: true, detail: { state: 'PROCESSING' } }));
            expect(ofType(run.posted, 'checkout-started')).toEqual([{ type: 'checkout-started', source: 'mj-orders-checkout', slug: 'summit-2027' }]);

            document.body.replaceChildren();
            const fresh = runBridge(mode);
            fresh.main.dispatchEvent(new CustomEvent('checkout-state-change', { bubbles: true, detail: { state: 'PROCESSING' } }));
            expect(ofType(fresh.posted, 'checkout-started')).toHaveLength(1);
        });
    }

    it('reports each completed order once, upper-casing the currency, keyed by order then session', () => {
        const { main, posted } = runBridge('fallback');
        const complete = (detail: object): void => {
            main.dispatchEvent(new CustomEvent('checkout-complete', { bubbles: true, detail }));
        };
        complete({ orderId: 'o-1', sessionId: 's-1', amount: 10, currency: 'usd' });
        complete({ orderId: 'o-1', sessionId: 's-1', amount: 10, currency: 'usd' });
        complete({ orderId: 'o-2', sessionId: 's-2', amount: 20, currency: 'eur' });
        complete({ sessionId: 's-3' });
        complete({ sessionId: 's-3' });
        const completes = ofType(posted, 'checkout-completed');
        expect(completes.map((m) => [m.orderId, m.sessionId, m.currency])).toEqual([
            ['o-1', 's-1', 'USD'],
            ['o-2', 's-2', 'EUR'],
            [null, 's-3', null],
        ]);
        expect(ofType(posted, 'checkout-started')).toHaveLength(1);
    });

    it('applies a configure message from the same-origin parent as text, and ignores anything else', () => {
        const el = runBridge('element');
        el.sendToBridge({ source: 'mj-orders-checkout-host', type: 'configure', buttonLabel: 'Evil' }, { origin: 'https://evil.example' });
        el.sendToBridge({ source: 'mj-orders-checkout-host', type: 'configure', buttonLabel: 'Evil' }, { source: {} });
        el.sendToBridge({ source: 'other', type: 'configure', buttonLabel: 'Evil' });
        el.sendToBridge(null);
        expect(el.element?.hasAttribute('button-label')).toBe(false);
        el.sendToBridge({ source: 'mj-orders-checkout-host', type: 'configure', buttonLabel: `  ${'R'.repeat(100)}  ` });
        expect(el.element?.getAttribute('button-label')).toBe('R'.repeat(80));

        document.body.replaceChildren();
        const fallback = runBridge('fallback');
        fallback.sendToBridge({ source: 'mj-orders-checkout-host', type: 'configure', buttonLabel: '<b>Register</b>' });
        const submit = fallback.main.querySelector('button.mj-co__submit');
        expect(submit?.textContent).toBe('<b>Register</b>');
        expect(submit?.querySelector('b')).toBeNull();
        expect(fallback.main.getAttribute('data-button-label')).toBe('<b>Register</b>');
    });
});

describe('the vanilla fallback form', () => {
    it('upper-cases the completion currency and labels its submit button from the bridge', () => {
        const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', cspNonce: 'n' });
        expect(html).toContain("currency: typeof config.currency === 'string' && config.currency.trim() ? config.currency.trim().toUpperCase() : null");
        expect(html).toContain("submit.textContent = host.getAttribute('data-button-label') || 'Continue';");
    });

    it('marks the element compact only when embedded and compact', () => {
        const src = '/checkout/element/main.js';
        expect(renderCheckoutHostPage({ slug: 's', apiRoot: '/checkout', cspNonce: 'n', elementSrc: src, embed: true, compact: true })).toMatch(/<mj-orders-checkout [^>]* compact="true">/);
        expect(renderCheckoutHostPage({ slug: 's', apiRoot: '/checkout', cspNonce: 'n', elementSrc: src, embed: true })).not.toMatch(/<mj-orders-checkout [^>]*compact=/);
        expect(renderCheckoutHostPage({ slug: 's', apiRoot: '/checkout', cspNonce: 'n', elementSrc: src, compact: true })).not.toMatch(/<mj-orders-checkout [^>]*compact=/);
    });
});
