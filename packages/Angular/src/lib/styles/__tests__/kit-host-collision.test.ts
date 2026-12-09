/**
 * The kit must not ship a rule that overrides host markup sharing one of its generic class names
 * (MemberJunction/MJ#7515).
 *
 * The section shell loads `orders-kit.css` with ViewEncapsulation.None, so once any Orders section
 * renders, every rule in it is global for the rest of the session. A bare utility such as
 * `.hidden { display: none !important; }` then wins over MJ's own `.shell-container.hidden`
 * (visibility only, layout box kept): Explorer's whole tab area collapsed to 0x0 while the shell
 * was loading, and MJ's records region gave up on its 0-size container and stayed empty. The same
 * rule removed every "available field" row from MJ's view-config panel, which marks those rows
 * `column-item hidden`.
 *
 * `!important` is what makes a collision unrecoverable: the host's own, more specific rule cannot
 * win. So a rule that MJ or another app's markup can match — one naming no class or element this
 * app owns — must not carry it.
 */
import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';

const kit = readFileSync(join(import.meta.dirname, '..', 'orders-kit.css'), 'utf8').replace(/\/\*[\s\S]*?\*\//g, '');

interface KitRule {
    Selector: string;
    Body: string;
}

/** Every style rule in the sheet, one entry per comma-separated selector, @media bodies included. */
function kitRules(): KitRule[] {
    const rules: KitRule[] = [];
    // `[^{}]` on both sides matches innermost rules only, so an @media block contributes the rules
    // inside it and never its own prelude.
    for (const match of kit.matchAll(/([^{}]+)\{([^{}]*)\}/g)) {
        for (const raw of match[1].split(',')) {
            rules.push({ Selector: raw.trim(), Body: match[2] });
        }
    }
    return rules;
}

/**
 * True when the selector names something this app owns — the `mjo-` / `mj-` / `fe-` class
 * prefixes or an `mjo-` element such as `mjo-section-shell` — so host markup cannot match it.
 * A selector built only from generic names (`.hidden`, `.row`, `kbd`) can match anyone's markup.
 */
function isAppOwned(selector: string): boolean {
    return /\.(mjo|mj|fe)-|(^|[\s>+~(])mjo-/.test(selector);
}

describe('orders-kit host collisions', () => {
    it('finds the kit rules', () => {
        expect(kitRules().length).toBeGreaterThan(100);
    });

    it('puts !important only on rules that host markup cannot match', () => {
        const reachable = kitRules()
            .filter((r) => !isAppOwned(r.Selector) && /!important/.test(r.Body))
            .map((r) => `${r.Selector} { ${r.Body.trim()} }`);
        expect(reachable, 'these global rules override MJ / other-app markup that uses the same class name').toEqual([]);
    });

    it('does not style the bare .hidden class MJ Explorer uses for its own loading state', () => {
        const bareHidden = kitRules()
            .filter((r) => /\.hidden(?![\w-])/.test(r.Selector))
            .map((r) => r.Selector);
        expect(bareHidden).toEqual([]);
    });
});
