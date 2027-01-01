import assert from 'node:assert/strict';
import {readFileSync, mkdtempSync, mkdirSync, writeFileSync, copyFileSync, rmSync, chmodSync, symlinkSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';
import test from 'node:test';
const read = p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const script = new URL('./validate-platform-pilot.sh',import.meta.url);
function fixture(){
  const temp=mkdtempSync(join(tmpdir(),'puzzall-compile-'));
  const repo=join(temp,'source'), bin=join(temp,'bin'), out=join(temp,'output'), log=join(temp,'commands');
  mkdirSync(repo);mkdirSync(bin);mkdirSync(out);mkdirSync(join(repo,'ios'));mkdirSync(join(repo,'tools'));
  copyFileSync(script,join(repo,'tools','validate-platform-pilot.sh'));writeFileSync(join(repo,'ios','project.yml'),'name: Puzzall\n');
  writeFileSync(join(repo,'.gitignore'),'*.xcodeproj\n/ios/PuzzallWindowed/VisionInfo.plist\n');
  const git=(...args)=>{const r=spawnSync('git',args,{cwd:repo,encoding:'utf8'});assert.equal(r.status,0,r.stderr);return r.stdout.trim();};
  git('init','-q');git('add','.');git('-c','user.name=Local Test','-c','user.email=local@example.invalid','commit','-qm','fixture');const sha=git('rev-parse','HEAD');
  function stub(name,body){const p=join(bin,name);writeFileSync(p,'#!/bin/bash\nset -eu\n'+body+'\n');chmodSync(p,0o755);}
  stub('uname','printf "%s\\n" "${FAKE_OS:-Darwin}"');
  stub('xcodegen','printf "xcodegen %s\\n" "$*" >> "$FAKE_LOG"; if [[ ${FAKE_NO_PROJECT:-0} != 1 ]]; then mkdir -p Puzzall.xcodeproj; touch Puzzall.xcodeproj/project.pbxproj; fi');
  stub('xcrun','printf "xcrun %s\\n" "$*" >> "$FAKE_LOG"; printf "%s\\n" "${FAKE_SDK:-27.0}"');
  stub('xcodebuild',String.raw`printf "xcodebuild %s\n" "$*" >> "$FAKE_LOG"
if [[ "$1" == -version ]]; then printf "Xcode %s\nBuild version test\n" "$FAKE_XCODE"; exit; fi
[[ "$FAKE_BUILD_EXIT" == 0 ]] || exit "$FAKE_BUILD_EXIT"
sdk= dd= result=
while [[ $# -gt 0 ]]; do
  case "$1" in
    -sdk) sdk="$2"; shift ;;
    -derivedDataPath) dd="$2"; shift ;;
    -resultBundlePath) result="$2"; shift ;;
  esac
  shift
done
case "$sdk" in
  macosx) release=Release; suffix=Contents/MacOS/Puzzall ;;
  xrsimulator) release=Release-xrsimulator; suffix=Puzzall ;;
  *) exit 80 ;;
esac
mode="$FAKE_ARTIFACT_MODE"
[[ "$mode" != no-artifacts ]] || { printf 'mock xcodebuild exit 0\n'; exit 0; }
[[ "$mode" != wrong-release ]] || release=Release-other
product=Puzzall.app
[[ "$mode" != wrong-product ]] || product=Wrong.app
[[ "$mode" != wrong-executable ]] || suffix=Wrong
mkdir -p "$FAKE_ESCAPE"
if [[ "$mode" == parent-link ]]; then ln -s "$FAKE_ESCAPE" "$dd"; fi
if [[ "$mode" == result-link ]]; then
  mkdir -p "$FAKE_ESCAPE/result"; printf 'result' > "$FAKE_ESCAPE/result/Info.plist"; ln -s "$FAKE_ESCAPE/result" "$result"
elif [[ "$mode" != missing-result ]]; then
  mkdir -p "$result"
  if [[ "$mode" == zero-result ]]; then touch "$result/Info.plist"; elif [[ "$mode" != empty-result ]]; then printf 'mock result' > "$result/Info.plist"; fi
  if [[ "$mode" == result-member-link ]]; then ln -s "$result/Info.plist" "$result/linked"; fi
fi
app="$dd/Build/Products/$release/$product"
if [[ "$mode" == app-link ]]; then
  mkdir -p "$(dirname "$app")" "$FAKE_ESCAPE/app"; ln -s "$FAKE_ESCAPE/app" "$app"
fi
binary="$app/$suffix"
if [[ "$mode" != missing-binary ]]; then
  mkdir -p "$(dirname "$binary")"
  case "$mode" in
    empty-binary) touch "$binary" ;;
    text-binary) printf 'not a Mach-O' > "$binary" ;;
    binary-link) printf 'fake' > "$FAKE_ESCAPE/other"; ln -s "$FAKE_ESCAPE/other" "$binary" ;;
    *) # A minimal arm64 Mach-O executable-header fixture, not a runnable app.
       printf '\317\372\355\376\014\000\000\001\000\000\000\000\002\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000\000' > "$binary" ;;
  esac
  chmod 755 "$binary"
fi
if [[ "$mode" == log-link ]]; then
  printf 'log' > "$FAKE_ESCAPE/log"; rm -f "$(dirname "$result")/platform-compile.log"; ln -s "$FAKE_ESCAPE/log" "$(dirname "$result")/platform-compile.log"
fi
[[ "$mode" == empty-log ]] || printf 'Mock compiler output\n'
exit 0`);
  const env={...process.env,PATH:bin+':'+process.env.PATH,FAKE_LOG:log,FAKE_ESCAPE:join(temp,'escape'),FAKE_XCODE:'27.0',FAKE_BUILD_EXIT:'0',FAKE_ARTIFACT_MODE:'ok'};
  const run=(platform,revision=sha,settings={},output=out)=>spawnSync('bash',[join(repo,'tools','validate-platform-pilot.sh'),platform,revision,output],{cwd:repo,encoding:'utf8',env:{...env,...settings}});
  const commands=()=>{try{return readFileSync(log,'utf8')}catch{return '';}};
  return {temp,repo,out,sha,run,commands,cleanup:()=>rmSync(temp,{recursive:true,force:true})};
}
test('source-only compile maps one explicit platform to exact SDK and scheme without delivery',()=>{
  for(const [platform,scheme,sdk,destination] of [
    ['macos','PuzzallMac','macosx','generic/platform=macOS'],
    ['visionos','PuzzallVision','xrsimulator','generic/platform=visionOS Simulator']]){
    const f=fixture();try{const result=f.run(platform);assert.equal(result.status,0,result.stderr);const command=f.commands();
      assert.ok(command.includes('xcrun --sdk '+sdk+' --show-sdk-version'));assert.ok(command.includes('-scheme '+scheme+' -configuration Release -sdk '+sdk+' -destination '+destination));
      assert.ok(command.includes('xcodegen generate --spec project.yml'));assert.ok(command.includes('CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO build'));
      assert.match(result.stdout,/No delivery or device claim/);assert.doesNotMatch(command,/archive|exportArchive|simctl|upload|signingStyle/);
      assert.equal(command.split('\n').filter(line=>line.includes('-scheme ')).length,1);
      const release=platform==='macos'?'Release':'Release-'+sdk;
      const binary=join(f.out,'DerivedData','Build','Products',release,'Puzzall.app',...(platform==='macos'?['Contents','MacOS']:[]),'Puzzall');
      assert.equal(readFileSync(binary).subarray(0,4).toString('hex'),'cffaedfe');
      assert.ok(readFileSync(join(f.out,'platform-compile.xcresult','Info.plist')).length>0);
      assert.ok(readFileSync(join(f.out,'platform-compile.log')).length>0);
    }finally{f.cleanup();}
  }
});
test('wrong SHA, dirty checkout, unsupported platform and non-Mac fail before SDK/build',()=>{
  for(const [platform,revision,settings,dirty] of [['linux',null,{},false],['macos','a'.repeat(40),{},false],['macos',null,{FAKE_OS:'Linux'},false],['visionos',null,{},true]]){
    const f=fixture();try{if(dirty)writeFileSync(join(f.repo,'dirty.txt'),'dirty');const result=f.run(platform,revision??f.sha,settings);assert.notEqual(result.status,0);assert.equal(f.commands(),'');}finally{f.cleanup();}
  }
});
test('wrong toolchain, SDK and failed compile never report success',()=>{
  for(const settings of [{FAKE_XCODE:'26.5'},{FAKE_SDK:'26.5'},{FAKE_BUILD_EXIT:'42'},{FAKE_NO_PROJECT:'1'}]){
    const f=fixture();try{const result=f.run('visionos',f.sha,settings);assert.notEqual(result.status,0);assert.doesNotMatch(result.stdout,/compile only:/);if(settings.FAKE_XCODE||settings.FAKE_SDK||settings.FAKE_NO_PROJECT)assert.doesNotMatch(f.commands(),/-scheme /);}finally{f.cleanup();}
  }
});
test('active Dev/Nightly and cheap PR CI do not invoke native pilot probe',()=>{
 for(const workflow of ['testflight.yml','native-validation.yml','ci.yml'])assert.doesNotMatch(read('.github/workflows/'+workflow),/validate-platform-pilot/);
});


test('reject nonempty, relative and source-contained output before SDK checks',()=>{
  const f=fixture();try{
    writeFileSync(join(f.out,'.existing'),'must not overwrite');
    assert.notEqual(f.run('macos').status,0);
    assert.notEqual(f.run('macos',f.sha,{},'relative').status,0);
    const inner=join(f.repo,'empty');mkdirSync(inner);
    assert.notEqual(f.run('macos',f.sha,{},inner).status,0);
    assert.equal(f.commands(),'');
  }finally{f.cleanup();}
});


test('ignored pre-existing project and generated plists fail before SDK/build',()=>{
  for(const kind of ['project','plist','project-link','plist-link']){
    const f=fixture();try{
      if(kind.startsWith('project')){
        const project=join(f.repo,'ios','Puzzall.xcodeproj');
        if(kind.endsWith('link'))symlinkSync(join(f.temp,'missing'),project);else{mkdirSync(project);writeFileSync(join(project,'project.pbxproj'),'stale');}
      }else{
        const generated=join(f.repo,'ios','PuzzallWindowed');mkdirSync(generated);const plist=join(generated,'VisionInfo.plist');
        if(kind.endsWith('link'))symlinkSync(join(f.temp,'missing'),plist);else writeFileSync(plist,'stale');
      }
      const status=spawnSync('git',['status','--porcelain'],{cwd:f.repo,encoding:'utf8'});assert.equal(status.status,0);assert.equal(status.stdout,'');
      const result=f.run('macos');assert.notEqual(result.status,0);assert.match(result.stderr,/Disposable checkout/);assert.equal(f.commands(),'');
    }finally{f.cleanup();}
  }
});


test('successful exit without exact fresh result, log and platform Mach-O fails closed',()=>{
  for(const mode of ['no-artifacts','missing-result','empty-result','zero-result','result-link','result-member-link','missing-binary','wrong-product','wrong-release','wrong-executable','empty-binary','text-binary','binary-link','app-link','parent-link','empty-log','log-link']){
    const f=fixture();try{const result=f.run('macos',f.sha,{FAKE_ARTIFACT_MODE:mode});assert.notEqual(result.status,0,mode+': '+result.stdout);assert.doesNotMatch(result.stdout,/compile only:/,mode);assert.ok(f.commands().includes('-scheme PuzzallMac'),mode);}finally{f.cleanup();}
  }
});
test('exact app expectation is bound to both source product name settings, not scheme names',()=>{
  const spec=read('ios/project.yml');assert.match(spec,/WindowedPractice:[\s\S]*?PRODUCT_NAME: Puzzall/); assert.match(spec,/PuzzallMac:\s*\n\s*templates: \[WindowedPractice\]/); assert.match(spec,/PuzzallVision:\s*\n\s*templates: \[WindowedPractice\]/);
  assert.match(read('tools/validate-platform-pilot.sh'),/Products\/\$product_dir\/Puzzall.app/);
});
