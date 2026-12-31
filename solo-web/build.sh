#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
# A second build cannot accidentally mix old and new runtime bytes.
test ! -e dist && test ! -e site
node ../web/embed-resources.mjs
swift package --swift-sdk swift-6.4.4-RELEASE_wasm js -c release
node stage.mjs
mkdir -p dist/engine
cp -a .build/plugins/PackageToJS/outputs/Package/. dist/engine/
test -s dist/engine/index.js
npm install --prefix dist/engine --ignore-scripts --omit=dev --no-audit --no-fund
mkdir -p dist/engine/vendor/browser_wasi_shim
cp -a dist/engine/node_modules/@bjorn3/browser_wasi_shim/dist dist/engine/vendor/browser_wasi_shim/
rm -rf dist/engine/node_modules
gzip -n -9 -c dist/engine/PuzzallWeb.wasm > dist/engine/PuzzallWeb.wasm.gz
node ../web/pack-wasm.mjs
# Only the independent static runtime is staged; no package metadata or source maps.
find dist/engine -type f \( -name '*.d.ts' -o -name '*.map' -o -name '*.tsbuildinfo' -o -name 'package*.json' \) -delete
node verify-artifact.mjs
mv dist site/play
