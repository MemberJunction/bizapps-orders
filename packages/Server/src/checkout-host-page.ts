/**
 * Public checkout host page — a self-contained HTML document that drives
 * `OrdersCheckoutEdge` POSTs from a browser with no Explorer shell. When the
 * `<mj-orders-checkout>` Angular Element bundle is available (`elementSrc`), the
 * page hosts that element; otherwise it renders a vanilla fallback form.
 *
 * All per-request values reach the boot script via HTML-escaped `data-*`
 * attributes (Forms host-page XSS rule): nothing attacker-controlled is
 * interpolated into the inline `<script>`.
 */

export interface CheckoutHostPageOptions {
    /** Distribution slug from `GET /checkout/:slug`. */
    slug: string;
    /**
     * URL prefix the boot script POSTs to (the extension RootPath, e.g. `/checkout`).
     * Relative so the page works behind whatever public origin MJAPI is served on.
     */
    apiRoot: string;
    /** Browser tab title before initialize returns the widget name. */
    pageTitle?: string;
    /** Per-response CSP nonce. Required so a caller cannot emit a nonce-less page. */
    cspNonce: string;
    /**
     * Relative URL of the `<mj-orders-checkout>` Angular Element bundle.
     * When set, the page hosts the reusable Angular widget (customUI, introspected
     * extension fields). When omitted, a vanilla fallback form is used.
     */
    elementSrc?: string;
    /**
     * A signed update-card link token (#289). Set, the element opens in the pay-renewal mode: it pays
     * the renewal order the token names instead of selling the widget's product.
     */
    renewalToken?: string;
    /**
     * Framed by an MJ Pages island on this same origin (`?embed=1`). Stamps `data-embed="1"`, drops the
     * full-viewport layout and adds the bridge script that reports height and the checkout funnel to
     * the parent — posted only to this page's own origin.
     */
    embed?: boolean;
    /** Compact spacing (`?compact=1`), stamped as `data-compact="1"`. Only meaningful with `embed`. */
    compact?: boolean;
}

export interface CheckoutHostSecurityOptions {
    /**
     * Allow framing by this same origin only (`frame-ancestors 'self'`, `X-Frame-Options: SAMEORIGIN`).
     * Every other directive is unchanged. Default: no framing at all.
     */
    embed?: boolean;
}

export interface CheckoutHostErrorOptions {
    message: string;
    pageTitle?: string;
    /** Per-response CSP nonce. Required so a caller cannot emit a nonce-less page. */
    cspNonce: string;
}

/** Headers for the public checkout host / error pages (CSP is nonce-based). */
export function checkoutHostSecurityHeaders(nonce: string, options?: CheckoutHostSecurityOptions): Record<string, string> {
    const n = nonce.replace(/[^A-Za-z0-9+/=_-]/g, '');
    const embed = options?.embed === true;
    const csp = [
        "default-src 'none'",
        "base-uri 'none'",
        "form-action 'none'",
        embed ? "frame-ancestors 'self'" : "frame-ancestors 'none'",
        `script-src 'nonce-${n}' 'self' https://js.stripe.com https://challenges.cloudflare.com`,
        `style-src 'nonce-${n}' 'self'`,
        "img-src 'self' data: https://*.stripe.com",
        'frame-src https://js.stripe.com https://*.js.stripe.com https://hooks.stripe.com https://*.stripe.com https://*.hcaptcha.com https://newassets.hcaptcha.com https://challenges.cloudflare.com',
        "connect-src 'self' https://api.stripe.com https://m.stripe.network",
    ].join('; ');
    return {
        'Content-Security-Policy': csp,
        'X-Frame-Options': embed ? 'SAMEORIGIN' : 'DENY',
        'Referrer-Policy': 'no-referrer',
        'X-Content-Type-Options': 'nosniff',
        'Cache-Control': 'no-store',
    };
}

/** Escape a string for safe insertion into HTML text content. */
export function escapeHtml(value: string): string {
    return value
        .replace(/&/g, '&amp;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;');
}

/** Escape a string for safe insertion into a double-quoted HTML attribute. */
export function escapeAttr(value: string): string {
    return escapeHtml(value).replace(/"/g, '&quot;');
}

export function renderCheckoutHostPage(options: CheckoutHostPageOptions): string {
    const title = escapeHtml(options.pageTitle ?? 'Checkout');
    const slug = escapeAttr(options.slug);
    const apiRoot = escapeAttr(options.apiRoot);
    const nonceAttr = ` nonce="${escapeAttr(options.cspNonce)}"`;
    const elementSrc = options.elementSrc ? escapeAttr(options.elementSrc) : '';
    const renewal = options.renewalToken ? ` renewal-token="${escapeAttr(options.renewalToken)}"` : '';
    const embed = options.embed === true;
    // Fixed literals only: request values never reach these attributes or the bridge script.
    const embedAttrs = embed ? ` data-embed="1"${options.compact === true ? ' data-compact="1"' : ''}` : '';
    const bridge = embed ? `\n  <script${nonceAttr}>${EMBED_BRIDGE_SCRIPT}</script>` : '';
    const elementCompact = embed && options.compact === true ? ' compact="true"' : '';
    if (elementSrc) {
        return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
  <meta name="robots" content="noindex" />
  <title>${title}</title>
  <style${nonceAttr}>${PAGE_CSS}</style>
  <script type="module" src="${elementSrc}"${nonceAttr}></script>
</head>
<body${embedAttrs}>
  <main class="mj-co"${embedAttrs}>
    <mj-orders-checkout slug="${slug}" api-root="${apiRoot}" csp-nonce="${escapeAttr(options.cspNonce)}"${renewal}${elementCompact}></mj-orders-checkout>
  </main>${bridge}
</body>
</html>`;
    }
    return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
  <meta name="robots" content="noindex" />
  <title>${title}</title>
  <style${nonceAttr}>${PAGE_CSS}</style>
</head>
<body${embedAttrs}>
  <main class="mj-co" id="mj-co" data-slug="${slug}" data-api-root="${apiRoot}"${embedAttrs}>
    <p class="mj-co__status" role="status">Loading checkout…</p>
  </main>
  <div id="mj-co-turnstile"></div>
  <script${nonceAttr}>${BOOT_SCRIPT}</script>${bridge}
</body>
</html>`;
}

export function renderCheckoutHostErrorPage(options: CheckoutHostErrorOptions): string {
    const title = escapeHtml(options.pageTitle ?? 'Checkout unavailable');
    const message = escapeHtml(options.message);
    const nonceAttr = ` nonce="${escapeAttr(options.cspNonce)}"`;
    return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
  <meta name="robots" content="noindex" />
  <title>${title}</title>
  <style${nonceAttr}>${PAGE_CSS}</style>
</head>
<body>
  <main class="mj-co">
    <p class="mj-co__error" role="alert">${message}</p>
  </main>
</body>
</html>`;
}

const PAGE_CSS = `
:root {
  color-scheme: light dark;
  --co-bg: #f8fafc;
  --co-text: #0f172a;
  --co-font: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
  --co-error: #b3261e;
  --co-ok: #0f7b3b;
  --co-border: #c9cdd4;
  --co-surface: #fff;
  --co-primary: #2563eb;
}
* { box-sizing: border-box; }
html, body { margin: 0; padding: 0; min-height: 100%; }
body {
  background: var(--co-bg);
  color: var(--co-text);
  font-family: var(--co-font);
  -webkit-text-size-adjust: 100%;
  min-height: 100vh;
}
.mj-co {
  max-width: 36rem;
  margin: 0 auto;
  padding: clamp(1.5rem, 5vw, 3rem) clamp(1rem, 4vw, 2rem);
}
.mj-co__status, .mj-co__error, .mj-co__ok {
  font-size: 1.0625rem;
  line-height: 1.5;
}
.mj-co__error { color: var(--co-error); }
.mj-co__ok { color: var(--co-ok); }
.mj-co h1 { font-size: 1.5rem; margin: 0 0 0.5rem; }
.mj-co p { margin: 0 0 1rem; }
.mj-co label { display: block; font-weight: 600; margin: 0.75rem 0 0.25rem; }
.mj-co input:not([type=checkbox]):not([type=radio]), .mj-co select, .mj-co textarea {
  width: 100%;
  padding: 0.5rem 0.65rem;
  border: 1px solid var(--co-border);
  border-radius: 6px;
  font: inherit;
  background: var(--co-surface);
  color: inherit;
}
.mj-co button {
  margin-top: 1.25rem;
  padding: 0.65rem 1.1rem;
  border: 0;
  border-radius: 6px;
  background: var(--co-primary);
  color: #fff;
  font: inherit;
  font-weight: 600;
  cursor: pointer;
}
.mj-co button[disabled] { opacity: 0.6; cursor: not-allowed; }
.mj-co__total { font-weight: 600; margin-top: 1rem; }
.mj-co__unit { border: 1px solid var(--mj-border-default, #d0d5dd); border-radius: 6px; margin: 1rem 0 0; padding: 0.5rem 1rem 1rem; }
.mj-co__unit legend { font-weight: 600; padding: 0 0.25rem; }
#mj-co-card { margin-top: 1rem; }
body[data-embed="1"] { background: transparent; min-height: 0; }
body[data-embed="1"] .mj-co { padding: 1rem; }
body[data-embed="1"][data-compact="1"] .mj-co { padding: 0.5rem; }
body[data-embed="1"][data-compact="1"] .mj-co h1 { font-size: 1.25rem; }
body[data-embed="1"][data-compact="1"] .mj-co label { margin: 0.5rem 0 0.2rem; }
`;

/**
 * Static boot script. Per-request values are read from `#mj-co` data-* attributes
 * at runtime — never spliced into this string.
 */
const BOOT_SCRIPT = `
(function () {
  var host = document.getElementById('mj-co');
  var slug = host.getAttribute('data-slug') || '';
  var apiRoot = (host.getAttribute('data-api-root') || '/checkout').replace(/\\/+$/, '');

  function showError(msg) {
    host.innerHTML = '';
    var p = document.createElement('p');
    p.className = 'mj-co__error';
    p.setAttribute('role', 'alert');
    p.textContent = msg;
    host.appendChild(p);
  }
  function setStatus(msg) {
    var el = host.querySelector('.mj-co__status');
    if (el) el.textContent = msg;
  }
  function clientKey() {
    var storageKey = 'mj-checkout-key:' + slug;
    try {
      var existing = sessionStorage.getItem(storageKey);
      if (existing) return existing;
    } catch (e) {}
    var key;
    if (window.crypto && crypto.randomUUID) {
      key = crypto.randomUUID();
    } else if (window.crypto && crypto.getRandomValues) {
      var b = new Uint8Array(16);
      crypto.getRandomValues(b);
      b[6] = (b[6] & 0x0f) | 0x40;
      b[8] = (b[8] & 0x3f) | 0x80;
      var hex = [];
      for (var i = 0; i < 16; i++) hex.push(('0' + b[i].toString(16)).slice(-2));
      key = hex.slice(0, 4).join('') + '-' + hex.slice(4, 6).join('') + '-' + hex.slice(6, 8).join('') + '-' + hex.slice(8, 10).join('') + '-' + hex.slice(10, 16).join('');
    } else {
      showError('Checkout requires a secure random source. Open this page over HTTPS.');
      return '';
    }
    try { sessionStorage.setItem(storageKey, key); } catch (e) {}
    return key;
  }
  // A reply that is not the edge's JSON: a gateway error page (a 504 when /complete outlasts the
  // proxy in front of the server) or no reply at all. Its message is for the buyer, never a parser error.
  function transportError(httpStatus) {
    var e = new Error('Checkout could not reach the server. Please try again.');
    e.transport = true;
    e.httpStatus = httpStatus;
    return e;
  }
  function post(path, body) {
    return fetch(apiRoot + path, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      credentials: 'same-origin',
      body: JSON.stringify(body)
    }).then(function (res) {
      return res.json().then(function (json) {
        if (!json || typeof json !== 'object') throw transportError(res.status);
        json._httpStatus = res.status;
        return json;
      }, function () { throw transportError(res.status); });
    }, function () { throw transportError(null); });
  }
  // Turnstile (#592): the edge's 403 names the site key, since the widget configuration only
  // arrives with /initialize. Render the challenge, retry once; a token works once, so every
  // later gated call asks for a fresh one.
  var turnstileSiteKey = null;
  var turnstileWidget = null;
  var turnstileWaiting = null;
  function loadTurnstile() {
    return new Promise(function (resolve, reject) {
      if (window.turnstile) { resolve(window.turnstile); return; }
      var s = document.createElement('script');
      s.src = 'https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit';
      s.onload = function () {
        if (!window.turnstile) { reject(new Error('Human verification did not load.')); return; }
        resolve(window.turnstile);
      };
      s.onerror = function () { reject(new Error('Could not load human verification. Check your connection and try again.')); };
      document.head.appendChild(s);
    });
  }
  function turnstileToken(siteKey) {
    return loadTurnstile().then(function (ts) {
      return new Promise(function (resolve, reject) {
        turnstileWaiting = { resolve: resolve, reject: reject };
        if (turnstileWidget === null) {
          turnstileWidget = ts.render(document.getElementById('mj-co-turnstile'), {
            sitekey: siteKey,
            execution: 'execute',
            appearance: 'interaction-only',
            callback: function (token) {
              var w = turnstileWaiting; turnstileWaiting = null;
              if (w) w.resolve(token);
            },
            'error-callback': function () {
              var w = turnstileWaiting; turnstileWaiting = null;
              if (w) w.reject(new Error('Human verification failed. Please try again.'));
              return true;
            }
          });
        } else {
          ts.reset(turnstileWidget);
        }
        ts.execute(turnstileWidget);
      });
    });
  }
  function turnstileChallenge(reply) {
    return reply && reply._httpStatus === 403 && reply.TurnstileRequired === true && typeof reply.TurnstileSiteKey === 'string' && reply.TurnstileSiteKey
      ? reply.TurnstileSiteKey
      : null;
  }
  function withToken(body, token) {
    var copy = {};
    for (var k in body) copy[k] = body[k];
    copy.turnstileToken = token;
    return copy;
  }
  function postGated(path, body) {
    var first = turnstileSiteKey
      ? turnstileToken(turnstileSiteKey).then(function (token) { return post(path, withToken(body, token)); })
      : post(path, body);
    return first.then(function (reply) {
      var siteKey = turnstileChallenge(reply);
      if (!siteKey) return reply;
      turnstileSiteKey = siteKey;
      return turnstileToken(siteKey).then(function (token) { return post(path, withToken(body, token)); });
    });
  }
  // /complete once the buyer has paid. The server may still be booking the order when the reply is
  // a gateway error, or when it answers that the session is Processing; it is replay-safe, so ask
  // again every 3 s for up to 2 min. Resolves { _delayed: true } when the wait runs out.
  function completeCheckout(body, onWaiting) {
    var deadline = Date.now() + 120000;
    var waiting = false;
    function attempt() {
      return postGated('/complete', body).then(function (reply) {
        return reply && reply.Success !== true && reply.Status === 'Processing' ? null : reply;
      }, function (err) {
        if (err && err.transport) return null;
        throw err;
      }).then(function (reply) {
        if (reply) return reply;
        if (!waiting) { waiting = true; onWaiting(); }
        if (Date.now() >= deadline) return { _delayed: true };
        return new Promise(function (resolve) { setTimeout(resolve, 3000); }).then(attempt);
      });
    }
    return attempt();
  }
  function fieldValue(el) {
    if (el.type === 'checkbox') return el.checked;
    if (el.type === 'number') return el.value === '' ? '' : Number(el.value);
    return el.value;
  }
  function loadStripe(pk) {
    return new Promise(function (resolve, reject) {
      // Reuse the same Stripe instance that created the Card Element. A second
      // Stripe(pk) object cannot confirm that element (Stripe.js throws).
      if (stripe) { resolve(stripe); return; }
      function inst() {
        stripe = window.Stripe(pk);
        resolve(stripe);
      }
      if (window.Stripe) { inst(); return; }
      var s = document.createElement('script');
      s.src = 'https://js.stripe.com/v3/';
      s.onload = function () {
        if (!window.Stripe) { reject(new Error('Stripe.js did not load')); return; }
        inst();
      };
      s.onerror = function () { reject(new Error('Could not load Stripe.js')); };
      document.head.appendChild(s);
    });
  }

  if (!slug) {
    showError('This checkout link is missing its reference. Please check the link and try again.');
    return;
  }

  var sessionKey = clientKey();
  if (!sessionKey) return;
  var sessionId = '';
  var config = {};
  var stripe = null;
  var cardElement = null;

  postGated('/initialize', { slug: slug, clientSessionKey: sessionKey }).then(function (init) {
    if (!init || !init.Success) {
      showError((init && init.ErrorMessage) || 'This checkout is not available.');
      return;
    }
    sessionId = init.SessionID;
    config = init.Configuration || {};
    var productId = config.productId;
    if (!productId) {
      showError('This checkout is not configured with a product.');
      return;
    }

    host.innerHTML = '';
    var h1 = document.createElement('h1');
    h1.textContent = config.title || init.WidgetName || 'Checkout';
    host.appendChild(h1);
    if (config.description) {
      var desc = document.createElement('p');
      desc.textContent = config.description;
      host.appendChild(desc);
    }

    var form = document.createElement('form');
    form.setAttribute('novalidate', 'novalidate');

    // parent and idSuffix place a field inside one unit's fieldset; the field keeps its name, and
    // each unit's values are read from its own fieldset.
    function addField(name, label, type, required, placeholder, options, parent, idSuffix) {
      var into = parent || form;
      var id = 'mj-co-' + name + (idSuffix || '');
      var lab = document.createElement('label');
      lab.setAttribute('for', id);
      lab.textContent = label + (required ? ' *' : '');
      into.appendChild(lab);
      var input;
      if (type === 'select' && options && options.length) {
        input = document.createElement('select');
        var blank = document.createElement('option');
        blank.value = '';
        blank.textContent = '';
        input.appendChild(blank);
        options.forEach(function (opt) {
          var o = document.createElement('option');
          if (typeof opt === 'object' && opt) {
            o.value = String(opt.value);
            o.textContent = String(opt.label);
          } else {
            o.value = String(opt);
            o.textContent = String(opt);
          }
          input.appendChild(o);
        });
      } else if (type === 'textarea') {
        input = document.createElement('textarea');
        input.rows = 3;
      } else if (type === 'boolean') {
        input = document.createElement('input');
        input.type = 'checkbox';
      } else {
        input = document.createElement('input');
        input.type = type === 'number' ? 'number' : (type === 'date' ? 'date' : 'text');
      }
      input.id = id;
      input.name = name;
      if (placeholder && input.placeholder !== undefined) input.placeholder = placeholder;
      if (required && input.type !== 'checkbox') input.required = true;
      into.appendChild(input);
      return input;
    }

    addField('email', 'Email', 'text', true, 'you@example.com');
    var countryInput = addField('country', 'Country', 'text', true, 'US');
    countryInput.value = 'US';
    var stateInput = addField('stateProvince', 'State / Province', 'text', false, 'NY');
    var postalInput = addField('postalCode', 'Postal / ZIP code', 'text', false, '10001');
    var qtyInput = null;
    if (config.allowQuantity !== false) {
      qtyInput = addField('quantity', 'Quantity', 'number', true, '1');
      qtyInput.min = '1';
      qtyInput.value = '1';
      if (config.maxQuantity) qtyInput.max = String(config.maxQuantity);
    }

    var extFields = Array.isArray(config.extensionFields) ? config.extensionFields : [];
    // A per-unit product books one line per unit, and the server refuses a line whose number of
    // detail sets differs from its quantity (#876). So it gets one set of fields per unit, redrawn
    // as the quantity changes, as the Angular element does.
    // Each unit's set carries every extension field. Without per-unit sets, email and the address
    // fields are already drawn above for the buyer, so a same-named extension field is left out.
    function isBuyerField(name) {
      return name === 'email' || name === 'country' || name === 'stateProvince' || name === 'postalCode';
    }
    var perUnit = (config.unitMode === 'perUnit' || config.isEvent === true) && extFields.length > 0;
    var unitFields = extFields.filter(function (f) { return f && f.name && (perUnit || !isBuyerField(f.name)); });
    var unitsBox = null;
    function unitCount() {
      var n = qtyInput ? parseInt(qtyInput.value, 10) || 1 : 1;
      var max = config.maxQuantity ? Number(config.maxQuantity) : 50;
      return Math.max(1, Math.min(n, max));
    }
    function readUnit(scope) {
      var values = {};
      unitFields.forEach(function (f) {
        var el = scope.elements.namedItem(f.name);
        if (el && 'type' in el) values[f.name] = fieldValue(el);
      });
      return values;
    }
    function unitSets() {
      return unitsBox ? Array.prototype.slice.call(unitsBox.querySelectorAll('fieldset.mj-co__unit')) : [];
    }
    function renderUnits() {
      var kept = unitSets().map(readUnit);
      unitsBox.innerHTML = '';
      var n = unitCount();
      for (var i = 0; i < n; i++) {
        var set = document.createElement('fieldset');
        set.className = 'mj-co__unit';
        var legend = document.createElement('legend');
        legend.textContent = 'Item ' + (i + 1);
        set.appendChild(legend);
        unitsBox.appendChild(set);
        unitFields.forEach(function (f) {
          var input = addField(f.name, f.label || f.name, f.type || 'text', !!f.required, f.placeholder || '', f.options, set, '-' + (i + 1));
          var prior = kept[i] ? kept[i][f.name] : undefined;
          if (prior === undefined || prior === '') return;
          if (input.type === 'checkbox') input.checked = prior === true;
          else input.value = String(prior);
        });
      }
    }
    if (perUnit) {
      unitsBox = document.createElement('div');
      form.appendChild(unitsBox);
      renderUnits();
      if (qtyInput) {
        qtyInput.addEventListener('input', renderUnits);
        qtyInput.addEventListener('change', renderUnits);
      }
    } else {
      unitFields.forEach(function (f) {
        addField(f.name, f.label || f.name, f.type || 'text', !!f.required, f.placeholder || '', f.options);
      });
    }

    var cardMount = document.createElement('div');
    cardMount.id = 'mj-co-card';
    form.appendChild(cardMount);

    var totalEl = document.createElement('p');
    totalEl.className = 'mj-co__total';
    form.appendChild(totalEl);

    var status = document.createElement('p');
    status.className = 'mj-co__status';
    status.setAttribute('role', 'status');
    form.appendChild(status);

    var submit = document.createElement('button');
    submit.type = 'submit';
    // An embedding MJ Pages block may relabel the button (the embed bridge stamps the label here).
    submit.textContent = host.getAttribute('data-button-label') || 'Continue';
    submit.className = 'mj-co__submit';
    form.appendChild(submit);
    host.appendChild(form);

    form.addEventListener('submit', function (ev) {
      ev.preventDefault();
      submit.disabled = true;
      // The same funnel events <mj-orders-checkout> dispatches, so an embedding page sees one contract.
      host.dispatchEvent(new CustomEvent('checkout-state-change', { bubbles: true, composed: true, detail: { state: 'PROCESSING' } }));
      status.textContent = 'Pricing…';
      // By id: a per-unit form can hold an attendee field also named email.
      var emailEl = document.getElementById('mj-co-email');
      var email = emailEl && 'value' in emailEl ? String(emailEl.value || '').trim() : '';
      var billingAddress = {
        Country: countryInput ? String(countryInput.value || '').trim().toUpperCase() : '',
        StateProvince: stateInput ? String(stateInput.value || '').trim().toUpperCase() : '',
        PostalCode: postalInput ? String(postalInput.value || '').trim() : ''
      };
      var qty = qtyInput ? Math.max(1, parseInt(qtyInput.value, 10) || 1) : 1;
      var line = { ProductID: productId, Quantity: qty };
      if (perUnit) {
        var units = unitSets().map(readUnit);
        line.ExtensionData = { EntityName: config.extensionEntityName, Fields: units[0] || {}, Units: units };
      } else {
        var extensionFields = readUnit(form);
        if (Object.keys(extensionFields).length) {
          line.ExtensionData = { EntityName: config.extensionEntityName, Fields: extensionFields };
        }
      }
      var finishing = function () { status.textContent = 'Payment received. Finishing your order…'; };
      post('/draft', {
        sessionId: sessionId,
        clientSessionKey: sessionKey,
        email: email,
        lines: [line],
        billingAddress: billingAddress
      }).then(function (draft) {
        if (!draft || !draft.Success) {
          throw new Error((draft && draft.ErrorMessage) || 'Could not price this checkout.');
        }
        var total = typeof draft.TotalGross === 'number' ? draft.TotalGross : 0;
        totalEl.textContent = 'Total: ' + total.toFixed(2);
        if (!draft.RequiresPayment) {
          status.textContent = 'Completing…';
          return completeCheckout({ sessionId: sessionId, clientSessionKey: sessionKey }, finishing);
        }
        status.textContent = 'Opening payment…';
        return post('/payment-intent', { sessionId: sessionId, clientSessionKey: sessionKey }).then(function (intent) {
          if (!intent || !intent.Success || !intent.ClientSecret) {
            throw new Error((intent && intent.ErrorMessage) || 'Could not start payment.');
          }
          // Resolved server-side by ResolveCheckoutPublishableKey: the provider's env key, else the widget's.
          var pk = config.stripePublishableKey;
          if (!pk) {
            throw new Error('This checkout requires card payment, but no Stripe publishable key is configured. Set <CredentialsRef>_PUBLISHABLE_KEY for the payment provider of the widget on the server, or stripePublishableKey on the widget.');
          }
          return loadStripe(pk).then(function (stripeInst) {
            stripe = stripeInst;
            if (!cardElement) {
              var elements = stripe.elements();
              cardElement = elements.create('card');
              cardElement.mount('#mj-co-card');
              status.textContent = 'Enter card details and submit again to pay.';
              submit.textContent = 'Pay';
              submit.disabled = false;
              form.dataset.payReady = '1';
              return { _waitForCard: true };
            }
            status.textContent = 'Confirming payment…';
            return stripe.confirmCardPayment(intent.ClientSecret, {
              payment_method: {
                card: cardElement,
                billing_details: {
                  email: email,
                  address: {
                    country: billingAddress.Country,
                    state: billingAddress.StateProvince,
                    postal_code: billingAddress.PostalCode
                  }
                }
              }
            }).then(function (result) {
              if (result.error) throw new Error(result.error.message || 'Payment failed.');
              status.textContent = 'Completing…';
              return completeCheckout({ sessionId: sessionId, clientSessionKey: sessionKey }, finishing);
            });
          });
        });
      }).then(function (done) {
        if (!done || done._waitForCard) return;
        if (done._delayed) {
          // Paid, but not confirmed within the wait: the form goes, so the buyer cannot pay twice.
          host.innerHTML = '';
          var late = document.createElement('p');
          late.className = 'mj-co__ok';
          late.setAttribute('role', 'status');
          late.textContent = 'Your payment went through, but confirming your order is taking longer than usual. Please do not pay again. Contact support if you need your order confirmation.';
          host.appendChild(late);
          return;
        }
        if (!done.Success) {
          throw new Error(done.ErrorMessage || 'Could not complete checkout.');
        }
        // An outbound DOM event for the embedding page, never a request: no personal data, only ids,
        // the order number, the SERVER's charged total (from /complete) and the currency.
        var completeDetail = {
          sessionId: sessionId,
          orderId: typeof done.OrderID === 'string' ? done.OrderID : null,
          orderNumber: done.OrderNumber ? String(done.OrderNumber) : null,
          currency: typeof config.currency === 'string' && config.currency.trim() ? config.currency.trim().toUpperCase() : null
        };
        completeDetail.amount = typeof done.TotalGross === 'number' ? done.TotalGross : null;
        host.dispatchEvent(new CustomEvent('checkout-complete', { bubbles: true, composed: true, detail: completeDetail }));
        host.innerHTML = '';
        var ok = document.createElement('p');
        ok.className = 'mj-co__ok';
        ok.setAttribute('role', 'status');
        ok.textContent = config.successMessage || ('Thank you. Order ' + (done.OrderNumber || '') + ' is confirmed.');
        host.appendChild(ok);
        if (config.redirectUrl) {
          // The landing page learns which order completed from ?order= (#295). Only the order
          // number: a URL lands in history, logs and referrers.
          var target = config.redirectUrl;
          if (done.OrderNumber) {
            try {
              var u = new URL(target, window.location.href);
              u.searchParams.set('order', String(done.OrderNumber));
              target = u.toString();
            } catch (e) { /* unreadable URL: redirect unchanged */ }
          }
          window.location.href = target;
        }
      }).catch(function (err) {
        status.textContent = '';
        var existing = form.querySelector('.mj-co__error');
        if (existing) existing.remove();
        var p = document.createElement('p');
        p.className = 'mj-co__error';
        p.setAttribute('role', 'alert');
        p.textContent = err && err.message ? err.message : 'Checkout failed.';
        form.insertBefore(p, submit);
        submit.disabled = false;
      });
    });
  }).catch(function (err) {
    var msg = err && /human verification/i.test(err.message || '') ? err.message : 'Checkout is temporarily unavailable. Please try again.';
    showError(msg);
  });
})();
`;


/**
 * Embed bridge (`?embed=1` only). Reports the page height and the checkout funnel to the MJ Pages
 * island that framed this page. Posts ONLY to this page's own origin — never `'*'` — so nothing
 * reaches a parent on another origin (which `frame-ancestors 'self'` already refuses to render).
 * Reads the slug from the element's / host's attributes; no request value is spliced in here.
 */
const EMBED_BRIDGE_SCRIPT = `
(function () {
  if (!window.parent || window.parent === window) return;
  var origin = window.location.origin;
  var element = document.querySelector('mj-orders-checkout');
  var fallbackHost = document.getElementById('mj-co');
  var slug = (element && element.getAttribute('slug')) || (fallbackHost && fallbackHost.getAttribute('data-slug')) || '';
  function send(message) {
    message.source = 'mj-orders-checkout';
    message.slug = slug;
    try { window.parent.postMessage(message, origin); } catch (e) {}
  }
  function text(value) { return typeof value === 'string' && value ? value : null; }
  function amount(value) { return typeof value === 'number' && isFinite(value) ? value : null; }
  var lastHeight = 0;
  function reportHeight() {
    // Observers can fire while the frame is torn down, after its document is gone.
    if (typeof document === 'undefined' || !document || !document.body || !document.documentElement) return;
    var height = Math.ceil(document.body.getBoundingClientRect().height || document.body.scrollHeight || 0);
    if (height > 0 && height !== lastHeight) {
      lastHeight = height;
      send({ type: 'resize', height: height });
    }
  }
  if (window.ResizeObserver) new ResizeObserver(reportHeight).observe(document.body);
  if (window.MutationObserver) new MutationObserver(reportHeight).observe(document.body, { childList: true, subtree: true, attributes: true });
  window.addEventListener('load', reportHeight);
  reportHeight();
  var started = false;
  var completed = {};
  function checkoutStarted() {
    if (started) return;
    started = true;
    send({ type: 'checkout-started' });
  }
  document.addEventListener('checkout-state-change', function (ev) {
    if (ev.detail && ev.detail.state === 'PROCESSING') checkoutStarted();
  }, true);
  // First focus inside the checkout starts the funnel, for the element and the vanilla form alike.
  if (element) element.addEventListener('focusin', checkoutStarted);
  if (fallbackHost) fallbackHost.addEventListener('focusin', checkoutStarted);
  document.addEventListener('checkout-complete', function (ev) {
    var d = ev.detail || {};
    // One per order (else session): a reset checkout that completes a second order reports it.
    var key = text(d.orderId) || text(d.sessionId) || '__default__';
    if (completed[key]) return;
    completed[key] = true;
    checkoutStarted();
    var currency = text(d.currency);
    send({
      type: 'checkout-completed',
      orderId: text(d.orderId),
      orderNumber: text(d.orderNumber),
      sessionId: text(d.sessionId),
      amount: amount(d.amount),
      currency: currency ? currency.toUpperCase() : null
    });
  }, true);
  // The island's presentation settings. Only from the parent window on this origin; the label is
  // applied as an attribute or textContent, never as markup.
  window.addEventListener('message', function (ev) {
    if (ev.origin !== origin || ev.source !== window.parent) return;
    var data = ev.data;
    if (!data || typeof data !== 'object' || data.source !== 'mj-orders-checkout-host' || data.type !== 'configure') return;
    var label = typeof data.buttonLabel === 'string' ? data.buttonLabel.trim().slice(0, 80) : '';
    if (!label) return;
    if (element) element.setAttribute('button-label', label);
    if (fallbackHost) {
      fallbackHost.setAttribute('data-button-label', label);
      var submit = fallbackHost.querySelector('button.mj-co__submit');
      if (submit) submit.textContent = label;
    }
  });
})();
`;
