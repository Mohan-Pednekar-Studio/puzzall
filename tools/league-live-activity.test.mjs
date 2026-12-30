import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const read = path => fs.readFileSync(new URL(`../${path}`, import.meta.url), 'utf8');
test('League Live Activity is registered in the existing native widget extension', () => {
  const spec = read('ios/project.yml');
  const widget = spec.split('  PentaStellarWidgets:\n')[1];
  assert.match(spec, /NSSupportsLiveActivities: true/);
  assert.match(widget, /path: Shared/);
  assert.match(widget, /path: PentaStellar\/Theme\/LeagueBody.swift/);
  assert.match(read('ios/PentaStellarWidgets/PentaStellarWidgetBundle.swift'), /\bLeagueLiveActivity\(\)/);
  assert.match(read('ios/PentaStellarWidgets/LeagueLiveActivity.swift'), /ActivityConfiguration\(for: LeagueActivityAttributes\.self\)/);
});
test('League activity requests are internal only, do not use push or competitive writes', () => {
  const app = read('ios/PentaStellar/App/LiveLeague.swift');
  assert.match(app, /#if PENTASTELLAR_DEV_MODE \|\| DEBUG/);
  assert.match(app, /guard !CanonicalCloudRollout\.isEnabled/);
  assert.match(app, /pushType: nil/);
  assert.doesNotMatch(app, /startLeagueAttempt\(|recordLeagueSolve\(|\.spend\(|\.perform\(/);
  const root = read('ios/PentaStellar/Views/Root/RootView.swift');
  assert.match(root, /current\.token == request\.token/);
  assert.match(read('ios/PentaStellar/Model/GameModel.swift'), /guard requiredLeagueActivityToken == nil else \{ return \}/);
});
