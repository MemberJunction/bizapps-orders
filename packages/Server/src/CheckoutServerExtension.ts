/**
 * The anonymous checkout edge — the public transport in front of `CheckoutSessionService`.
 *
 * Until this extension existed the checkout service had no edge at all: nothing exposed
 * InitializeSession / UpdateDraft / CompleteCheckout to a browser, so the widget could not be
 * driven end-to-end. Like the payment webhook, the edge mounts through `serverExtensions[]`
 * BEFORE MJServer installs its auth middleware — an anonymous buyer presents no bearer token;
 * the distribution slug plus the session id + client session key (re-verified inside the
 * service on every mutating call) are the credentials.
 *
 * `GET {RootPath}/page-island.js` is the MJ Pages / Web Studio island adapter (`checkout-page-island.ts`):
 * public static code, like the element bundle, registered before `/:slug`. With `?embed=1` the host
 * page below may be framed by that island on this same origin, and nowhere else.
 *
 * `GET {RootPath}/:slug` is the first-party public page. It hosts the reusable
 * Angular `<mj-checkout-widget>` (as `<mj-orders-checkout>`) when the element
 * bundle is built; otherwise a vanilla fallback. Extension fields come from
 * ProductType.OrderLineExtensionEntity metadata — not a hard-coded event form.
 * MJ auto-loads this extension from `@mj-biz-apps/orders-server`'s `MJ_SERVER_EXTENSIONS`
 * when the package is listed in the host `dynamicPackages.server[]`.
 *
 * ═══ THE GATE SEQUENCE, in order, all fail-closed ═══
 *
 * 1. BODY CAP — `express.json()` scoped to these routes with a small limit. Checkout inputs
 *    are tiny; anything large is abuse.
 * 2. RATE LIMIT — fixed-window, per client IP (and per IP+slug on initialize), in-memory.
 *    Session initialization is a row-insert primitive and Person resolution touches the
 *    database; both must be bounded per caller.
 * 3. ORIGIN ALLOWLIST — when the widget's admin-authored Configuration sets
 *    `allowedOrigins`, a browser request from any other origin is refused AND receives no
 *    CORS grant (so the browser blocks the response either way). With no allowlist
 *    configured, any origin is allowed — the distribution slug remains the access control.
 *    The element bundle (`GET {RootPath}/element/main.js`) is the exception: it is public
 *    static code, served to every origin (`setElementAssetCorsHeaders`).
 * 4. TURNSTILE — when the widget sets `requireTurnstile`, session initialization and
 *    completion demand a Cloudflare Turnstile token, verified server-side against the secret
 *    named by `Settings.TurnstileSecretEnvVar`. A missing or refused token answers 403 with
 *    `TurnstileRequired` and the public `Settings.TurnstileSiteKey`: the configuration only
 *    reaches the browser in the reply to initialize, so this refusal is how a client learns
 *    which challenge to render before retrying. Required-but-unconfigured (no secret or no
 *    site key) verifies as a 503, never as a silent pass.
 *
 * ═══ THE PRICING-INPUT RULE HOLDS AT THIS BOUNDARY ═══
 * The request bodies accepted here carry NO amount, price, product resolution or provider.
 * `CheckoutLineInput` has no price field; the payment-intent route takes only the session
 * id + key (amount comes from the session's server-priced snapshot; the provider from the
 * widget's Configuration). Anything else in a request body is ignored.
 *
 * ═══ THE ACTING USER ═══
 * Writes run strictly as the active service principal named by `Settings.ServiceUserEmail` —
 * a named checkout principal is auditable and permission-scopeable. When `ServiceUserEmail` is
 * missing, blank, unresolved, or inactive, checkout fails closed with HTTP 503 and zero database
 * reads/writes — never falling back to MJ's system/owner user (ORD-01). Resolved per request,
 * same reasoning as the payment webhook: the user cache may not be ready at Initialize time.
 *
 * CONNECTS TO:
 *   SERVICE: @mj-biz-apps/orders-core-entities-server → CheckoutSessionService
 *   CONFIG:  mj.config.cjs → serverExtensions[] (DriverClass 'OrdersCheckoutEdge')
 *   PLAN:    aidp-next plans/aidp-unified-transactions-plan.md §3.2
 */
import BodyParser from 'body-parser';
import type { Application, NextFunction, Request, Response } from 'express';
import { LogError, LogStatus, Metadata, RunView, UserInfo } from '@memberjunction/core';
import { UserCache } from '@memberjunction/generic-database-provider';
import { RegisterClass } from '@memberjunction/global';
import {
    BaseServerExtension,
    type ExtensionHealthResult,
    type ExtensionInitResult,
    type ServerExtensionConfig,
} from '@memberjunction/server-extensions-core';
import {
    CheckoutSessionService,
    DispatchOutboundDeliveries,
    EnsureCheckoutAccount,
    EscapeText,
    GetCheckoutAccessStatus,
    LoadRenewalPaymentOrder,
    RenewalPaymentLinkSecret,
    RenewalPaymentTokenMessage,
    VerifyRenewalPaymentToken,
    HasCheckoutAccountStep,
    SetCheckoutAccountPassword,
    type CheckoutBillingAddressInput,
    type CheckoutLineInput,
} from '@mj-biz-apps/orders-core-entities-server';
import type { CheckoutAnswersInput, CheckoutChoicesInput, CheckoutWidgetConfiguration } from '@mj-biz-apps/orders-entities';
import { randomBytes } from 'node:crypto';
import { existsSync } from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { isValidCheckoutSlug, originAllowed as originIsAllowed, resolveClientIp, resolveIpCountryHeader } from './checkout-edge-policy.js';
import { checkoutHostSecurityHeaders, renderCheckoutHostErrorPage, renderCheckoutHostPage } from './checkout-host-page.js';
import { renderCheckoutPageIslandScript } from './checkout-page-island.js';

/** Checkout request bodies are small; anything larger is abuse, not commerce. */
const MAX_BODY = '256kb';

/** Fixed-window rate limit defaults (overridable via extension Settings). */
const DEFAULT_RATE_WINDOW_MS = 60_000;
const DEFAULT_RATE_MAX_PER_WINDOW = 30;
/** Aggregate cap per IP across all slugs — sits on top of the per-slug window. */
const DEFAULT_RATE_MAX_GLOBAL = 90;
const REAP_INTERVAL_MS = 60_000;

const requireFromHere = createRequire(import.meta.url);

/**
 * Directory of the `<mj-orders-checkout>` Angular Element bundle, if it was built.
 *
 * `CHECKOUT_ELEMENT_DIR`, when set, is the only directory considered: a host can serve the
 * bundle from a fixed location, and tests control whether an element "is built" without
 * depending on what is on disk (#795).
 */
export function resolveCheckoutElementDir(env: NodeJS.ProcessEnv = process.env): string | null {
    const configured = env.CHECKOUT_ELEMENT_DIR?.trim();
    if (configured) {
        return existsSync(path.join(configured, 'main.js')) ? configured : null;
    }
    const candidates: string[] = [];
    try {
        const entry = requireFromHere.resolve('@mj-biz-apps/orders-ng');
        candidates.push(path.join(path.dirname(entry), 'checkout-element'));
    } catch {
        /* package not resolvable */
    }
    try {
        const here = path.dirname(fileURLToPath(import.meta.url));
        candidates.push(path.resolve(here, '../../Angular/dist/checkout-element'));
        candidates.push(path.resolve(here, '../../../Angular/dist/checkout-element'));
    } catch {
        /* non-file URL */
    }
    for (const dir of candidates) {
        if (existsSync(path.join(dir, 'main.js'))) {
            return dir;
        }
    }
    return null;
}

/**
 * Hosts load the element from their own origin with `<script type="module">`, and a
 * cross-origin module script is refused by the browser without `Access-Control-Allow-Origin`.
 * The bundle is public, static and carries no credentials, so any origin may read it. This is
 * deliberately not the widget's `allowedOrigins`: the script is fetched before the page names
 * a widget, and the POST routes still apply each widget's origin policy.
 */
export function setElementAssetCorsHeaders(res: Pick<Response, 'setHeader'>): void {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Cross-Origin-Resource-Policy', 'cross-origin');
}

/** Bounded size of the rate-limit map — oldest windows evict first. */
const RATE_CACHE_MAX = 50_000;

const CHECKOUT_SESSION_ENTITY = 'MJ_BizApps_Orders: Checkout Sessions';
const CHECKOUT_DISTRIBUTION_ENTITY = 'MJ_BizApps_Orders: Checkout Widget Distributions';
const CHECKOUT_WIDGET_ENTITY = 'MJ_BizApps_Orders: Checkout Widgets';

const TURNSTILE_VERIFY_URL = 'https://challenges.cloudflare.com/turnstile/v0/siteverify';

interface CheckoutEdgeSettings {
    /** Email of the named checkout service principal; falls back to the system user. */
    ServiceUserEmail?: string;
    /** Name of the env var holding the Cloudflare Turnstile secret. */
    TurnstileSecretEnvVar?: string;
    /**
     * Public Cloudflare Turnstile site key paired with that secret. Sent to the browser on a
     * Turnstile refusal so the checkout clients can render the challenge. One per edge, because
     * Cloudflare accepts a token only under the secret of the site key that issued it.
     */
    TurnstileSiteKey?: string;
    /** Rate-limit window in ms (default 60000). */
    RateLimitWindowMs?: number;
    /** Max requests per window per client key (default 30). */
    RateLimitMax?: number;
    /**
     * Aggregate max per IP per window across all slugs (default 90).
     * Independent of the per-slug cap.
     */
    RateLimitMaxGlobal?: number;
    /**
     * Number of reverse proxies that append to X-Forwarded-For. 0 (default)
     * ignores XFF and uses the socket address — the leftmost XFF hop is
     * client-supplied and must not key rate limits or Turnstile.
     */
    TrustedProxyHops?: number;
    /**
     * Name of the request header carrying the buyer's IP country as a two-letter code, set by the
     * proxy or CDN in front of MJAPI (for example `CF-IPCountry`). A completed checkout records it
     * on the order as VAT location evidence (#480); the IP address itself is never stored. Unset
     * (the default) records no IP country. Name only a header the proxy sets and overwrites on
     * every request: anything else is whatever the browser sent.
     */
    IPCountryHeader?: string;
    /**
     * When true, GET `{root}/element/main.js.map` is registered. Default off —
     * the map is original TypeScript on an unauthenticated payment route.
     * Also honoured via env `CHECKOUT_ELEMENT_SOURCEMAP=1` when the setting is unset.
     */
    ServeElementSourceMap?: boolean;
}

/** Source maps on the public checkout element are opt-in (dev). Default: do not serve. */
export function shouldServeCheckoutElementSourceMap(
    settings: Pick<CheckoutEdgeSettings, 'ServeElementSourceMap'>,
    env: NodeJS.ProcessEnv = process.env,
): boolean {
    if (settings.ServeElementSourceMap === true) {
        return true;
    }
    if (settings.ServeElementSourceMap === false) {
        return false;
    }
    return env.CHECKOUT_ELEMENT_SOURCEMAP === '1';
}

/**
 * Which Turnstile edge setting is missing, or null when the site key and the secret both resolve.
 * The startup warning and the per-request 503 share it, so they always name the same gap.
 */
export function turnstileConfigGap(
    settings: Pick<CheckoutEdgeSettings, 'TurnstileSecretEnvVar' | 'TurnstileSiteKey'>,
    env: NodeJS.ProcessEnv = process.env,
): string | null {
    const envVar = settings.TurnstileSecretEnvVar;
    if (!envVar || !env[envVar]) {
        return `Settings.TurnstileSecretEnvVar${envVar ? `='${envVar}' resolved empty` : ' unset'}`;
    }
    return settings.TurnstileSiteKey?.trim() ? null : 'Settings.TurnstileSiteKey unset';
}

/** The body of a Turnstile refusal; a 403 also names the challenge the client must render. */
interface TurnstileRefusal {
    ErrorMessage: string;
    TurnstileRequired?: true;
    TurnstileSiteKey?: string;
}

interface WidgetEdgePolicy {
    allowedOrigins?: string[];
    requireTurnstile?: boolean;
}

@RegisterClass(BaseServerExtension, 'OrdersCheckoutEdge')
export class CheckoutServerExtension extends BaseServerExtension {
    private settings: CheckoutEdgeSettings = {};
    private rateWindows = new Map<string, { windowStart: number; count: number }>();
    private warnedMissingServiceUser = false;
    private rootPath = '/checkout';
    private lastReapAt = 0;

    public async Initialize(app: Application, config: ServerExtensionConfig): Promise<ExtensionInitResult> {
        this.settings = (config.Settings ?? {}) as CheckoutEdgeSettings;
        const root = config.RootPath.replace(/\/+$/, '') || '/checkout';
        this.rootPath = root;
        const json = BodyParser.json({ limit: MAX_BODY });

        const elementDir = resolveCheckoutElementDir();
        if (elementDir) {
            app.get(`${root}/element/main.js`, (_req, res) => {
                setElementAssetCorsHeaders(res);
                res.type('application/javascript').sendFile(path.join(elementDir, 'main.js'));
            });
            if (shouldServeCheckoutElementSourceMap(this.settings)) {
                app.get(`${root}/element/main.js.map`, (_req, res) => {
                    setElementAssetCorsHeaders(res);
                    res.type('application/json').sendFile(path.join(elementDir, 'main.js.map'));
                });
            }
            LogStatus(`[Orders] Checkout Angular Element served from ${elementDir} at GET ${root}/element/main.js`);
        }

        const routes: Array<[string, (req: Request, res: Response) => Promise<void>]> = [
            [`${root}/initialize`, (req, res) => this.handleInitialize(req, res)],
            [`${root}/draft`, (req, res) => this.handleDraft(req, res)],
            [`${root}/payment-intent`, (req, res) => this.handlePaymentIntent(req, res)],
            [`${root}/complete`, (req, res) => this.handleComplete(req, res)],
            [`${root}/account`, (req, res) => this.handleAccount(req, res)],
            [`${root}/account/password`, (req, res) => this.handleAccountPassword(req, res)],
            [`${root}/access-status`, (req, res) => this.handleAccessStatus(req, res)],
        ];

        for (const [path, handler] of routes) {
            // CORS preflight: answered per-widget after the origin gate resolves the policy.
            app.options(path, (req, res) => {
                void this.handlePreflight(req, res);
            });
            app.post(path, json, (req: Request, res: Response, _next: NextFunction) => {
                void this.guardAndRun(req, res, handler);
            });
        }

        // The update-card link (#289). Registered before `/:slug`, which it would otherwise never reach
        // past: `renew` is a reserved slug, and the token is the second path segment.
        const renewPath = `${root}/renew/:token`;
        app.get(renewPath, (req: Request, res: Response) => this.handleGetRenewal(req, res));

        // The MJ Pages island adapter. Before `/:slug`, which would otherwise take `page-island.js` as a slug.
        const islandPath = `${root}/page-island.js`;
        app.get(islandPath, (_req: Request, res: Response) => this.handleGetPageIsland(res));

        const hostPath = `${root}/:slug`;
        app.get(hostPath, (req: Request, res: Response) => this.handleGetHost(req, res));

        LogStatus(`[Orders] Checkout edge registered at GET ${islandPath}, GET ${hostPath} and POST ${root}/{initialize,draft,payment-intent,complete,account,account/password,access-status}`);
        // Widgets can't be read here (the user cache may not be loaded yet), so this names the gap
        // for every widget: one that sets requireTurnstile answers 503 until the edge is configured.
        const turnstileGap = turnstileConfigGap(this.settings);
        if (turnstileGap) {
            LogStatus(`[OrdersCheckoutEdge] Turnstile is not configured (${turnstileGap}): a widget that sets requireTurnstile answers 503 on initialize and complete. Setup: docs/checkout-widget-and-session-architecture.md#turnstile`);
        }
        return {
            Success: true,
            Message: 'Orders anonymous checkout edge mounted (public GET host, rate-limited POSTs, origin-gated, optional Turnstile).',
            RegisteredRoutes: [...routes.map(([path]) => `POST ${path}`), `GET ${renewPath}`, `GET ${islandPath}`, `GET ${hostPath}`],
        };
    }

    public async Shutdown(): Promise<void> {
        this.rateWindows.clear();
    }

    public async HealthCheck(): Promise<ExtensionHealthResult> {
        const user = this.resolveActingUser();
        return user
            ? { Healthy: true, Name: 'OrdersCheckoutEdge' }
            : {
                  Healthy: false,
                  Name: 'OrdersCheckoutEdge',
                  Details: { Reason: 'Settings.ServiceUserEmail is not configured or does not resolve to an active user; checkout fails closed with HTTP 503.' },
              };
    }

    // ─── Gate pipeline ────────────────────────────────────────────────────────

    /** Runs the shared gates (rate limit → origin → turnstile where required) then the handler. */
    private async guardAndRun(req: Request, res: Response, handler: (req: Request, res: Response) => Promise<void>): Promise<void> {
        try {
            const ip = this.clientIp(req);
            const slug = typeof req.body?.slug === 'string' ? req.body.slug : '';
            const globalMax = this.settings.RateLimitMaxGlobal ?? DEFAULT_RATE_MAX_GLOBAL;
            // The success screen polls access-status for up to a minute. It counts in its own window
            // so that polling cannot use up the per-slug allowance the buyer's password step needs.
            const bucket = req.path?.endsWith('/access-status') ? `${ip}|access-status|${slug}` : `${ip}|${slug}`;
            if (this.rateLimitExceeded(`${ip}|*`, globalMax) || this.rateLimitExceeded(bucket)) {
                res.status(429).json({ Success: false, ErrorMessage: 'Too many requests — slow down and try again shortly.' });
                return;
            }

            const policy = await this.resolveEdgePolicy(req);
            if (policy === null) {
                // Session/slug did not resolve; let the service produce its own not-found
                // message with no origin grant beyond a same-origin default.
                await handler(req, res);
                return;
            }

            if (!this.applyOriginGate(req, res, policy)) {
                return; // refused; response already written
            }

            if (policy.requireTurnstile && this.isTurnstileGatedPath(req)) {
                const turnstileFailure = await this.verifyTurnstile(req);
                if (turnstileFailure) {
                    const [status, body] = turnstileFailure;
                    res.status(status).json({ Success: false, ...body });
                    return;
                }
            }

            await handler(req, res);
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[OrdersCheckoutEdge] Unhandled error on ${req.path}: ${msg}`);
            if (!res.headersSent) {
                res.status(500).json({ Success: false, ErrorMessage: 'Checkout is temporarily unavailable.' });
            }
        }
    }

    /** OPTIONS preflight: grant CORS only to origins the widget policy allows. */
    private async handlePreflight(req: Request, res: Response): Promise<void> {
        try {
            const policy = (await this.resolveEdgePolicy(req)) ?? {};
            const origin = req.headers.origin;
            if (origin && this.originAllowed(origin, policy, req)) {
                this.setCorsHeaders(res, origin);
                res.status(204).end();
            } else {
                res.status(403).end();
            }
        } catch {
            res.status(403).end();
        }
    }

    /**
     * Resolves the widget edge policy (allowed origins + turnstile requirement) for this
     * request — by slug on initialize, by session id on the other routes. Returns null when
     * nothing resolves (unknown slug/session): the underlying service will answer with its
     * own refusal.
     */
    private async resolveEdgePolicy(req: Request): Promise<WidgetEdgePolicy | null> {
        const user = this.resolveActingUser();
        if (!user) {
            return null;
        }
        const rv = new RunView();

        let widgetId: string | null = null;
        const slug = this.requestSlug(req);
        const sessionId = typeof req.body?.sessionId === 'string' ? req.body.sessionId.trim() : '';

        if (slug) {
            const distRes = await rv.RunView<{ ID: string; CheckoutWidgetID: string }>({
                EntityName: CHECKOUT_DISTRIBUTION_ENTITY,
                Fields: ['ID', 'CheckoutWidgetID'],
                ExtraFilter: `Slug = '${EscapeText(slug)}' AND Status = 'Active'`,
                ResultType: 'simple',
            }, user);
            widgetId = distRes?.Success && distRes.Results?.length ? distRes.Results[0].CheckoutWidgetID : null;
        } else if (sessionId && /^[0-9a-f-]{36}$/i.test(sessionId)) {
            const sessRes = await rv.RunView<{ ID: string; CheckoutWidgetID: string }>({
                EntityName: CHECKOUT_SESSION_ENTITY,
                Fields: ['ID', 'CheckoutWidgetID'],
                ExtraFilter: `ID = '${EscapeText(sessionId)}'`,
                ResultType: 'simple',
            }, user);
            widgetId = sessRes?.Success && sessRes.Results?.length ? sessRes.Results[0].CheckoutWidgetID : null;
        }

        if (!widgetId) {
            return null;
        }

        const widgetRes = await rv.RunView<{ ID: string; Configuration: string | null }>({
            EntityName: CHECKOUT_WIDGET_ENTITY,
            Fields: ['ID', 'Configuration'],
            ExtraFilter: `ID = '${EscapeText(widgetId)}'`,
            ResultType: 'simple',
        }, user);
        const configRaw = widgetRes?.Success && widgetRes.Results?.length ? widgetRes.Results[0].Configuration : null;
        if (!configRaw) {
            return {};
        }
        try {
            const config = JSON.parse(configRaw) as CheckoutWidgetConfiguration;
            return {
                allowedOrigins: Array.isArray(config.allowedOrigins) ? config.allowedOrigins.filter((o): o is string => typeof o === 'string') : undefined,
                requireTurnstile: config.requireTurnstile === true,
            };
        } catch {
            return {};
        }
    }

    /** Enforces the per-widget origin allowlist; grants CORS to allowed origins. */
    private applyOriginGate(req: Request, res: Response, policy: WidgetEdgePolicy): boolean {
        const origin = req.headers.origin;
        if (!origin) {
            // Non-browser client (no Origin header): nothing to grant, nothing to block here —
            // the session credentials remain the gate.
            return true;
        }
        if (!this.originAllowed(origin, policy, req)) {
            res.status(403).json({ Success: false, ErrorMessage: 'This origin is not allowed to use this checkout.' });
            return false;
        }
        this.setCorsHeaders(res, origin);
        return true;
    }

    private originAllowed(origin: string, policy: WidgetEdgePolicy, req: Request): boolean {
        return originIsAllowed(origin, policy, typeof req.headers.host === 'string' ? req.headers.host : undefined);
    }

    private setCorsHeaders(res: Response, origin: string): void {
        res.setHeader('Access-Control-Allow-Origin', origin);
        res.setHeader('Vary', 'Origin');
        res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
        res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
        res.setHeader('Access-Control-Max-Age', '600');
    }

    /** Turnstile applies to the abuse-sensitive endpoints: initialize and complete. */
    private isTurnstileGatedPath(req: Request): boolean {
        return req.path.endsWith('/initialize') || req.path.endsWith('/complete');
    }

    /**
     * Verifies the Cloudflare Turnstile token. Returns null on success, or [status, body] on
     * refusal. A widget that REQUIRES Turnstile with no secret or site key configured fails
     * closed with a 503 — a silent pass would advertise protection that is not running, and
     * without a site key no client can render the challenge. A missing or refused token is a
     * 403 carrying the site key, which the clients answer by rendering the challenge and
     * retrying once with a fresh token (tokens are single-use).
     */
    private async verifyTurnstile(req: Request): Promise<[number, TurnstileRefusal] | null> {
        const missing = turnstileConfigGap(this.settings);
        const envVar = this.settings.TurnstileSecretEnvVar;
        const secret = envVar ? process.env[envVar] : undefined;
        const siteKey = this.settings.TurnstileSiteKey?.trim();
        // turnstileConfigGap already rules out an empty secret or site key; the extra checks narrow the types.
        if (missing || !secret || !siteKey) {
            LogError(`[OrdersCheckoutEdge] Widget requires Turnstile but it is not configured (${missing})`);
            return [503, { ErrorMessage: 'Checkout verification is not configured — contact the site operator.' }];
        }
        const challenge = (message: string): [number, TurnstileRefusal] => [
            403,
            { ErrorMessage: message, TurnstileRequired: true, TurnstileSiteKey: siteKey },
        ];
        const token = typeof req.body?.turnstileToken === 'string' ? req.body.turnstileToken : '';
        if (!token) {
            return challenge('Human verification is required for this checkout.');
        }
        try {
            const params = new URLSearchParams({ secret, response: token, remoteip: this.clientIp(req) });
            const verifyRes = await fetch(TURNSTILE_VERIFY_URL, {
                method: 'POST',
                headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
                body: params.toString(),
            });
            const outcome = (await verifyRes.json()) as { success?: boolean };
            return outcome?.success === true ? null : challenge('Human verification failed — please try again.');
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[OrdersCheckoutEdge] Turnstile verification call failed: ${msg}`);
            return [503, { ErrorMessage: 'Human verification is temporarily unavailable — please try again.' }];
        }
    }

    // ─── MJ Pages island adapter ──────────────────────────────────────────────

    /**
     * `GET /checkout/page-island.js` — the ES module an MJ Pages `checkout` island imports. Public,
     * static and credential-free (it names no widget until the page's config does), so it gets the
     * element bundle's any-origin CORS grant and a short public cache. Whether the element bundle is
     * built is checked per request, as `GET /:slug` does.
     */
    private handleGetPageIsland(res: Response): void {
        setElementAssetCorsHeaders(res);
        res.setHeader('Content-Type', 'application/javascript; charset=utf-8');
        res.setHeader('X-Content-Type-Options', 'nosniff');
        res.setHeader('Cache-Control', 'public, max-age=300');
        res.status(200).send(renderCheckoutPageIslandScript({
            defaultRootPath: this.rootPath,
            elementAvailable: Boolean(resolveCheckoutElementDir()),
        }));
    }

    // ─── Public host page ─────────────────────────────────────────────────────

    /**
     * `GET /checkout/:slug` — first-party HTML that talks to the POST edge.
     * Unknown/reserved slugs 404; missing service principal is a 503. The page
     * itself is cache-free; initialize still enforces Active widget + distribution.
     *
     * `?embed=1` is the MJ Pages island's framed fallback: framing is allowed for this same origin
     * only, and the page reports its height and funnel to the parent. `?compact=1` tightens spacing.
     * Only these fixed flags are read — no query value reaches the page.
     */
    private async handleGetHost(req: Request, res: Response): Promise<void> {
        // Exactly the string '1': not 'true', not a repeated param (an array), nothing else.
        const embed = req.query?.embed === '1';
        const compact = embed && req.query?.compact === '1';
        try {
            const slug = typeof req.params?.slug === 'string' ? req.params.slug.trim() : '';
            if (!isValidCheckoutSlug(slug)) {
                this.sendHostError(res, 404, 'This checkout link is not valid.', { embed });
                return;
            }
            const ip = this.clientIp(req);
            const globalMax = this.settings.RateLimitMaxGlobal ?? DEFAULT_RATE_MAX_GLOBAL;
            if (this.rateLimitExceeded(`${ip}|*`, globalMax) || this.rateLimitExceeded(`${ip}|get|${slug}`)) {
                this.sendHostError(res, 429, 'Too many requests — slow down and try again shortly.', { embed });
                return;
            }
            const user = this.resolveActingUser();
            if (!user) {
                this.sendHostError(res, 503, 'Checkout is not ready — please try again shortly.', { embed });
                return;
            }
            const exists = await this.activeDistributionExists(slug, user);
            if (!exists) {
                this.sendHostError(res, 404, 'This checkout is not available.', { embed });
                return;
            }
            this.maybeReapExpiredSessions(user);
            const nonce = randomBytes(16).toString('base64url');
            this.applyHostSecurityHeaders(res, nonce, { embed });
            res
                .status(200)
                .setHeader('Content-Type', 'text/html; charset=utf-8')
                .send(renderCheckoutHostPage({
                    slug,
                    apiRoot: this.rootPath,
                    cspNonce: nonce,
                    elementSrc: resolveCheckoutElementDir() ? `${this.rootPath}/element/main.js` : undefined,
                    embed,
                    compact,
                }));
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[OrdersCheckoutEdge] Unhandled error on GET host: ${msg}`);
            if (!res.headersSent) {
                this.sendHostError(res, 500, 'Checkout is temporarily unavailable.', { embed });
            }
        }
    }

    /**
     * `GET /checkout/renew/:token` — the update-card link (#289). The token is checked here so an
     * expired or forged link gets a page that says so; the page then hosts the element in its
     * pay-renewal mode, inside the distribution of the widget that sold the subscription, so that
     * widget's origin and Turnstile policy apply to every call it makes. The token is checked again,
     * with the order, by `/initialize`. `Referrer-Policy: no-referrer` keeps it out of other sites'
     * logs.
     */
    private async handleGetRenewal(req: Request, res: Response): Promise<void> {
        try {
            const token = typeof req.params?.token === 'string' ? req.params.token.trim() : '';
            const ip = this.clientIp(req);
            const globalMax = this.settings.RateLimitMaxGlobal ?? DEFAULT_RATE_MAX_GLOBAL;
            if (this.rateLimitExceeded(`${ip}|*`, globalMax) || this.rateLimitExceeded(`${ip}|get|renew`)) {
                this.sendHostError(res, 429, 'Too many requests — slow down and try again shortly.');
                return;
            }
            const user = this.resolveActingUser();
            if (!user) {
                this.sendHostError(res, 503, 'Checkout is not ready — please try again shortly.');
                return;
            }
            const check = await VerifyRenewalPaymentToken(token, RenewalPaymentLinkSecret());
            if (check.Valid === false) {
                this.sendHostError(res, check.Reason === 'not-configured' ? 503 : 404, RenewalPaymentTokenMessage(check.Reason));
                return;
            }
            const elementDir = resolveCheckoutElementDir();
            if (!elementDir) {
                this.sendHostError(res, 503, 'Renewal payment is not available on this server.');
                return;
            }
            const slug = await this.renewalDistributionSlug(check.OrderID, user);
            if (!slug) {
                this.sendHostError(res, 404, 'This renewal cannot be paid here.');
                return;
            }
            const nonce = randomBytes(16).toString('base64url');
            this.applyHostSecurityHeaders(res, nonce);
            res
                .status(200)
                .setHeader('Content-Type', 'text/html; charset=utf-8')
                .send(renderCheckoutHostPage({
                    slug,
                    apiRoot: this.rootPath,
                    cspNonce: nonce,
                    elementSrc: `${this.rootPath}/element/main.js`,
                    renewalToken: token,
                    pageTitle: 'Renew your subscription',
                }));
        } catch (err) {
            const msg = err instanceof Error ? err.message : String(err);
            LogError(`[OrdersCheckoutEdge] Unhandled error on GET renewal: ${msg}`);
            if (!res.headersSent) {
                this.sendHostError(res, 500, 'Checkout is temporarily unavailable.');
            }
        }
    }

    /** An active distribution slug of the widget that sold the renewed subscription, or null. */
    private async renewalDistributionSlug(orderID: string, user: UserInfo): Promise<string | null> {
        const provider = Metadata.Provider;
        if (!provider) return null;
        const order = await LoadRenewalPaymentOrder(orderID, provider, user);
        if (!order?.SourceCheckoutWidgetID) return null;
        const rv = new RunView();
        const dist = await rv.RunView<{ Slug: string }>({
            EntityName: CHECKOUT_DISTRIBUTION_ENTITY,
            Fields: ['Slug'],
            ExtraFilter: `CheckoutWidgetID = '${EscapeText(order.SourceCheckoutWidgetID)}' AND Status = 'Active'`,
            MaxRows: 1,
            ResultType: 'simple',
        }, user);
        const slug = dist?.Results?.[0]?.Slug ?? '';
        return isValidCheckoutSlug(slug) ? slug : null;
    }

    private sendHostError(res: Response, status: number, message: string, options?: { embed?: boolean }): void {
        const nonce = randomBytes(16).toString('base64url');
        this.applyHostSecurityHeaders(res, nonce, options);
        res
            .status(status)
            .setHeader('Content-Type', 'text/html; charset=utf-8')
            .send(renderCheckoutHostErrorPage({ message, cspNonce: nonce }));
    }

    private applyHostSecurityHeaders(res: Response, nonce: string, options?: { embed?: boolean }): void {
        for (const [name, value] of Object.entries(checkoutHostSecurityHeaders(nonce, options))) {
            res.setHeader(name, value);
        }
    }

    private maybeReapExpiredSessions(user: UserInfo): void {
        const now = Date.now();
        if (now - this.lastReapAt < REAP_INTERVAL_MS) {
            return;
        }
        this.lastReapAt = now;
        void CheckoutSessionService.ReapExpiredOpenSessions(user).catch((err: unknown) => {
            LogError(`[OrdersCheckoutEdge] Session reap failed: ${err instanceof Error ? err.message : String(err)}`);
        });
    }

    private requestSlug(req: Request): string {
        if (typeof req.params?.slug === 'string' && req.params.slug.trim()) {
            return req.params.slug.trim();
        }
        return typeof req.body?.slug === 'string' ? req.body.slug.trim() : '';
    }

    private async activeDistributionExists(slug: string, user: UserInfo): Promise<boolean> {
        const rv = new RunView();
        const distRes = await rv.RunView<{ ID: string }>({
            EntityName: CHECKOUT_DISTRIBUTION_ENTITY,
            Fields: ['ID'],
            ExtraFilter: `Slug = '${EscapeText(slug)}' AND Status = 'Active'`,
            ResultType: 'simple',
        }, user);
        return !!(distRes?.Success && distRes.Results?.length);
    }

    // ─── Route handlers (thin shells over the service) ───────────────────────

    private async handleInitialize(req: Request, res: Response): Promise<void> {
        const user = this.resolveActingUser();
        if (!user) {
            res.status(503).json({ Success: false, ErrorMessage: 'Checkout is not ready — the service principal is unavailable.' });
            return;
        }
        const slug = typeof req.body?.slug === 'string' ? req.body.slug : '';
        const clientSessionKey = typeof req.body?.clientSessionKey === 'string' ? req.body.clientSessionKey : '';
        const renewalToken = typeof req.body?.renewalToken === 'string' ? req.body.renewalToken.trim() : '';
        this.maybeReapExpiredSessions(user);
        // The update-card link opens a session on the renewal order its token names (#289). The slug
        // still went through the edge gates above; the token is the credential for the order.
        const result = renewalToken
            ? await CheckoutSessionService.InitializeRenewalPaymentSession(renewalToken, clientSessionKey, user)
            : await CheckoutSessionService.InitializeSession(slug, clientSessionKey, user);
        res.status(result.Success ? 200 : 400).json(result);
    }

    private async handleDraft(req: Request, res: Response): Promise<void> {
        const user = this.resolveActingUser();
        if (!user) {
            res.status(503).json({ Success: false, ErrorMessage: 'Checkout is not ready — the service principal is unavailable.' });
            return;
        }
        const sessionId = typeof req.body?.sessionId === 'string' ? req.body.sessionId : '';
        const clientSessionKey = typeof req.body?.clientSessionKey === 'string' ? req.body.clientSessionKey : '';
        const email = typeof req.body?.email === 'string' ? req.body.email : '';
        const lines = Array.isArray(req.body?.lines) ? (req.body.lines as CheckoutLineInput[]) : [];
        // Shape-checked by the service (CheckBillingLocation); anything that is not an object is absent.
        const rawAddress: unknown = req.body?.billingAddress;
        const billingAddress = rawAddress && typeof rawAddress === 'object' && !Array.isArray(rawAddress)
            ? (rawAddress as CheckoutBillingAddressInput)
            : null;
        // Passed through unchecked: UpdateDraft keeps the attribution and tracking only when they read, and
        // judges the answers and choices against the widget's own questions and choice groups. The
        // member token is verified server-side by the widget's registered resolver and never stored (#324).
        // Promotion codes are passed as sent; the service normalises and bounds them
        // (NormalizeCheckoutPromotionCodes).
        const result = await CheckoutSessionService.UpdateDraft(sessionId, clientSessionKey, email, lines, billingAddress, user, {
            Attribution: req.body?.attribution,
            Tracking: req.body?.tracking,
            Answers: req.body?.answers as CheckoutAnswersInput | undefined,
            Choices: req.body?.choices as CheckoutChoicesInput | undefined,
            PromotionCodes: req.body?.promotionCodes,
            MemberToken: typeof req.body?.memberToken === 'string' ? req.body.memberToken : undefined,
            BuyerContact: req.body?.buyerContact,
        });
        res.status(result.Success ? 200 : 400).json(result);
    }

    private async handlePaymentIntent(req: Request, res: Response): Promise<void> {
        const user = this.resolveActingUser();
        if (!user) {
            res.status(503).json({ Success: false, ErrorMessage: 'Checkout is not ready — the service principal is unavailable.' });
            return;
        }
        const sessionId = typeof req.body?.sessionId === 'string' ? req.body.sessionId : '';
        const clientSessionKey = typeof req.body?.clientSessionKey === 'string' ? req.body.clientSessionKey : '';
        const result = await CheckoutSessionService.OpenPaymentIntentForSession(sessionId, clientSessionKey, user, {
            AutoRenewConsent: req.body?.autoRenewConsent === true,
        });
        res.status(result.Success ? 200 : 400).json(result);
    }

    private async handleComplete(req: Request, res: Response): Promise<void> {
        const user = this.resolveActingUser();
        if (!user) {
            res.status(503).json({ Success: false, ErrorMessage: 'Checkout is not ready — the service principal is unavailable.' });
            return;
        }
        const sessionId = typeof req.body?.sessionId === 'string' ? req.body.sessionId : '';
        const clientSessionKey = typeof req.body?.clientSessionKey === 'string' ? req.body.clientSessionKey : '';
        const result = await CheckoutSessionService.CompleteCheckout(sessionId, clientSessionKey, user, {
            IPCountry: resolveIpCountryHeader(req, this.settings.IPCountryHeader),
        });
        if (!result.Success) {
            res.status(409).json(result);
            return;
        }
        // The confirmation is answered without waiting on the host's identity provider. When a host
        // registered an account step, the widget asks for it next through /checkout/account.
        res.status(200).json(HasCheckoutAccountStep() ? { ...result, AccountStep: true } : result);
        // The order's outbound events are committed by now; send them rather than waiting for the
        // minute job, so a buyer's access is not a minute late. After the response, and never
        // awaited by it: a slow or failing consumer must not hold the buyer's checkout.
        if (result.OrderID) {
            DispatchOutboundDeliveries({ OrderHeaderID: result.OrderID }, Metadata.Provider, user).catch((err) =>
                LogError(`[OrdersCheckoutEdge] outbound dispatch after session ${sessionId} completed failed: ${err instanceof Error ? err.message : String(err)}`)
            );
        }
    }

    /** The account step's outcome for a completed checkout, asking the host again only after a failure. */
    private async handleAccount(req: Request, res: Response): Promise<void> {
        const user = this.resolveActingUser();
        if (!user) {
            res.status(503).json({ Success: false, ErrorMessage: 'Checkout is not ready — the service principal is unavailable.' });
            return;
        }
        const sessionId = typeof req.body?.sessionId === 'string' ? req.body.sessionId : '';
        const clientSessionKey = typeof req.body?.clientSessionKey === 'string' ? req.body.clientSessionKey : '';
        const result = await EnsureCheckoutAccount(sessionId, clientSessionKey, user);
        res.status(result.Success ? 200 : 400).json(result);
    }

    /** Sets the password of the account this checkout created. The password is passed on, never logged. */
    private async handleAccountPassword(req: Request, res: Response): Promise<void> {
        const user = this.resolveActingUser();
        if (!user) {
            res.status(503).json({ Success: false, ErrorMessage: 'Checkout is not ready — the service principal is unavailable.' });
            return;
        }
        const sessionId = typeof req.body?.sessionId === 'string' ? req.body.sessionId : '';
        const clientSessionKey = typeof req.body?.clientSessionKey === 'string' ? req.body.clientSessionKey : '';
        const result = await SetCheckoutAccountPassword(sessionId, clientSessionKey, req.body?.password, user);
        res.status(result.Success ? 200 : 400).json(result);
    }

    /** Whether a completed checkout's access is ready, for the success screen to poll (#325). */
    private async handleAccessStatus(req: Request, res: Response): Promise<void> {
        const user = this.resolveActingUser();
        if (!user) {
            res.status(503).json({ Success: false, ErrorMessage: 'Checkout is not ready — the service principal is unavailable.' });
            return;
        }
        const sessionId = typeof req.body?.sessionId === 'string' ? req.body.sessionId : '';
        const clientSessionKey = typeof req.body?.clientSessionKey === 'string' ? req.body.clientSessionKey : '';
        const result = await GetCheckoutAccessStatus(sessionId, clientSessionKey, user);
        res.status(result.Success ? 200 : 400).json(result);
    }

    // ─── Infrastructure ──────────────────────────────────────────────────────

    /** Fixed-window limiter over a bounded, insertion-ordered map. */
    private rateLimitExceeded(clientKey: string, maxPerWindow = this.settings.RateLimitMax ?? DEFAULT_RATE_MAX_PER_WINDOW): boolean {
        const windowMs = this.settings.RateLimitWindowMs ?? DEFAULT_RATE_WINDOW_MS;
        const now = Date.now();
        const entry = this.rateWindows.get(clientKey);
        if (!entry || now - entry.windowStart >= windowMs) {
            if (this.rateWindows.size >= RATE_CACHE_MAX) {
                const oldest = this.rateWindows.keys().next().value;
                if (oldest !== undefined) {
                    this.rateWindows.delete(oldest);
                }
            }
            this.rateWindows.set(clientKey, { windowStart: now, count: 1 });
            return false;
        }
        entry.count++;
        return entry.count > maxPerWindow;
    }

    /**
     * The client IP for rate limiting and Turnstile. Ignores X-Forwarded-For unless
     * `Settings.TrustedProxyHops` is a positive integer (Nth-from-right hop).
     */
    private clientIp(req: Request): string {
        return resolveClientIp(req, this.settings.TrustedProxyHops ?? 0);
    }

    /**
     * The acting principal for checkout writes: strictly the active user named by
     * `Settings.ServiceUserEmail`. Fails closed (`undefined` -> HTTP 503, zero DB writes)
     * whenever `ServiceUserEmail` is missing, blank, unresolved, or inactive — never falling
     * back to the system/owner user (ORD-01).
     */
    private resolveActingUser(): UserInfo | undefined {
        try {
            const email = this.settings.ServiceUserEmail?.trim().toLowerCase();
            if (!email) {
                if (!this.warnedMissingServiceUser) {
                    this.warnedMissingServiceUser = true;
                    LogError('[OrdersCheckoutEdge] Settings.ServiceUserEmail is not configured — checkout fails closed with HTTP 503.');
                }
                return undefined;
            }
            const named = UserCache.Instance.Users?.find(
                (u) => u.Email?.trim().toLowerCase() === email && u.IsActive !== false
            );
            if (!named) {
                LogError(`[OrdersCheckoutEdge] Configured ServiceUserEmail '${email}' does not resolve to an active user — checkout fails closed with HTTP 503.`);
                return undefined;
            }
            return named;
        } catch {
            return undefined;
        }
    }
}

/** Tree-shaking anchor — call from the server bootstrap so @RegisterClass is retained. */
export function LoadCheckoutServerExtension(): void {
    // intentionally empty
}
