import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync,existsSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const workflow=read('.github/workflows/android-consumer-proof.yml');
test('Android package proof is exact path-aware PR/manual Linux-only and least privilege',()=>{
  const triggers=workflow.slice(workflow.indexOf('on:\n'),workflow.indexOf('\npermissions:'));
  const paths=Array.from(triggers.matchAll(/^\s+- '([^']+)'$/gm),m=>m[1]);
  assert.deepEqual(paths,[
    '.github/workflows/android-consumer-proof.yml','android/app/src/main/**','android/app/build.gradle.kts',
    'android/build.gradle.kts','android/settings.gradle.kts','android/tools/**',
    'tools/android-magic-practice.test.mjs','tools/android-consumer-proof.test.mjs','!android/**/*.md']);
  assert.match(triggers,/\n  pull_request:\n    paths:/);
  assert.match(triggers,/\n  workflow_dispatch:\s*$/);
  assert.doesNotMatch(triggers,/\b(push|schedule|pull_request_target|workflow_run|workflow_call):/);
  assert.match(workflow,/\npermissions:\n  contents: read\n/);
  assert.equal((workflow.match(/^\s*permissions:/gm)||[]).length,1);
  assert.match(workflow,/if: github\.event_name == 'workflow_dispatch' \|\| github\.event\.pull_request\.head\.repo\.full_name == github\.repository/);
  assert.match(workflow,/runs-on: ubuntu-24\.04/);assert.doesNotMatch(workflow,/runs-on:\s*mac|id-token:|secrets\.|upload-artifact|pull_request_target|git push/);
  assert.match(workflow,/persist-credentials: false/);
  assert.doesNotMatch(workflow,/cancel-in-progress:\s*true/);
});
test('Android package proof checks exact source, pinned public engine and toolchain before unsigned build',()=>{
  const gradle=read('android/app/build.gradle.kts');
  const engine=gradle.match(/val enginePin = "([0-9a-f]{40})"/)[1];
  assert.equal(engine,'bdd1b84343655e4f9fe45ad18ff8f589501743b7');
  assert.ok(workflow.includes('ENGINE_PIN: '+engine));
  assert.match(workflow,/EXPECTED_SHA: \$\{\{ github\.event\.pull_request\.head\.sha \|\| github\.sha \}\}/);
  assert.match(workflow,/test "\$\(git rev-parse HEAD\)" = "\$EXPECTED_SHA"/);
  assert.match(workflow,/https:\/\/github\.com\/Mohan-Pednekar-Studio\/puzzlecore\.git "\$ENGINE_PIN"/);
  assert.match(workflow,/SWIFT_IMAGE: swift:6\.4\.4-noble@sha256:bebbd782deedca01bba833c13bc9c59fdedfe021d6ef297d257e2ea316998a64/);
  assert.match(workflow,/--checksum 02cbb6152920de71709c135d21e4b6797ee136825f834ed68396246f4a20f770/);
  assert.match(workflow,/d725d707bfabd4dfdc958c624003b3c80accc03f7037b5122c4b1d0ef15cecab/);
  assert.match(workflow,/test -s "\$sdk\/platforms\/android-35\/android\.jar"/);
  assert.match(workflow,/30\\\.0\\\.16248370/);
  assert.match(workflow,/JAVA_HOME_17_X64/);
  assert.match(workflow,/docker run --rm --network none/);
  assert.match(workflow,/-v "\$engine:\/src:ro" -v "\$ANDROID_NDK_HOME:\/ndk:ro"/);
  assert.match(workflow,/-Pandroid\.builder\.sdkDownload=false/);
  assert.match(workflow,/-Dorg\.gradle\.java\.installations\.auto-download=false/);
  assert.match(workflow,/-PunsignedConsumerProof=true :app:assembleDebug/);
  assert.match(gradle,/check\(gradle\.startParameter\.taskNames == listOf\(":app:assembleDebug"\)\)/);
  assert.match(gradle,/buildTypes\.getByName\("debug"\)\.signingConfig = null/);
});
test('actual APK command, package identity, signature, no permission and native closure proof are wired',()=>{
  for(const path of ['android/tools/StrictJsonSmoke.java','android/app/src/main/java/com/mohanpednekar/puzzall/StrictJson.java',
    'android/tools/stage-engine.py','android/tools/check-consumer-apk.py','android/tools/prepare-engine.sh','tools/android-magic-practice.test.mjs']){
    assert.ok(existsSync(new URL('../'+path,import.meta.url)),path);
  }
  assert.match(workflow,/com\.mohanpednekar\.puzzall\.StrictJsonSmoke/);
  assert.match(workflow,/android\/app\/build\/outputs\/apk\/debug\/app-debug-unsigned\.apk/);
  assert.match(workflow,/"\$tools\/zipalign" -c -P 16 -v 4 "\$apk"/);
  assert.match(workflow,/if "\$tools\/apksigner" verify "\$apk"; then/);
  assert.match(workflow,/com\\\.mohanpednekar\\\.puzzall/);
  assert.match(workflow,/sdkVersion:'26'/);assert.match(workflow,/targetSdkVersion:'35'/);
  assert.match(workflow,/application-label:'Puzzall'/);
  assert.match(workflow,/grep -Eq '\^uses-permission'/);
  assert.match(workflow,/python3 android\/tools\/check-consumer-apk\.py/);
});
