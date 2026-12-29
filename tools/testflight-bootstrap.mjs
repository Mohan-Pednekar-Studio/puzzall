// Fresh PentaStellar TestFlight groups only. No build assignment, public link, metadata or review submission.
// Apple API:
// https://developer.apple.com/documentation/appstoreconnectapi/beta-groups
// https://developer.apple.com/documentation/appstoreconnectapi/post-v1-betagroups-_id_-relationships-betatesters
import { token } from './game-center-setup.mjs'
import { pathToFileURL } from 'node:url'
const api='https://api.appstoreconnect.apple.com'
export const APP_ID='6853781340', BUNDLE='com.mohanpednekar.pentastellar'
// Existing historical internal Release Candidate is deliberately ignored. This
// bootstrap never modifies or deletes legacy groups or distributes builds.
const groups=[
  {name:'PentaStellar Dev',isInternalGroup:true,hasAccessToAllBuilds:false},
  {name:'PentaStellar Nightly',isInternalGroup:true,hasAccessToAllBuilds:false},
  {name:'PentaStellar RC',isInternalGroup:false,hasAccessToAllBuilds:false,publicLinkEnabled:false},
  {name:'PentaStellar Public',isInternalGroup:false,hasAccessToAllBuilds:false,publicLinkEnabled:false}
]
const collection=async(request,path)=>{
  const result=[],seen=new Set()
  for(let next=path;next;){
    if(seen.has(next)||seen.size>=30)throw Error('Unexpected pagination')
    seen.add(next)
    const page=await request('GET',next)
    if(!Array.isArray(page.data))throw Error('Unexpected collection')
    result.push(...page.data)
    next=page.links?.next
  }
  return result
}
function validate(group,expected){
  if(group.type!=='betaGroups'||!group.id)throw Error('Unexpected beta group')
  for(const [key,value] of Object.entries(expected))
    if(group.attributes?.[key]!==value)throw Error('Existing group differs: '+expected.name+' / '+key)
}
function unique(items, name){
  const matches=items.filter(g=>g.attributes?.name===name)
  if(matches.length>1)throw Error('Duplicate beta group: '+name)
  return matches[0]
}
async function app(request,id,bundle){
  const {data}=await request('GET','/v1/apps/'+id+'?fields[apps]=bundleId')
  if(data?.type!=='apps'||data.id!==id||data.attributes?.bundleId!==bundle)throw Error('App identity mismatch')
}
const listGroups=(request,id)=>collection(request,'/v1/apps/'+id+'/betaGroups?limit=200')
const listTesters=(request,id)=>collection(request,'/v1/betaGroups/'+encodeURIComponent(id)+'/betaTesters?limit=200')
export async function bootstrap({request,apply=false,copyOwner=false,log=console.log,appId=APP_ID}){
  if(!/^\d+$/.test(appId))throw Error('Fresh Apple app ID not verified')
  await app(request,appId,BUNDLE)
  const current=await listGroups(request,appId)
  let owner
  if(copyOwner){
    // Read-only historical lookup: owner is the sole existing old Dev tester.
    const old='6850096178'
    await app(request,old,'com.mohanpednekar.'+['logi','verse'].join(''))
    const previous=unique(await listGroups(request,old),['Logi','verse Dev'].join(''))
    if(!previous||previous.attributes?.isInternalGroup!==true)throw Error('Previous internal Dev group not verified')
    const testers=await listTesters(request,previous.id)
    if(testers.length!==1||testers[0].type!=='betaTesters'||!testers[0].id)throw Error('Previous Dev group does not contain exactly one tester')
    owner=testers[0].id
  }
  // Validate every existing matching group and all membership before any mutation.
  const plans=[]
  for(const expected of groups){
    const found=unique(current,expected.name)
    if(found)validate(found,expected)
    const members=owner&&found&&expected.isInternalGroup?await listTesters(request,found.id):[]
    if(members.some(m=>m.type!=='betaTesters'||!m.id))throw Error('Unexpected beta tester')
    plans.push({expected,found,addOwner:Boolean(owner&&expected.isInternalGroup&&!members.some(m=>m.id===owner))})
  }
  let created=0,added=0
  for(const plan of plans){
    const {expected}=plan
    let group=plan.found
    if(!group){
      log((apply?'Creating ':'Would create ')+expected.name)
      if(apply){
        const {data}=await request('POST','/v1/betaGroups',{data:{type:'betaGroups',attributes:expected,relationships:{app:{data:{type:'apps',id:appId}}}}})
        validate(data,expected)
        group=data
      }
      created++
    }
    if(plan.addOwner){
      log((apply?'Adding verified sole internal tester to ':'Would add verified sole internal tester to ')+expected.name)
      if(apply)await request('POST','/v1/betaGroups/'+encodeURIComponent(group.id)+'/relationships/betaTesters',{data:[{type:'betaTesters',id:owner}]})
      added++
    }
  }
  if(apply){
    const actual=await listGroups(request,appId)
    for(const expected of groups){
      const group=unique(actual,expected.name)
      if(!group)throw Error('Group missing after creation')
      validate(group,expected)
      if(owner&&expected.isInternalGroup&&!(await listTesters(request,group.id)).some(t=>t.type==='betaTesters'&&t.id===owner))
        throw Error('Internal tester not verified after assignment: '+expected.name)
    }
  }
  log((apply?'Applied':'Dry run')+': '+created+' missing groups; '+added+' missing internal memberships.')
  return {created,added}
}
function client(credentials){
  return async(method,path,body)=>{
    const url=new URL(path,api)
    if(url.origin!==api||!url.pathname.startsWith('/v1/'))throw Error('Unexpected ASC API URL')
    const response=await fetch(url,{method,headers:{Authorization:'Bearer '+token(credentials),'Content-Type':'application/json'},body:body===undefined?undefined:JSON.stringify(body)})
    if(!response.ok)throw Error('ASC '+method+' request failed (HTTP '+response.status+')')
    return response.status===204?{}:response.json()
  }
}
if(import.meta.url===pathToFileURL(process.argv[1]??'').href){
  const {ASC_KEY_ID:keyId,ASC_ISSUER_ID:issuerId,ASC_KEY_P8:key,BUNDLE_ID}=process.env
  if(BUNDLE_ID!==BUNDLE)throw Error('Require exact configured fresh app bundle ID')
  if(!keyId||!issuerId||!key)throw Error('ASC credentials missing')
  await bootstrap({request:client({keyId,issuerId,key:key.includes('BEGIN')?key:Buffer.from(key,'base64').toString()}),apply:process.argv.includes('--apply'),copyOwner:process.argv.includes('--copy-owner')})
}
