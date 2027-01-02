import assert from 'node:assert/strict';
import test from 'node:test';
import {readFileSync} from 'node:fs';

const url = path => new URL('../' + path, import.meta.url);
const read = path => readFileSync(url(path), 'utf8');
const json = path => JSON.parse(read(path));
const full = read('ios/project.yml');
const template = full.split('targetTemplates:\n')[1].split('\ntargets:\n')[0];
const target = name => full.match(new RegExp('^  '+name+':\\n([\\s\\S]*?)(?=^  \\w+:|^schemes:)', 'm'))[1];
const windows = read('ios/PuzzallWindowed/PuzzallWindowedApp.swift');

test('Mac and Vision are distinct native app targets with shared real solo source/identity, no provider SDKs', () => {
    assert.match(full,/iOS: "26\.0"\n    watchOS: "10\.0"\n    tvOS: "18\.0"\n    macOS: "26\.0"\n    visionOS: "26\.0"/);
    assert.match(template,/PRODUCT_BUNDLE_IDENTIFIER: \$\(PUZZALL_BUNDLE_ID\)/);
    assert.match(template,/PUZZALL_DEV_MODE: "NO"/);
    assert.match(template,/PUZZALL_CANONICAL_SIGNING: "NO"/);
    assert.deepEqual([...template.matchAll(/- package: (.*)$/gm)].map(m=>m[1]),['PuzzallKit']);
    assert.doesNotMatch(template,/GoogleMobileAds|PuzzallWatch|PuzzallMessages|PuzzallWidgets|PublicReleaseProfile|PuzzallPublicApp/);
    for (const path of ['PuzzallPublic/PublicSoloRoot.swift','PuzzallPublic/PublicSoloStore.swift','Shared/PuzzleProgressGlyph.swift','Shared/PuzzleCatalogueSearch.swift','Puzzall/Views/Boards','Puzzall/Views/Game/NumberPad.swift']) {
        assert.ok(template.includes(path), path);
    }
    assert.match(target('PuzzallMac'),/templates: \[WindowedPractice\]\n    platform: macOS/);
    assert.match(target('PuzzallVision'),/templates: \[WindowedPractice\]\n    platform: visionOS/);
    assert.match(target('PuzzallVision'),/TARGETED_DEVICE_FAMILY: "7"/);
    assert.match(target('PuzzallVision'),/UIApplicationSupportsMultipleScenes: false/);
    assert.match(target('PuzzallMac'),/ENABLE_HARDENED_RUNTIME: YES/);
    assert.match(read('ios/PuzzallWindowed/MacSandbox.entitlements'),/<key>com.apple.security.app-sandbox<\/key>\s*<true\/>/);
    assert.doesNotMatch(read('ios/PuzzallWindowed/MacSandbox.entitlements'),/network|icloud|game-center/i);
    assert.doesNotMatch(read('ios/project-public.yml'),/PuzzallMac|PuzzallVision|WindowedPractice/);
    assert.match(windows, /PublicSoloStore\(windowedPractice:\s*true\)/);
    assert.match(windows, /PublicSoloRoot\(store: store, windowedPractice: true\)/);
    assert.match(windows, /Window\("Puzzall", id: "practice"\)/);
    assert.match(windows, /WindowGroup/);
    assert.doesNotMatch(windows,/StoreKit|GameKit|CloudKit|GoogleMobileAds/);
});

test('platform inputs are guarded and native UI tests exercise visible controls rather than injection', () => {
    const ui = read('ios/PuzzallWindowedUITests/WindowedPracticeVisibleTests.swift');
    const numberPad = read('ios/Puzzall/Views/Game/NumberPad.swift');
    assert.match(numberPad,/#if os\(macOS\)\s*[\s\S]*\.modifier\(NativePracticeNumberShortcut\(value: v\)\)/);
    assert.match(numberPad,/content\.keyboardShortcut\(KeyEquivalent\(digit\), modifiers: \[\]\)/);
    assert.match(read('ios/Puzzall/Views/Boards/BoardHover.swift'),/#if os\(macOS\)[\s\S]*self\s*#else[\s\S]*\.hoverEffect\(\.highlight\)/);
    assert.match(ui,/guard element\.exists, element\.isHittable, element\.isEnabled/);
    assert.match(ui,/element\.click\(\)/);
    assert.match(ui,/element\.tap\(\)/);
    assert.match(ui,/app\.typeText\("1"\)/);
    assert.match(ui,/app\.terminate\(\)\s*app\.launch\(\)/);
    assert.doesNotMatch(ui,/launchArguments|launchEnvironment|forceTap|coordinate\(/);
    assert.match(full,/PuzzallMac: all\n    test:\n      targets: \[PuzzallMacUITests\]/);
    assert.match(full,/PuzzallVision: all\n    test:\n      targets: \[PuzzallVisionUITests\]/);
});

test('Mac size-specific icon, genuine layered Vision artwork and exact shared brand wordmark', () => {
    function png(path, size, colourType) {
        const bytes = readFileSync(url(path));
        assert.equal(bytes.readUInt32BE(16),size);
        assert.equal(bytes.readUInt32BE(20),size);
        assert.equal(bytes[25],colourType);
    }
    const mac = 'ios/PuzzallMacAssets.xcassets/PuzzallMacIcon.appiconset/';
    const icons = json(mac+'Contents.json').images;
    assert.equal(icons.length,10);
    for (const icon of icons) {
        assert.equal(icon.idiom,'mac');
        png(mac+icon.filename,parseInt(icon.size)*parseInt(icon.scale),6);
    }
    const vision = 'ios/PuzzallVisionAssets.xcassets/PuzzallVisionIcon.solidimagestack/';
    const layers = json(vision+'Contents.json').layers.map(layer=>layer.filename);
    assert.deepEqual(layers,['Front.solidimagestacklayer','Back.solidimagestacklayer']);
    for (const [i, layer] of layers.entries()) {
        const folder = vision+layer+'/Content.imageset/';
        const image = json(folder+'Contents.json').images[0];
        assert.equal(image.idiom,'vision');
        png(folder+image.filename,1024,i===0?6:2);
    }
    assert.deepEqual(readFileSync(url('ios/PuzzallWindowedAssets.xcassets/BrandWordmarkRoman.imageset/Roman.png')),readFileSync(url('ios/Puzzall/Resources/Assets.xcassets/BrandWordmarkRoman.imageset/Roman.png')));
});


test('windowed rules and restart are title controls; first meeting uses isolated family history', () => {
    const root = read('ios/PuzzallPublic/PublicSoloRoot.swift');
    const title = root.split('private func game(')[1].split('private func board(')[0];
    assert.match(title, /if windowedPractice \{[\s\S]*Button\("How to play"\)[\s\S]*Button\("Restart"\)/);
    assert.match(root, /puzzall\.windowed\.practice\.seenRules\.v1/);
    assert.match(root, /!seenRules\.split\(separator: "\|"\)\.contains\(Substring\(puzzle\.rawValue\)\)/);
    assert.match(root, /seen\.insert\(puzzle\.rawValue\)/);
    assert.match(root, /onAppear \{ if windowedPractice \{ presentFirstRulesIfNeeded\(\)/);
    assert.match(root, /if started \{[\s\S]*presentFirstRulesIfNeeded\(\)/);
    assert.match(root, /confirm.*Restart this puzzle[\s\S]*Button\("Restart puzzle", role: \.destructive\)/i);
    assert.match(root, /!windowedPractice \{ Button\("Restart"\)/);
    assert.match(root, /geometry\.size\.width > geometry\.size\.height/);
    assert.match(root, /Untimed internal practice/);
});

test('background and disappearance invalidate only the windowed pending generation and transient tools', () => {
    const root = read('ios/PuzzallPublic/PublicSoloRoot.swift');
    const store = read('ios/PuzzallPublic/PublicSoloStore.swift');
    assert.match(root, /if phase == \.background \{ suspendPractice\(\) \}/);
    assert.match(root, /onDisappear \{ if windowedPractice \{ suspendPractice\(\) \}/);
    assert.match(root, /generationTask\?\.cancel\(\)[\s\S]*generationID = nil[\s\S]*store\.cancelPendingStart\(\)[\s\S]*clearTools\(\)/);
    assert.match(root, /guard generationID == id, !Task\.isCancelled else \{ return \}/);
    assert.match(store, /withTaskCancellationHandler[\s\S]*worker\.cancel\(\)/);
    assert.match(store, /guard pendingStart == token, !Task\.isCancelled else \{ return false \}/);
    assert.match(store, /defer \{ if pendingStart == token \{ pendingStart = nil; busy = false \} \}/);
    assert.match(store, /guard storageNamespace == Self\.windowedNamespace \|\| storageNamespace == Self\.internalWindowedNamespace else \{ return \}[\s\S]*pendingStart = nil; busy = false/);
});
