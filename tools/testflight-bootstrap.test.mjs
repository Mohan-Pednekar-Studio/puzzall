import {test} from 'node:test'
import assert from 'node:assert/strict'
import {bootstrap,APP_ID as configuredAppId,BUNDLE} from './testflight-bootstrap.mjs'
const APP_ID='1234567890' // injected fixture; never used by the CLI or real network
const oldId='6853781340', oldBundle='com.mohanpednekar.'+['penta','stellar'].join('')
const oldGroup={type:'betaGroups',id:'old-dev',attributes:{name:['Penta','Stellar Dev'].join(''),isInternalGroup:true}}
const owner={type:'betaTesters',id:'authorized-owner'}
function setup({badIdentity=false, oldTesters=[owner], initial=[]}={}){
  const current=[...initial],members=new Map([[oldGroup.id,oldTesters]]),writes=[],calls=[]
  async function request(method,path,body){
    const url=new URL(path,'https://api.appstoreconnect.apple.com'),p=url.pathname
    calls.push({method,p})
    if(method==='GET'){
      if(p==='/v1/apps/'+APP_ID)return {data:{type:'apps',id:APP_ID,attributes:{bundleId:badIdentity?oldBundle:BUNDLE}}}
      if(p==='/v1/apps/'+oldId)return {data:{type:'apps',id:oldId,attributes:{bundleId:oldBundle}}}
      if(p==='/v1/apps/'+APP_ID+'/betaGroups')return {data:current}
      if(p==='/v1/apps/'+oldId+'/betaGroups')return {data:[oldGroup]}
      const match=p.match(/^\/v1\/betaGroups\/([^/]+)\/betaTesters$/)
      if(match)return {data:members.get(match[1])??[]}
    }
    writes.push({method,p,body})
    if(method==='POST'&&p==='/v1/betaGroups'){
      assert.equal(body.data.relationships.app.data.id,APP_ID)
      assert.equal(body.data.relationships.app.data.type,'apps')
      assert.equal(body.data.type,'betaGroups')
      const group={type:'betaGroups',id:'new-'+current.length,attributes:body.data.attributes}
      current.push(group)
      return {data:group}
    }
    const match=p.match(/^\/v1\/betaGroups\/(new-\d+)\/relationships\/betaTesters$/)
    if(method==='POST'&&match){
      assert.equal(current.find(g=>g.id===match[1]).attributes.isInternalGroup,true)
      assert.deepEqual(body.data,[owner])
      members.set(match[1],body.data)
      return {}
    }
    throw Error('Unexpected API mutation '+method+' '+p)
  }
  return {request,current,members,writes,calls}
}
const silent=()=>{}
test('dry run verifies identities and old sole tester without any mutation',async()=>{
  const f=setup(), result=await bootstrap({request:f.request,appId:APP_ID,copyOwner:true,log:silent})
  assert.deepEqual(result,{created:4,added:2})
  assert.equal(f.writes.length,0)
})
test('apply creates exactly four groups, adds only verified owner to internal, and is idempotent',async()=>{
  const f=setup()
  assert.deepEqual(await bootstrap({request:f.request,appId:APP_ID,apply:true,copyOwner:true,log:silent}),{created:4,added:2})
  assert.equal(f.writes.length,6)
  assert.deepEqual(f.current.map(g=>g.attributes),[
    {name:'Puzzall Dev',isInternalGroup:true,hasAccessToAllBuilds:false},
    {name:'Puzzall Nightly',isInternalGroup:true,hasAccessToAllBuilds:false},
    {name:'Puzzall RC',isInternalGroup:false,hasAccessToAllBuilds:false,publicLinkEnabled:false},
    {name:'Puzzall Public',isInternalGroup:false,hasAccessToAllBuilds:false,publicLinkEnabled:false}
  ])
  assert.deepEqual(await bootstrap({request:f.request,appId:APP_ID,apply:true,copyOwner:true,log:silent}),{created:0,added:0})
  assert.equal(f.writes.length,6)
  assert.equal(f.members.has('new-2'),false)
  assert.equal(f.members.has('new-3'),false)
})
test('legacy internal RC stays untouched; external RC stays invite-only',async()=>{
  const legacy={type:'betaGroups',id:'legacy-rc',attributes:{name:'Puzzall Release Candidate',isInternalGroup:true,hasAccessToAllBuilds:false}}
  const f=setup({initial:[legacy]})
  assert.deepEqual(await bootstrap({request:f.request,appId:APP_ID,apply:true,copyOwner:true,log:silent}),{created:4,added:2})
  assert.equal(f.current[0],legacy)
  assert.equal(f.writes.some(w=>w.p.includes(legacy.id)),false)
  assert.equal(f.calls.some(c=>c.p.includes(legacy.id)),false)
  const external=f.current.find(g=>g.attributes.name==='Puzzall RC')
  assert.equal(external.attributes.isInternalGroup,false)
  assert.equal(external.attributes.publicLinkEnabled,false)
  assert.equal(f.members.has(external.id),false)
})
test('without copy-owner option never reads old account or creates memberships',async()=>{
  const f=setup()
  assert.deepEqual(await bootstrap({request:f.request,appId:APP_ID,apply:true,log:silent}),{created:4,added:0})
  assert.equal(f.writes.length,4)
  assert.equal(f.calls.some(c=>c.p.includes(oldId)),false)
})
test('wrong bundle, ambiguous tester, duplicate or incompatible group fails before all writes',async()=>{
  const sample={type:'betaGroups',id:'existing',attributes:{name:'Puzzall Public',isInternalGroup:false,hasAccessToAllBuilds:false,publicLinkEnabled:true}}
  for(const [options,regex] of [
    [{badIdentity:true},/App identity mismatch/],
    [{oldTesters:[owner,{...owner,id:'unexpected'}]},/exactly one tester/],
    [{initial:[sample]},/Existing group differs/],
    [{initial:[sample,{...sample,id:'duplicate'}]},/Duplicate beta group/]
  ]){
    const f=setup(options)
    await assert.rejects(bootstrap({request:f.request,appId:APP_ID,apply:true,copyOwner:true,log:silent}),regex)
    assert.equal(f.writes.length,0)
  }
})

test('an unverified app ID refuses all requests even when apply was requested',async()=>{
  const f=setup()
  await assert.rejects(bootstrap({request:f.request,appId:'',apply:true,copyOwner:true,log:silent}),/Fresh Apple app ID not verified/)
  assert.equal(f.calls.length,0)
})

test('production CLI targets only the verified fresh Puzzall Apple ID',()=>{assert.ok(configuredAppId==='' || /^\d+$/.test(configuredAppId) && !['6853781340','6853097681','6850096178'].includes(configuredAppId))})

test('historical identities cannot be bootstrap destinations',async()=>{for(const id of ['6853781340','6853097681','6850096178']){const f=setup(); await assert.rejects(bootstrap({request:f.request,appId:id,apply:true,log:silent}),/Fresh Apple app ID not verified/); assert.equal(f.calls.length,0)}})
