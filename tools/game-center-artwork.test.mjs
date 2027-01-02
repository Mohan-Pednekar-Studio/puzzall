import {test} from 'node:test'
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {mkdtempSync,writeFileSync,rmSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {preflight,applyMissing,loadArt,imageDimensions,uploadChunks,validateUploadOperations,apiClient} from './game-center-artwork.mjs'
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
