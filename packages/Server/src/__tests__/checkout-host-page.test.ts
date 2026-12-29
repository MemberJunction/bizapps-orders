import { describe, expect, it } from 'vitest';
import {
    checkoutHostSecurityHeaders,
    escapeAttr,
    escapeHtml,
    renderCheckoutHostErrorPage,
    renderCheckoutHostPage,
} from '../checkout-host-page.js';

describe('escapeHtml / escapeAttr', () => {
    it('escapes markup and quotes', () => {
        expect(escapeHtml('<script>alert(1)</script>')).toBe('&lt;script&gt;alert(1)&lt;/script&gt;');
        expect(escapeAttr('x" onclick="alert(1)')).toBe('x&quot; onclick=&quot;alert(1)');
        expect(escapeAttr('a&b<c>')).toBe('a&amp;b&lt;c&gt;');
    });
});

describe('renderCheckoutHostPage', () => {
    it('keeps the full-width field rule off checkboxes and radios', () => {
        const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', cspNonce: 'nOnce+/1' });
        const css = html.slice(html.indexOf('<style'), html.indexOf('</style>'));
        expect(css).toContain('.mj-co input:not([type=checkbox]):not([type=radio]), .mj-co select, .mj-co textarea {');
        expect(css).not.toMatch(/\.mj-co input\s*[,{]/);
    });

    it('hosts the Angular Element when elementSrc is provided', () => {
        const html = renderCheckoutHostPage({
            slug: 'summit-2027',
            apiRoot: '/checkout',
            elementSrc: '/checkout/element/main.js',
            cspNonce: 'nOnce+/1',
        });
        expect(html).toContain('slug="summit-2027"');
        expect(html).toContain('api-root="/checkout"');
        expect(html).toContain('csp-nonce="nOnce+/1"');
        expect(html).toContain('src="/checkout/element/main.js"');
        expect(html).toContain('type="module"');
        expect(html).toContain('nonce="nOnce+/1"');
        expect(html).not.toContain("'/initialize'");
    });

    it('bakes slug and api root into data-* attributes, never into the script block', () => {
        const evil = 'summit"</script><script>alert(1)</script>';
        const html = renderCheckoutHostPage({ slug: evil, apiRoot: '/checkout', cspNonce: 'nOnce+/1' });
        expect(html).toContain('data-slug="summit&quot;&lt;/script&gt;&lt;script&gt;alert(1)&lt;/script&gt;"');
        expect(html).toContain('data-api-root="/checkout"');
        const scriptOpen = html.indexOf('<script');
        const scriptTagEnd = html.indexOf('>', scriptOpen);
        const script = html.slice(scriptTagEnd + 1, html.indexOf('</script>'));
        expect(script).not.toContain(evil);
        expect(script).not.toContain('summit"');
        expect(script).toContain("host.getAttribute('data-slug')");
        expect(script).toContain("host.getAttribute('data-api-root')");
    });

    it('drives only the existing POST verbs (no amount/price/provider in the request shape)', () => {
        const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', cspNonce: 'nOnce+/1' });
        expect(html).toContain("postGated('/initialize'");
        expect(html).toContain("post('/draft'");
        expect(html).toContain("post('/payment-intent'");
        expect(html).toContain("postGated('/complete'");
        expect(html).toContain('if (stripe) { resolve(stripe); return; }');
        expect(html).toContain('crypto.getRandomValues');
        expect(html).not.toContain('Math.random');
        expect(html).not.toContain('amount:');
        expect(html).not.toContain('UnitPrice');
        expect(html).not.toContain('paymentProviderId');
    });

    it('is a complete HTML document with noindex and utf-8', () => {
        const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', pageTitle: 'Buy <tickets>', cspNonce: 'nOnce+/1' });
        expect(html.startsWith('<!doctype html>')).toBe(true);
        expect(html).toContain('<title>Buy &lt;tickets&gt;</title>');
        expect(html).toContain('name="robots" content="noindex"');
        expect(html).toContain('charset="utf-8"');
    });
});

describe('renderCheckoutHostErrorPage', () => {
    it('escapes the operator-facing message and has no boot script', () => {
        const html = renderCheckoutHostErrorPage({ message: 'Not <found> & gone', cspNonce: 'nOnce+/1' });
        expect(html).toContain('Not &lt;found&gt; &amp; gone');
        expect(html).not.toContain('<script>');
        expect(html).toContain('role="alert"');
    });

    it('stamps a CSP nonce onto style and script when provided', () => {
        const html = renderCheckoutHostPage({ slug: 's', apiRoot: '/checkout', cspNonce: 'nOnce+/1' });
        expect(html).toContain('nonce="nOnce+/1"');
        expect(html).toMatch(/<style nonce="nOnce\+\/1">/);
        expect(html).toMatch(/<script nonce="nOnce\+\/1">/);
    });
});

describe('checkoutHostSecurityHeaders', () => {
    it('denies framing and scopes scripts to the nonce plus Stripe', () => {
        const h = checkoutHostSecurityHeaders('abc123');
        expect(h['X-Frame-Options']).toBe('DENY');
        expect(h['Referrer-Policy']).toBe('no-referrer');
        expect(h['Content-Security-Policy']).toContain("frame-ancestors 'none'");
        expect(h['Content-Security-Policy']).toContain("'nonce-abc123'");
        expect(h['Content-Security-Policy']).toContain("'self'");
        expect(h['Content-Security-Policy']).toContain('https://js.stripe.com');
        expect(h['Content-Security-Policy']).toContain("default-src 'none'");
    });

describe('the fallback host page redirect (#295)', () => {
    it('adds the order number to the redirect, and only the order number', () => {
        const html = renderCheckoutHostPage({ slug: 'annual', apiRoot: '/checkout', cspNonce: 'n' });
        expect(html).toContain("u.searchParams.set('order', String(done.OrderNumber))");
        expect(html).not.toMatch(/searchParams\.set\('(email|name)'/);
    });
});
});

describe('per-unit details on the fallback page (#876)', () => {
    it('draws one set of fields per unit and sends them as the line’s unit payloads', () => {
        const html = renderCheckoutHostPage({ slug: 'summit', apiRoot: '/checkout', cspNonce: 'n' });
        expect(html).toContain("config.unitMode === 'perUnit' || config.isEvent === true");
        expect(html).toContain("set.className = 'mj-co__unit'");
        expect(html).toContain("qtyInput.addEventListener('input', renderUnits)");
        expect(html).toContain('Fields: units[0] || {}, Units: units');
        // The buyer's e-mail is read by id, since a unit can carry a field named email too.
        expect(html).toContain("document.getElementById('mj-co-email')");
    });
});

describe('Turnstile on the fallback page and the host page CSP (#592)', () => {
    it('lets the Turnstile script and challenge frame load', () => {
        const csp = checkoutHostSecurityHeaders('n')['Content-Security-Policy'];
        const directive = (name: string) => csp.split('; ').find((d) => d.startsWith(`${name} `)) ?? '';
        expect(directive('script-src')).toContain('https://challenges.cloudflare.com');
        expect(directive('frame-src')).toContain('https://challenges.cloudflare.com');
    });

    it('answers a Turnstile refusal on initialize and complete, with a container the form redraws cannot remove', () => {
        const html = renderCheckoutHostPage({ slug: 'annual', apiRoot: '/checkout', cspNonce: 'n' });
        expect(html).toContain('<div id="mj-co-turnstile"></div>');
        expect(html.indexOf('id="mj-co-turnstile"')).toBeGreaterThan(html.indexOf('</main>'));
        expect(html).toContain('reply.TurnstileRequired === true');
        expect(html).toContain('copy.turnstileToken = token');
        expect(html).not.toContain("post('/initialize'");
        expect(html).not.toContain("post('/complete'");
    });
});

describe('the fallback page when /complete outlasts the gateway', () => {
    const html = renderCheckoutHostPage({ slug: 'annual', apiRoot: '/checkout', cspNonce: 'n' });
    const script = html.slice(html.lastIndexOf('<script'), html.lastIndexOf('</script>'));

    it('reads only JSON replies, so a gateway error page never becomes a parser error', () => {
        expect(script).toContain('}, function () { throw transportError(res.status); });');
        expect(script).toContain("'Checkout could not reach the server. Please try again.'");
    });

    it('asks /complete again while the server may still be finishing, and never shows a paid buyer a failure', () => {
        expect(script).toContain("reply.Status === 'Processing' ? null : reply");
        expect(script).toContain('if (err && err.transport) return null;');
        expect(script.match(/completeCheckout\(\{ sessionId: sessionId, clientSessionKey: sessionKey \}, finishing\)/g)).toHaveLength(2);
        expect(script).toContain('Please do not pay again.');
    });

    it('is a script that parses', () => {
        const body = script.slice(script.indexOf('>') + 1);
        expect(() => new Function(body)).not.toThrow();
    });
});

describe('the pay-renewal page (#289)', () => {
    it('passes the update-card token to the element as an escaped attribute, and only when given', async () => {
        const { renderCheckoutHostPage } = await import('../checkout-host-page.js');
        const page = renderCheckoutHostPage({ slug: 'annual', apiRoot: '/checkout', cspNonce: 'n', elementSrc: '/checkout/element/main.js', renewalToken: 'a"b.c' });
        expect(page).toContain('renewal-token="a&quot;b.c"');
        const plain = renderCheckoutHostPage({ slug: 'annual', apiRoot: '/checkout', cspNonce: 'n', elementSrc: '/checkout/element/main.js' });
        expect(plain).not.toContain('renewal-token');
    });
});

describe('the fallback page billing location (#908)', () => {
    it('collects country, state/province, and postal code and includes billingAddress in /draft and card confirmation', () => {
        const html = renderCheckoutHostPage({ slug: 'annual', apiRoot: '/checkout', cspNonce: 'n' });
        const script = html.slice(html.lastIndexOf('<script'), html.lastIndexOf('</script>'));
        expect(script).toContain("addField('country', 'Country', 'text', true, 'US')");
        expect(script).toContain("addField('stateProvince', 'State / Province', 'text', false, 'NY')");
        expect(script).toContain("addField('postalCode', 'Postal / ZIP code', 'text', false, '10001')");
        expect(script).toContain('billingAddress: billingAddress');
        expect(script).toContain('country: billingAddress.Country');
        expect(script).toContain('state: billingAddress.StateProvince');
        expect(script).toContain('postal_code: billingAddress.PostalCode');
    });
});

describe('the ?embed=1 host page (MJ Pages island fallback)', () => {
    it('frames only for this same origin, and changes no other header', () => {
        const plain = checkoutHostSecurityHeaders('nOnce');
        const embedded = checkoutHostSecurityHeaders('nOnce', { embed: true });
        expect(plain['X-Frame-Options']).toBe('DENY');
        expect(plain['Content-Security-Policy']).toContain("frame-ancestors 'none'");
        expect(embedded['X-Frame-Options']).toBe('SAMEORIGIN');
        expect(embedded['Content-Security-Policy']).toBe(plain['Content-Security-Policy'].replace("frame-ancestors 'none'", "frame-ancestors 'self'"));
        const { 'X-Frame-Options': _a, 'Content-Security-Policy': _b, ...plainRest } = plain;
        const { 'X-Frame-Options': _c, 'Content-Security-Policy': _d, ...embeddedRest } = embedded;
        expect(embeddedRest).toEqual(plainRest);
        expect(checkoutHostSecurityHeaders('nOnce', { embed: false })).toEqual(plain);
    });

    for (const mode of ['element', 'fallback'] as const) {
        const elementSrc = mode === 'element' ? '/checkout/element/main.js' : undefined;

        it(`stamps fixed embed flags and adds a nonce-protected same-origin bridge (${mode} host)`, () => {
            const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', cspNonce: 'nOnce+/1', elementSrc, embed: true, compact: true });
            expect(html).toContain('<body data-embed="1" data-compact="1">');
            expect(html).toMatch(/<main class="mj-co"[^>]* data-embed="1" data-compact="1">/);
            const bridgeStart = html.lastIndexOf('<script nonce="nOnce+/1">');
            expect(bridgeStart).toBeGreaterThan(-1);
            const bridge = html.slice(bridgeStart, html.indexOf('</script>', bridgeStart));
            expect(bridge).toContain('window.parent.postMessage(message, origin)');
            expect(bridge).toContain('var origin = window.location.origin;');
            expect(bridge).not.toMatch(/postMessage\([^)]*'\*'/);
            expect(bridge).toContain("source = 'mj-orders-checkout'");
            expect(bridge).toContain("type: 'resize'");
            expect(bridge).toContain("type: 'checkout-started'");
            expect(bridge).toContain("type: 'checkout-completed'");
            expect(bridge).not.toContain('summit-2027');
            expect(() => new Function(bridge.slice(bridge.indexOf('>') + 1))).not.toThrow();
        });

        it(`adds nothing when not embedded (${mode} host)`, () => {
            const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', cspNonce: 'nOnce+/1', elementSrc, compact: true });
            expect(html).not.toMatch(/<(body|main)[^>]* data-embed=/);
            expect(html).not.toMatch(/<(body|main)[^>]* data-compact=/);
            expect(html).not.toContain('postMessage');
        });
    }

    it('never splices a hostile slug into the bridge', () => {
        const evil = 'summit"</script><script>alert(1)</script>';
        const html = renderCheckoutHostPage({ slug: evil, apiRoot: '/checkout', cspNonce: 'nOnce', embed: true });
        expect(html).not.toContain('<script>alert(1)');
    });

    it('has embed CSS that drops the full-viewport layout and tightens compact spacing', () => {
        const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', cspNonce: 'nOnce', embed: true });
        expect(html).toContain('body[data-embed="1"] { background: transparent; min-height: 0; }');
        expect(html).toContain('body[data-embed="1"][data-compact="1"] .mj-co { padding: 0.5rem; }');
    });

    it('lets the fallback form announce start and completion with the element’s event names, carrying no PII or price input', () => {
        const html = renderCheckoutHostPage({ slug: 'summit-2027', apiRoot: '/checkout', cspNonce: 'nOnce' });
        expect(html).toContain("host.dispatchEvent(new CustomEvent('checkout-state-change', { bubbles: true, composed: true, detail: { state: 'PROCESSING' } }))");
        expect(html).toContain("host.dispatchEvent(new CustomEvent('checkout-complete', { bubbles: true, composed: true, detail: completeDetail }))");
        const start = html.indexOf('var completeDetail = {');
        expect(start).toBeGreaterThan(-1);
        const detail = html.slice(start, html.indexOf('host.dispatchEvent', start));
        expect(detail).toContain('orderId:');
        expect(detail).toContain('orderNumber:');
        expect(detail).toContain('completeDetail.amount = typeof done.TotalGross');
        expect(detail).not.toMatch(/email|name:/i);
        // The draft body is unchanged: no client-supplied price, amount or provider.
        const draft = html.slice(html.indexOf("post('/draft'"), html.indexOf('}).then(function (draft)'));
        expect(draft).not.toMatch(/price|amount|provider/i);
    });
});
