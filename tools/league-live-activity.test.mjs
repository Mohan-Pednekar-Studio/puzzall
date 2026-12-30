import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const read = path => fs.readFileSync(new URL(`../${path}`, import.meta.url), 'utf8');
test('League Live Activity is registered in the existing native widget extension', () => {
  const spec = read('ios/project.yml');
  const widget = spec.split('  PuzzallWidgets:\n')[1];
  assert.match(spec, /NSSupportsLiveActivities: true/);
  assert.match(widget, /path: Shared/);
  assert.match(widget, /path: Puzzall\/Theme\/LeagueBody.swift/);
  assert.match(read('ios/PuzzallWidgets/PuzzallWidgetBundle.swift'), /\bLeagueLiveActivity\(\)/);
  assert.match(read('ios/PuzzallWidgets/LeagueLiveActivity.swift'), /ActivityConfiguration\(for: LeagueActivityAttributes\.self\)/);
});
test('League activity requests are internal only, do not use push or competitive writes', () => {
  const app = read('ios/Puzzall/App/LiveLeague.swift');
  assert.match(app, /#if PUZZALL_DEV_MODE \|\| DEBUG/);
  assert.match(app, /guard !CanonicalCloudRollout\.isEnabled/);
  assert.match(app, /pushType: nil/);
  assert.doesNotMatch(app, /startLeagueAttempt\(|recordLeagueSolve\(|\.spend\(|\.perform\(/);
  const root = read('ios/Puzzall/Views/Root/RootView.swift');
  assert.match(root, /current\.token == request\.token/);
  assert.match(read('ios/Puzzall/Model/GameModel.swift'), /guard requiredLeagueActivityToken == nil else \{ return \}/);
});
