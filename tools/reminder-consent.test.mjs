// Host-side contract checks; actual OS prompts and wrist feedback need a signed device.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';

const read = path => readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const service = read('ios/Puzzall/App/PuzzleReminderService.swift');
const settings = read('ios/Puzzall/Views/Profile/ProfileView.swift').split('private struct PuzzleReminderSettings: View')[1];

test('passive reminder permission is alert only and sound is explicit', () => {
  const passive = service.split('func requestPermission() async {')[1].split('func requestSound() async {')[0];
  const explicit = service.split('func requestSound() async {')[1].split('func reconcile(')[0];
  assert.match(passive, /requestAuthorization\(options: \[\.alert\]\)/);
  assert.doesNotMatch(passive, /\.sound/);
  assert.match(explicit, /defaults\.bool\(forKey: Self\.enabledKey\),\s*defaults\.bool\(forKey: Self\.tapKey\), watchAvailable, silentSoundAvailable/);
  assert.match(explicit, /requestAuthorization\(options: \[\.alert, \.sound\]\)/);
  assert.equal([...service.matchAll(/requestAuthorization\(options:/g)].length, 2);
  assert.equal([...settings.matchAll(/service\.requestSound\(\)/g)].length, 1);
  assert.match(settings, /tap = value\s*if value \{[\s\S]*?service\.requestSound\(\)/);
});

test('tap opt-in has advance disclosure and neutral wording', () => {
  const disclosure = settings.indexOf('settings-reminder-watch-disclosure');
  const toggle = settings.indexOf('settings-reminder-watch-tap');
  assert.ok(disclosure >= 0 && disclosure < toggle);
  assert.match(settings, /may tap your Watch or vibrate your iPhone/);
  assert.match(settings, /Watch may chime unless in Silent Mode/);
  assert.match(settings, /seven-day streak repair is unchanged/);
  assert.doesNotMatch(settings, /streak is at risk|Watch taps if/);
  assert.match(settings, /enabled && tap && \(service\.authorization != \.authorized \|\| !service\.soundAllowed\)/);
});

test('actual notification request gates active interruption and reconciles lost eligibility', () => {
  assert.match(service, /session\.activationState == \.activated && session\.isPaired && session\.isWatchAppInstalled/);
  assert.match(service, /tapWanted: defaults\.bool\(forKey: Self\.tapKey\), watchAvailable: watchAvailable,\s*soundAllowed: authorization == \.authorized && soundAllowed && silentSoundAvailable/);
  assert.match(service, /content\.interruptionLevel = plan\.taps \? \.active : \.passive/);
  assert.match(service, /if plan\.taps \{ content\.sound = UNNotificationSound/);
  assert.match(service, /pending\.content\.userInfo\["tap"\] as\? Bool \?\? false\) == plan\.taps/);
  assert.match(service, /\.onChange\(of: service\.soundAllowed\)/);
  assert.match(service, /\.onChange\(of: WatchGlanceSender\.shared\.hasWatch\)/);
  assert.match(service, /Bundle\.main\.url\(forResource: "ReminderTap", withExtension: "wav"\) != nil/);
});

test('phone notification audio resource is short, valid PCM silence', () => {
  const wav = readFileSync(new URL('../ios/Puzzall/Resources/ReminderTap.wav', import.meta.url));
  assert.equal(wav.toString('ascii', 0, 4), 'RIFF');
  assert.equal(wav.readUInt32LE(4), wav.length - 8);
  assert.equal(wav.toString('ascii', 8, 16), 'WAVEfmt ');
  assert.equal(wav.readUInt32LE(16), 16);
  assert.equal(wav.readUInt16LE(20), 1); // PCM
  assert.equal(wav.readUInt16LE(22), 1); // mono
  assert.equal(wav.readUInt16LE(34), 16);
  assert.equal(wav.toString('ascii', 36, 40), 'data');
  assert.equal(wav.readUInt32LE(40), wav.length - 44);
  assert.ok(wav.readUInt32LE(40) / wav.readUInt32LE(28) < 30);
  assert.ok(wav.subarray(44).every(byte => byte === 0));
});

test('both existing Watch session delegates revoke and restore the same observable availability', () => {
  const glance = read('ios/Puzzall/App/WatchSync.swift');
  const relay = read('ios/Puzzall/Store/CanonicalWatchPhoneRelay.swift');
  const callback = (source, name, next) => source.split('func ' + name)[1].split('func ' + next)[0];
  assert.match(glance, /func invalidateAvailability\(\) \{\s*if hasWatch \{ hasWatch = false \}/);
  assert.match(glance, /if ready != hasWatch \{ hasWatch = ready \}/);
  assert.match(callback(glance, 'session(_ session: WCSession, activationDidCompleteWith', 'sessionDidBecomeInactive'),
    /if activationState == \.activated && error == nil \{ flush\(\) \}\s*else \{ invalidateAvailability\(\) \}/);
  assert.match(callback(glance, 'sessionDidBecomeInactive', 'sessionDidDeactivate'), /invalidateAvailability\(\)/);
  assert.match(callback(glance, 'sessionDidDeactivate', 'sessionWatchStateDidChange'), /invalidateAvailability\(\)\s*session\.activate\(\)/);
  assert.match(callback(glance, 'sessionWatchStateDidChange', 'publish'), /flush\(\)/);
  assert.match(callback(relay, 'session(_ session: WCSession, activationDidCompleteWith', 'sessionWatchStateDidChange'),
    /if activationState != \.activated \|\| error != nil \{\s*WatchGlanceSender\.shared\.invalidateAvailability\(\)\s*invalidateLink\(\)\s*\} else \{ WatchGlanceSender\.shared\.flush\(\) \}/);
  assert.match(callback(relay, 'sessionWatchStateDidChange', 'sessionDidBecomeInactive'), /WatchGlanceSender\.shared\.flush\(\)/);
  assert.match(callback(relay, 'sessionDidBecomeInactive', 'sessionDidDeactivate'),
    /WatchGlanceSender\.shared\.invalidateAvailability\(\)\s*invalidateLink\(\)/);
  assert.match(callback(relay, 'sessionDidDeactivate', 'sessionReachabilityDidChange'),
    /WatchGlanceSender\.shared\.invalidateAvailability\(\)\s*invalidateLink\(\)\s*if enabled \{ session\.activate\(\) \}/);
  // A failed callback cannot leave the scheduler relying on a live-state read alone.
  assert.match(service, /guard WatchGlanceSender\.shared\.hasWatch, WCSession\.isSupported\(\) else \{ return false \}/);
});
