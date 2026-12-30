import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
const read=path=>readFileSync(new URL('../'+path,import.meta.url),'utf8')
test('public parity contract exposes only barebones solo; independent internal gates stay in place',()=>{
 const p=JSON.parse(read('release-features.json'))
 assert.equal(p.game,'puzzall');assert.equal(p.schema,1);assert.equal(p.publicRelease.catalogue,'releasedKindsV1')
 assert.deepEqual(p.publicRelease.platforms,['ios','android','web']);assert.deepEqual(p.publicRelease.enabled,['soloFreePlay','calibratedDifficulty','localProgress','rules','undo','notes','restart'])
 for(const feature of ['accounts','nativeSync','crossPlatformSync','leaguePractice','rankedCompetition','multiplayer','sharePlay','friends','photons','hints','checks','purchases','subscriptions','ads','internalPuzzles'])assert.ok(p.publicRelease.disabled.includes(feature),feature)
 assert.equal(new Set([...p.publicRelease.enabled,...p.publicRelease.disabled]).size,p.publicRelease.enabled.length+p.publicRelease.disabled.length)
 assert.deepEqual(p.internalDev,{profile:'full-existing-gates',overrideIndependentSafetyGates:false})
})
test('isolated bridge uses real shared released catalogue, calibrated admission and action replay only',()=>{
 const source=read('solo-web/Sources/PuzzallWeb/main.swift'),packageSource=read('solo-web/Package.swift')
 assert.match(packageSource,/\.package\(path: "\.\.\/PuzzleCore"\)/)
 assert.match(source,/private let kinds = PuzzleKind\.releasedKindsV1/);assert.match(source,/CalibratedPuzzleGenerator\.generate/);assert.match(source,/CalibratedPuzzleGenerator\.replay/)
 assert.match(source,/action\.replay\(on:session\)/);assert.match(source,/action\.replay\(on:original\)/)
 assert.match(source,/guard let decoded=try\? JSONDecoder\(\)\.decode\(Save\.self/);assert.match(source,/decoded\.format==namespace/)
 assert.deepEqual([...source.matchAll(/^@JS func (\w+)/gm)].map(m=>m[1]),['soloNamespace','soloCatalogue','soloRestore','soloCommand'])
 assert.doesNotMatch(source,/\b(?:TokenBank|PurchaseBackend|StoreKit|URLSession|GameCenter|LeagueAttempt|AdMob|webTutorialCommand)\b/)
 const app=read('solo-web/app.js');assert.match(app,/api\.soloNamespace\(\)!==saveKey/);assert.match(app,/puzzall\.web\.solo\.v1/);assert.match(app,/api\.soloRestore\(saved\)/)
 assert.doesNotMatch(app,/\b(?:fetch\(|XMLHttpRequest|WebSocket|serviceWorker|h5-test|rewarded\.js)\b/)
 assert.match(app,/localStorage\.setItem\(saveKey,result\.save\)/);assert.match(app,/localStorage\.getItem\(saveKey\)!==\(saved\|\|null\)/)
 assert.match(app,/stroke\.points\.length<999/);assert.match(app,/x\.points\.length<1000/);assert.match(app,/mazeDirection\(name,e\.altKey\?'remove':'draw'\)/);assert.match(app,/locale\.region\?\?locale\.maximize\(\)\.region/)
 const html=read('solo-web/index.html');assert.match(html,/role="status" aria-label="Game status"/);assert.match(html,/<main inert hidden>/);assert.match(html,/This web version is for exploration and testing only\. It may be discontinued after the official App Store and Google Play launch\./);assert.match(html,/Your progress may not transfer to the official apps\./);assert.match(app,/launchNotice\.showModal\(\)/);assert.match(app,/launchNotice\.addEventListener\('close',.*inert=false;main\.hidden=false/);assert.match(app,/if\(stale\|\|launchNotice\.open\)return false/);assert.doesNotMatch(read('solo-web/solo.spec.mjs'),/getByRole\('status'\)/)
})
test('proof is Linux-only artifact with no write, deploy or existing preview mutation',()=>{
 const wf=read('.github/workflows/solo-web-proof.yml'),build=read('solo-web/build.sh'),stage=read('solo-web/stage.mjs')
 assert.match(wf,/permissions:\n  contents: read/);assert.doesNotMatch(wf,/runs-on:\s*macos|contents:\s*write|secrets\.|git push|deploy/i)
 assert.match(wf,/puzzall-solo-public-candidate/);assert.match(wf,/playwright install --with-deps chromium webkit/)
 assert.match(build,/node \.\.\/web\/pack-wasm\.mjs/);assert.match(read('solo-web/production-proof.mjs'),/connect-src 'self'/);assert.match(read('solo-web/production-proof.mjs'),/payment=\(\)/)
 assert.match(stage,/release-features\.json/);assert.match(stage,/\.\.\/web\/style\.css/);assert.match(stage,/\['boards\.js','wasm-payload\.js'\]/)
})
