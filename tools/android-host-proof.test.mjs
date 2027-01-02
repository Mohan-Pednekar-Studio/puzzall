import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('fresh Linux host proof derives existing app pin, bounds scratch and checks inputs before compiling',()=>{
 const source=read('android/tools/build-host-practice-proof.sh');
 assert.match(source,/test "\$#" -eq 4/);
 assert.match(source,/test "\$\(uname -s\)" = Linux/);
 assert.match(source,/Choose separate scratch outside source trees/);
 assert.match(source,/Scratch must be empty/);
 assert.match(source,/enginePin.*app\/build\.gradle\.kts/);
 assert.match(source,/engine_rev="\$\(git -C "\$engine" rev-parse HEAD\)"/);
 assert.match(source,/test "\$engine_rev" = "\$pin"/);
 assert.match(source,/status --porcelain --untracked-files=all/);
 assert.match(source,/export GIT_OPTIONAL_LOCKS=0/);
 assert.match(source,/99e64ebbe749e6df284f852f11b3c73f6ea97baf15120428f40f887fe0616e61  jni\.h/);
 assert.match(source,/88cb5c33e306900dd35a78d5a439087123b8e91b0986bb5acb42cc9bd2fcc42e  jni_md\.h/);
 assert.ok(source.indexOf('Scratch must be empty')<source.indexOf('swift build "${build[@]}" --product'));
 assert.ok(source.indexOf('jni.h')<source.indexOf('swift build "${build[@]}" --product'));
});
test('host proof builds real C and JNI, verifies loader path, and runs the existing witness harness',()=>{
 const source=read('android/tools/build-host-practice-proof.sh');
 assert.match(source,/--disable-automatic-resolution --skip-update/);
 assert.match(source,/--product PuzzleMechanicsC -j 2/);
 assert.match(source,/cc -std=c11 -Wall -Wextra -Werror -fPIC -shared -I"\$scratch\/headers"/);
 assert.match(source,/puzzle_mechanics_jni\.c" -L"\$host" -lPuzzleMechanicsC/);
 assert.match(source,/ldd "\$host\/libpuzzle_mechanics_jni\.so"/);
 assert.match(source,/test "\$resolved" = "\$host\/libPuzzleMechanicsC\.so"/);
 assert.match(source,/sha256sum "\$host\/libPuzzleMechanicsC\.so" "\$host\/libpuzzle_mechanics_jni\.so"/);
 assert.match(source,/bash "\$android\/tools\/host-magic-practice-smoke\.sh" "\$engine" "\$json" "\$host" "\$scratch\/classes"/);
 assert.doesNotMatch(source,/curl |wget |git (clone|fetch)|gradle |adb |xcodebuild |gh |sudo /);
});

test('scratch contains Swift state, verified staged JNI headers and all nested JVM temporary paths',()=>{
 const source=read('android/tools/build-host-practice-proof.sh'),harness=read('android/tools/host-magic-practice-smoke.sh');
 assert.match(source,/export HOME="\$scratch\/home" TMPDIR="\$scratch\/tmp"/);
 assert.match(source,/XDG_CACHE_HOME="\$scratch\/xdg-cache" XDG_CONFIG_HOME="\$scratch\/xdg-config"/);
 assert.match(source,/--cache-path "\$scratch\/swift-cache"/);
 assert.match(source,/--config-path "\$scratch\/swift-config" --security-path "\$scratch\/swift-security"/);
 assert.match(source,/cp -- "\$headers\/jni\.h" "\$headers\/jni_md\.h" "\$scratch\/headers\/"/);
 assert.match(source,/check_headers "\$scratch\/headers"/);
 assert.match(source,/unset CPATH C_INCLUDE_PATH CPLUS_INCLUDE_PATH OBJC_INCLUDE_PATH/);
 assert.match(harness,/export GIT_OPTIONAL_LOCKS=0/);
 assert.match(harness,/java_opts=\(-Djava\.io\.tmpdir="\$out\/\.java-tmp" -Duser\.home="\$out\/\.java-home" -XX:-UsePerfData\)/);
 assert.match(harness,/compile=\(javac "-J\$\{java_opts\[0\]\}" "-J\$\{java_opts\[1\]\}" "-J\$\{java_opts\[2\]\}"\)/);
 assert.match(harness,/compile=\(java "\$\{java_opts\[@\]\}" -m jdk\.compiler/);
 const launches=harness.split("\n").filter(line=>line.startsWith("java "));
 const expected=['Magic','Sudoku','Knight','Latin','Binary','Futoshiki','Skyscrapers','Dots','JigsawSudoku','SumCages','CageMath','ExpandedNumeric','Move','Spatial','InternalPreview'];
 assert.equal(launches.length,expected.length);
 for (const family of expected) {
   assert.equal(launches.filter(line=>line.endsWith('com.mohanpednekar.puzzall.'+family+'PracticeHostSmoke')).length,1);
   assert.ok(harness.includes('"$android/tools/'+family+'PracticeHostSmoke.java"'));
 }
 assert.ok(launches.every(line=>line.startsWith('java "${java_opts[@]}" -Xcheck:jni')));
 assert.match(harness,/-proc:none -classpath "\$out" -sourcepath "\$out"/);
});
