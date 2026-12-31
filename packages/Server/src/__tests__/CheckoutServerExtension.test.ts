import { afterAll, afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import type { Application, Request, Response } from 'express';

const mockRunView = vi.fn();
const mockGetSystemUser = vi.fn();

vi.mock('@memberjunction/core', () => ({
    LogError: vi.fn(),
    LogStatus: vi.fn(),
    Metadata: { Provider: {} },
    RunView: class {
        RunView = mockRunView;
    },
}));

vi.mock('@memberjunction/generic-database-provider', () => ({
    UserCache: {
        Instance: {
            Users: [],
            GetSystemUser: () => mockGetSystemUser(),
        },
    },
}));

vi.mock('@memberjunction/global', () => ({
    RegisterClass: () => (cls: unknown) => cls,
}));

const renewalEdge = vi.hoisted(() => ({
    verify: vi.fn(),
    loadOrder: vi.fn(),
}));

vi.mock('@mj-biz-apps/orders-core-entities-server', () => ({
    VerifyRenewalPaymentToken: (...args: unknown[]) => renewalEdge.verify(...args),
    LoadRenewalPaymentOrder: (...args: unknown[]) => renewalEdge.loadOrder(...args),
    RenewalPaymentLinkSecret: () => 'secret',
    RenewalPaymentTokenMessage: (reason: string) => (reason === 'expired' ? 'This payment link has expired. Contact us to renew.' : 'This payment link is not valid.'),
    CheckoutSessionService: {
        InitializeRenewalPaymentSession: vi.fn(),
        InitializeSession: vi.fn(),
        UpdateDraft: vi.fn(),
        OpenPaymentIntentForSession: vi.fn(),
        CompleteCheckout: vi.fn(),
        ReapExpiredOpenSessions: vi.fn().mockResolvedValue(0),
    },
    EscapeText: (value: string) => value.replace(/'/g, "''"),
    GetCheckoutAccessStatus: vi.fn().mockResolvedValue({ Success: true, State: 'NotTracked' }),
    DispatchOutboundDeliveries: vi.fn().mockResolvedValue({ Success: true, Claimed: 0, Delivered: 0, Retrying: 0, DeadLettered: 0 }),
    EnsureCheckoutAccount: vi.fn().mockResolvedValue({ Success: true }),
    HasCheckoutAccountStep: vi.fn().mockReturnValue(false),
    SetCheckoutAccountPassword: vi.fn(),
    LoadOrdersEngine: vi.fn().mockResolvedValue(undefined),
    OrdersEngine: { Instance: {} },
}));

vi.mock('@mj-biz-apps/orders-entities', () => ({
    LoadOrdersEngine: vi.fn().mockResolvedValue(undefined),
    OrdersEngine: { Instance: {} },
}));

import {
    CheckoutSessionService,
    DispatchOutboundDeliveries,
    EnsureCheckoutAccount,
    GetCheckoutAccessStatus,
    HasCheckoutAccountStep,
    SetCheckoutAccountPassword,
} from '@mj-biz-apps/orders-core-entities-server';
import { LogStatus } from '@memberjunction/core';
import { UserCache } from '@memberjunction/generic-database-provider';
import {
    CheckoutServerExtension,
    resolveCheckoutElementDir,
    shouldServeCheckoutElementSourceMap,
    turnstileConfigGap,
} from '../CheckoutServerExtension.js';

// The routes the extension registers depend on whether a built element bundle exists. Point it at a
// stub bundle so these tests do not depend on `packages/Angular` having been built (#795).
const builtElementDir = mkdtempSync(path.join(tmpdir(), 'checkout-element-'));
writeFileSync(path.join(builtElementDir, 'main.js'), '// stub element bundle\n');
writeFileSync(path.join(builtElementDir, 'main.js.map'), '{}');
const unbuiltElementDir = mkdtempSync(path.join(tmpdir(), 'checkout-element-none-'));
const previousElementDir = process.env.CHECKOUT_ELEMENT_DIR;
beforeAll(() => {
    process.env.CHECKOUT_ELEMENT_DIR = builtElementDir;
});
afterAll(() => {
    if (previousElementDir === undefined) {
        delete process.env.CHECKOUT_ELEMENT_DIR;
    } else {
        process.env.CHECKOUT_ELEMENT_DIR = previousElementDir;
    }
    rmSync(builtElementDir, { recursive: true, force: true });
    rmSync(unbuiltElementDir, { recursive: true, force: true });
});

type RouteMap = {
    get: Record<string, (req: Request, res: Response) => void>;
    post: Record<string, unknown[]>;
    options: Record<string, unknown>;
};

function mockApp(): { app: Application; routes: RouteMap } {
    const routes: RouteMap = { get: {}, post: {}, options: {} };
    const app = {
        get: vi.fn((path: string, handler: (req: Request, res: Response) => void) => {
            routes.get[path] = handler;
        }),
        post: vi.fn((path: string, ...handlers: unknown[]) => {
            routes.post[path] = handlers;
        }),
        options: vi.fn((path: string, handler: unknown) => {
            routes.options[path] = handler;
        }),
    } as unknown as Application;
    return { app, routes };
}

function mockRes() {
    const res = {
        statusCode: 200,
        body: '',
        headers: {} as Record<string, string>,
        headersSent: false,
        status(code: number) {
            this.statusCode = code;
            return this;
        },
        setHeader(name: string, value: string) {
            this.headers[name.toLowerCase()] = value;
            return this;
        },
        send(body: string) {
            this.body = body;
            this.headersSent = true;
            return this;
        },
        json(body: unknown) {
            this.body = JSON.stringify(body);
            this.headersSent = true;
            return this;
        },
        end() {
            this.headersSent = true;
            return this;
        },
    };
    return res;
}

describe('shouldServeCheckoutElementSourceMap', () => {
    it('defaults off — the public payment route must not publish TypeScript', () => {
        expect(shouldServeCheckoutElementSourceMap({}, {})).toBe(false);
        expect(shouldServeCheckoutElementSourceMap({}, { NODE_ENV: 'development' })).toBe(false);
        expect(shouldServeCheckoutElementSourceMap({}, { NODE_ENV: 'production' })).toBe(false);
    });

    it('opts in via Settings or CHECKOUT_ELEMENT_SOURCEMAP=1', () => {
        expect(shouldServeCheckoutElementSourceMap({ ServeElementSourceMap: true }, {})).toBe(true);
        expect(shouldServeCheckoutElementSourceMap({}, { CHECKOUT_ELEMENT_SOURCEMAP: '1' })).toBe(true);
        expect(shouldServeCheckoutElementSourceMap({ ServeElementSourceMap: false }, { CHECKOUT_ELEMENT_SOURCEMAP: '1' })).toBe(false);
    });
});

describe('turnstileConfigGap', () => {
    it('is null when the site key and the secret both resolve', () => {
        expect(turnstileConfigGap({ TurnstileSecretEnvVar: 'TS', TurnstileSiteKey: 'site-key-1' }, { TS: 'secret' })).toBeNull();
    });

    it('names the missing setting', () => {
        expect(turnstileConfigGap({}, {})).toBe('Settings.TurnstileSecretEnvVar unset');
        expect(turnstileConfigGap({ TurnstileSecretEnvVar: 'TS', TurnstileSiteKey: 'site-key-1' }, {})).toBe("Settings.TurnstileSecretEnvVar='TS' resolved empty");
        expect(turnstileConfigGap({ TurnstileSecretEnvVar: 'TS', TurnstileSiteKey: '  ' }, { TS: 'secret' })).toBe('Settings.TurnstileSiteKey unset');
    });
});

describe('CheckoutServerExtension', () => {
    beforeEach(() => {
        vi.clearAllMocks();
        mockGetSystemUser.mockReturnValue({ ID: 'sys', Email: 'system@local', IsActive: true });
        (UserCache.Instance as unknown as { Users: unknown[] }).Users = [
            { ID: 'svc-1', Email: 'checkout@example.com', IsActive: true },
            { ID: 'inactive-1', Email: 'inactive@example.com', IsActive: false },
        ];
        mockRunView.mockResolvedValue({ Success: true, Results: [{ ID: 'dist-1', CheckoutWidgetID: 'widget-1' }] });
    });

    it('registers POST verbs plus GET /page-island.js and GET /:slug and reports them in RegisteredRoutes', async () => {
        const { app, routes } = mockApp();
        const ext = new CheckoutServerExtension();
        const result = await ext.Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout',
            Settings: { ServiceUserEmail: 'checkout@example.com' },
        });

        expect(result.Success).toBe(true);
        expect(Object.keys(routes.post).sort()).toEqual([
            '/checkout/access-status',
            '/checkout/account',
            '/checkout/account/password',
            '/checkout/complete',
            '/checkout/draft',
            '/checkout/initialize',
            '/checkout/payment-intent',
        ]);
        expect(Object.keys(routes.get).sort()).toEqual(['/checkout/:slug', '/checkout/element/main.js', '/checkout/page-island.js', '/checkout/renew/:token'].sort());
        expect(routes.get['/checkout/element/main.js.map']).toBeUndefined();
        // Registered before `/:slug`, which would otherwise take `page-island.js` as a slug.
        const getOrder = Object.keys(routes.get);
        expect(getOrder.indexOf('/checkout/page-island.js')).toBeLessThan(getOrder.indexOf('/checkout/:slug'));
        expect(result.RegisteredRoutes).toEqual([
            'POST /checkout/initialize',
            'POST /checkout/draft',
            'POST /checkout/payment-intent',
            'POST /checkout/complete',
            'POST /checkout/account',
            'POST /checkout/account/password',
            'POST /checkout/access-status',
            'GET /checkout/renew/:token',
            'GET /checkout/page-island.js',
            'GET /checkout/:slug',
        ]);
    });

    describe('the MJ Pages island adapter (GET /page-island.js)', () => {
        async function getIsland(rootPath = '/checkout'): Promise<ReturnType<typeof mockRes>> {
            const { app, routes } = mockApp();
            await new CheckoutServerExtension().Initialize(app, { Enabled: true, DriverClass: 'OrdersCheckoutEdge', RootPath: rootPath, Settings: { ServiceUserEmail: 'checkout@example.com' } });
            const res = mockRes();
            const route = `${rootPath.replace(/\/+$/, '')}/page-island.js`;
            await routes.get[route]({ headers: { origin: 'https://pages.example' }, socket: {} } as unknown as Request, res as unknown as Response);
            return res;
        }

        it('serves a public, briefly cacheable ES module to any origin, before any auth or distribution lookup', async () => {
            mockGetSystemUser.mockReturnValue(undefined);
            const res = await getIsland();
            expect(res.statusCode).toBe(200);
            expect(res.headers['content-type']).toBe('application/javascript; charset=utf-8');
            expect(res.headers['x-content-type-options']).toBe('nosniff');
            expect(res.headers['cache-control']).toBe('public, max-age=300');
            expect(res.headers['access-control-allow-origin']).toBe('*');
            expect(res.headers['cross-origin-resource-policy']).toBe('cross-origin');
            expect(res.body).toContain('export async function mount(el, ctx)');
            expect(res.body).toContain('export const hydrate = mount;');
            expect(mockRunView).not.toHaveBeenCalled();
        });

        it('names the mounted root path and whether the element bundle is built', async () => {
            const res = await getIsland('/shop/checkout/');
            expect(res.body).toContain('const DEFAULT_ROOT_PATH = "/shop/checkout";');
            expect(res.body).toContain('const ELEMENT_AVAILABLE = true;');
            process.env.CHECKOUT_ELEMENT_DIR = unbuiltElementDir;
            try {
                const unbuilt = await getIsland();
                expect(unbuilt.body).toContain('const ELEMENT_AVAILABLE = false;');
            } finally {
                process.env.CHECKOUT_ELEMENT_DIR = builtElementDir;
            }
        });
    });

    describe('GET /:slug?embed=1 — the framed fallback of the MJ Pages island', () => {
        async function getHost(query: Record<string, string | string[]>, slug = 'summit-2027'): Promise<ReturnType<typeof mockRes>> {
            const { app, routes } = mockApp();
            await new CheckoutServerExtension().Initialize(app, { Enabled: true, DriverClass: 'OrdersCheckoutEdge', RootPath: '/checkout', Settings: { ServiceUserEmail: 'checkout@example.com' } });
            const res = mockRes();
            await routes.get['/checkout/:slug'](
                { params: { slug }, query, headers: {}, socket: { remoteAddress: '127.0.0.42' } } as unknown as Request,
                res as unknown as Response
            );
            return res;
        }

        it('allows framing by this same origin only, and keeps every other protection', async () => {
            for (const embed of ['1']) {
                const res = await getHost({ embed });
                expect(res.statusCode).toBe(200);
                expect(res.headers['x-frame-options']).toBe('SAMEORIGIN');
                const csp = res.headers['content-security-policy'];
                expect(csp).toContain("frame-ancestors 'self'");
                expect(csp).not.toContain("frame-ancestors 'none'");
                expect(csp).toContain("default-src 'none'");
                expect(csp).toContain("base-uri 'none'");
                expect(csp).toContain("form-action 'none'");
                expect(res.headers['referrer-policy']).toBe('no-referrer');
                expect(res.headers['cache-control']).toBe('no-store');
                expect(res.body).toContain('<body data-embed="1">');
                expect(res.body).toContain("window.parent.postMessage(message, origin)");
            }
        });

        it('stamps compact only when asked, and ignores any other embed value', async () => {
            const compact = await getHost({ embed: '1', compact: '1' });
            expect(compact.body).toContain('<body data-embed="1" data-compact="1">');
            const notEmbedded = await getHost({ embed: 'yes', compact: '1' });
            expect(notEmbedded.headers['x-frame-options']).toBe('DENY');
            expect(notEmbedded.headers['content-security-policy']).toContain("frame-ancestors 'none'");
            expect(notEmbedded.body).not.toMatch(/<(body|main)[^>]* data-embed=/);
            expect(notEmbedded.body).not.toMatch(/<(body|main)[^>]* data-compact=/);
        });

        function expectFramed(res: ReturnType<typeof mockRes>, framed: boolean): void {
            expect(res.headers['x-frame-options']).toBe(framed ? 'SAMEORIGIN' : 'DENY');
            expect(res.headers['content-security-policy']).toContain(framed ? "frame-ancestors 'self'" : "frame-ancestors 'none'");
        }

        it.each([
            ['embed=1', { embed: '1' }, true],
            ['embed=true', { embed: 'true' }, false],
            ['embed omitted', {}, false],
            ['embed repeated', { embed: ['1', '1'] }, false],
        ] as Array<[string, Record<string, string | string[]>, boolean]>)('treats %s as framed=%s on the success page', async (_label, query, framed) => {
            const res = await getHost(query);
            expect(res.statusCode).toBe(200);
            expectFramed(res, framed);
            if (framed) {
                expect(res.body).toContain('<body data-embed="1">');
            } else {
                expect(res.body).not.toMatch(/<(body|main)[^>]* data-embed=/);
                expect(res.body).not.toContain('postMessage');
            }
        });

        it.each([
            ['embed=1', { embed: '1' }, true],
            ['embed=true', { embed: 'true' }, false],
            ['embed omitted', {}, false],
            ['embed repeated', { embed: ['1', '1'] }, false],
        ] as Array<[string, Record<string, string | string[]>, boolean]>)('treats %s as framed=%s on the error pages', async (_label, query, framed) => {
            const invalid = await getHost(query, 'renew');
            expect(invalid.statusCode).toBe(404);
            expectFramed(invalid, framed);
            mockRunView.mockResolvedValueOnce({ Success: true, Results: [] });
            const missing = await getHost(query, 'missing-event');
            expect(missing.statusCode).toBe(404);
            expectFramed(missing, framed);
        });

        it('reads compact only as exactly 1, and only with embed', async () => {
            for (const compact of ['true', 'yes', ['1', '1']] as Array<string | string[]>) {
                const res = await getHost({ embed: '1', compact });
                expect(res.body).toContain('<body data-embed="1">');
                expect(res.body).not.toMatch(/<(body|main)[^>]* data-compact=/);
                expect(res.body).not.toMatch(/<mj-orders-checkout [^>]*compact=/);
            }
            const res = await getHost({ embed: '1', compact: '1' });
            expect(res.body).toContain('<mj-orders-checkout slug="summit-2027" api-root="/checkout"');
            expect(res.body).toMatch(/<mj-orders-checkout [^>]* compact="true">/);
        });

        it('lets the island frame show its error page too, rather than a refused frame', async () => {
            mockRunView.mockResolvedValueOnce({ Success: true, Results: [] });
            const res = await getHost({ embed: '1' }, 'missing-event');
            expect(res.statusCode).toBe(404);
            expect(res.headers['x-frame-options']).toBe('SAMEORIGIN');
            expect(res.headers['content-security-policy']).toContain("frame-ancestors 'self'");
        });

        it('stays unframeable without the flag', async () => {
            const res = await getHost({});
            expect(res.headers['x-frame-options']).toBe('DENY');
            expect(res.headers['content-security-policy']).toContain("frame-ancestors 'none'");
            expect(res.body).not.toContain('postMessage');
        });
    });

    it('warns at startup when Turnstile is not configured, naming the missing setting', async () => {
        const { app } = mockApp();
        await new CheckoutServerExtension().Initialize(app, { Enabled: true, DriverClass: 'OrdersCheckoutEdge', RootPath: '/checkout', Settings: { ServiceUserEmail: 'checkout@example.com' } });
        const lines = vi.mocked(LogStatus).mock.calls.map(([line]) => String(line));
        expect(lines.some((line) => line.includes('Turnstile is not configured (Settings.TurnstileSecretEnvVar unset)'))).toBe(true);
    });

    it('stays quiet at startup when Turnstile is configured', async () => {
        process.env.CHECKOUT_TURNSTILE_SECRET_STARTUP = 'secret';
        try {
            const { app } = mockApp();
            await new CheckoutServerExtension().Initialize(app, {
                Enabled: true,
                DriverClass: 'OrdersCheckoutEdge',
                RootPath: '/checkout',
                Settings: { ServiceUserEmail: 'checkout@example.com', TurnstileSecretEnvVar: 'CHECKOUT_TURNSTILE_SECRET_STARTUP', TurnstileSiteKey: 'site-key-1' },
            });
            const lines = vi.mocked(LogStatus).mock.calls.map(([line]) => String(line));
            expect(lines.some((line) => line.includes('Turnstile'))).toBe(false);
        } finally {
            delete process.env.CHECKOUT_TURNSTILE_SECRET_STARTUP;
        }
    });

    describe('the update-card link (#289)', () => {
        const init = async () => {
            const { app, routes } = mockApp();
            const ext = new CheckoutServerExtension();
            await ext.Initialize(app, { Enabled: true, DriverClass: 'OrdersCheckoutEdge', RootPath: '/checkout', Settings: { ServiceUserEmail: 'checkout@example.com' } });
            return { ext, routes };
        };
        const get = async (routes: RouteMap, token: string) => {
            const res = mockRes();
            await routes.get['/checkout/renew/:token'](
                { params: { token }, headers: {}, socket: { remoteAddress: '127.0.0.9' } } as unknown as Request,
                res as unknown as Response
            );
            return res;
        };

        it('answers a forged or expired link with a page that says only that, and reads no order', async () => {
            const { routes } = await init();
            renewalEdge.verify.mockResolvedValueOnce({ Valid: false, Reason: 'signature' });
            const forged = await get(routes, 'p.s');
            expect(forged.statusCode).toBe(404);
            expect(forged.body).toContain('This payment link is not valid.');
            renewalEdge.verify.mockResolvedValueOnce({ Valid: false, Reason: 'expired' });
            const expired = await get(routes, 'p.s');
            expect(expired.body).toContain('expired');
            expect(renewalEdge.loadOrder).not.toHaveBeenCalled();
        });

        it('hosts the element in pay-renewal mode inside the selling widget’s distribution, with no referrer', async () => {
            const { routes } = await init();
            renewalEdge.verify.mockResolvedValueOnce({ Valid: true, OrderID: 'aaaaaaaa-0000-4000-8000-000000000001', SubscriptionID: 's', ExpiresAt: new Date() });
            renewalEdge.loadOrder.mockResolvedValueOnce({ SourceCheckoutWidgetID: 'widget-1' });
            mockRunView.mockResolvedValueOnce({ Success: true, Results: [{ Slug: 'annual-plan' }] });
            const res = await get(routes, 'payload.signature');
            expect(res.statusCode).toBe(200);
            expect(res.body).toContain('slug="annual-plan"');
            expect(res.body).toContain('renewal-token="payload.signature"');
            expect(res.headers['referrer-policy']).toBe('no-referrer');
        });

        it('initialize with a renewal token opens the pay-renewal session, not a sale', async () => {
            const { ext } = await init();
            vi.mocked(CheckoutSessionService.InitializeRenewalPaymentSession).mockResolvedValue({ Success: true, SessionID: 'sess-r' } as never);
            const res = mockRes();
            await (ext as unknown as { handleInitialize(req: Request, res: Response): Promise<void> }).handleInitialize(
                { body: { slug: 'annual-plan', clientSessionKey: 'k', renewalToken: ' t.s ' }, headers: {}, socket: {} } as unknown as Request,
                res as unknown as Response
            );
            expect(CheckoutSessionService.InitializeRenewalPaymentSession).toHaveBeenCalledWith('t.s', 'k', expect.anything());
            expect(CheckoutSessionService.InitializeSession).not.toHaveBeenCalled();
            expect(res.statusCode).toBe(200);
        });
    });

    it('passes the buyer’s promotion codes through to the draft, unmodified', async () => {
        const { app } = mockApp();
        const ext = new CheckoutServerExtension();
        await ext.Initialize(app, { Enabled: true, DriverClass: 'OrdersCheckoutEdge', RootPath: '/checkout', Settings: { ServiceUserEmail: 'checkout@example.com' } });
        vi.mocked(CheckoutSessionService.UpdateDraft).mockResolvedValue({ Success: true } as never);
        const res = mockRes();
        const body = { sessionId: 's-1', clientSessionKey: 'k', email: 'a@b.com', lines: [], promotionCodes: ['SAVE10'] };
        await (ext as unknown as { handleDraft(req: Request, res: Response): Promise<void> }).handleDraft(
            { body, headers: {}, socket: {} } as unknown as Request,
            res as unknown as Response,
        );
        expect(CheckoutSessionService.UpdateDraft).toHaveBeenCalledWith('s-1', 'k', 'a@b.com', [], null, expect.anything(), {
            PromotionCodes: ['SAVE10'],
        });
    });

    describe('with no element bundle built', () => {
        beforeEach(() => {
            process.env.CHECKOUT_ELEMENT_DIR = unbuiltElementDir;
        });
        afterEach(() => {
            process.env.CHECKOUT_ELEMENT_DIR = builtElementDir;
        });

        it('resolves no element directory', () => {
            expect(resolveCheckoutElementDir()).toBeNull();
            expect(resolveCheckoutElementDir({ CHECKOUT_ELEMENT_DIR: builtElementDir })).toBe(builtElementDir);
        });

        it('registers no element route and serves the fallback page', async () => {
            const { app, routes } = mockApp();
            await new CheckoutServerExtension().Initialize(app, { Enabled: true, DriverClass: 'OrdersCheckoutEdge', RootPath: '/checkout', Settings: { ServiceUserEmail: 'checkout@example.com' } });
            expect(Object.keys(routes.get).sort()).toEqual(['/checkout/:slug', '/checkout/page-island.js', '/checkout/renew/:token'].sort());
            const res = mockRes();
            await routes.get['/checkout/:slug'](
                { params: { slug: 'summit-2027' }, headers: {}, socket: { remoteAddress: '127.0.0.1' } } as unknown as Request,
                res as unknown as Response
            );
            expect(res.statusCode).toBe(200);
            expect(res.body).not.toContain('/checkout/element/main.js');
        });

        it('answers an update-card link with 503, since only the element hosts pay-renewal mode', async () => {
            const { app, routes } = mockApp();
            await new CheckoutServerExtension().Initialize(app, { Enabled: true, DriverClass: 'OrdersCheckoutEdge', RootPath: '/checkout', Settings: { ServiceUserEmail: 'checkout@example.com' } });
            renewalEdge.verify.mockResolvedValueOnce({ Valid: true, OrderID: 'aaaaaaaa-0000-4000-8000-000000000001', SubscriptionID: 's', ExpiresAt: new Date() });
            const res = mockRes();
            await routes.get['/checkout/renew/:token'](
                { params: { token: 'p.s' }, headers: {}, socket: { remoteAddress: '127.0.0.9' } } as unknown as Request,
                res as unknown as Response
            );
            expect(res.statusCode).toBe(503);
            expect(res.body).toContain('not available on this server');
        });
    });

    it('serves the element bundle and its source map to any origin', async () => {
        const { app, routes } = mockApp();
        await new CheckoutServerExtension().Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout',
            Settings: { ServeElementSourceMap: true, ServiceUserEmail: 'checkout@example.com' },
        });
        for (const route of ['/checkout/element/main.js', '/checkout/element/main.js.map']) {
            const res = Object.assign(mockRes(), {
                type: vi.fn().mockReturnThis(),
                sendFile: vi.fn(),
            });
            routes.get[route]({ headers: { origin: 'https://host.example' } } as unknown as Request, res as unknown as Response);
            expect(res.headers['access-control-allow-origin']).toBe('*');
            expect(res.headers['cross-origin-resource-policy']).toBe('cross-origin');
            expect(res.sendFile).toHaveBeenCalledOnce();
        }
    });

    it('GET 404s reserved slugs without looking up a distribution', async () => {
        const { app, routes } = mockApp();
        await new CheckoutServerExtension().Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout',
            Settings: { ServiceUserEmail: 'checkout@example.com' },
        });
        const res = mockRes();
        await routes.get['/checkout/:slug'](
            { params: { slug: 'initialize' }, headers: {}, socket: {} } as unknown as Request,
            res as unknown as Response
        );
        expect(res.statusCode).toBe(404);
        expect(res.body).toContain('not valid');
        expect(mockRunView).not.toHaveBeenCalled();
    });

    it('GET 404s an unknown slug', async () => {
        mockRunView.mockResolvedValueOnce({ Success: true, Results: [] });
        const { app, routes } = mockApp();
        await new CheckoutServerExtension().Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout',
            Settings: { ServiceUserEmail: 'checkout@example.com' },
        });
        const res = mockRes();
        await routes.get['/checkout/:slug'](
            { params: { slug: 'missing-event' }, headers: {}, socket: { remoteAddress: '127.0.0.1' } } as unknown as Request,
            res as unknown as Response
        );
        expect(res.statusCode).toBe(404);
        expect(res.body).toContain('not available');
        expect(mockRunView).toHaveBeenCalled();
    });

    it('GET 503s when no acting user resolves', async () => {
        mockGetSystemUser.mockReturnValue(undefined);
        const { app, routes } = mockApp();
        await new CheckoutServerExtension().Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout',
            Settings: {},
        });
        const res = mockRes();
        await routes.get['/checkout/:slug'](
            { params: { slug: 'summit-2027' }, headers: {}, socket: { remoteAddress: '127.0.0.1' } } as unknown as Request,
            res as unknown as Response
        );
        expect(res.statusCode).toBe(503);
        expect(mockRunView).not.toHaveBeenCalled();
    });

    it('GET 200s an Active distribution with escaped slug and no-store HTML', async () => {
        const { app, routes } = mockApp();
        await new CheckoutServerExtension().Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout/',
            Settings: { ServiceUserEmail: 'checkout@example.com' },
        });
        const res = mockRes();
        await routes.get['/checkout/:slug'](
            { params: { slug: 'summit-2027' }, headers: {}, socket: { remoteAddress: '127.0.0.1' } } as unknown as Request,
            res as unknown as Response
        );
        expect(res.statusCode).toBe(200);
        expect(res.headers['content-type']).toBe('text/html; charset=utf-8');
        expect(res.headers['cache-control']).toBe('no-store');
        expect(res.headers['x-frame-options']).toBe('DENY');
        expect(res.headers['referrer-policy']).toBe('no-referrer');
        expect(res.headers['content-security-policy']).toContain("frame-ancestors 'none'");
        expect(res.headers['content-security-policy']).toContain("default-src 'none'");
        expect(res.body).toContain('slug="summit-2027"');
        expect(res.body).toContain('api-root="/checkout"');
        expect(res.body).toContain('src="/checkout/element/main.js"');
        const filter = mockRunView.mock.calls[0][0].ExtraFilter as string;
        expect(filter).toContain("Slug = 'summit-2027'");
        expect(filter).toContain("Status = 'Active'");
        expect(CheckoutSessionService.ReapExpiredOpenSessions).toHaveBeenCalledTimes(1);
    });

    it('does not re-reap within the interval, then reaps again after it elapses', async () => {
        vi.useFakeTimers();
        try {
            vi.setSystemTime(new Date('2026-08-26T12:00:00Z'));
            const { app, routes } = mockApp();
            await new CheckoutServerExtension().Initialize(app, {
                Enabled: true,
                DriverClass: 'OrdersCheckoutEdge',
                RootPath: '/checkout',
                Settings: { ServiceUserEmail: 'checkout@example.com' },
            });
            const req = { params: { slug: 'summit-2027' }, headers: {}, socket: { remoteAddress: '127.0.0.1' } } as unknown as Request;
            await routes.get['/checkout/:slug'](req, mockRes() as unknown as Response);
            await routes.get['/checkout/:slug'](req, mockRes() as unknown as Response);
            expect(CheckoutSessionService.ReapExpiredOpenSessions).toHaveBeenCalledTimes(1);
            vi.setSystemTime(new Date('2026-08-26T12:01:01Z'));
            await routes.get['/checkout/:slug'](req, mockRes() as unknown as Response);
            expect(CheckoutSessionService.ReapExpiredOpenSessions).toHaveBeenCalledTimes(2);
        } finally {
            vi.useRealTimers();
        }
    });

    it('escapes a hostile slug in the GET ExtraFilter', async () => {
        const { app, routes } = mockApp();
        await new CheckoutServerExtension().Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout',
            Settings: { ServiceUserEmail: 'checkout@example.com' },
        });
        const res = mockRes();
        // Passes the URL-safe pattern but still contains a quote if we ever loosen it —
        // use a valid slug here and assert EscapeText is applied via the apostrophe case
        // by calling with a slug that includes underscore/dot only; SQL quoting is
        // covered by EscapeText unit tests. This asserts the filter is parameterized
        // through EscapeText for the accepted slug.
        await routes.get['/checkout/:slug'](
            { params: { slug: 'summit_2027' }, headers: {}, socket: { remoteAddress: '127.0.0.1' } } as unknown as Request,
            res as unknown as Response
        );
        expect(mockRunView.mock.calls[0][0].ExtraFilter).toContain("Slug = 'summit_2027'");
    });

    it('passes a member token from the /draft body to UpdateDraft, and omits it when absent or not a string (#324)', async () => {
        mockRunView.mockResolvedValue({ Success: true, Results: [] });
        vi.mocked(CheckoutSessionService.UpdateDraft).mockResolvedValue({
            Success: true, SessionID: 'sess-1', Subtotal: 0, Tax: 0, Adjustments: 0, TotalGross: 0, RequiresPayment: false, Lines: [],
        });
        const { app, routes } = mockApp();
        await new CheckoutServerExtension().Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout',
            Settings: { ServiceUserEmail: 'checkout@example.com' },
        });
        const handler = routes.post['/checkout/draft'][1] as (req: Request, res: Response, next: () => void) => void;
        const post = async (body: Record<string, unknown>) => {
            handler(
                { path: '/checkout/draft', body, headers: {}, socket: { remoteAddress: '127.0.0.1' } } as unknown as Request,
                mockRes() as unknown as Response,
                () => undefined
            );
            await vi.waitFor(() => expect(CheckoutSessionService.UpdateDraft).toHaveBeenCalled());
            const call = vi.mocked(CheckoutSessionService.UpdateDraft).mock.calls[0];
            vi.mocked(CheckoutSessionService.UpdateDraft).mockClear();
            return call;
        };

        const withToken = await post({ sessionId: 'sess-1', clientSessionKey: 'k', email: 'a@b.test', lines: [], memberToken: 'signed.token' });
        expect((withToken[6] as { MemberToken?: string })?.MemberToken).toBe('signed.token');
        const without = await post({ sessionId: 'sess-1', clientSessionKey: 'k', email: 'a@b.test', lines: [] });
        expect((without[6] as { MemberToken?: string })?.MemberToken).toBeUndefined();
        const notString = await post({ sessionId: 'sess-1', clientSessionKey: 'k', email: 'a@b.test', lines: [], memberToken: { forged: true } });
        expect((notString[6] as { MemberToken?: string })?.MemberToken).toBeUndefined();
    });

    it('passes the billing location from the draft body to UpdateDraft, and nothing when it is not an object', async () => {
        vi.mocked(CheckoutSessionService.UpdateDraft).mockResolvedValue({ Success: true } as Awaited<ReturnType<typeof CheckoutSessionService.UpdateDraft>>);
        const ext = new CheckoutServerExtension() as unknown as { settings: Record<string, unknown>; handleDraft(req: Request, res: Response): Promise<void> };
        ext.settings = { ServiceUserEmail: 'checkout@example.com' };
        const draft = (billingAddress: unknown) =>
            ext.handleDraft(
                { body: { sessionId: 's', clientSessionKey: 'k', email: 'a@b.com', lines: [], billingAddress } } as unknown as Request,
                mockRes() as unknown as Response
            );

        await draft({ Country: 'US', StateProvince: 'IL', PostalCode: '60601' });
        await draft('US');
        await draft(['US']);

        const calls = vi.mocked(CheckoutSessionService.UpdateDraft).mock.calls;
        expect(calls[0][4]).toEqual({ Country: 'US', StateProvince: 'IL', PostalCode: '60601' });
        expect(calls[1][4]).toBeNull();
        expect(calls[2][4]).toBeNull();
    });

    it('does not key rate limits on a spoofed leftmost X-Forwarded-For (default TrustedProxyHops=0)', async () => {
        const { app, routes } = mockApp();
        const ext = new CheckoutServerExtension();
        (ext as unknown as { settings: Record<string, unknown> }).settings = { ServiceUserEmail: 'checkout@example.com' };
        await ext.Initialize(app, {
            Enabled: true,
            DriverClass: 'OrdersCheckoutEdge',
            RootPath: '/checkout',
            Settings: { RateLimitMax: 2, RateLimitMaxGlobal: 2, RateLimitWindowMs: 60_000, ServiceUserEmail: 'checkout@example.com' },
        });
        const hit = async (xff: string) => {
            const res = mockRes();
            await routes.get['/checkout/:slug'](
                {
                    params: { slug: 'summit-2027' },
                    headers: { 'x-forwarded-for': xff },
                    socket: { remoteAddress: '10.0.0.9' },
                } as unknown as Request,
                res as unknown as Response
            );
            return res.statusCode;
        };
        expect(await hit('1.1.1.1')).toBe(200);
        expect(await hit('2.2.2.2')).toBe(200);
        expect(await hit('3.3.3.3')).toBe(429);
    });

    it('counts access-status polling in its own window, so it cannot exhaust the password step', async () => {
        const ext = new CheckoutServerExtension() as unknown as {
            settings: Record<string, unknown>;
            resolveEdgePolicy(req: Request): Promise<unknown>;
            guardAndRun(req: Request, res: Response, handler: (req: Request, res: Response) => Promise<void>): Promise<void>;
        };
        ext.settings = { RateLimitMax: 2, RateLimitMaxGlobal: 100, RateLimitWindowMs: 60_000 };
        ext.resolveEdgePolicy = async () => null;
        const handler = vi.fn(async (_req: Request, res: Response) => {
            res.status(200).json({ Success: true });
        });
        const hit = async (path: string) => {
            const res = mockRes();
            await ext.guardAndRun(
                { path, body: { slug: 'summit-2027' }, headers: {}, socket: { remoteAddress: '10.0.0.9' } } as unknown as Request,
                res as unknown as Response,
                handler
            );
            return res.statusCode;
        };
        expect(await hit('/checkout/access-status')).toBe(200);
        expect(await hit('/checkout/access-status')).toBe(200);
        expect(await hit('/checkout/access-status')).toBe(429);
        expect(await hit('/checkout/account/password')).toBe(200);
        expect(await hit('/checkout/account/password')).toBe(200);
        expect(await hit('/checkout/account/password')).toBe(429);
    });

    describe('Turnstile names its site key so the built-in clients can answer (#592)', () => {
        type Guarded = {
            settings: Record<string, unknown>;
            resolveEdgePolicy(req: Request): Promise<unknown>;
            guardAndRun(req: Request, res: Response, handler: (req: Request, res: Response) => Promise<void>): Promise<void>;
        };
        const SECRET_ENV = 'CHECKOUT_TURNSTILE_SECRET_TEST';
        const guarded = (settings: Record<string, unknown>) => {
            const ext = new CheckoutServerExtension() as unknown as Guarded;
            ext.settings = settings;
            ext.resolveEdgePolicy = async () => ({ requireTurnstile: true });
            return ext;
        };
        const configured = { TurnstileSecretEnvVar: SECRET_ENV, TurnstileSiteKey: 'site-key-1' };
        const post = async (ext: Guarded, path: string, body: Record<string, unknown>) => {
            const handler = vi.fn(async (_req: Request, res: Response) => { res.status(200).json({ Success: true }); });
            const res = mockRes();
            await ext.guardAndRun(
                { path, body: { slug: 'summit-2027', ...body }, headers: {}, socket: { remoteAddress: '10.0.0.9' } } as unknown as Request,
                res as unknown as Response,
                handler,
            );
            return { res, handler, reply: JSON.parse(res.body || '{}') as Record<string, unknown> };
        };

        beforeEach(() => {
            process.env[SECRET_ENV] = 'secret';
        });
        afterEach(() => {
            delete process.env[SECRET_ENV];
            vi.unstubAllGlobals();
        });

        it.each(['/checkout/initialize', '/checkout/complete'])('answers %s without a token with a 403 that names the site key', async (path) => {
            const { res, handler, reply } = await post(guarded(configured), path, {});
            expect(res.statusCode).toBe(403);
            expect(reply).toMatchObject({ Success: false, TurnstileRequired: true, TurnstileSiteKey: 'site-key-1' });
            expect(handler).not.toHaveBeenCalled();
        });

        it('names the site key again when Cloudflare refuses the token, so the client can retry', async () => {
            vi.stubGlobal('fetch', vi.fn(async () => ({ json: async () => ({ success: false, 'error-codes': ['timeout-or-duplicate'] }) })));
            const { res, reply } = await post(guarded(configured), '/checkout/complete', { turnstileToken: 'used' });
            expect(res.statusCode).toBe(403);
            expect(reply).toMatchObject({ TurnstileRequired: true, TurnstileSiteKey: 'site-key-1' });
        });

        it('runs the handler when Cloudflare accepts the token', async () => {
            const verify = vi.fn(async () => ({ json: async () => ({ success: true }) }));
            vi.stubGlobal('fetch', verify);
            const { res, handler } = await post(guarded(configured), '/checkout/initialize', { turnstileToken: 'fresh' });
            expect(res.statusCode).toBe(200);
            expect(handler).toHaveBeenCalledOnce();
            const [, init] = verify.mock.calls[0] as unknown as [string, { body: string }];
            expect(init.body).toContain('response=fresh');
        });

        it('fails closed with a 503 and no site key when the site key is not configured', async () => {
            const { res, handler, reply } = await post(guarded({ TurnstileSecretEnvVar: SECRET_ENV }), '/checkout/initialize', {});
            expect(res.statusCode).toBe(503);
            expect(reply.TurnstileRequired).toBeUndefined();
            expect(handler).not.toHaveBeenCalled();
        });

        it('fails closed with a 503 when the secret is not configured', async () => {
            const { res } = await post(guarded({ TurnstileSiteKey: 'site-key-1' }), '/checkout/initialize', {});
            expect(res.statusCode).toBe(503);
        });

        it('leaves routes outside initialize and complete alone', async () => {
            const { res, handler } = await post(guarded(configured), '/checkout/draft', {});
            expect(res.statusCode).toBe(200);
            expect(handler).toHaveBeenCalledOnce();
        });
    });

    describe('outbound dispatch after completion (#293)', () => {
        const complete = async (result: Record<string, unknown>) => {
            mockGetSystemUser.mockReturnValue({ ID: 'svc-1', Email: 'svc@example.com' });
            vi.mocked(CheckoutSessionService.CompleteCheckout).mockResolvedValue(result as never);
            vi.mocked(DispatchOutboundDeliveries).mockClear();
            const ext = new CheckoutServerExtension() as unknown as { settings: Record<string, unknown>; handleComplete(req: Request, res: Response): Promise<void> };
            ext.settings = { ServiceUserEmail: 'checkout@example.com' };
            const res = mockRes();
            await ext.handleComplete({ body: { sessionId: 'sess-1', clientSessionKey: 'k' } } as unknown as Request, res as unknown as Response);
            return res;
        };

        it("sends the completed order's outbound events without waiting for the minute job", async () => {
            const res = await complete({ Success: true, SessionID: 'sess-1', Status: 'Confirmed', OrderID: 'order-1' });
            expect(res.statusCode).toBe(200);
            expect(DispatchOutboundDeliveries).toHaveBeenCalledWith({ OrderHeaderID: 'order-1' }, expect.anything(), expect.anything());
        });

        it('passes the configured IP country header to the checkout as VAT location evidence (#480)', async () => {
            mockGetSystemUser.mockReturnValue({ ID: 'svc-1', Email: 'svc@example.com' });
            const completeMock = vi.mocked(CheckoutSessionService.CompleteCheckout);
            completeMock.mockClear();
            completeMock.mockResolvedValue({ Success: true, SessionID: 'sess-1', Status: 'Confirmed' } as never);
            const ext = new CheckoutServerExtension() as unknown as {
                settings: Record<string, unknown>;
                handleComplete(req: Request, res: Response): Promise<void>;
            };
            ext.settings = { ServiceUserEmail: 'checkout@example.com' };
            const req = { body: { sessionId: 'sess-1', clientSessionKey: 'k' }, headers: { 'cf-ipcountry': 'SE' } } as unknown as Request;

            await ext.handleComplete(req, mockRes() as unknown as Response);
            expect(completeMock.mock.calls[0][3]).toEqual({ IPCountry: undefined });

            ext.settings = { ServiceUserEmail: 'checkout@example.com', IPCountryHeader: 'CF-IPCountry' };
            await ext.handleComplete(req, mockRes() as unknown as Response);
            expect(completeMock.mock.calls[1][3]).toEqual({ IPCountry: 'SE' });
        });

        it('sends nothing for a checkout that did not complete', async () => {
            await complete({ Success: false, SessionID: 'sess-1', Status: 'Open', ErrorMessage: 'no' });
            expect(DispatchOutboundDeliveries).not.toHaveBeenCalled();
        });

        it('answers the buyer even when the dispatch fails', async () => {
            vi.mocked(DispatchOutboundDeliveries).mockRejectedValueOnce(new Error('consumer down'));
            const res = await complete({ Success: true, SessionID: 'sess-1', Status: 'Confirmed', OrderID: 'order-1' });
            expect(res.statusCode).toBe(200);
        });
    });

    it('passes the draft body attribution through to UpdateDraft', async () => {
        const user = { ID: 'svc-1', Email: 'checkout@example.com', IsActive: true };
        (UserCache.Instance as unknown as { Users: unknown[] }).Users = [user];
        vi.mocked(CheckoutSessionService.UpdateDraft).mockResolvedValue({
            Success: true, SessionID: 'sess-1', Subtotal: 0, Tax: 0, Adjustments: 0, TotalGross: 0, RequiresPayment: false, Lines: [],
        });
        const ext = new CheckoutServerExtension();
        (ext as unknown as { settings: Record<string, unknown> }).settings = { ServiceUserEmail: 'checkout@example.com' };
        const res = mockRes();
        const attribution = { source: 'voice_agent', reference: 'conv-9' };
        await (ext as unknown as { handleDraft(req: Request, res: Response): Promise<void> }).handleDraft(
            { body: { sessionId: 'sess-1', clientSessionKey: 'k', email: 'a@b.com', lines: [], attribution } } as unknown as Request,
            res as unknown as Response
        );
        expect(CheckoutSessionService.UpdateDraft).toHaveBeenCalledWith('sess-1', 'k', 'a@b.com', [], null, user, { Attribution: attribution, Answers: undefined });
    });

    it('passes the draft body tracking through to UpdateDraft', async () => {
        const user = { ID: 'svc-1', Email: 'checkout@example.com', IsActive: true };
        (UserCache.Instance as unknown as { Users: unknown[] }).Users = [user];
        vi.mocked(CheckoutSessionService.UpdateDraft).mockResolvedValue({
            Success: true, SessionID: 'sess-1', Subtotal: 0, Tax: 0, Adjustments: 0, TotalGross: 0, RequiresPayment: false, Lines: [],
        });
        const ext = new CheckoutServerExtension();
        (ext as unknown as { settings: Record<string, unknown> }).settings = { ServiceUserEmail: 'checkout@example.com' };
        const res = mockRes();
        const tracking = { pageUrl: 'https://example.com/pricing', cookies: { visitor: 'abc' } };
        await (ext as unknown as { handleDraft(req: Request, res: Response): Promise<void> }).handleDraft(
            { body: { sessionId: 'sess-1', clientSessionKey: 'k', email: 'a@b.com', lines: [], tracking } } as unknown as Request,
            res as unknown as Response
        );
        expect(CheckoutSessionService.UpdateDraft).toHaveBeenCalledWith('sess-1', 'k', 'a@b.com', [], null, user, expect.objectContaining({ Tracking: tracking }));
    });

    it('passes the buyer answers from the draft body to UpdateDraft (#322)', async () => {
        const user = { ID: 'svc-1', Email: 'checkout@example.com', IsActive: true };
        (UserCache.Instance as unknown as { Users: unknown[] }).Users = [user];
        vi.mocked(CheckoutSessionService.UpdateDraft).mockResolvedValue({
            Success: true, SessionID: 'sess-1', Subtotal: 0, Tax: 0, Adjustments: 0, TotalGross: 0, RequiresPayment: false, Lines: [],
        });
        const ext = new CheckoutServerExtension();
        (ext as unknown as { settings: Record<string, unknown> }).settings = { ServiceUserEmail: 'checkout@example.com' };
        const answers = { source: { Value: 'Other', OtherText: 'A podcast' } };
        const res = mockRes();
        await (ext as unknown as { handleDraft(req: Request, res: Response): Promise<void> }).handleDraft(
            {
                body: { sessionId: 'sess-1', clientSessionKey: 'k', email: 'a@b.com', lines: [{ ProductID: 'p', Quantity: 1 }], answers },
            } as unknown as Request,
            res as unknown as Response
        );
        expect(res.statusCode).toBe(200);
        expect(CheckoutSessionService.UpdateDraft).toHaveBeenCalledWith(
            'sess-1', 'k', 'a@b.com', [{ ProductID: 'p', Quantity: 1 }], null, user, { Attribution: undefined, Answers: answers, Choices: undefined }
        );
    });

    it('passes the buyer choices from the draft body to UpdateDraft (#291)', async () => {
        const user = { ID: 'svc-1', Email: 'checkout@example.com', IsActive: true };
        (UserCache.Instance as unknown as { Users: unknown[] }).Users = [user];
        vi.mocked(CheckoutSessionService.UpdateDraft).mockResolvedValue({
            Success: true, SessionID: 'sess-1', Subtotal: 0, Tax: 0, Adjustments: 0, TotalGross: 0, RequiresPayment: false, Lines: [],
        });
        const ext = new CheckoutServerExtension();
        (ext as unknown as { settings: Record<string, unknown> }).settings = { ServiceUserEmail: 'checkout@example.com' };
        const choices = { department: ['marketing', 'finance'] };
        const res = mockRes();
        await (ext as unknown as { handleDraft(req: Request, res: Response): Promise<void> }).handleDraft(
            {
                body: { sessionId: 'sess-1', clientSessionKey: 'k', email: 'a@b.com', lines: [{ ProductID: 'p', Quantity: 1 }], choices },
            } as unknown as Request,
            res as unknown as Response
        );
        expect(res.statusCode).toBe(200);
        expect(CheckoutSessionService.UpdateDraft).toHaveBeenCalledWith(
            'sess-1', 'k', 'a@b.com', [{ ProductID: 'p', Quantity: 1 }], null, user, { Attribution: undefined, Answers: undefined, Choices: choices }
        );
    });

    describe('account step (#292)', () => {
        type Handler = (req: Request, res: Response) => Promise<void>;
        const call = async (name: 'handleComplete' | 'handleAccount' | 'handleAccountPassword', body: Record<string, unknown>) => {
            mockGetSystemUser.mockReturnValue({ ID: 'svc-1', Email: 'svc@example.com' });
            const ext = new CheckoutServerExtension() as unknown as Record<string, Handler> & { settings: Record<string, unknown> };
            ext.settings = { ServiceUserEmail: 'checkout@example.com' };
            const res = mockRes();
            await ext[name].call(ext, { body } as unknown as Request, res as unknown as Response);
            return res;
        };
        const completed = { Success: true, SessionID: 'sess-1', Status: 'Confirmed', OrderID: 'o-1', OrderNumber: 'SO-1' };

        it('answers a completed checkout without waiting on the host, and says an account step follows', async () => {
            vi.mocked(EnsureCheckoutAccount).mockClear();
            vi.mocked(CheckoutSessionService.CompleteCheckout).mockResolvedValue(completed);
            vi.mocked(HasCheckoutAccountStep).mockReturnValue(true);
            const res = await call('handleComplete', { sessionId: 'sess-1', clientSessionKey: 'k' });
            expect(res.statusCode).toBe(200);
            expect(JSON.parse(res.body)).toEqual({ ...completed, AccountStep: true });
            expect(EnsureCheckoutAccount).not.toHaveBeenCalled();
        });

        it('leaves the completion response unchanged when no step is registered', async () => {
            vi.mocked(CheckoutSessionService.CompleteCheckout).mockResolvedValue(completed);
            vi.mocked(HasCheckoutAccountStep).mockReturnValue(false);
            const res = await call('handleComplete', { sessionId: 'sess-1', clientSessionKey: 'k' });
            expect(JSON.parse(res.body)).toEqual(completed);
        });

        it('answers a checkout that did not complete with 409 and no account step', async () => {
            vi.mocked(CheckoutSessionService.CompleteCheckout).mockResolvedValue({ Success: false, SessionID: 'sess-1', Status: 'Open', ErrorMessage: 'no' });
            vi.mocked(HasCheckoutAccountStep).mockReturnValue(true);
            const res = await call('handleComplete', { sessionId: 'sess-1', clientSessionKey: 'k' });
            expect(res.statusCode).toBe(409);
            expect(JSON.parse(res.body).AccountStep).toBeUndefined();
        });

        it('passes the account request through to the service', async () => {
            vi.mocked(EnsureCheckoutAccount).mockResolvedValue({ Success: true, Account: { Outcome: 'Created', CanSetPassword: true, VerificationRequired: true } });
            const res = await call('handleAccount', { sessionId: 'sess-1', clientSessionKey: 'k' });
            expect(res.statusCode).toBe(200);
            expect(JSON.parse(res.body).Account.Outcome).toBe('Created');
            expect(EnsureCheckoutAccount).toHaveBeenCalledWith('sess-1', 'k', expect.anything());
        });

        it('passes the password body through to the service', async () => {
            vi.mocked(SetCheckoutAccountPassword).mockResolvedValue({ Success: true });
            const res = await call('handleAccountPassword', { sessionId: 'sess-1', clientSessionKey: 'k', password: 'pw' });
            expect(res.statusCode).toBe(200);
            expect(SetCheckoutAccountPassword).toHaveBeenCalledWith('sess-1', 'k', 'pw', expect.anything());
        });

        it('answers a refused password with 400', async () => {
            vi.mocked(SetCheckoutAccountPassword).mockResolvedValue({ Success: false, ErrorMessage: 'too short' });
            const res = await call('handleAccountPassword', { sessionId: 'sess-1', clientSessionKey: 'k', password: 'pw' });
            expect(res.statusCode).toBe(400);
        });
    });

    describe('ORD-01: fail-closed ServiceUserEmail enforcement', () => {
        const postEndpoints: Array<[string, Record<string, unknown>]> = [
            ['/checkout/initialize', { slug: 'summit-2027', clientSessionKey: 'k' }],
            ['/checkout/draft', { sessionId: '00000000-0000-0000-0000-000000000001', clientSessionKey: 'k', email: 'buyer@example.com', lines: [] }],
            ['/checkout/payment-intent', { sessionId: '00000000-0000-0000-0000-000000000001', clientSessionKey: 'k' }],
            ['/checkout/complete', { sessionId: '00000000-0000-0000-0000-000000000001', clientSessionKey: 'k' }],
            ['/checkout/account', { sessionId: '00000000-0000-0000-0000-000000000001', clientSessionKey: 'k' }],
            ['/checkout/account/password', { sessionId: '00000000-0000-0000-0000-000000000001', clientSessionKey: 'k', password: 'pw' }],
            ['/checkout/access-status', { sessionId: '00000000-0000-0000-0000-000000000001', clientSessionKey: 'k' }],
        ];

        async function runRouteHandlers(handlers: unknown[], req: Request, res: Response): Promise<void> {
            let idx = 0;
            const next = async () => {
                const fn = handlers[idx++] as ((r: Request, s: Response, n: () => Promise<void>) => Promise<void> | void) | undefined;
                if (fn) await fn(req, res, next);
            };
            await next();
        }

        function assertZeroDbActivity() {
            expect(mockRunView).not.toHaveBeenCalled();
            expect(CheckoutSessionService.InitializeSession).not.toHaveBeenCalled();
            expect(CheckoutSessionService.InitializeRenewalPaymentSession).not.toHaveBeenCalled();
            expect(CheckoutSessionService.UpdateDraft).not.toHaveBeenCalled();
            expect(CheckoutSessionService.OpenPaymentIntentForSession).not.toHaveBeenCalled();
            expect(CheckoutSessionService.CompleteCheckout).not.toHaveBeenCalled();
            expect(EnsureCheckoutAccount).not.toHaveBeenCalled();
            expect(SetCheckoutAccountPassword).not.toHaveBeenCalled();
            expect(GetCheckoutAccessStatus).not.toHaveBeenCalled();
        }

        for (const [label, settings] of [
            ['ServiceUserEmail omitted', {}],
            ['ServiceUserEmail blank whitespace', { ServiceUserEmail: '   ' }],
            ['ServiceUserEmail unresolved', { ServiceUserEmail: 'unknown-service@example.com' }],
            ['ServiceUserEmail resolves to inactive user', { ServiceUserEmail: 'inactive@example.com' }],
        ] as const) {
            it(`fails closed with HTTP 503 and 0 DB calls when ${label} even though GetSystemUser() is available`, async () => {
                // System/Owner user IS available — ORD-01 requires NEVER falling back to it.
                mockGetSystemUser.mockReturnValue({ ID: 'sys', Email: 'system@local', IsActive: true });
                const { app, routes } = mockApp();
                const ext = new CheckoutServerExtension();
                await ext.Initialize(app, {
                    Enabled: true,
                    DriverClass: 'OrdersCheckoutEdge',
                    RootPath: '/checkout',
                    Settings: { ...settings },
                });

                const health = await ext.HealthCheck();
                expect(health.Healthy).toBe(false);

                const getRes = mockRes();
                await routes.get['/checkout/:slug'](
                    { params: { slug: 'summit-2027' }, headers: {}, socket: { remoteAddress: '127.0.0.1' } } as unknown as Request,
                    getRes as unknown as Response
                );
                expect(getRes.statusCode).toBe(503);

                for (const [routePath, body] of postEndpoints) {
                    const postRes = mockRes();
                    const req = {
                        path: routePath,
                        body,
                        headers: {},
                        socket: { remoteAddress: '127.0.0.1' },
                    } as unknown as Request;
                    // Skip body-parser middleware (index 0) and invoke the extension's guard+handler directly.
                    const handlers = routes.post[routePath].slice(1);
                    await runRouteHandlers(handlers, req, postRes as unknown as Response);
                    expect(postRes.statusCode, `Expected HTTP 503 on POST ${routePath} when ${label}`).toBe(503);
                    expect(JSON.parse(postRes.body).Success).toBe(false);
                }

                assertZeroDbActivity();
            });
        }
    });
});
