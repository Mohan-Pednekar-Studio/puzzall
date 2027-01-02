import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
const repo = new URL('../', import.meta.url);
const read = name => fs.readFileSync(new URL(name, repo), 'utf8');
const watch = read('ios/PuzzallWatch/PuzzallWatchApp.swift');
const phone = read('ios/Puzzall/Store/CanonicalCloudStorage.swift');
const relay = read('ios/Puzzall/Store/CanonicalWatchPhoneRelay.swift');
const client = read('ios/PuzzallWatch/CanonicalWatchClient.swift');

test('shared rollout gate protects both Watch routes; no canonical local fallback', () => {
  assert.match(phone, /static let isEnabled = CanonicalOnlineRollout\.isEnabled && DevMode\.isCompiledIn/);
  assert.match(watch, /if WatchPracticeAccess\.isAllowed \{\s*WatchLocalPracticeRoot\(\)\s*\} else if WatchPracticeAccess\.onlineEnabled && !WatchPracticeAccess\.isForcedLocked \{\s*CanonicalTinyPuzzleView\(\)\s*\} else \{\s*WatchOnlineUnavailableView\(\)/);
  assert.match(watch, /onlineEnabled: onlineEnabled, forceLock: isForcedLocked/);
  assert.match(watch, /#if PUZZALL_DEV_MODE\s*CanonicalOnlineRollout\.isEnabled\s*#else\s*false/);
  assert.match(watch, /private func recordSolve\([^)]*\) \{\s*guard WatchPracticeAccess\.isAllowed/);
  assert.match(watch, /private func persist\(\) \{\s*guard WatchPracticeAccess\.isAllowed/);
  assert.match(watch, /private func commitCell\([^)]*\) \{\s*guard WatchPracticeAccess\.isAllowed/);
  assert.match(watch, /#if DEBUG\s*\/\/ Test may only tighten[\s\S]*?ProcessInfo[\s\S]*?#else\s*false/);
});
test('standalone Watch save never enters the phone canonical migration or shared ledger', () => {
  const swiftFiles = dir => fs.readdirSync(dir, {withFileTypes:true}).flatMap(e =>
    e.isDirectory() ? swiftFiles(path.join(dir, e.name)) : e.name.endsWith('.swift') ? [path.join(dir,e.name)] : []);
  const watchFiles = swiftFiles(new URL('ios/PuzzallWatch/',repo).pathname);
  for (const file of watchFiles) {
    const sw = fs.readFileSync(file,'utf8');
    assert.doesNotMatch(sw, /import (CloudKit|GameKit)|UserDefaults\(suiteName:|CanonicalStorage|CanonicalSoloAuthority|creditMockPhotons|submitScore/);
  }
  assert.doesNotMatch(client, /@AppStorage|UserDefaults|GameSession\(|\.transferUserInfo\(|\.updateApplicationContext\(|\.transferFile\(/);
  for (const file of swiftFiles(new URL('ios/Puzzall/',repo).pathname)) {
    assert.doesNotMatch(fs.readFileSync(file,'utf8'), /"tiny-puzzle-v1"|"tiny-solved-v1"|"watch-qualified-practice-v1"|"watch-qualified-solved-v1"/);
  }
  assert.match(read('ios/project.yml'), /INFOPLIST_KEY_WKRunsIndependentlyOfCompanionApp: YES/);
});
test('only immediate reachable request/reply reaches the authenticated live phone authority', () => {
  assert.match(client, /sendMessageData\(bytes\)/);
  assert.match(client, /replyClient == expectedClient, replyOperation == operation/);
  assert.match(relay, /state == \.active \|\| \(backgroundAllowed && state == \.background\)/);
  assert.match(relay, /beginBackgroundTask\(withName: "Canonical Watch request"\)/);
  assert.match(relay, /if self.epoch == expected \{ self.invalidateLink\(\) \}/);
  assert.match(relay, /return !replied && self.live\(session\)/);
  assert.match(relay, /guard background != \.invalid else \{ finish\(unavailable\); return \}/);
  const host = read('ios/Puzzall/Views/Root/CanonicalOnlineHost.swift');
  assert.match(host, /scenePhase == \.background, !expired, authority.phase == \.disconnected/);
  assert.match(host, /bindWatch\(authority, backgroundAllowed: true\)/);
  assert.match(host, /guard scenePhase == \.active else \{ return \}/);
  const authority = read('ios/Puzzall/Model/CanonicalSoloAuthority.swift');
  assert.match(authority, /await connect\(watchLink: link\)/);
  assert.match(authority, /if watchLink == nil \{ scheduleLeagueMirror\(\) \}/);
  assert.match(relay, /session.isPaired && session.isWatchAppInstalled && session.isReachable/);
  assert.match(relay, /authority.watchHello\(client: client, link: link\)/);
  assert.match(relay, /authority.watchOperation\(client: client, token: token, command: command, link: link\)/);
  assert.doesNotMatch(relay, /\.transferUserInfo\(|\.updateApplicationContext\(|\.transferFile\(/);
  assert.match(read('ios/Puzzall/Model/CanonicalSoloAuthority.swift'), /watchLease == lease/);
});

test('Watch menus use the existing game branding on both access routes', () => {
  assert.equal([...watch.matchAll(/\.navigationTitle\("Puzzall"\)/g)].length, 2);
  assert.doesNotMatch(watch, /\.navigationTitle\("Tiny puzzles"\)/);
});

test('full Watch practice shares the qualified generation and reducer, with independent saves and visible controls', () => {
  const adapter = read('PuzzallKit/Sources/PuzzallKit/WatchQualifiedPractice.swift');
  assert.match(adapter, /internalPreview \? PuzzleKind\.internalSoloKindsV1: PuzzleKind\.releasedKindsV1/);
  assert.match(adapter, /families\(internalPreview:internalPreview,surface:surface\)\.contains/);
  assert.match(watch, /#if PUZZALL_DEV_MODE[\s\S]*watch-qualified-internal-practice-v1/);
  assert.match(adapter, /CalibratedPuzzleGenerator\.availableDifficulties/);
  assert.match(adapter, /CalibratedPuzzleGenerator\.prepare/);
  assert.match(adapter, /CalibratedPuzzleGenerator\.replay/);
  assert.match(adapter, /BoardOutcome\.isComplete/);
  assert.match(watch, /@AppStorage\("watch-qualified-practice-v1"\)/);
  assert.match(watch, /@AppStorage\("tiny-puzzle-v1"\)/);
  assert.match(watch, /WatchQualifiedPractice\.levels\(for:type,internalPreview:WatchPracticeAccess\.internalPreview\)/);
  assert.match(watch, /Button\(level\.displayName\)/);
  assert.match(watch, /ScrollView\(\[\.horizontal,\.vertical\]\)/);
  assert.match(watch, /drawingEnabled:!mazePan/);
  assert.match(watch, /digitalCrownRotation\(crownValue/);
});
