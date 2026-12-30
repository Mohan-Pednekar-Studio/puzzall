import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,readdirSync} from 'node:fs'
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8')
test('public iOS spec is independent of full Dev target/package/delegates, existing bundle identity retained',()=>{
 const spec=read('ios/project-public.yml'),full=read('ios/project.yml'),target=spec.split('targets:\n')[1].split('\nschemes:')[0]
 assert.match(spec,/name: PuzzallPublic/);assert.match(spec,/PUZZALL_BUNDLE_ID: com\.mohanpednekar\.puzzall/)
 assert.match(target,/PRODUCT_BUNDLE_IDENTIFIER: \$\(PUZZALL_BUNDLE_ID\)/);assert.match(target,/PRODUCT_NAME: Puzzall/)
 assert.deepEqual([...spec.matchAll(/^      - package: (.*)$/gm)].map(m=>m[1]),['PuzzleCore'])
 assert.doesNotMatch(spec,/GoogleMobileAds|GADApplicationIdentifier|GameCenter|CloudKit|PuzzallWatch|PuzzallMessages|PuzzallWidgets|NSGKFriendListUsageDescription|SKAdNetwork/)
 assert.match(target,/path: \.\.\/release-features\.json\n        buildPhase: resources/);assert.match(target,/CODE_SIGN_ENTITLEMENTS: ""/);assert.match(target,/PUZZALL_DEV_MODE: "NO"/);assert.match(target,/PUZZALL_CANONICAL_SIGNING: "NO"/)
 assert.match(spec,/type: bundle\.ui-testing/);assert.match(spec,/TEST_TARGET_NAME: PuzzallPublic/);assert.match(spec,/test:\n      targets:\n        - PuzzallPublicUITests/)
 const ui=read('ios/PuzzallPublicUITests/PublicSoloVisibleTests.swift');assert.match(ui,/isHittable/);assert.match(ui,/app\.terminate\(\); app\.launch\(\)/);assert.doesNotMatch(ui,/launchArguments|launchEnvironment|forceTap|screenshot\(/)
 assert.match(full,/package: GoogleMobileAds/);assert.match(full,/target: PuzzallWatch/);assert.doesNotMatch(full,/PuzzallPublic/)
 for(const name of readdirSync(new URL('../.github/workflows',import.meta.url)).filter(n=>/\.ya?ml$/.test(n))) assert.doesNotMatch(read('.github/workflows/'+name),/PuzzallPublic|project-public\.yml/,'No active release path until reviewed separately: '+name)
})
test('same release manifest enforced at native startup; no provider routes or prior save deletion',()=>{
 const manifest=JSON.parse(read('release-features.json')),profile=read('ios/PuzzallPublic/PublicReleaseProfile.swift'),app=read('ios/PuzzallPublic/PuzzallPublicApp.swift'),store=read('ios/PuzzallPublic/PublicSoloStore.swift'),view=read('ios/PuzzallPublic/PublicSoloRoot.swift')
 for(const name of ['enabled','disabled']){const list=profile.match(new RegExp('static let '+name+': Set<String> = (\\[[^\\n]+\\])'))?.[1];assert.deepEqual(JSON.parse(list),manifest.publicRelease[name])}
 assert.match(app,/PublicReleaseProfile\.load\(\) == nil \? nil : PublicSoloStore\(\)/);assert.match(profile,/Set\(publicRelease\.enabled\) == Self\.enabled/);assert.match(profile,/Set\(publicRelease\.disabled\) == Self\.disabled/)
 assert.match(store,/puzzall\.native\.solo\.v1/);assert.match(store,/PuzzallPublicSolo/);assert.match(store,/LocalSoloProgress\.restore/);assert.match(store,/guard actual == lastSaved/);assert.match(store,/bytes\.write\(to: file, options: \.atomic\)/);assert.doesNotMatch(store,/removeItem|UserDefaults|CKContainer|URLSession/)
 for(const src of [profile,app,store,view])assert.doesNotMatch(src,/^import (StoreKit|GameKit|CloudKit|GoogleMobileAds|AuthenticationServices|WatchConnectivity|GroupActivities|ActivityKit|UserNotifications)\b/m)
 assert.match(view,/PuzzleKind\.releasedKindsV1/);assert.match(view,/CalibratedPuzzleGenerator\.availableDifficulties/);assert.match(view,/PuzzleBoard\(session: displayed/);assert.match(view,/Button\("Undo"\)/);assert.match(view,/Button\("Restart"\)/);assert.match(view,/NumberPad\(session:/);assert.match(view,/onMaze: /);assert.match(view,/confirmationDialog\("Replace/)
 assert.match(read('solo-web/Sources/PuzzallWeb/main.swift'),/LocalSoloProgress\.restore/)
})
