/**
 * Orders' global CSS must not override host markup that shares one of its class names
 * (MemberJunction/MJ#7515).
 *
 * The section shell loads `orders-kit.css` with ViewEncapsulation.None, so once any Orders section
 * renders, every rule in it is global for the rest of the session. The same holds for the inline
 * `styles` of every other ViewEncapsulation.None component. A bare utility such as
 * `.hidden { display: none !important; }` then wins over MJ's own `.shell-container.hidden`
 * (visibility only, layout box kept): Explorer's whole tab area collapsed to 0x0 while the shell
 * was loading, and MJ's records region gave up on its 0-size container and stayed empty. The same
 * rule removed every "available field" row from MJ's view-config panel, which marks those rows
 * `column-item hidden`.
 *
 * `!important` is what makes a collision unrecoverable: the host's own, more specific rule cannot
 * win. So a rule that MJ or another app's markup can match must not carry it. Only the `mjo-`
 * prefix is this app's: `mj-` is MJ's own (see the NAMING note at the top of `orders-kit.css`).
 */
import { describe, expect, it } from 'vitest';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';

const libRoot = join(import.meta.dirname, '..', '..');

interface CssRule {
    Selector: string;
    /** The rule's own declarations, without any nested rule blocks. */
    Declarations: string;
    /** True when the rule's body holds nested rules (native CSS nesting). */
    HasNestedRules: boolean;
}

interface GlobalSheet {
    Source: string;
    Css: string;
}

/** At-rules whose blocks hold ordinary style rules that apply globally. */
const groupingAtRule = /^@(media|supports|layer|container|document)\b/i;

/** Index of the `}` that closes the block opened at `open`, or -1 when the block never closes. */
function closingBrace(css: string, open: number): number {
    let depth = 0;
    for (let i = open; i < css.length; i++) {
        if (css[i] === '{') depth++;
        else if (css[i] === '}' && --depth === 0) return i;
    }
    return -1;
}

/** Splits `text` on commas only where they are outside every (), so `:is(.a, .b)` stays whole. */
function splitSelectorList(text: string): string[] {
    const parts: string[] = [];
    let depth = 0;
    let start = 0;
    for (let i = 0; i < text.length; i++) {
        if (text[i] === '(') depth++;
        else if (text[i] === ')') depth--;
        else if (text[i] === ',' && depth === 0) {
            parts.push(text.slice(start, i));
            start = i + 1;
        }
    }
    parts.push(text.slice(start));
    return parts.map((p) => p.trim()).filter((p) => p.length > 0);
}

/** The text of `body` with every nested `{...}` block removed: the rule's own declarations. */
function ownDeclarations(body: string): string {
    let out = '';
    let depth = 0;
    for (const ch of body) {
        if (ch === '{') depth++;
        else if (ch === '}') depth--;
        else if (depth === 0) out += ch;
    }
    return out;
}

/**
 * Every style rule in `css`, one entry per selector in its selector list. Rules inside grouping
 * at-rules (`@media`, `@supports`, ...) are included; `@keyframes`, `@font-face` and similar are
 * skipped because their blocks hold no selectors.
 */
function parseRules(css: string): CssRule[] {
    const text = css.replace(/\/\*[\s\S]*?\*\//g, '');
    const rules: CssRule[] = [];
    let cursor = 0;
    while (cursor < text.length) {
        const open = text.indexOf('{', cursor);
        if (open === -1) break;
        const close = closingBrace(text, open);
        if (close === -1) throw new Error(`Unbalanced braces after: ${text.slice(cursor, open).trim().slice(0, 80)}`);
        // The prelude starts after the previous statement: a `}` or a `;`-terminated at-rule such as @import.
        const prelude = text.slice(cursor, open).split(';').pop()!.trim();
        const body = text.slice(open + 1, close);
        if (groupingAtRule.test(prelude)) {
            rules.push(...parseRules(body));
        } else if (!prelude.startsWith('@')) {
            for (const selector of splitSelectorList(prelude)) {
                rules.push({ Selector: selector, Declarations: ownDeclarations(body), HasNestedRules: body.includes('{') });
            }
        }
        cursor = close + 1;
    }
    return rules;
}

/** `selector` with every `:not(...)` removed: a negation never makes a selector this app's own. */
function withoutNegations(selector: string): string {
    let out = selector;
    for (let start = out.search(/:not\(/i); start !== -1; start = out.search(/:not\(/i)) {
        let depth = 0;
        let end = start;
        for (; end < out.length; end++) {
            if (out[end] === '(') depth++;
            else if (out[end] === ')' && --depth === 0) break;
        }
        out = out.slice(0, start) + out.slice(end + 1);
    }
    return out;
}

/**
 * True when the selector can only match this app's markup: it names an `mjo-` class or an `mjo-`
 * element such as `mjo-section-shell` outside any `:not()`. Generic names (`.hidden`, `.row`,
 * `kbd`) and MJ's own `mj-` classes can match anyone's markup.
 */
function isAppOwned(selector: string): boolean {
    return /\.mjo-|(^|[\s>+~(,])mjo-[\w-]/.test(withoutNegations(selector));
}

function hasImportant(declarations: string): boolean {
    return /!\s*important/i.test(declarations);
}

/** The selectors in `css` that the `!important` guard reports. */
function importantViolations(css: string): string[] {
    return parseRules(css)
        .filter((r) => !isAppOwned(r.Selector) && hasImportant(r.Declarations))
        .map((r) => r.Selector);
}

/** The CSS strings of a component's `styles: [\`...\`, ...]` or `styles: \`...\``. */
function inlineStyles(source: string): string[] {
    const start = /\bstyles\s*:\s*(\[|`)/.exec(source);
    if (!start) return [];
    const after = start.index + start[0].length;
    if (start[1] === '`') return [source.slice(after, source.indexOf('`', after))];
    const css: string[] = [];
    const literal = /\s*`([^`]*)`\s*,?/y;
    literal.lastIndex = after;
    for (let m = literal.exec(source); m; m = literal.exec(source)) css.push(m[1]);
    return css;
}

/** Every .ts file under `dir`, tests excluded. */
function componentFiles(dir: string): string[] {
    const files: string[] = [];
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
        const path = join(dir, entry.name);
        if (entry.isDirectory()) {
            if (entry.name !== '__tests__') files.push(...componentFiles(path));
        } else if (entry.name.endsWith('.ts') && !entry.name.endsWith('.test.ts')) {
            files.push(path);
        }
    }
    return files;
}

/** Every stylesheet the package injects globally: the kit, plus each unencapsulated component's own styles. */
function globalSheets(): GlobalSheet[] {
    const sheets: GlobalSheet[] = [{ Source: 'styles/orders-kit.css', Css: readFileSync(join(libRoot, 'styles', 'orders-kit.css'), 'utf8') }];
    for (const file of componentFiles(libRoot)) {
        const source = readFileSync(file, 'utf8');
        if (!/ViewEncapsulation\.None/.test(source)) continue;
        for (const css of inlineStyles(source)) {
            sheets.push({ Source: file.slice(libRoot.length + 1), Css: css });
        }
    }
    return sheets;
}

describe('global CSS host collisions', () => {
    it('finds the kit rules and every unencapsulated component sheet', () => {
        const sheets = globalSheets();
        expect(parseRules(sheets[0].Css).length).toBeGreaterThan(100);
        expect(sheets.map((s) => s.Source)).toEqual(
            // lts/6.2: section-shell has no inline styles here (its only global CSS is the kit itself).
            expect.arrayContaining([expect.stringContaining('side-panel.component.ts')]),
        );
    });

    it('puts !important only on rules that host markup cannot match', () => {
        const reachable = globalSheets().flatMap((s) => importantViolations(s.Css).map((sel) => `${s.Source}: ${sel}`));
        expect(reachable, 'these global rules override MJ / other-app markup that uses the same class name').toEqual([]);
    });

    it('does not style the bare .hidden class MJ Explorer uses for its own loading state', () => {
        const bareHidden = globalSheets().flatMap((s) =>
            parseRules(s.Css)
                .filter((r) => /\.hidden(?![\w-])/.test(r.Selector))
                .map((r) => `${s.Source}: ${r.Selector}`),
        );
        expect(bareHidden).toEqual([]);
    });

    it('uses no nested style rules, which the checks above would only see the outside of', () => {
        const nested = globalSheets().flatMap((s) =>
            parseRules(s.Css)
                .filter((r) => r.HasNestedRules)
                .map((r) => `${s.Source}: ${r.Selector}`),
        );
        expect(nested).toEqual([]);
    });
});

describe('kit-host-collision guard itself (review of bizapps-orders#1214)', () => {
    it.each([
        ['an MJ-prefixed class, which is MJ markup, not ours', '.mj-page-header { display: none !important; }'],
        ['a bare :not() of our class, which matches every host element', ':not(.mjo-x) { display: none !important; }'],
        ['a generic class with a :not() of our class', '.row:not(.mjo-x) { display: none !important; }'],
        ['"! important" with a space', '.row { display: none ! important; }'],
        ['upper-case !IMPORTANT', '.row { display: none !IMPORTANT; }'],
        ['an outer rule that holds a nested rule', '.hidden { display: none !important; .child { color: red; } }'],
        ['a generic rule inside @media', '@media (min-width: 1px) { .row { display: none !important; } }'],
    ])('rejects %s', (_label, css) => {
        expect(importantViolations(css)).not.toEqual([]);
    });

    it.each([
        ['a scoped rule whose selector list has commas inside :is()', ':where(mjo-section-shell) :is(.a, .b) { display: none !important; }'],
        ['an mjo- class', '.mjo-x { display: none !important; }'],
        ['a rule under the mjo-section-shell element', 'mjo-section-shell .mj-page-header { display: none !important; }'],
        ['a generic rule without !important', '.row { display: flex; }'],
        ['@keyframes steps', '@keyframes spin { from { opacity: 0 !important; } to { opacity: 1; } }'],
    ])('accepts %s', (_label, css) => {
        expect(importantViolations(css)).toEqual([]);
    });

    it('reads every string of a styles array', () => {
        expect(inlineStyles('@Component({ styles: [`a{}`, `b{}`] })')).toEqual(['a{}', 'b{}']);
        expect(inlineStyles('@Component({ styles: `c{}` })')).toEqual(['c{}']);
    });
});
