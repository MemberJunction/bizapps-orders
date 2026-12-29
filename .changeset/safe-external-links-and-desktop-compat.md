---
"@mj-biz-apps/orders-ng": patch
---

Harden external link and `mailto:` dispatch in `DispatchFormNavigation` for Explorer and Electron desktop compatibility:

- Validate `external-link` URLs to allow only `https:` and `http:` protocols (rejecting control characters, relative paths, and unsafe schemes) and always open via `window.open(url, '_blank', 'noopener,noreferrer')` rather than `'_self'`.
- Dispatch validated `mailto:` links via a detached `<a href="mailto:...">` click instead of `window.open(..., '_self')` so Electron never disrupts the main frame.
