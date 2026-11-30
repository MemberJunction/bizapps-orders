/**
 * Bundle the public checkout Angular Element for GET /checkout/:slug.
 * Requires `ngc` to have already emitted dist/lib/checkout-widget/*.js
 *
 * Angular FESM is partial-compiled (`ɵɵngDeclare*`). esbuild does not run the
 * linker, so we babel-transform `@angular/*` with
 * `@angular/compiler-cli/linker/babel`. That keeps CSP free of `unsafe-eval`
 * (JIT would need it; a payment page must not).
 */
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const pkgRoot = path.join(path.dirname(fileURLToPath(import.meta.url)), '..');
const hostJs = path.join(pkgRoot, 'dist/lib/checkout-widget/checkout-public-host.component.js');
if (!fs.existsSync(hostJs)) {
    console.error('build-checkout-element: ngc output missing at', hostJs);
    process.exit(1);
}

const requireFromHere = createRequire(import.meta.url);

function findSiblingAngularNodeModules() {
    let dir = pkgRoot;
    for (let i = 0; i < 6; i++) {
        const candidate = path.join(dir, 'bizapps-orders', 'packages', 'Angular', 'node_modules');
        if (fs.existsSync(candidate)) {
            return candidate;
        }
        const parent = path.dirname(dir);
        if (parent === dir) break;
        dir = parent;
    }
    return null;
}

function findPnpmStoreDirs() {
    const dirs = [];
    let dir = pkgRoot;
    for (let i = 0; i < 6; i++) {
        const pnpmDir = path.join(dir, 'node_modules', '.pnpm');
        if (fs.existsSync(pnpmDir)) {
            dirs.push(pnpmDir);
        }
        const parent = path.dirname(dir);
        if (parent === dir) break;
        dir = parent;
    }
    return dirs;
}

const siblingAngularNodeModules = findSiblingAngularNodeModules();
const pnpmStoreDirs = findPnpmStoreDirs();

function resolvePackageDirFallback(pkgName) {
    const parts = pkgName.split('/');
    if (siblingAngularNodeModules) {
        const candidate = path.join(siblingAngularNodeModules, ...parts);
        if (fs.existsSync(path.join(candidate, 'package.json'))) {
            return candidate;
        }
    }
    const prefix = `${pkgName.replace('/', '+')}@`;
    for (const pnpmDir of pnpmStoreDirs) {
        for (const entry of fs.readdirSync(pnpmDir)) {
            if (entry.startsWith(prefix)) {
                const candidate = path.join(pnpmDir, entry, 'node_modules', ...parts);
                if (fs.existsSync(path.join(candidate, 'package.json'))) {
                    return candidate;
                }
            }
        }
    }
    return null;
}

async function importPackage(specifier) {
    try {
        return await import(specifier);
    } catch {
        // Fallback when running inside a git worktree without member-level node_modules.
    }
    const parts = specifier.split('/');
    const pkgName = specifier.startsWith('@') ? `${parts[0]}/${parts[1]}` : parts[0];
    const pkgDir = resolvePackageDirFallback(pkgName);
    if (pkgDir) {
        const pkgRequire = createRequire(path.join(pkgDir, 'package.json'));
        const resolved = pkgRequire.resolve(specifier);
        return await import(pathToFileURL(resolved).href);
    }
    const resolved = requireFromHere.resolve(specifier);
    return await import(pathToFileURL(resolved).href);
}

const esbuild = await importPackage('esbuild');
const babel = await importPackage('@babel/core');
const linkerMod = await importPackage('@angular/compiler-cli/linker/babel');
const linkerPlugin = linkerMod.default ?? linkerMod.createEs2015LinkerPlugin;

function angularLinkerPlugin() {
    return {
        name: 'angular-linker',
        setup(build) {
            build.onLoad({ filter: /[\\/]@angular[\\/].*\.[cm]?js$/ }, async (args) => {
                const source = await fs.promises.readFile(args.path, 'utf8');
                if (!source.includes('ngDeclare')) {
                    return null;
                }
                const result = await babel.transformAsync(source, {
                    filename: args.path,
                    configFile: false,
                    babelrc: false,
                    compact: false,
                    plugins: [linkerPlugin],
                });
                if (!result?.code) {
                    return null;
                }
                return { contents: result.code, loader: 'js' };
            });
        },
    };
}

const outdir = path.join(pkgRoot, 'dist/checkout-element');
fs.mkdirSync(outdir, { recursive: true });

const localEntitiesDir = path.resolve(pkgRoot, '../Entities');
const localEntitiesEntry = path.join(localEntitiesDir, 'dist/index.js');
const extraNodePaths = siblingAngularNodeModules ? [siblingAngularNodeModules] : [];
const zonePkgDir = resolvePackageDirFallback('zone.js');
if (zonePkgDir) {
    extraNodePaths.push(path.dirname(zonePkgDir));
}

function localEntitiesPlugin() {
    return {
        name: 'local-orders-entities',
        setup(build) {
            if (!fs.existsSync(localEntitiesEntry)) {
                return;
            }
            build.onResolve({ filter: /^@mj-biz-apps\/orders-entities(\/.*)?$/ }, (args) => {
                const subpath = args.path.slice('@mj-biz-apps/orders-entities'.length);
                if (!subpath) {
                    return { path: localEntitiesEntry };
                }
                const target = path.join(localEntitiesDir, subpath.slice(1));
                return fs.existsSync(target) ? { path: target } : null;
            });
        },
    };
}

await esbuild.build({
    absWorkingDir: pkgRoot,
    entryPoints: [path.join(pkgRoot, 'scripts/checkout-element-entry.ts')],
    bundle: true,
    format: 'esm',
    outfile: path.join(outdir, 'main.js'),
    platform: 'browser',
    target: 'es2022',
    ...(extraNodePaths.length > 0 ? { nodePaths: extraNodePaths } : {}),
    // Default off: the public GET /checkout/element/main.js.map would otherwise
    // publish original TypeScript on an unauthenticated payment route. Set
    // CHECKOUT_ELEMENT_SOURCEMAP=1 for local debugging.
    sourcemap: process.env.CHECKOUT_ELEMENT_SOURCEMAP === '1',
    legalComments: 'none',
    plugins: [localEntitiesPlugin(), angularLinkerPlugin()],
    logOverride: { 'empty-import-meta': 'silent' },
});

const out = path.join(outdir, 'main.js');
const js = fs.readFileSync(out, 'utf8');
if (js.includes('needs to be compiled using the JIT compiler')) {
    console.warn('build-checkout-element: bundle still mentions JIT compiler error string (may be fine)');
}
console.log('checkout-element →', out);
