import {test} from 'node:test'
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {mkdtempSync,writeFileSync,rmSync,readFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {preflight,applyMissing,loadArt,imageDimensions,uploadChunks,validateUploadOperations,inspectUploadOperations,apiClient} from './game-center-artwork.mjs'
const hash=b=>createHash('sha256').update(b).digest('hex')
const app='6854122195',bundle='com.mohanpednekar.puzzall'
const today='puzzall.activity.today'
const achievement='puzzall.achievement.firstLight'
const challenge='puzzall.challenge.lunar'
const makeArt=(id,kind,title)=>{const bytes=Buffer.from(id),sha256=hash(bytes);return {id,kind,title,dimensions:kind==='achievements'?[1024,1024]:[3840,2160],bytes,sha256,fileName:id+'-'+sha256+(kind==='achievements'?'.png':'.jpg')}}
const art={manifestSha256:hash('manifest'),artifacts:[makeArt(achievement,'achievements','First Light'),makeArt(today,'activities',"Today's puzzles"),makeArt(challenge,'challenges','Lunar daily dash')]}
const specs={
 achievements:{plural:'gameCenterAchievementsV2',type:'gameCenterAchievements',stem:'/v2/gameCenterAchievements',versionType:'gameCenterAchievementVersions',imageType:'gameCenterAchievementImages',imageBase:'/v2/gameCenterAchievementImages'},
 activities:{plural:'gameCenterActivities',type:'gameCenterActivities',stem:'/v1/gameCenterActivities',versionType:'gameCenterActivityVersions',imageType:'gameCenterActivityImages',imageBase:'/v1/gameCenterActivityImages'},
 challenges:{plural:'gameCenterChallenges',type:'gameCenterChallenges',stem:'/v1/gameCenterChallenges',versionType:'gameCenterChallengeVersions',imageType:'gameCenterChallengeImages',imageBase:'/v1/gameCenterChallengeImages'},
}
const obj=(type,id,attributes={},relationships)=>({type,id,attributes,...(relationships&&{relationships})})
const result=data=>({data})
function fake({wrongApp=false,activeVersion=false,wrongLinkedId=false,badLink=false,existing=null,imageState='COMPLETE',linkRace=false,mismatch=false}={}){
  const calls=[],images=new Map(),versionRecords=new Map(),links=new Map(),records=new Map()
  let committed=0
  for(const item of art.artifacts){
    const s=specs[item.kind],component='comp-'+item.kind,vid='version-'+item.kind
    const base=(item.kind==='achievements'?'/v2/':'/v1/')+s.versionType+'/'+vid
    const version=obj(s.versionType,vid,{state:activeVersion?'LIVE':'PREPARE_FOR_SUBMISSION'})
    records.set('/v1/gameCenterDetails/detail/'+s.plural+'?limit=200',result([obj(s.type,component,{vendorIdentifier:item.id,archived:false})]))
    records.set(s.stem+'/'+component+'/versions?limit=200',result([version]))
    versionRecords.set(base,version)
    if(item.kind==='achievements'){
      records.set(base+'/localizations?limit=200',result([obj('gameCenterAchievementLocalizations','loc-en',{locale:'en-US'}),obj('gameCenterAchievementLocalizations','loc-fr',{locale:'fr-FR'})]))
      for(const loc of ['loc-en','loc-fr'])links.set('/v2/gameCenterAchievementLocalizations/'+loc+'/relationships/image',null)
    }else links.set(base+'/relationships/defaultImage',null)
    if(existing===item.id){
      const link=[...links.keys()].at(-1),imageId='preserved'
      links.set(link,{type:s.imageType,id:imageId})
      images.set(s.imageBase+'/'+imageId,obj(s.imageType,imageId,{fileName:'portal-existing.png',fileSize:11,assetDeliveryState:{state:'UPLOAD_COMPLETE'}}))
    }
  }
  let linkReadCount=0
  async function request(method,path,body){
    calls.push({method,path,body})
    if(method==='GET'){
      if(path.startsWith('/v1/apps?'))return result([obj('apps',wrongApp?'000':app,{bundleId:bundle})])
      if(path==='/v1/apps/'+app+'/gameCenterDetail')return result(obj('gameCenterDetails','detail'))
      if(records.has(path))return structuredClone(records.get(path))
      if(versionRecords.has(path))return result(structuredClone(versionRecords.get(path)))
      if(links.has(path)){
        linkReadCount++
        if(badLink)return {}
        if(linkRace&&linkReadCount===4)fail('Unexpected portal mutation')
        return result(links.get(path))
      }
      if(images.has(path)){
        const image=structuredClone(images.get(path))
        if(wrongLinkedId)image.id='wrong-id'
        return result(image)
      }
    }
    if(method==='POST'){
      const data=body.data,id='asset-'+calls.length,spec=Object.values(specs).find(s=>s.imageBase===path)
      assert.ok(spec);assert.equal(data.type,spec.imageType)
      const key=Object.keys(data.relationships)[0],parent=data.relationships[key].data
      assert.equal(key,spec===specs.achievements?'localization':'version')
      const link=(key==='localization'?'/v2/gameCenterAchievementLocalizations/':'/v1/'+parent.type+'/')+parent.id+'/relationships/'+(key==='localization'?'image':'defaultImage')
      assert.equal(links.get(link),null)
      links.set(link,{type:data.type,id})
      const reservation=obj(data.type,id,{...data.attributes,assetDeliveryState:{state:'AWAITING_UPLOAD'},uploadOperations:[{method:'PUT',url:'https://store-030.blobstore.apple.com/a?secret=not-logged',offset:0,length:data.attributes.fileSize,requestHeaders:[]}]})
      images.set(path+'/'+id,reservation)
      return result(structuredClone(reservation))
    }
    if(method==='PATCH'){
      assert.deepEqual(Object.keys(body.data.attributes),['uploaded'])
      assert.equal(body.data.attributes.uploaded,true)
      const im=images.get(path),item=art.artifacts.find(a=>a.fileName===im.attributes.fileName)
      assert.ok(item);committed++
      im.attributes.assetDeliveryState.state=imageState
      im.attributes.imageAsset={width:mismatch?1:item.dimensions[0],height:item.dimensions[1]}
      return result(structuredClone(im))
    }
    throw Error('Unexpected mock request '+method+' '+path)
  }
  return {request,calls,images,links,versionRecords,get committed(){return committed}}
}
function fail(msg){throw Error(msg)}
const opts=plan=>({plan,expectedManifestSha256:plan.manifestSha256,expectedPlanSha256:plan.planSha256})
test('read-only preflight scopes canonical app, uses v2 draft achievements, excludes in-flight Today, includes every existing locale',async()=>{
  const f=fake(),p=await preflight({request:f.request,art})
  assert.ok(f.calls.every(c=>c.method==='GET'))
  assert.deepEqual(p.excluded,[today])
  assert.deepEqual(p.targets.map(t=>[t.art.id,t.locale,t.status]),[[achievement,'en-US','missing'],[achievement,'fr-FR','missing'],[challenge,'default','missing']])
  assert.ok(!f.calls.some(c=>c.path.includes('comp-activities/versions')))
  assert.ok(f.calls.some(c=>c.path.includes('/v2/gameCenterAchievementVersions/')))
  assert.match(p.planSha256,/^[0-9a-f]{64}$/)
})
test('explicit opt-in to Today includes that draft only; wrong app, active versions and ambiguous absence fail closed',async()=>{
  const f=fake(),p=await preflight({request:f.request,art,includeToday:true})
  assert.equal(p.targets.length,4);assert.deepEqual(p.excluded,[])
  for(const config of [{wrongApp:true},{activeVersion:true},{badLink:true},{existing:achievement,wrongLinkedId:true}]){
    const bad=fake(config);await assert.rejects(preflight({request:bad.request,art}))
    assert.ok(bad.calls.every(c=>c.method==='GET'))
  }
})
test('wrong confirmed digests make no writes, exact reads reserve/upload/commit missing images and preserve pending portal image',async()=>{
  const f=fake({existing:challenge}),p=await preflight({request:f.request,art})
  await assert.rejects(applyMissing({request:f.request,...opts(p),expectedPlanSha256:'0'.repeat(64)}),/digests/)
  await assert.rejects(applyMissing({request:f.request,...opts(p),expectedManifestSha256:'0'.repeat(64)}),/digests/)
  assert.ok(f.calls.every(c=>c.method==='GET'))
  const got=[],out=await applyMissing({request:f.request,...opts(p),upload:async(ops,bytes)=>{validateUploadOperations(ops,bytes.length);got.push(hash(bytes))},pollRounds:1})
  assert.equal(got.length,2);assert.ok(got.every(h=>h===art.artifacts[0].sha256))
  assert.equal(f.committed,2)
  assert.equal(out.results.filter(r=>r.status==='uploaded-and-verified-complete').length,2)
  assert.equal(out.results.find(r=>r.id===challenge).status,'existing-pending-preserved')
  assert.ok(!f.calls.some(c=>c.method==='DELETE'||/review|release|score/i.test(c.path)))
  const next=await preflight({request:f.request,art})
  assert.ok(next.targets.every(t=>t.status!=='missing'),'idempotent re-read sees links')
})
test('missing-only writes fail before transfer when portal creates an image or version changes',async()=>{
  for(const race of ['image','version']){
    const f=fake(),p=await preflight({request:f.request,art}),first=p.targets[0]
    if(race==='image'){
      const id='portal-race'
      f.links.set(first.base+'/relationships/image',{type:first.spec.imageType,id})
      f.images.set(first.spec.imageBase+'/'+id,obj(first.spec.imageType,id,{assetDeliveryState:{state:'AWAITING_UPLOAD'}}))
    }else f.versionRecords.get(first.versionBase).attributes.state='READY_FOR_REVIEW'
    await assert.rejects(applyMissing({request:f.request,...opts(p),upload:async()=>fail('Not allowed')}),/appeared|version changed/)
    assert.ok(f.calls.every(c=>c.method==='GET'))
  }
})
test('processing, failed, and complete-but-wrong dimensions never count as complete',async()=>{
  for(const [config,expected] of [[{imageState:'UPLOAD_COMPLETE'},'processing'],[{imageState:'FAILED'},'failed'],[{mismatch:true},'mismatch']]){
    const f=fake(config),p=await preflight({request:f.request,art}),run=applyMissing({request:f.request,...opts(p),upload:async()=>{},pollRounds:1})
    if(expected==='processing'){
      const out=await run;assert.equal(out.processing,3);assert.ok(out.results.every(r=>r.status==='uploaded-processing'))
    }else await assert.rejects(run,new RegExp(expected))
  }
})
test('upload operations partition bytes, use only Apple HTTPS host and requested headers without token',async()=>{
  const bytes=Buffer.from('abcdef'),operation=(offset,length)=>({method:'PUT',url:'https://store-001.blobstore.apple.com/asset?signature=redacted',offset,length,requestHeaders:[{name:'Content-Length',value:String(length)}]})
  const got=[]
  await uploadChunks([operation(3,3),operation(0,3)],bytes,async(url,options)=>{
    got.push(options.body.toString());assert.equal(options.method,'PUT');assert.equal(options.redirect,'error');assert.ok(!('Authorization' in options.headers))
    return {ok:true}
  })
  assert.deepEqual(got,['abc','def'])
  for(const ops of [[operation(0,4),operation(3,3)],[operation(0,3)], [{...operation(0,6),url:'https://evil.example/'}],
    [{...operation(0,6),method:'POST'}],[{...operation(0,6),requestHeaders:[{name:'Authorization',value:'secret'}]}],[{...operation(0,6),requestHeaders:[{name:'Content-Length',value:'5'}]}]])
    assert.throws(()=>validateUploadOperations(ops,bytes.length))
})
test('API host and transport never leak token to upload or log provider error content',async()=>{
  const client=apiClient({},async()=>fail('must not attempt'))
  await assert.rejects(client('GET','https://evil.example/v1/apps'),/Unexpected/)
})
test('manifest is validated before network, bad hash, path, mode, duplicates and JPEG/PNG format rejected',()=>{
  const dir=mkdtempSync(join(tmpdir(),'game-center-art-'))
  try{
    const png=Buffer.alloc(33);Buffer.from('89504e470d0a1a0a','hex').copy(png);png.write('IHDR',12);png.writeUInt32BE(1024,16);png.writeUInt32BE(1024,20);png[24]=8;png[25]=2
    assert.deepEqual(imageDimensions(png,'.png'),[1024,1024])
    const row={id:achievement,title:'First Light',kind:'achievements',target:'localization image',file:achievement+'.png',size:[1024,1024],mode:'RGB',dpi:96,sha256:hash(png)}
    const cat={achievements:[{id:achievement,title:'First Light'}],activities:[],challenges:[]}
    writeFileSync(join(dir,row.file),png);const manifest=()=>join(dir,'manifest.json')
    writeFileSync(manifest(),JSON.stringify([row]));assert.equal(loadArt(dir,cat).artifacts.length,1)
    for(const bad of [{...row,sha256:'a'.repeat(64)},{...row,file:'../'+row.file},{...row,mode:'RGBA'},{...row,size:[100,100]}]){
      writeFileSync(manifest(),JSON.stringify([bad]));assert.throws(()=>loadArt(dir,cat))
    }
    writeFileSync(manifest(),JSON.stringify([row,row]));assert.throws(()=>loadArt(dir,cat))
    assert.throws(()=>imageDimensions(Buffer.from('not a jpeg'),'.jpg'))
  }finally{rmSync(dir,{recursive:true,force:true})}
})

const resumeId='preserved'
const reservedPath=specs.achievements.imageBase+'/'+resumeId
const reservedLink='/v2/gameCenterAchievementLocalizations/loc-fr/relationships/image'
const resumeArt=art.artifacts[0]
const approvedHost='store-030.blobstore.apple.com'
function existingReservation({host=approvedHost}={}){
  const f=fake({existing:achievement})
  const image=f.images.get(reservedPath)
  image.attributes={fileName:resumeArt.fileName,fileSize:resumeArt.bytes.length,assetDeliveryState:{state:'AWAITING_UPLOAD'},
    uploadOperations:[{method:'PUT',url:'https://'+host+'/private-path?signature=private-query',offset:0,
      length:resumeArt.bytes.length,requestHeaders:[{name:'X-Signed-Header',value:'private-header-value'}]}]}
  return f
}
const resumePlan=f=>preflight({request:f.request,art,resumeAssetId:resumeId})
const applyResume=(f,p,extra={})=>applyMissing({request:f.request,...opts(p),resumeAssetId:resumeId,pollRounds:1,...extra})
const assertReadOnly=f=>assert.ok(f.calls.every(c=>c.method==='GET'))

test('read-only diagnosis shows only sanitized DNS host, safe identity facts and validated operation layout; unknown hosts remain untrusted',async()=>{
  const f=existingReservation({host:'unknown.storage.example.com'}),p=await resumePlan(f)
  assertReadOnly(f)
  const row=p.rows.find(r=>r.existingAssetId===resumeId)
  assert.equal(row.asset.assetId,resumeId)
  assert.equal(row.asset.state,'AWAITING_UPLOAD')
  assert.equal(row.asset.expectedFileName,resumeArt.fileName)
  assert.equal(row.asset.providerFileNameSha256,hash(resumeArt.fileName))
  assert.equal(row.asset.fileSize,resumeArt.bytes.length)
  assert.equal(row.asset.dimensions,null)
  assert.deepEqual(row.asset.expectedDimensions,[1024,1024])
  assert.deepEqual(row.asset.upload.hosts,['unknown.storage.example.com'])
  assert.equal(row.asset.upload.validatedCount,1)
  assert.equal(row.asset.upload.hostsAllowed,false)
  assert.equal(p.resume.eligible,false)
  assert.equal(p.resume.matchCount,1)
  assert.doesNotMatch(JSON.stringify(p.rows),/private-path|private-query|private-header|signature=|https:\/\//)
  await assert.rejects(applyResume(f,p,{upload:async()=>fail('not allowed')}),/allowed host/)
  assertReadOnly(f)
  // Signed material and userinfo never enter diagnostics or either digest.
  const raw=f.images.get(reservedPath).attributes.uploadOperations[0]
  raw.url='https://secret-user:secret-password@unknown.storage.example.com/another-path?secret=another-token'
  raw.requestHeaders=[{name:'X-Private',value:'private-token'}]
  const next=await resumePlan(f)
  assert.doesNotMatch(JSON.stringify(next.rows),/secret-user|secret-password|another-token|private-token|X-Private|another-path/)
  assert.equal(next.planSha256,p.planSha256)
  for(const value of ['not a URL?secret=oops','https://127.0.0.1/a?secret=oops','http://[::1]/a?secret=oops']){
    const d=inspectUploadOperations([{...raw,url:value}],resumeArt.bytes.length)
    assert.deepEqual(d.hosts,[]);assert.equal(d.hostsAllowed,false)
    assert.doesNotMatch(JSON.stringify(d),/secret|oops|127.0.0.1|::1/)
  }
  raw.url='https://unknown.storage.example.com/a?secret=x'
  raw.requestHeaders=[{name:'Authorization',value:'never-read'}]
  const malformed=await resumePlan(f)
  const d=malformed.rows.find(r=>r.existingAssetId===resumeId).asset.upload
  assert.equal(d.validatedCount,null);assert.equal(d.shapeValid,false);assert.equal(d.hostsAllowed,false)
  assert.deepEqual(d.hosts,['unknown.storage.example.com'])
  assert.doesNotMatch(JSON.stringify(malformed.rows),/never-read|Authorization|secret=x/)
  assert.notEqual(malformed.planSha256,p.planSha256)
})

test('explicit matching resume uploads only selected linked reservation then one PATCH, no POST or other targets; complete verified',async()=>{
  const f=existingReservation(),p=await resumePlan(f)
  assert.deepEqual(p.resume,{assetId:resumeId,matchCount:1,eligible:true})
  const ordinary=await preflight({request:f.request,art})
  assert.equal(ordinary.resume,null);assert.notEqual(ordinary.planSha256,p.planSha256)
  const transfers=[]
  const result=await applyResume(f,p,{upload:async(ops,bytes)=>{
    validateUploadOperations(ops,bytes.length);transfers.push(hash(bytes))
    assert.equal(f.calls.filter(c=>c.path===reservedLink).length,3) // old preflight, ordinary preflight, fresh linked read
  }})
  assert.deepEqual(transfers,[resumeArt.sha256])
  assert.deepEqual(f.calls.filter(c=>c.method!=='GET').map(c=>[c.method,c.path]),[['PATCH',reservedPath]])
  assert.equal(result.results.length,1)
  assert.equal(result.results[0].status,'uploaded-and-verified-complete')
  assert.ok(!f.calls.some(c=>c.method==='POST'||c.method==='DELETE'))
  assert.equal((await resumePlan(f)).resume.eligible,false)
})

test('exact documented Apple Object Store host and unprocessed zero dimensions resume only one matching reservation',async()=>{
  const host='northamerica-1.object-storage.apple.com'
  const f=existingReservation({host}),a=f.images.get(reservedPath).attributes
  a.imageAsset={width:0,height:0}
  const p=await resumePlan(f),row=p.rows.find(r=>r.existingAssetId===resumeId)
  assert.deepEqual(row.asset.dimensions,[0,0]);assert.deepEqual(row.asset.upload.hosts,[host])
  assert.equal(row.asset.upload.hostsAllowed,true);assert.equal(p.resume.eligible,true)
  assert.doesNotMatch(JSON.stringify(p.rows),/private-path|private-query|private-header|https:\/\//)
  let transfers=0
  const out=await applyResume(f,p,{upload:async(ops,bytes)=>{validateUploadOperations(ops,bytes.length);assert.equal(hash(bytes),resumeArt.sha256);transfers++}})
  assert.equal(transfers,1);assert.deepEqual(f.calls.filter(c=>c.method!=='GET').map(c=>[c.method,c.path]),[['PATCH',reservedPath]])
  assert.equal(out.results.length,1);assert.equal(out.results[0].status,'uploaded-and-verified-complete');assert.equal(out.results[0].dimensionsMatch,true)
  for(const url of [
    'https://northamerica-2.object-storage.apple.com/private-path?signature=x',
    'https://northamerica-1.object-storage.apple.com.evil.test/a',
    'https://fake.northamerica-1.object-storage.apple.com/a',
    'https://northamerica-1.object-storage.apple.com./a',
    'http://northamerica-1.object-storage.apple.com/a',
    'https://northamerica-1.object-storage.apple.com:444/a',
    'https://test:password@northamerica-1.object-storage.apple.com/a',
    'https://northamerica-1.object-storage.apple.com/a#fragment',
  ]){
    const bad=existingReservation({host});const im=bad.images.get(reservedPath).attributes
    im.imageAsset={width:0,height:0};im.uploadOperations[0].url=url
    assert.throws(()=>validateUploadOperations(im.uploadOperations,resumeArt.bytes.length),/Untrusted Apple/)
    const plan=await resumePlan(bad);assert.equal(plan.resume.eligible,false)
    await assert.rejects(applyResume(bad,plan,{upload:async()=>fail('not allowed')}),/resume requires/)
    assertReadOnly(bad)
  }
  for(const [state,dimensions] of [['COMPLETE',[0,0]],['UPLOAD_COMPLETE',[0,0]],['PROCESSING',[0,0]],['FAILED',[0,0]],
    ['AWAITING_UPLOAD',[0,1024]],['AWAITING_UPLOAD',[1024,0]],['AWAITING_UPLOAD',[null,0]],['AWAITING_UPLOAD',[1,1]]]){
    const bad=existingReservation({host});const im=bad.images.get(reservedPath).attributes
    im.assetDeliveryState.state=state;im.imageAsset={width:dimensions[0],height:dimensions[1]}
    const plan=await resumePlan(bad);assert.equal(plan.resume.eligible,false)
    await assert.rejects(applyResume(bad,plan,{upload:async()=>fail('not allowed')}),/resume requires/)
    assertReadOnly(bad)
  }
  const incomplete=existingReservation({host});incomplete.images.get(reservedPath).attributes.imageAsset={width:0,height:0}
  const plan=await resumePlan(incomplete)
  const request=async(method,path,body)=>{
    const response=await incomplete.request(method,path,body)
    if(method==='PATCH')incomplete.images.get(reservedPath).attributes.imageAsset={width:0,height:0}
    return response
  }
  await assert.rejects(applyMissing({request,...opts(plan),resumeAssetId:resumeId,pollRounds:1,upload:async()=>{}}),/Completed asset identity\/size\/dimensions mismatch/)
  assert.deepEqual(incomplete.calls.filter(c=>c.method!=='GET').map(c=>[c.method,c.path]),[['PATCH',reservedPath]])
})

test('wrong ID, digest, ambiguous linked ID, state, filename, size, or dimensions cause no upload and no writes',async()=>{
  for(const mutate of [
    f=>f.images.get(reservedPath).attributes.assetDeliveryState.state='COMPLETE',
    f=>f.images.get(reservedPath).attributes.assetDeliveryState.state='UPLOAD_COMPLETE',
    f=>f.images.get(reservedPath).attributes.fileName='private-file-name.png',
    f=>f.images.get(reservedPath).attributes.fileSize++,
    f=>f.images.get(reservedPath).attributes.imageAsset={width:1,height:1024},
    f=>f.images.get(reservedPath).attributes.imageAsset={width:null,height:1024},
    f=>f.links.set('/v2/gameCenterAchievementLocalizations/loc-en/relationships/image',{type:specs.achievements.imageType,id:resumeId}),
    f=>f.images.get(reservedPath).attributes.uploadOperations[0].url='https://evil.example/secret?token=private',
  ]){
    const f=existingReservation();mutate(f);const p=await resumePlan(f)
    assert.equal(p.resume.eligible,false,String(mutate))
    await assert.rejects(applyResume(f,p,{upload:async()=>fail('not allowed')}),/resume requires/)
    assertReadOnly(f);assert.doesNotMatch(JSON.stringify(p.rows),/private-file-name|token=private/)
  }
  const f=existingReservation(),p=await resumePlan(f)
  const absent=await preflight({request:f.request,art,resumeAssetId:'not-existing'})
  assert.equal(absent.resume.matchCount,0)
  for(const extra of [{resumeAssetId:null},{resumeAssetId:'another'},{expectedPlanSha256:'0'.repeat(64)},{expectedManifestSha256:'0'.repeat(64)}]){
    await assert.rejects(applyResume(f,p,{...extra,upload:async()=>fail('not allowed')}),/Protected/)
  }
  await assert.rejects(preflight({request:f.request,art,resumeAssetId:'bad?id=private'}),/Invalid explicit resume asset ID/)
  assertReadOnly(f)
})

test('fresh resume rechecks state, draft, exact link, hostname and operation layout before PUT, and again before PATCH',async()=>{
  for(const mutate of [
    f=>f.images.get(reservedPath).attributes.assetDeliveryState.state='FAILED',
    f=>f.images.get(reservedPath).attributes.fileName='changed',
    f=>f.images.get(reservedPath).attributes.fileSize++,
    f=>f.images.get(reservedPath).attributes.uploadOperations[0].url='https://store-031.blobstore.apple.com/asset',
    f=>f.images.get(reservedPath).attributes.uploadOperations[0].url='https://outside.example/asset',
    f=>{const op=f.images.get(reservedPath).attributes.uploadOperations[0]; const length=op.length;op.length=1;f.images.get(reservedPath).attributes.uploadOperations.push({...op,offset:1,length:length-1})},
    f=>f.links.set(reservedLink,null),
    f=>f.versionRecords.get('/v2/gameCenterAchievementVersions/version-achievements').attributes.state='LIVE',
  ]){
    const before=existingReservation(),pre=await resumePlan(before);mutate(before)
    await assert.rejects(applyResume(before,pre,{upload:async()=>fail('not allowed')}),/changed|resume/)
    assertReadOnly(before)
    const after=existingReservation(),next=await resumePlan(after);let transfers=0
    await assert.rejects(applyResume(after,next,{upload:async()=>{transfers++;mutate(after)}}),/changed|resume/)
    assert.equal(transfers,1);assertReadOnly(after)
  }
})

test('ordinary missing-only upload still preserves an awaiting existing reservation even when its host is unknown',async()=>{
  const f=existingReservation({host:'unknown.storage.example.com'}),p=await preflight({request:f.request,art})
  const result=await applyMissing({request:f.request,...opts(p),upload:async()=>{},pollRounds:1})
  assert.ok(result.results.some(r=>r.assetId===resumeId&&r.status==='existing-pending-preserved'))
  assert.ok(!f.calls.some(c=>c.method==='PATCH'&&c.path===reservedPath))
  assert.equal(f.committed,2)
})

test('manual lane guards blank-default explicit resume, exact source and reviewed plan manifest without changing provider permissions',()=>{
  const workflow=readFileSync(new URL('../.github/workflows/game-center-setup.yml',import.meta.url),'utf8')
  assert.match(workflow,/resume_asset_id:\s*\n[^\n]+\n\s+type: string\n\s+default: ''/)
  assert.match(workflow,/\[\[ "\$EXPECTED_SOURCE" =~ \^\[0-9a-f\]\{40\}\$ && "\$EXPECTED_SOURCE" == "\$GITHUB_SHA" \]\]/)
  assert.match(workflow,/--resume-asset-id "\$RESUME_ASSET_ID"/)
  assert.match(workflow,/--apply --expect-manifest "\$EXPECTED_MANIFEST" --expect-plan "\$EXPECTED_PLAN"/)
  assert.match(workflow,/permissions:\n  contents: read/)
  assert.match(workflow,/test -z "\$RESUME_ASSET_ID" \|\|/)
  assert.match(workflow,/cancel-in-progress: false/)
})

test('tampering local cached target evidence after preflight cannot pass matching digest inputs',async()=>{
  for(const mutate of [
    p=>{p.targets.find(t=>t.image?.id===resumeId).image.attributes.fileSize++},
    p=>{p.targets.find(t=>t.image?.id===resumeId).image.attributes.uploadOperations[0].url='https://store-031.blobstore.apple.com/a'},
    p=>{p.resume.eligible=false},
  ]){
    const f=existingReservation(),p=await resumePlan(f);mutate(p)
    await assert.rejects(applyResume(f,p,{upload:async()=>fail('not allowed')}),/Protected preflight target evidence changed/)
    assertReadOnly(f)
  }
})
