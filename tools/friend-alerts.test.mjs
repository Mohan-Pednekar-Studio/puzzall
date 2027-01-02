import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const read = name => fs.readFileSync(new URL(`../${name}`, import.meta.url), 'utf8');
const matches = read('ios/Puzzall/Social/TurnMatches.swift');
const watch = read('ios/PuzzallWatch/WatchFriendHints.swift');

// The app targets aren't compiled on Linux: this holds them to the tested PuzzleCore rules.
test('only a chosen close announces itself; failed-send cleanup does not', () => {
  assert.match(matches, /message: match\.closeNotice\(deliberate: false\)/);
  assert.match(matches, /message: item\.match\.closeNotice\(deliberate: true\)/);
  assert.equal(matches.match(/closeNotice/g).length, 2);
  assert.match(matches, /game\.message = message\n\s+try\? await game\.endMatchInTurn/);
});

test('the Watch drops challenges when a read starts or the screen is left', () => {
  assert.match(watch, /let read = waiting\.begin\(\)/);
  assert.match(watch, /waiting\.finish\(reply, of: read, cancelled: Task\.isCancelled\)/);
  assert.match(watch, /else \{ hints\.clearChallenges\(\) \}/);
  assert.match(watch, /guard phase != \.active else \{ return \}\s+hints\.clearChallenges\(\)\s+dismiss\(\)/);
});
