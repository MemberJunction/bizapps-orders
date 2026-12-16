// @vitest-environment jsdom
import { afterAll, afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { existsSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { renderCheckoutPageIslandScript } from '../checkout-page-island.js';
import { CHECKOUT_RESERVED_SLUGS, CHECKOUT_SLUG_PATTERN } from '../checkout-edge-policy.js';

/** What the island module exports. */
interface IslandContext {
    ID?: string;
    Key?: string | null;
    Kind?: string;
    ResourceKey?: string;
    Config?: Record<string, string | boolean | number | null>;
    EmitBeacon?: (eventType: string, properties: Record<string, string | number | null>) => void;
}
interface IslandModule {
    mount: (el: HTMLElement, ctx: IslandContext) => Promise<() => void>;
    hydrate: (el: HTMLElement, ctx: IslandContext) => Promise<() => void>;
    resolveWidgetSlug: (el: HTMLElement | null, ctx: IslandContext | null) => string | null;
    resolveCheckoutRootPath: (ctx: IslandContext | null, moduleUrl: string, pageOrigin: string) => string;
    isValidSlug: (slug: string) => boolean;
}

/** Lets microtasks and MutationObserver callbacks run. */
const settle = (): Promise<void> => new Promise((resolve) => setTimeout(resolve, 0));

const tempDirs: string[] = [];
// Inside the package (vite will not load a module from outside the project root), in ignored space.
const islandCacheDir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../node_modules/.cache/checkout-page-island-test');
mkdirSync(islandCacheDir, { recursive: true });

/** Writes the served module to disk and imports it, as MJ Pages' `import()` would. */
async function loadIsland(options: { defaultRootPath?: string; elementAvailable?: boolean } = {}): Promise<IslandModule> {
    const dir = mkdtempSync(path.join(islandCacheDir, 'island-'));
    tempDirs.push(dir);
    const file = path.join(dir, 'page-island.js');
    writeFileSync(file, renderCheckoutPageIslandScript({
        defaultRootPath: options.defaultRootPath ?? '/checkout',
        elementAvailable: options.elementAvailable ?? false,
    }));
    return (await import(/* @vite-ignore */ file)) as IslandModule;
}

function islandElement(key = 'island-1'): HTMLElement {
    const el = document.createElement('mj-page-island');
    el.dataset.islandId = key;
    el.dataset.islandKind = 'checkout';
    document.body.appendChild(el);
    return el;
}

function frameOf(el: HTMLElement): HTMLIFrameElement {
    const frame = el.querySelector('iframe');
    if (!frame) throw new Error('no iframe mounted');
    return frame;
}

function post(frame: HTMLIFrameElement, data: Record<string, string | number | null>, overrides: { origin?: string; source?: Window | null } = {}): void {
    window.dispatchEvent(new MessageEvent('message', {
        data,
        origin: overrides.origin ?? window.location.origin,
        source: overrides.source === undefined ? frame.contentWindow : overrides.source,
    }));
}

afterEach(() => {
    document.body.replaceChildren();
    document.head.replaceChildren();
    vi.restoreAllMocks();
});

afterAll(() => {
    for (const dir of tempDirs) rmSync(dir, { recursive: true, force: true });
});

describe('renderCheckoutPageIslandScript', () => {
    it('is an ES module exporting mount and hydrate, built with DOM APIs only', () => {
        const js = renderCheckoutPageIslandScript({ defaultRootPath: '/checkout', elementAvailable: true });
        expect(js).toContain('export async function mount(el, ctx)');
        expect(js).toContain('export const hydrate = mount;');
        expect(js).toContain('const DEFAULT_ROOT_PATH = "/checkout";');
        expect(js).toContain('const ELEMENT_AVAILABLE = true;');
        expect(js).not.toMatch(/innerHTML|outerHTML|insertAdjacentHTML|document\.write/);
        expect(js).not.toMatch(/setAttribute\(\s*'style'/);
    });

    it('never embeds an unsafe default root path', () => {
        expect(renderCheckoutPageIslandScript({ defaultRootPath: '/shop/checkout/', elementAvailable: false })).toContain('const DEFAULT_ROOT_PATH = "/shop/checkout";');
        for (const bad of ['//evil.example', 'https://evil.example', '/x"; alert(1);//', '']) {
            const js = renderCheckoutPageIslandScript({ defaultRootPath: bad, elementAvailable: false });
            expect(js).toContain('const DEFAULT_ROOT_PATH = "/checkout";');
            expect(js).not.toContain('alert(1)');
        }
    });

    it('carries no pricing input: no price, amount or provider is ever sent to the edge', () => {
        const js = renderCheckoutPageIslandScript({ defaultRootPath: '/checkout', elementAvailable: true });
        expect(js).not.toMatch(/fetch\(/);
        expect(js).not.toMatch(/\/draft|\/payment-intent|\/initialize|\/complete'/);
    });
});

describe('island slug and root path resolution', () => {
    it('reads the slug from config, then the resource key, then the island key, and validates it', async () => {
        const island = await loadIsland();
        const el = islandElement();
        el.dataset.islandKey = 'from-island-key';
        expect(island.resolveWidgetSlug(el, { Config: { WidgetSlug: '  summit-2027 ' } })).toBe('summit-2027');
        expect(island.resolveWidgetSlug(el, { ResourceKey: 'from-resource' })).toBe('from-resource');
        expect(island.resolveWidgetSlug(el, { Key: 'from-key' })).toBe('from-key');
        expect(island.resolveWidgetSlug(el, {})).toBe('from-island-key');
        expect(island.resolveWidgetSlug(el, { Config: { WidgetSlug: '../admin' } })).toBeNull();
        expect(island.resolveWidgetSlug(el, { Config: { WidgetSlug: 'a'.repeat(129) } })).toBeNull();
        expect(island.resolveWidgetSlug(el, { Config: { WidgetSlug: 'Renew' } })).toBeNull();
    });

    // Shared vectors: the same table is asserted by checkout-edge-policy.test.ts and
    // orders-checkout-page-widget-config.component.test.ts, so the edge, the island and the picker agree.
    it.each([
        ['summer_26', true],
        ['v2.0', true],
        ['summit-27', true],
        ['renew', false],
        ['page-island.js', false],
        ['account', false],
        ['access-status', false],
        ['element', false],
        ['-lead', false],
        ['a'.repeat(128), true],
        ['a'.repeat(129), false],
    ])('shared slug vector %s -> %s', async (slug, valid) => {
        const island = await loadIsland();
        expect(island.isValidSlug(slug)).toBe(valid);
        expect(island.resolveWidgetSlug(null, { Config: { WidgetSlug: slug } })).toBe(valid ? slug : null);
    });

    it('emits the edge policy slug rule verbatim', () => {
        const js = renderCheckoutPageIslandScript({ defaultRootPath: '/checkout', elementAvailable: false });
        expect(js).toContain(`const SLUG_PATTERN = ${CHECKOUT_SLUG_PATTERN.toString()};`);
        expect(js).toContain(`const RESERVED_SLUGS = new Set(${JSON.stringify([...CHECKOUT_RESERVED_SLUGS].sort())});`);
    });

    it('prefers the root the module was served from over the stock /checkout default in config', async () => {
        const island = await loadIsland({ defaultRootPath: '/store' });
        const origin = 'https://pages.example';
        expect(island.resolveCheckoutRootPath({ Config: { CheckoutRootPath: '/checkout' } }, `${origin}/shop/checkout/page-island.js`, origin)).toBe('/shop/checkout');
        expect(island.resolveCheckoutRootPath({}, `${origin}/shop/checkout/page-island.js`, origin)).toBe('/shop/checkout');
        // Not inferable (cross-origin module): the configured value, then the server's root.
        expect(island.resolveCheckoutRootPath({ Config: { CheckoutRootPath: '/checkout' } }, 'https://cdn.example/shop/checkout/page-island.js', origin)).toBe('/checkout');
        expect(island.resolveCheckoutRootPath({}, 'https://cdn.example/shop/checkout/page-island.js', origin)).toBe('/store');
        // An explicit non-default root still wins over the module URL.
        expect(island.resolveCheckoutRootPath({ Config: { CheckoutRootPath: '/pay' } }, `${origin}/shop/checkout/page-island.js`, origin)).toBe('/pay');
    });

    it('accepts only a root-relative config path, else infers from a same-origin module URL, else the server default', async () => {
        const island = await loadIsland({ defaultRootPath: '/store' });
        const origin = 'https://pages.example';
        expect(island.resolveCheckoutRootPath({ Config: { CheckoutRootPath: '/shop/checkout/' } }, `${origin}/x/page-island.js`, origin)).toBe('/shop/checkout');
        expect(island.resolveCheckoutRootPath({ Config: { CheckoutRootPath: '//evil.example' } }, `${origin}/pay/page-island.js`, origin)).toBe('/pay');
        expect(island.resolveCheckoutRootPath({ Config: { CheckoutRootPath: 'https://evil.example' } }, `${origin}/pay/page-island.js`, origin)).toBe('/pay');
        expect(island.resolveCheckoutRootPath({ Config: { CheckoutRootPath: 'javascript:alert(1)' } }, 'https://cdn.example/pay/page-island.js', origin)).toBe('/store');
        expect(island.resolveCheckoutRootPath({}, `${origin}/other.js`, origin)).toBe('/store');
    });
});

describe('island mount — invalid configuration', () => {
    it('renders an accessible alert and returns cleanly when the slug is missing or invalid', async () => {
        const island = await loadIsland();
        for (const ctx of [{}, { Config: { WidgetSlug: '<script>' } }]) {
            const el = islandElement();
            await expect(island.mount(el, ctx)).resolves.toBeTypeOf('function');
            const alert = el.querySelector('[role="alert"]');
            expect(alert?.textContent).toContain('choose a published Checkout Widget');
            expect(el.querySelector('iframe, mj-orders-checkout')).toBeNull();
            el.remove();
        }
    });
});

describe('island mount — framed ?embed=1 fallback', () => {
    let island: IslandModule;
    beforeEach(async () => {
        // elementAvailable: the bundle import fails here, so this also proves the fallback after a failed load.
        island = await loadIsland({ elementAvailable: true });
    });

    it('frames the same-origin host page with embed (and compact) flags, Brand Kit tokens and headings', async () => {
        const el = islandElement();
        await island.mount(el, {
            ID: 'island-7',
            Config: { WidgetSlug: 'summit-2027', Headline: 'Join us', Subheadline: 'Two days of talks', CompactMode: true, ButtonLabel: 'Register' },
        });
        const frame = frameOf(el);
        expect(frame.getAttribute('src')).toBe('/checkout/summit-2027?embed=1&compact=1');
        expect(frame.style.getPropertyValue('min-height')).toBe('480px');
        expect(frame.style.getPropertyValue('width')).toBe('100%');
        expect(frame.style.getPropertyValue('display')).toBe('block');
        expect(el.querySelector('mj-orders-checkout')).toBeNull();

        const wrapper = el.querySelector<HTMLElement>('.mjo-page-checkout');
        expect(wrapper?.classList.contains('mjo-page-checkout--compact')).toBe(true);
        expect(wrapper?.getAttribute('data-compact')).toBe('1');
        expect(wrapper?.getAttribute('data-button-label')).toBe('Register');
        expect(wrapper?.getAttribute('data-checkout-mode')).toBe('frame');
        expect(wrapper?.style.getPropertyValue('--mj-primary-color')).toBe('var(--mj-page-primary)');
        expect(wrapper?.style.getPropertyValue('--mj-bg-color')).toBe('var(--mj-page-surface, var(--mj-page-bg))');
        expect(wrapper?.style.getPropertyValue('--mj-text-color')).toBe('var(--mj-page-text)');
        expect(wrapper?.style.getPropertyValue('--mj-font-family')).toBe('var(--mj-page-font-body)');
        expect(wrapper?.style.getPropertyValue('--mj-border-radius')).toBe('var(--mj-page-radius)');
        expect(el.querySelector('h2')?.textContent).toBe('Join us');
        expect(el.querySelector('p.mjo-page-checkout__subheadline')?.textContent).toBe('Two days of talks');
    });

    it('omits empty headings and the compact flag by default', async () => {
        const el = islandElement();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027', Headline: '   ' } });
        expect(frameOf(el).getAttribute('src')).toBe('/checkout/summit-2027?embed=1');
        expect(el.querySelector('h2')).toBeNull();
        expect(el.querySelector('.mjo-page-checkout__subheadline')).toBeNull();
    });

    it('renders hostile config as text, never markup', async () => {
        const el = islandElement();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027', Headline: '<img src=x onerror=alert(1)>' } });
        expect(el.querySelector('img')).toBeNull();
        expect(el.querySelector('h2')?.textContent).toBe('<img src=x onerror=alert(1)>');
    });

    it('rejects an unsafe CheckoutRootPath and falls back to the default root', async () => {
        const el = islandElement();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027', CheckoutRootPath: '//evil.example/checkout' } });
        expect(frameOf(el).getAttribute('src')).toBe('/checkout/summit-2027?embed=1');
    });

    it('resizes within bounds and bridges start/complete once each, as DOM events and beacons with no PII', async () => {
        const el = islandElement();
        const beacon = vi.fn();
        const starts: CustomEvent[] = [];
        const completes: CustomEvent[] = [];
        el.addEventListener('mj-page-checkout-start', (ev) => starts.push(ev as CustomEvent));
        el.addEventListener('mj-page-checkout-complete', (ev) => completes.push(ev as CustomEvent));
        await island.mount(el, { ID: 'island-9', Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        const frame = frameOf(el);

        post(frame, { source: 'mj-orders-checkout', type: 'resize', slug: 'summit-2027', height: 812.4 });
        expect(frame.style.getPropertyValue('height')).toBe('813px');
        post(frame, { source: 'mj-orders-checkout', type: 'resize', height: 10 });
        expect(frame.style.getPropertyValue('height')).toBe('240px');
        post(frame, { source: 'mj-orders-checkout', type: 'resize', height: 999999 });
        expect(frame.style.getPropertyValue('height')).toBe('4000px');

        post(frame, { source: 'mj-orders-checkout', type: 'checkout-started', slug: 'summit-2027' });
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-started', slug: 'summit-2027' });
        expect(starts).toHaveLength(1);
        expect(starts[0].bubbles).toBe(true);
        expect(starts[0].detail).toEqual({ IslandID: 'island-9', WidgetSlug: 'summit-2027', CheckoutKey: 'summit-2027' });

        post(frame, {
            source: 'mj-orders-checkout', type: 'checkout-completed', slug: 'summit-2027',
            orderId: 'aaaaaaaa-0000-4000-8000-000000000001', orderNumber: 'SO-1001', sessionId: 'sess-1', amount: 199, currency: 'USD',
        });
        post(frame, {
            source: 'mj-orders-checkout', type: 'checkout-completed', slug: 'summit-2027',
            orderId: 'aaaaaaaa-0000-4000-8000-000000000001', orderNumber: 'SO-1001', sessionId: 'sess-1', amount: 199, currency: 'USD',
        });
        expect(completes).toHaveLength(1);
        const completeDetail = {
            IslandID: 'island-9',
            WidgetSlug: 'summit-2027',
            OrderID: 'aaaaaaaa-0000-4000-8000-000000000001',
            OrderNumber: 'SO-1001',
            SessionID: 'sess-1',
            Amount: 199,
            Currency: 'USD',
        };
        expect(completes[0].detail).toEqual(completeDetail);
        expect(beacon.mock.calls).toEqual([
            ['Checkout Start', { IslandID: 'island-9', WidgetSlug: 'summit-2027', CheckoutKey: 'summit-2027' }],
            ['Checkout Complete', completeDetail],
        ]);
        expect(JSON.stringify(beacon.mock.calls)).not.toMatch(/@|email/i);

        // A reset checkout completing a second order is a second conversion; start stays single.
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-completed', orderId: 'order-2', sessionId: 'sess-2', amount: 50, currency: 'eur' });
        expect(completes).toHaveLength(2);
        expect(completes[1].detail).toMatchObject({ OrderID: 'order-2', SessionID: 'sess-2', Currency: 'EUR' });
        expect(starts).toHaveLength(1);
        // No order id: keyed by session.
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-completed', sessionId: 'sess-3' });
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-completed', sessionId: 'sess-3' });
        expect(completes).toHaveLength(3);
    });

    it('sends the button label to the frame by same-origin postMessage on load, never in the URL', async () => {
        const el = islandElement();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027', ButtonLabel: 'Register <now>' } });
        const frame = frameOf(el);
        expect(frame.getAttribute('src')).toBe('/checkout/summit-2027?embed=1');
        const contentWindow = frame.contentWindow;
        if (!contentWindow) throw new Error('no frame window');
        const postMessage = vi.spyOn(contentWindow, 'postMessage').mockImplementation(() => undefined);
        frame.dispatchEvent(new Event('load'));
        expect(postMessage).toHaveBeenCalledWith(
            { source: 'mj-orders-checkout-host', type: 'configure', buttonLabel: 'Register <now>' },
            window.location.origin,
        );
    });

    it('sends no configure message without a button label', async () => {
        const el = islandElement();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027' } });
        const frame = frameOf(el);
        const contentWindow = frame.contentWindow;
        if (!contentWindow) throw new Error('no frame window');
        const postMessage = vi.spyOn(contentWindow, 'postMessage').mockImplementation(() => undefined);
        frame.dispatchEvent(new Event('load'));
        expect(postMessage).not.toHaveBeenCalled();
    });

    it('ignores messages from another origin, another window, or another source tag', async () => {
        const el = islandElement();
        const beacon = vi.fn();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        const frame = frameOf(el);
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-started' }, { origin: 'https://evil.example' });
        post(frame, { source: 'mj-orders-checkout', type: 'resize', height: 900 }, { origin: 'https://evil.example' });
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-started' }, { source: window });
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-started' }, { source: null });
        post(frame, { source: 'something-else', type: 'checkout-started' });
        expect(beacon).not.toHaveBeenCalled();
        expect(frame.style.getPropertyValue('height')).toBe('');
    });

    it('removes its message listener once the island leaves the DOM, or when disposed', async () => {
        const el = islandElement();
        const beacon = vi.fn();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        const frame = frameOf(el);
        const contentWindow = frame.contentWindow;
        el.remove();
        await new Promise((resolve) => setTimeout(resolve, 0));
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-started' }, { source: contentWindow });
        expect(beacon).not.toHaveBeenCalled();

        const removeSpy = vi.spyOn(window, 'removeEventListener');
        const el2 = islandElement('island-2');
        const dispose = await island.mount(el2, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        dispose();
        expect(removeSpy).toHaveBeenCalledWith('message', expect.any(Function));
    });

    it('disposes the previous mount when the same element is mounted again: one frame, one listener, no duplicate beacons', async () => {
        const el = islandElement();
        const beacon = vi.fn();
        const addSpy = vi.spyOn(window, 'addEventListener');
        const removeSpy = vi.spyOn(window, 'removeEventListener');
        const messageAdds = (): number => addSpy.mock.calls.filter(([type]) => type === 'message').length;

        // Overlapping: the second mount starts before the first has finished loading.
        const first = island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        const second = island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        await Promise.all([first, second]);
        expect(el.querySelectorAll('iframe')).toHaveLength(1);
        expect(el.querySelectorAll('.mjo-page-checkout')).toHaveLength(1);
        expect(messageAdds()).toBe(1);

        // Sequential: the third mount removes the second mount's listener before adding its own.
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        expect(removeSpy.mock.calls.filter(([type]) => type === 'message')).toHaveLength(1);
        expect(messageAdds()).toBe(2);
        expect(el.querySelectorAll('iframe')).toHaveLength(1);

        post(frameOf(el), { source: 'mj-orders-checkout', type: 'checkout-started' });
        expect(beacon).toHaveBeenCalledTimes(1);
    });

    it('attaches nothing when the island is removed while the element bundle is still loading', async () => {
        const el = islandElement();
        const beacon = vi.fn();
        const addSpy = vi.spyOn(window, 'addEventListener');
        const pending = island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        el.remove();
        const dispose = await pending;
        expect(dispose).toBeTypeOf('function');
        expect(addSpy.mock.calls.filter(([type]) => type === 'message')).toHaveLength(0);
        expect(el.querySelector('iframe')).toBeNull();
        expect(el.querySelector('.mjo-page-checkout')?.getAttribute('data-checkout-mode')).toBeNull();
        expect(beacon).not.toHaveBeenCalled();
    });

    it('ignores messages that arrive after dispose', async () => {
        const el = islandElement();
        const beacon = vi.fn();
        const completes: Event[] = [];
        el.addEventListener('mj-page-checkout-complete', (ev) => completes.push(ev));
        const dispose = await island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        const frame = frameOf(el);
        dispose();
        dispose();
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-completed', orderId: 'late-1' });
        post(frame, { source: 'mj-orders-checkout', type: 'checkout-started' });
        await settle();
        expect(beacon).not.toHaveBeenCalled();
        expect(completes).toHaveLength(0);
    });

    it('falls back to the consented <mj-pages-beacon> when the host gives no EmitBeacon', async () => {
        const sendBeacon = vi.fn().mockReturnValue(true);
        Object.defineProperty(navigator, 'sendBeacon', { value: sendBeacon, configurable: true, writable: true });
        const marker = document.createElement('mj-pages-beacon');
        marker.setAttribute('data-endpoint', '/api/pages/beacon');
        marker.setAttribute('data-page-id', 'page-1');
        marker.setAttribute('data-variant-key', 'b');
        marker.setAttribute('data-session-id', 'visit-1');
        document.body.appendChild(marker);

        const el = islandElement();
        await island.mount(el, { ID: 'island-3', Config: { WidgetSlug: 'summit-2027' } });
        post(frameOf(el), { source: 'mj-orders-checkout', type: 'checkout-started' });
        expect(sendBeacon).toHaveBeenCalledTimes(1);
        const [endpoint, blob] = sendBeacon.mock.calls[0] as [string, Blob];
        expect(endpoint).toBe('/api/pages/beacon');
        const body = await new Promise<string>((resolve) => {
            const reader = new FileReader();
            reader.onload = () => resolve(String(reader.result));
            reader.readAsText(blob);
        });
        expect(blob.type).toBe('text/plain;charset=utf-8');
        expect(JSON.parse(body)).toEqual({
            PageID: 'page-1',
            VariantKey: 'b',
            VariantID: null,
            SplitTestID: null,
            EventType: 'Checkout Start',
            SessionID: 'visit-1',
            Properties: { IslandID: 'island-3', WidgetSlug: 'summit-2027', CheckoutKey: 'summit-2027' },
        });
    });

    it('sends no beacon at all without consent (no <mj-pages-beacon>) and no EmitBeacon', async () => {
        const sendBeacon = vi.fn().mockReturnValue(true);
        Object.defineProperty(navigator, 'sendBeacon', { value: sendBeacon, configurable: true, writable: true });
        const el = islandElement();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027' } });
        post(frameOf(el), { source: 'mj-orders-checkout', type: 'checkout-started' });
        expect(sendBeacon).not.toHaveBeenCalled();
    });
});

// Runs last: a custom element definition cannot be undone within this jsdom window.
describe('island mount — <mj-orders-checkout> element mode', () => {
    it('mounts the element with slug, api root, nonce, compact flag and Brand Kit tokens, and bridges its events', async () => {
        if (!customElements.get('mj-orders-checkout')) {
            customElements.define('mj-orders-checkout', class extends HTMLElement {});
        }
        const nonceScript = document.createElement('script');
        nonceScript.setAttribute('nonce', 'page-nonce-1');
        document.head.appendChild(nonceScript);

        const island = await loadIsland({ elementAvailable: false });
        const el = islandElement();
        const beacon = vi.fn();
        const starts: CustomEvent[] = [];
        const completes: CustomEvent[] = [];
        el.addEventListener('mj-page-checkout-start', (ev) => starts.push(ev as CustomEvent));
        el.addEventListener('mj-page-checkout-complete', (ev) => completes.push(ev as CustomEvent));
        await island.hydrate(el, {
            ID: 'island-5',
            Config: { WidgetSlug: 'summit-2027', CompactMode: true, CheckoutRootPath: '/shop/checkout', ButtonLabel: 'Buy now' },
            EmitBeacon: beacon,
        });

        expect(el.querySelector('iframe')).toBeNull();
        const checkout = el.querySelector<HTMLElement>('mj-orders-checkout');
        expect(checkout).not.toBeNull();
        expect(checkout?.getAttribute('slug')).toBe('summit-2027');
        expect(checkout?.getAttribute('api-root')).toBe('/shop/checkout');
        expect(checkout?.getAttribute('api-base')).toBe('/shop/checkout');
        expect(checkout?.getAttribute('csp-nonce')).toBe('page-nonce-1');
        expect(checkout?.getAttribute('data-compact')).toBe('1');
        expect(checkout?.getAttribute('compact')).toBe('true');
        expect(checkout?.getAttribute('data-button-label')).toBe('Buy now');
        expect(checkout?.getAttribute('button-label')).toBe('Buy now');
        expect(checkout?.style.getPropertyValue('--mj-primary-color')).toBe('var(--mj-page-primary)');
        expect(el.querySelector('.mjo-page-checkout')?.getAttribute('data-checkout-mode')).toBe('element');

        checkout?.dispatchEvent(new CustomEvent('checkout-state-change', { detail: { state: 'CHECKOUT' } }));
        expect(starts).toHaveLength(0);
        checkout?.dispatchEvent(new CustomEvent('checkout-state-change', { detail: { state: 'PROCESSING' } }));
        checkout?.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
        expect(starts).toHaveLength(1);
        expect(starts[0].detail).toEqual({ IslandID: 'island-5', WidgetSlug: 'summit-2027', CheckoutKey: 'summit-2027' });

        const detail = { sessionId: 'sess-9', productName: 'Annual Plan', productId: 'prod-1', amount: 49.5, currency: 'EUR', coupon: null, orderId: 'order-9' };
        checkout?.dispatchEvent(new CustomEvent('checkout-complete', { detail }));
        checkout?.dispatchEvent(new CustomEvent('checkout-complete', { detail }));
        expect(completes).toHaveLength(1);
        expect(completes[0].detail).toEqual({
            IslandID: 'island-5',
            WidgetSlug: 'summit-2027',
            OrderID: 'order-9',
            OrderNumber: null,
            SessionID: 'sess-9',
            Amount: 49.5,
            Currency: 'EUR',
        });
        expect(beacon.mock.calls.map(([type]) => type)).toEqual(['Checkout Start', 'Checkout Complete']);
    });

    it('emits checkout start on first focus inside the element', async () => {
        const island = await loadIsland();
        const el = islandElement();
        const beacon = vi.fn();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        el.querySelector('mj-orders-checkout')?.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
        expect(beacon).toHaveBeenCalledWith('Checkout Start', { IslandID: 'island-1', WidgetSlug: 'summit-2027', CheckoutKey: 'summit-2027' });
    });

    it('sets neither button-label nor compact when the block leaves them unset', async () => {
        const island = await loadIsland();
        const el = islandElement();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027', ButtonLabel: '  ', CompactMode: false } });
        const checkout = el.querySelector('mj-orders-checkout');
        expect(checkout?.hasAttribute('button-label')).toBe(false);
        expect(checkout?.hasAttribute('compact')).toBe(false);
    });

    it('ignores focusin and checkout-complete dispatched after dispose', async () => {
        const island = await loadIsland();
        const el = islandElement();
        const beacon = vi.fn();
        const events: Event[] = [];
        el.addEventListener('mj-page-checkout-start', (ev) => events.push(ev));
        el.addEventListener('mj-page-checkout-complete', (ev) => events.push(ev));
        const dispose = await island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        const checkout = el.querySelector('mj-orders-checkout');
        dispose();
        checkout?.dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
        checkout?.dispatchEvent(new CustomEvent('checkout-complete', { detail: { orderId: 'late-order', sessionId: 's' } }));
        checkout?.dispatchEvent(new CustomEvent('checkout-state-change', { detail: { state: 'PROCESSING' } }));
        expect(beacon).not.toHaveBeenCalled();
        expect(events).toHaveLength(0);
    });

    it('disposes automatically when the island leaves the DOM', async () => {
        const island = await loadIsland();
        const el = islandElement();
        const beacon = vi.fn();
        await island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon });
        const checkout = el.querySelector('mj-orders-checkout');
        el.remove();
        await settle();
        checkout?.dispatchEvent(new CustomEvent('checkout-complete', { detail: { orderId: 'o-1' } }));
        expect(beacon).not.toHaveBeenCalled();
    });

    it('keeps only the newest of overlapping element mounts listening', async () => {
        const island = await loadIsland();
        const el = islandElement();
        const beacon = vi.fn();
        await Promise.all([
            island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon }),
            island.mount(el, { Config: { WidgetSlug: 'summit-2027' }, EmitBeacon: beacon }),
        ]);
        const checkouts = el.querySelectorAll('mj-orders-checkout');
        expect(checkouts).toHaveLength(1);
        checkouts[0].dispatchEvent(new FocusEvent('focusin', { bubbles: true }));
        checkouts[0].dispatchEvent(new CustomEvent('checkout-complete', { detail: { orderId: 'o-1' } }));
        expect(beacon.mock.calls.map(([type]) => type)).toEqual(['Checkout Start', 'Checkout Complete']);
    });
});

describe('metadata/page-widget-types', () => {
    const repoRoot = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../../..');
    const dir = path.join(repoRoot, 'metadata', 'page-widget-types');

    it('syncs only the mj-orders-checkout row of MJ: Page Widget Types, and is in directoryOrder', () => {
        const sync = JSON.parse(readFileSync(path.join(dir, '.mj-sync.json'), 'utf8'));
        expect(sync).toEqual({
            entity: 'MJ: Page Widget Types',
            filePattern: '**/.*.json',
            ignoreFiles: ['.mj-sync.json'],
            pull: { filter: "Code = 'mj-orders-checkout'" },
        });
        const root = JSON.parse(readFileSync(path.join(repoRoot, 'metadata', '.mj-sync.json'), 'utf8'));
        expect(root.directoryOrder).toContain('page-widget-types');
    });

    it('declares the checkout widget type with the island path the edge serves and the package that registers its config driver', () => {
        const records = JSON.parse(readFileSync(path.join(dir, '.mj-orders-checkout-widget.json'), 'utf8'));
        expect(Array.isArray(records)).toBe(true);
        expect(records).toHaveLength(1);
        const [record] = records;
        expect(record.primaryKey).toEqual({ ID: '1E95F806-3F59-4D49-8DB2-BE0CE720F020' });
        const f = record.fields;
        expect(f).toMatchObject({
            Code: 'mj-orders-checkout',
            DisplayName: 'Orders Checkout',
            Category: 'conversion',
            Icon: 'fa-solid fa-cart-shopping',
            IslandKind: 'checkout',
            IslandScriptPath: '/checkout/page-island.js',
            CustomElementTag: 'mj-orders-checkout',
            ConfigDriverClass: 'MJOrdersCheckoutPageWidgetConfig',
            ConversionEventType: 'Checkout Complete',
            Aliases: 'OrdersCheckout,CheckoutWidget,MJCheckout',
            Status: 'Active',
        });
        const angularPkg = JSON.parse(readFileSync(path.join(repoRoot, 'packages', 'Angular', 'package.json'), 'utf8'));
        expect(f.PackageName).toBe(angularPkg.name);
        const manifest = readFileSync(path.join(repoRoot, 'mj-app.json'), 'utf8');
        expect(manifest).toContain(`"${angularPkg.name}"`);
        const configSource = path.join(repoRoot, 'packages', 'Angular', 'src', 'lib', 'page-widgets', 'orders-checkout-page-widget-config.component.ts');
        expect(existsSync(configSource)).toBe(true);
        expect(readFileSync(configSource, 'utf8')).toContain(`'${f.ConfigDriverClass}'`);
    });

    it('carries a PropsSchemaJSON in MJ BlockPropSchema shape and defaults that satisfy it', () => {
        const [record] = JSON.parse(readFileSync(path.join(dir, '.mj-orders-checkout-widget.json'), 'utf8'));
        const f = record.fields;
        const schema = JSON.parse(f.PropsSchemaJSON) as Record<string, Record<string, string | number | boolean>>;
        expect(Object.keys(schema)).toEqual(['WidgetSlug', 'Headline', 'Subheadline', 'ButtonLabel', 'CompactMode', 'CheckoutRootPath']);
        const allowedKeys = new Set(['Kind', 'Label', 'Description', 'Required', 'MaxLength', 'Default']);
        const kinds = new Set(['string', 'text', 'html', 'url', 'image-url', 'number', 'boolean', 'enum', 'string-list', 'object-list', 'json']);
        for (const [name, prop] of Object.entries(schema)) {
            for (const key of Object.keys(prop)) expect(allowedKeys.has(key), `${name}.${key}`).toBe(true);
            expect(kinds.has(String(prop.Kind)), name).toBe(true);
            expect(typeof prop.Label).toBe('string');
        }
        expect(schema.WidgetSlug).toEqual({ Kind: 'string', Label: 'Checkout Widget Slug', Description: 'Published Checkout Widget distribution slug.', Required: true, MaxLength: 128 });
        expect(schema.Subheadline.Kind).toBe('text');
        expect(schema.CompactMode).toMatchObject({ Kind: 'boolean', Default: false });
        expect(schema.CheckoutRootPath).toMatchObject({ Kind: 'string', MaxLength: 128, Default: '/checkout' });
        expect(JSON.parse(f.DefaultPropsJSON)).toEqual({ Headline: '', CompactMode: false, CheckoutRootPath: '/checkout' });
    });
});
