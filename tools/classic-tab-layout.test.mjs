import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';

const read = path => fs.readFileSync(new URL('../' + path, import.meta.url), 'utf8');
const bar = read('ios/Puzzall/Views/Root/TabBar.swift');
const root = read('ios/Puzzall/Views/Root/RootView.swift');

test('Classic reserves the actual Today hit target and keeps decoration non-interactive', () => {
  assert.match(bar, /\.frame\(width: barWidth, height: Self\.height \+ Self\.rise, alignment: \.bottom\)/);
  assert.match(bar, /\.frame\(height: Self\.height \+ Self\.rise\)/);
  assert.match(bar, /\.frame\(width: barWidth, height: Self\.height\)\s*\.accessibilityHidden\(true\)\s*\.allowsHitTesting\(false\)/);
  assert.doesNotMatch(root, /\.padding\(\.top, CosmicTabBar\.rise\)/);
  assert.match(bar, /tabButton\(tab\)\.frame\(width: slotWidth\)/);
  assert.match(bar, /Button \{ choose\(tab\) \} label: \{ label\(tab\) \}/);
});

test('Classic geometry follows every actual destination with a separate League and mirrored dome', () => {
  // Contract-check the actual Swift formula; exercise both prior three-slot
  // and restored four-slot order, compact phones and resized wide windows.
  for (const fragment of [
    'let order = AppTab.nativeOrder',
    'let count = CGFloat(order.count)',
    'let barWidth = max(0, min(geometry.size.width, 560))',
    'let slotWidth = barWidth / count',
    'let groupCount = CGFloat(order.count - 1)',
    'let gap = min(8, slotWidth)',
    'let groupWidth = max(0, slotWidth * groupCount - gap / 2)',
    'let todayX = (CGFloat(order.firstIndex(of: .today) ?? 0) + 0.5) * slotWidth',
    'let center = groupWidth > 0 ? min(1, max(0, todayX / groupWidth)) : 0.5',
    'domeFraction: layoutDirection == .rightToLeft ? 1 - center : center',
    'width: max(0, slotWidth - gap / 2)',
  ]) assert.ok(bar.includes(fragment), fragment);
  for (const [count, today] of [[3, 1], [4, 0], [4, 1]]) {
    for (const offeredWidth of [0, 320, 375, 430, 560, 820]) {
      const width = Math.max(0, Math.min(offeredWidth, 560));
      const slotWidth = width / count;
      const gap = Math.min(8, slotWidth);
      const groupWidth = Math.max(0, slotWidth * (count - 1) - gap / 2);
      const leagueWidth = Math.max(0, slotWidth - gap / 2);
      const todayX = (today + 0.5) * slotWidth;
      const center = groupWidth > 0 ? Math.min(1, Math.max(0, todayX / groupWidth)) : 0.5;
      assert.ok(Math.abs(groupWidth + gap + leagueWidth - width) < 1e-8);
      assert.ok(Math.abs(groupWidth * center - todayX) < 1e-8);
      assert.ok(Math.abs(leagueWidth + gap + groupWidth * (1 - center) - (width - todayX)) < 1e-8);
      if (offeredWidth >= 320) {
        assert.ok(slotWidth >= 44);
        assert.ok(todayX >= 26); // 52pt emblem fits inside its dome.
        assert.ok(groupWidth - todayX >= 26);
      }
    }
  }
});
