---
"@mj-biz-apps/orders-ng": patch
---

Explicitly style `.mj-qty-btn` text color, margin, and padding (and reset margins on `.mj-qty-input`, `.mj-btn-link`, and `.mj-checkout-promo__apply`) so host-page `button` rules such as `.mj-co button` cannot render `-`/`+` quantity controls as white-on-white or misalign them.
