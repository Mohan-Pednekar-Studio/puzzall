// The Messages app compiles some of the phone app's files, and a PR's checks never compile
// Swift, so check here what would otherwise first fail in the archive.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { existsSync, readFileSync, readdirSync, statSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const ios = fileURLToPath(new URL('../ios/', import.meta.url));
const spec = readFileSync(ios + 'project.yml', 'utf8').split('\n  PentaStellarMessages:\n')[1].split('\nschemes:')[0];
const sources = [...spec.matchAll(/^ {6}- path: (\S+)$/gm)].map((m) => m[1]);
const swift = (path) => statSync(path).isDirectory()
  ? readdirSync(path).flatMap((name) => swift(`${path}/${name}`))
  : path.endsWith('.swift') ? [path] : [];

test('every file the Messages app compiles exists and is safe in an extension', () => {
  assert.ok(sources.length > 1);
  for (const source of sources) {
    assert.ok(existsSync(ios + source), source);
    for (const file of swift(ios + source)) {
      const code = readFileSync(file, 'utf8').replace(/\/\/.*$/gm, '');
      assert.doesNotMatch(code, /\b(UIApplication|ProgressStore|Purchases)\b/, file);
    }
  }
});

test('the generated plist names the bundle an extension', () => {
  assert.match(spec, /CFBundlePackageType: "XPC!"/);
});
