import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

test('Google Mobile Ads links its JavaScriptCore SDK dependency on the phone only', () => {
  const spec = fs.readFileSync(new URL('../ios/project.yml', import.meta.url), 'utf8');
  const phone = spec.split('  PentaStellar:\n')[1].split('  PentaStellarWatch:\n')[0];
  const dependencyBlock = phone.split('    dependencies:\n')[1].split('    info:\n')[0];
  assert.match(dependencyBlock, /^      - package: GoogleMobileAds$/m);
  assert.match(dependencyBlock, /^      - sdk: JavaScriptCore\.framework$/m);
  assert.equal([...spec.matchAll(/^      - sdk: JavaScriptCore\.framework$/gm)].length, 1);
});
