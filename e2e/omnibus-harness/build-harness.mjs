/**
 * Build the Real Angular Omnibus UX Harness bundle for Playwright E2E & screenshot capture.
 *
 * Compiles `e2e/omnibus-harness/main.ts` with esbuild + the official Angular Ivy linker
 * (`@angular/compiler-cli/linker/babel`) so our REAL compiled Angular components from
 * `packages/Angular/dist/` (`BizAppsOrderHeaderFormComponent`,
 * `BizAppsShippingProviderAccountFormComponent`, `OrdersShippingQueueWidgetComponent`,
 * `BizAppsStandingOrderFormComponent`, `BizAppsShippingSetupComponent`,
 * `BizAppsShipmentTrackingTimelineComponent`, `BizAppsProductEditionChainComponent`)
 * render natively in Chromium with official MemberJunction `--mj-*` design tokens.
 */
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(here, '../..');
const angularPkgRoot = path.join(repoRoot, 'packages/Angular');
const distDir = path.join(here, 'dist');
fs.mkdirSync(distDir, { recursive: true });

const reqFromAngular = createRequire(path.join(angularPkgRoot, 'package.json'));
const esbuild = reqFromAngular('esbuild');
const babel = reqFromAngular('@babel/core');
const linkerMod = await import(
    pathToFileURL(reqFromAngular.resolve('@angular/compiler-cli/linker/babel')).href
);
const linkerPlugin = linkerMod.default ?? linkerMod.createEs2015LinkerPlugin;

function angularLinkerPlugin() {
    return {
        name: 'angular-linker-all',
        setup(build) {
            build.onLoad({ filter: /\.[cm]?js$/ }, async (args) => {
                if (
                    !args.path.includes('@angular') &&
                    !args.path.includes('@memberjunction') &&
                    !args.path.includes('@mj-biz-apps') &&
                    !args.path.includes('packages/Angular/dist')
                ) {
                    return null;
                }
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
                if (!result?.code) return null;
                return { contents: result.code, loader: 'js' };
            });
        },
    };
}

// 1. AOT-compile e2e/omnibus-harness/main.ts using Angular's real `ngc` compiler
const ngcBin = path.join(angularPkgRoot, 'node_modules/.bin/ngc');
execFileSync(ngcBin, ['-p', path.join(here, 'tsconfig.json')], {
    cwd: repoRoot,
    stdio: 'inherit',
});

// Copy official MJ design tokens, UI primitives CSS, and Orders component kit CSS
const tokensCss = path.join(angularPkgRoot, 'node_modules/@memberjunction/ui-primitives-core/styles/tokens.css');
const primitivesCss = path.join(angularPkgRoot, 'node_modules/@memberjunction/ui-primitives-core/styles/primitives.css');
const ordersKitCss = path.join(angularPkgRoot, 'dist/lib/styles/orders-kit.css');

fs.copyFileSync(tokensCss, path.join(distDir, 'tokens.css'));
fs.copyFileSync(primitivesCss, path.join(distDir, 'primitives.css'));
fs.copyFileSync(ordersKitCss, path.join(distDir, 'orders-kit.css'));
fs.copyFileSync(path.join(here, 'index.html'), path.join(distDir, 'index.html'));

const entryJs = fs.existsSync(path.join(here, '.ngc-out/e2e/omnibus-harness/main.js'))
    ? path.join(here, '.ngc-out/e2e/omnibus-harness/main.js')
    : path.join(here, '.ngc-out/main.js');

const buildResult = await esbuild.build({
    absWorkingDir: angularPkgRoot,
    entryPoints: [entryJs],
    bundle: true,
    format: 'esm',
    outfile: path.join(distDir, 'main.js'),
    platform: 'browser',
    target: 'es2022',
    sourcemap: false,
    legalComments: 'none',
    nodePaths: [
        path.join(angularPkgRoot, 'node_modules'),
        path.join(repoRoot, 'node_modules'),
    ],
    define: {
        'process.env.NODE_ENV': '"production"',
        global: 'globalThis',
    },
    plugins: [angularLinkerPlugin()],
    logOverride: { 'empty-import-meta': 'silent' },
});

console.log(`omnibus-harness built → ${path.join(distDir, 'main.js')} (${buildResult.warnings.length} warnings)`);
