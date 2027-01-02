import {test} from 'node:test';
import assert from 'node:assert/strict';
import {discover} from './xcode-cloud-discovery.mjs';
const fixtureApp={appId:'1234567890'};
const discoverFixture=request=>discover(request,fixtureApp);
function api({mismatch=false,product=false,badNext=false,badProduct=false,badProductNext=false,productError=false,badIncluded=false,missingIncluded=false}={}){
  const calls=[];
  const get=async path=>{
    calls.push(path);
    const u=new URL(path,'https://api.appstoreconnect.apple.com');
    const id=u.pathname.split('/')[3];
    if(u.pathname==='/v1/ciProducts') {
      const app=u.searchParams.get('filter[app]');
      if(productError) throw Error('404');
      return {data:product?[{type:'ciProducts',id:'ci-'+app,attributes:{name:'CI product'},relationships:{app:{data:{type:'apps',id:badProduct?'other':app}}}}]:[],included:product&&!missingIncluded?[{type:'apps',id:app,attributes:{bundleId:badIncluded?'wrong':app==='6841083265'?'com.mohanpednekar.tens':'com.mohanpednekar.puzzall'}}]:[],links:badProductNext?{next:'/v1/ciProducts?filter[app]=wrong'}:{}};
    }
    if(u.pathname.includes('/ciProducts/')) return {data:[{type:'ciWorkflows',id:'workflow-'+id,attributes:{name:'Weekly',isEnabled:false}}],links:badNext?{next:'https://example.com/steal'}:{}};
    return {data:{type:'apps',id,attributes:{bundleId:mismatch?'wrong':id==='6841083265'?'com.mohanpednekar.tens':'com.mohanpednekar.puzzall'}}};
  };
  return {get,calls};
}
test('only reads exact two app identities and an exhaustive scoped CI product list',async()=>{const a=api();const r=await discoverFixture(a.get);assert.deepEqual(r.map(x=>x.status),['no-visible-product','no-visible-product']);assert.equal(a.calls.length,4)});
test('reports actual product and workflows without any update',async()=>{const a=api({product:true});const r=await discoverFixture(a.get);assert.equal(r.length,2);assert.equal(r[1].workflows[0].name,'Weekly');assert.equal(r[1].workflows[0].enabled,false);assert.equal(a.calls.length,6)});
test('fails closed on mismatched identity or suspicious pagination',async()=>{await assert.rejects(()=>discoverFixture(api({mismatch:true}).get),/App identity mismatch/);await assert.rejects(()=>discoverFixture(api({product:true,badNext:true}).get),/Unexpected API navigation/)});

test('a 404, mismatched product or cross-app pagination never means no visible product',async()=>{
  await assert.rejects(()=>discoverFixture(api({productError:true}).get),/404/);
  await assert.rejects(()=>discoverFixture(api({product:true,badProduct:true}).get),/Invalid CI product evidence/);
  await assert.rejects(()=>discoverFixture(api({badProductNext:true}).get),/Invalid product pagination/);
  await assert.rejects(()=>discoverFixture(api({product:true,badIncluded:true}).get),/Invalid CI product evidence/);
  await assert.rejects(()=>discoverFixture(api({product:true,missingIncluded:true}).get),/Invalid CI product evidence/);
});

test('pilot pre-build guard never permits archive or unknown cloud action', async()=>{
  const {spawnSync}=await import('node:child_process');
  const {fileURLToPath}=await import('node:url');
  const script=fileURLToPath(new URL('../ios/ci_scripts/ci_pre_xcodebuild.sh',import.meta.url));
  const {mkdtempSync,writeFileSync,rmSync}=await import('node:fs');
  const {tmpdir}=await import('node:os');
  const {join}=await import('node:path');
  const dir=mkdtempSync(join(tmpdir(),'xcode-cloud-27-'));
  try {
    writeFileSync(join(dir,'xcodebuild'),'#!/bin/bash\nset -eu\n[[ "$*" == "-version" ]] || exit 7\nprintf "%s\\n" "$MOCK_XCODE_VERSION"\n',{mode:0o755});
    writeFileSync(join(dir,'xcrun'),'#!/bin/bash\nset -eu\n[[ "$*" == "--sdk iphonesimulator --show-sdk-version" ]] || exit 7\nprintf "%s\\n" "$MOCK_SDK_VERSION"\n',{mode:0o755});
    const run=(cloud,action,xcode='Xcode 27.1\nBuild version 18B1',sdk='27.1')=>spawnSync('bash',[script],{env:{...process.env,PATH:dir+':'+process.env.PATH,CI_XCODE_CLOUD:cloud,CI_XCODEBUILD_ACTION:action,MOCK_XCODE_VERSION:xcode,MOCK_SDK_VERSION:sdk}}).status;
    for(const action of ['build','build-for-testing','test-without-building','analyze']) assert.equal(run('TRUE',action),0);
    for(const action of ['archive','','unknown']) assert.notEqual(run('TRUE',action),0);
    for(const version of ['Xcode 26.6','Xcode 28.0','Xcode 270.1','Xcode 27.beta','27.1','']) assert.notEqual(run('TRUE','build',version),0);
    for(const sdk of ['26.6','28.0','270.1','27.beta','']) assert.notEqual(run('TRUE','build','Xcode 27.1',sdk),0);
    for(const version of ['Xcode 27','Xcode 27.0','Xcode 27.3.1']) assert.equal(run('TRUE','build',version,'27'),0);
    assert.equal(run('FALSE','archive','malformed','malformed'),0);
  }finally{rmSync(dir,{recursive:true,force:true})}
});

test('post-clone bootstrap verifies checked-out commit, bundle, XcodeGen version and generated shared schemes', async()=>{
  const {spawnSync,execFileSync}=await import('node:child_process');
  const {mkdtempSync,mkdirSync,writeFileSync,rmSync}=await import('node:fs');
  const {tmpdir}=await import('node:os');
  const {join}=await import('node:path');
  const {fileURLToPath}=await import('node:url');
  const dir=mkdtempSync(join(tmpdir(),'puzzall-xcode-cloud-'));
  try {
    mkdirSync(join(dir,'ios'));writeFileSync(join(dir,'ios','project.yml'),'name: puzzall\n');
    execFileSync('git',['init','--quiet',dir]);execFileSync('git',['-C',dir,'add','ios/project.yml']);
    execFileSync('git',['-C',dir,'-c','user.name=Test','-c','user.email=test@example.invalid','commit','--quiet','-m','fixture']);
    const sha=execFileSync('git',['-C',dir,'rev-parse','HEAD'],{encoding:'utf8'}).trim();
    mkdirSync(join(dir,'bin'));
    writeFileSync(join(dir,'bin','xcodegen'),'#!/bin/bash\nset -e\nif [[ "$1" == "--version" ]]; then echo "Version: ${FAKE_XCODEGEN_VERSION:-2.49.1}"; exit 0; fi\nmkdir -p Puzzall.xcodeproj/xcshareddata/xcschemes\ntouch Puzzall.xcodeproj/project.pbxproj Puzzall.xcodeproj/xcshareddata/xcschemes/{Puzzall,PuzzallWatch}.xcscheme\n',{mode:0o755});
    const script=fileURLToPath(new URL('../ios/ci_scripts/ci_post_clone.sh',import.meta.url));
    const env={...process.env,PATH:join(dir,'bin')+':'+process.env.PATH,CI_XCODE_CLOUD:'TRUE',CI_PRIMARY_REPOSITORY_PATH:dir,CI_COMMIT:sha,CI_BUNDLE_ID:'com.mohanpednekar.puzzall'};
    assert.equal(spawnSync('bash',[script],{env}).status,0);
    for(const changes of [{CI_COMMIT:'a'.repeat(40)},{CI_BUNDLE_ID:'wrong'},{FAKE_XCODEGEN_VERSION:'1.0.0'}]) assert.notEqual(spawnSync('bash',[script],{env:{...env,...changes}}).status,0);
  }finally{rmSync(dir,{recursive:true,force:true})}
});

test('unverified historical identity is refused before Apple lookup',async()=>{const a=api(); for(const appId of ['', '6853781340','6853097681','6850096178']) await assert.rejects(()=>discover(a.get,{appId}),/Fresh Apple app ID not verified/); assert.equal(a.calls.length,0)});
