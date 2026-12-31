import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const read = p => fs.readFileSync(new URL('../'+p, import.meta.url), 'utf8');
const root = read('ios/Puzzall/Views/Root/RootView.swift');
const bar = read('ios/Puzzall/Views/Root/TabBar.swift');

test('three primary destinations share exactly one preserved five-route native stack set', () => {
  assert.match(bar, /static let nativeOrder: \[AppTab\] = \[\.expedition, \.today, \.league\]/);
  assert.match(bar, /static let routeOrder: \[AppTab\] = \[\.worlds, \.expedition, \.today, \.profile, \.league\]/);
  assert.match(bar, /case \.worlds, \.expedition: \.expedition/);
  assert.match(bar, /case \.worlds: selected == \.worlds/);
  assert.match(bar, /case \.profile: selected == \.profile/);
  assert.match(root, /ForEach\(AppTab\.routeOrder, id: \\.self\)/);
  assert.match(root, /\.hidden\(!AppTab\.nativeVisibleRoutes\(selected: tab\)\.contains\(place\)\)/);
  assert.match(root, /GameStack\(path: path\(in: place\)/);
  assert.match(root, /\.environment\(\\\.shoulderTabActive, place == tab\)/);
  assert.match(root, /tabs\(hidesBar: !nativeBar \|\| isPlaying \|\| isProfile,/);
  assert.match(root, /if !isPlaying && !isProfile && navigation\.isSide/);
  assert.match(root, /if !isPlaying && !isProfile && !nativeBar && !navigation\.isSide/);
});

test('League is not Search: guarded SDK27 prominent role and a separate Classic pill', () => {
  assert.match(root, /#if compiler\(>=6\.4\)[\s\S]*?if #available\(iOS 27\.0, \*\), place == \.league \{ return \.prominent \}[\s\S]*?#endif\s*return nil/);
  assert.match(root, /Tab\(value: place, role: nativeTabRole\(place\)\)/);
  assert.doesNotMatch(root, /role: \.search/);
  assert.match(root, /\.tabViewBottomAccessory\(isEnabled: cue != nil\)/);
  assert.match(bar, /HStack\(spacing: gap\) \{\s*ConsolePanel\(domeFraction:[\s\S]*?LeagueNavPill\(selected: selection == \.league\)/);
  assert.match(bar, /if tab == \.league && vertical/);
});

test('Atlas and Profile use visible headers, with exact return route and no game reset', () => {
  assert.match(root, /case \.worlds: WorldsView\(openExplore: \{ choose\(\.expedition\) \}, openProfile: openProfile\)/);
  assert.match(root, /case \.expedition: ExpeditionView\(openAtlas: \{ choose\(\.worlds\) \}, openProfile: openProfile\)/);
  assert.match(root, /private func openProfile\(\) \{\s*guard tab != \.profile, games\[tab, default: \[\]\]\.isEmpty else \{ return \}\s*profileReturn = tab\s*choose\(\.profile\)/);
  assert.match(root, /private func closeProfile\(\) \{\s*guard tab == \.profile, games\[\.profile, default: \[\]\]\.isEmpty else \{ return \}\s*choose\(profileReturn\)/);
  for (const p of ['Today/TodayView.swift','League/LeagueView.swift','Worlds/WorldsView.swift','Worlds/AtlasView.swift','Expedition/ExpeditionView.swift','Expedition/DiscoveryFrontierView.swift']) {
    assert.match(read('ios/Puzzall/Views/'+p), /RootHeaderButton\.profile\(openProfile\)/, p);
  }
  const profile = read('ios/Puzzall/Views/Profile/ProfileView.swift');
  assert.match(profile, /TabScreen\(rootNavigationTitle: "Profile"\)/);
  assert.match(profile, /ToolbarItem\(placement: \.topBarLeading\) \{\s*Button\(action: closeProfile\)[\s\S]*?\.accessibilityIdentifier\("profile-close"\)/);
  assert.match(root, /\.toolbar\(rootNavigationTitle != nil \? \.visible/);
});
