import {test} from 'node:test';
import assert from 'node:assert/strict';
import {discover} from './xcode-cloud-discovery.mjs';
function api({mismatch=false,product=false,badNext=false}={}){
  const calls=[];
  const get=async path=>{
    calls.push(path);
    const u=new URL(path,'https://api.appstoreconnect.apple.com');
    const id=u.pathname.split('/')[3];
    if(u.pathname.endsWith('/relationships/ciProduct')) return {data:product?{type:'ciProducts',id:'ci-'+id}:null};
    if(u.pathname.includes('/ciProducts/')) return {data:[{type:'ciWorkflows',id:'workflow-'+id,attributes:{name:'Weekly',isEnabled:false}}],links:badNext?{next:'https://example.com/steal'}:{}};
    return {data:{type:'apps',id,attributes:{bundleId:mismatch?'wrong':id==='6841083265'?'com.mohanpednekar.tens':'com.mohanpednekar.sutark'}}};
  };
  return {get,calls};
}
test('only reads exact two app identities and explicitly absent CI product links',async()=>{const a=api();const r=await discover(a.get);assert.deepEqual(r.map(x=>x.status),['not-onboarded','not-onboarded']);assert.equal(a.calls.length,4)});
test('reports actual product and workflows without any update',async()=>{const a=api({product:true});const r=await discover(a.get);assert.equal(r.length,2);assert.equal(r[1].workflows[0].name,'Weekly');assert.equal(r[1].workflows[0].enabled,false);assert.equal(a.calls.length,6)});
test('fails closed on mismatched identity or suspicious pagination',async()=>{await assert.rejects(()=>discover(api({mismatch:true}).get),/App identity mismatch/);await assert.rejects(()=>discover(api({product:true,badNext:true}).get),/Unexpected API navigation/)});

test('pilot pre-build guard never permits archive or unknown cloud action', async()=>{
  const {spawnSync}=await import('node:child_process');
  const {fileURLToPath}=await import('node:url');
  const script=fileURLToPath(new URL('../ios/ci_scripts/ci_pre_xcodebuild.sh',import.meta.url));
  for(const action of ['build','build-for-testing','test-without-building','analyze']) assert.equal(spawnSync('bash',[script],{env:{...process.env,CI_XCODE_CLOUD:'TRUE',CI_XCODEBUILD_ACTION:action}}).status,0);
  for(const action of ['archive','', 'unknown']) assert.notEqual(spawnSync('bash',[script],{env:{...process.env,CI_XCODE_CLOUD:'TRUE',CI_XCODEBUILD_ACTION:action}}).status,0);
  assert.equal(spawnSync('bash',[script],{env:{...process.env,CI_XCODE_CLOUD:'FALSE',CI_XCODEBUILD_ACTION:'archive'}}).status,0);
});

test('post-clone bootstrap verifies checked-out commit, bundle, XcodeGen version and generated shared schemes', async()=>{
  const {spawnSync,execFileSync}=await import('node:child_process');
  const {mkdtempSync,mkdirSync,writeFileSync,rmSync}=await import('node:fs');
  const {tmpdir}=await import('node:os');
  const {join}=await import('node:path');
  const {fileURLToPath}=await import('node:url');
  const dir=mkdtempSync(join(tmpdir(),'sutark-xcode-cloud-'));
  try {
    mkdirSync(join(dir,'ios'));writeFileSync(join(dir,'ios','project.yml'),'name: sutark\n');
    execFileSync('git',['init','--quiet',dir]);execFileSync('git',['-C',dir,'add','ios/project.yml']);
    execFileSync('git',['-C',dir,'-c','user.name=Test','-c','user.email=test@example.invalid','commit','--quiet','-m','fixture']);
    const sha=execFileSync('git',['-C',dir,'rev-parse','HEAD'],{encoding:'utf8'}).trim();
    mkdirSync(join(dir,'bin'));
    writeFileSync(join(dir,'bin','xcodegen'),'#!/bin/bash\nset -e\nif [[ "$1" == "--version" ]]; then echo "Version: ${FAKE_XCODEGEN_VERSION:-2.49.1}"; exit 0; fi\nmkdir -p Sutark.xcodeproj/xcshareddata/xcschemes\ntouch Sutark.xcodeproj/project.pbxproj Sutark.xcodeproj/xcshareddata/xcschemes/{Sutark,SutarkWatch}.xcscheme\n',{mode:0o755});
    const script=fileURLToPath(new URL('../ios/ci_scripts/ci_post_clone.sh',import.meta.url));
    const env={...process.env,PATH:join(dir,'bin')+':'+process.env.PATH,CI_XCODE_CLOUD:'TRUE',CI_PRIMARY_REPOSITORY_PATH:dir,CI_COMMIT:sha,CI_BUNDLE_ID:'com.mohanpednekar.sutark'};
    assert.equal(spawnSync('bash',[script],{env}).status,0);
    for(const changes of [{CI_COMMIT:'a'.repeat(40)},{CI_BUNDLE_ID:'wrong'},{FAKE_XCODEGEN_VERSION:'1.0.0'}]) assert.notEqual(spawnSync('bash',[script],{env:{...env,...changes}}).status,0);
  }finally{rmSync(dir,{recursive:true,force:true})}
});
