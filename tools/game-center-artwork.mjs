/**
 * Missing-only Game Center image uploader. Apple OpenAPI 4.6.1:
 * https://developer.apple.com/sample-code/app-store-connect/app-store-connect-openapi-specification.zip
 * No metadata creation, delete, release, submission, or scoring endpoints.
 * The V2 achievement API exposes the required explicit draft version state.
 */
import {createHash} from 'node:crypto'
import {readFileSync, lstatSync} from 'node:fs'
import {resolve,basename} from 'node:path'
import {pathToFileURL} from 'node:url'
import {setTimeout as sleep} from 'node:timers/promises'
import {token} from './game-center-setup.mjs'
import {requireFreshAppId, BUNDLE} from './app-identity.mjs'

const ASC='https://api.appstoreconnect.apple.com'
const EXPECTED_ID='6854122195'
const EXPECTED_BUNDLE='com.mohanpednekar.puzzall'
const TODAY='puzzall.activity.today'
const DRAFT='PREPARE_FOR_SUBMISSION'
const MAX_IMAGE_BYTES=25*1024*1024
const hash=b=>createHash('sha256').update(b).digest('hex')
const jsonHash=o=>hash(JSON.stringify(o))
const fail=m=>{throw new Error(m)}
const safeID=id=>{if(typeof id!=='string'||!/^[-A-Za-z0-9_]+$/.test(id))fail('Invalid provider resource ID');return id}
const resource=(type,id)=>({type,id:safeID(id)})
const one=(data,type)=>{if(!data||typeof data!=='object'||data.type!==type)fail('Unexpected provider resource type');safeID(data.id);return data}
const EXACT_CATALOG=JSON.parse(readFileSync(new URL('../PuzzallKit/Sources/PuzzallKit/Resources/gamecenter.json',import.meta.url),'utf8'))
const SPECS={
  achievements:{name:'gameCenterAchievementsV2',componentType:'gameCenterAchievements',versionBase:'/v2/gameCenterAchievements',versionType:'gameCenterAchievementVersions',imageBase:'/v2/gameCenterAchievementImages',imageType:'gameCenterAchievementImages',imageRelationship:'image'},
  activities:{name:'gameCenterActivities',componentType:'gameCenterActivities',versionBase:'/v1/gameCenterActivities',versionType:'gameCenterActivityVersions',imageBase:'/v1/gameCenterActivityImages',imageType:'gameCenterActivityImages',imageRelationship:'defaultImage'},
  challenges:{name:'gameCenterChallenges',componentType:'gameCenterChallenges',versionBase:'/v1/gameCenterChallenges',versionType:'gameCenterChallengeVersions',imageBase:'/v1/gameCenterChallengeImages',imageType:'gameCenterChallengeImages',imageRelationship:'defaultImage'},
}

/** Only strict matching complete manifest rows; bytes are cached and hashed before the first API call. */
export function loadArt(directory,catalog=EXACT_CATALOG){
  const root=resolve(directory)
  const manifestPath=resolve(root,'manifest.json')
  if(!lstatSync(manifestPath).isFile())fail('Manifest must be a regular file')
  const manifestBytes=readFileSync(manifestPath)
  const manifest=JSON.parse(manifestBytes)
  if(!Array.isArray(manifest))fail('Expected artwork manifest array')
  const expected=Object.entries(SPECS).flatMap(([kind])=>catalog[kind].map(e=>({kind,id:e.id,title:e.title??e.name})))
  if(manifest.length!==expected.length)fail('Manifest/catalog count mismatch')
  const artifacts=[]
  for(const item of expected){
    const matches=manifest.filter(e=>e.id===item.id)
    if(matches.length!==1)fail('Missing or duplicate artwork ID '+item.id)
    const row=matches[0], achievement=item.kind==='achievements'
    const dimensions=achievement?[1024,1024]:[3840,2160]
    const ext=achievement?'.png':'.jpg'
    if(row.file!==item.id+ext||row.file!==basename(row.file)||row.kind!==item.kind||row.title!==item.title||
      row.target!==(achievement?'localization image':'default image')|| JSON.stringify(row.size)!==JSON.stringify(dimensions)||
      row.mode!=='RGB'||!(Number.isFinite(row.dpi)&&row.dpi>=72)||!/^[0-9a-f]{64}$/.test(row.sha256))fail('Invalid artwork metadata for '+item.id)
    const file=resolve(root,row.file)
    const st=lstatSync(file)
    if(!st.isFile()|| st.size<1||st.size>MAX_IMAGE_BYTES)fail('Artwork must be a bounded regular file '+item.id)
    const bytes=readFileSync(file)
    if(hash(bytes)!==row.sha256)fail('Artwork SHA-256 mismatch '+item.id)
    const actual=imageDimensions(bytes,ext)
    if(JSON.stringify(actual)!==JSON.stringify(dimensions))fail('Invalid artwork dimensions '+item.id)
    artifacts.push({...item,dimensions,bytes,sha256:row.sha256,fileName:item.id+'-'+row.sha256+ext})
  }
  if(new Set(artifacts.map(a=>a.sha256)).size!==artifacts.length)fail('Artwork contains duplicate bytes')
  return {manifestSha256:hash(manifestBytes),artifacts}
}
export function imageDimensions(bytes,extension){
  if(extension==='.png'){
    if(bytes.length<33||!bytes.subarray(0,8).equals(Buffer.from('89504e470d0a1a0a','hex'))||
      bytes.subarray(12,16).toString()!=='IHDR'||bytes[24]!==8||bytes[25]!==2)fail('Expected 8-bit RGB PNG')
    return [bytes.readUInt32BE(16),bytes.readUInt32BE(20)]
  }
  if(extension!=='.jpg'||bytes.length<4||bytes.readUInt16BE(0)!==0xffd8)fail('Expected a JPEG')
  for(let i=2;i+4<bytes.length;){
    if(bytes[i++]!==0xff)fail('Malformed JPEG marker')
    while(bytes[i]===0xff)i++
    const marker=bytes[i++]
    if(marker===0xd9||marker===0xda)break
    if(marker===0x01||(marker>=0xd0&&marker<=0xd7))continue
    const length=bytes.readUInt16BE(i)
    if(length<2||i+length>bytes.length)fail('Malformed JPEG segment')
    if([0xc0,0xc1,0xc2].includes(marker)){
      if(length<8||bytes[i+2]!==8||bytes[i+7]!==3)fail('Expected 8-bit, 3-component JPEG')
      return [bytes.readUInt16BE(i+5),bytes.readUInt16BE(i+3)]
    }
    i+=length
  }
  fail('JPEG dimensions unavailable')
}

/** API errors are fixed labels/statuses only; no raw bodies, auth material, signed URLs or headers. */
export function apiClient(credentials,fetcher=fetch){
  return async(method,path,body)=>{
    const url=new URL(path,ASC)
    if(url.origin!==ASC||url.username||url.password||url.hash||!/^\/v[12]\//.test(url.pathname))fail('Unexpected App Store Connect address')
    let response
    try{
      response=await fetcher(url,{method,redirect:'error',signal:AbortSignal.timeout(25000),
        headers:{Authorization:'Bearer '+token(credentials),'Content-Type':'application/json'},
        body:body===undefined?undefined:JSON.stringify(body)})
    }catch{fail('App Store Connect request failed; unknown result, reconcile before retry')}
    if(!response.ok)fail('App Store Connect '+method+' '+response.status+'; no automatic write retry')
    try{return await response.json()}catch{fail('Invalid App Store Connect JSON')}
  }
}

/** Apple's pre-signed blobstore URL contains its own authorization. Never send an ASC JWT there. */
// Apple Transporter User Guide lists this exact HTTPS Object Store hostname.
// Do not authorize sibling object-storage hosts by a wildcard or suffix match.
const APPLE_OBJECT_STORE_HOST='northamerica-1.object-storage.apple.com'
const trustedUploadHost=url=>url.protocol==='https:'&&
  (/^[a-z0-9-]+\.blobstore\.apple\.com$/i.test(url.hostname)||url.hostname.toLowerCase()===APPLE_OBJECT_STORE_HOST)&&
  !url.username&&!url.password&&!url.port&&!url.hash
function validateOperationShape(operations,size,requireTrustedHost){
  if(!Array.isArray(operations)||!operations.length||operations.length>100)fail('Missing or excessive upload operations')
  const sorted=[...operations].sort((a,b)=>a.offset-b.offset)
  let offset=0
  for(const op of sorted){
    if(op.method!=='PUT'||!Number.isSafeInteger(op.offset)||!Number.isSafeInteger(op.length)||op.offset!==offset||op.length<=0||offset+op.length>size)fail('Upload ranges must partition exact file bytes')
    let url
    try{url=new URL(op.url)}catch{fail('Invalid upload address')}
    if(requireTrustedHost&&!trustedUploadHost(url))fail('Untrusted Apple asset upload host')
    if(!Array.isArray(op.requestHeaders))fail('Missing advertised upload headers')
    const names=new Set()
    for(const {name,value} of op.requestHeaders){
      if(typeof name!=='string'||typeof value!=='string'||!/^[!#$%&'*+.^_`|~0-9A-Za-z-]+$/.test(name)||/[\r\n]/.test(value)||
          /^(authorization|cookie|host|proxy-authorization|transfer-encoding)$/i.test(name)||names.has(name.toLowerCase()))fail('Unexpected upload header')
      names.add(name.toLowerCase())
      if(name.toLowerCase()==='content-length'&&Number(value)!==op.length)fail('Upload Content-Length mismatch')
    }
    offset+=op.length
  }
  if(offset!==size)fail('Upload operations do not cover complete file')
  return sorted
}
export function validateUploadOperations(operations,size){return validateOperationShape(operations,size,true)}
// Read-only operator diagnostics: parse DNS hostname only, never the raw URL,
// path, query, userinfo, headers, or provider-provided error string. This is
// not an allowlist expansion; all PUTs still use validateUploadOperations.
function dnsHostname(value){
  try{
    if(typeof value!=='string'||value.length>16384)return null
    const host=new URL(value).hostname.toLowerCase()
    if(host.length>253||!host.includes('.')||/^[0-9.]+$/.test(host)||
      !host.split('.').every(label=>/^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(label)))return null
    return host
  }catch{return null}
}
export function inspectUploadOperations(operations,size){
  if(!Array.isArray(operations)||!operations.length||operations.length>100)return {validatedCount:null,hosts:[],shapeValid:false,hostsAllowed:false,layoutSha256:null}
  const hosts=[...new Set(operations.map(op=>dnsHostname(op?.url)).filter(Boolean))].sort()
  let sorted
  try{sorted=validateOperationShape(operations,size,false)}catch{return {validatedCount:null,hosts,shapeValid:false,hostsAllowed:false,layoutSha256:null}}
  // Only public structural fields in this digest; signed URL path/query,
  // userinfo and even header names/values are deliberately excluded.
  const layout=sorted.map(op=>({offset:op.offset,length:op.length,host:dnsHostname(op.url)}))
  let allowed=true
  try{validateUploadOperations(operations,size)}catch{allowed=false}
  return {validatedCount:sorted.length,hosts,shapeValid:true,hostsAllowed:allowed,layoutSha256:jsonHash(layout)}
}
export async function uploadChunks(operations,bytes,fetcher=fetch){
  for(const op of validateUploadOperations(operations,bytes.length)){
    let response
    try {
      response=await fetcher(op.url,{method:'PUT',redirect:'error',signal:AbortSignal.timeout(60000),
        headers:Object.fromEntries(op.requestHeaders.map(h=>[h.name,h.value])),body:bytes.subarray(op.offset,op.offset+op.length)})
    }catch{fail('Binary upload failed; unknown result, reconcile before retry')}
    if(!response.ok)fail('Binary upload HTTP '+response.status+'; no automatic retry')
  }
}
async function all(request,path,type){
  const items=[],seen=new Set(), initial=new URL(path,ASC)
  for(let next=path;next;){
    const pageURL=new URL(next,ASC)
    if(pageURL.origin!==ASC||pageURL.pathname!==initial.pathname||pageURL.username||pageURL.password||pageURL.hash||
      [...initial.searchParams].some(([key,value])=>key!=='limit'&&pageURL.searchParams.get(key)!==value))fail('Invalid provider pagination scope')
    if(seen.has(pageURL.href)||seen.size>=20)fail('Invalid provider pagination')
    seen.add(pageURL.href)
    const page=await request('GET',next)
    if(!Array.isArray(page.data))fail('Expected list from App Store Connect')
    items.push(...page.data.map(d=>one(d,type)))
    next=page.links?.next
    if(next&&typeof next!=='string')fail('Invalid provider next page')
  }
  if(new Set(items.map(i=>i.id)).size!==items.length)fail('Duplicate provider resource IDs')
  return items
}
function unique(items,predicate,label){
  const matches=items.filter(predicate)
  if(matches.length!==1)fail('Expected exactly one '+label)
  return matches[0]
}
function linkedVersion(version,component,kind){
  if(version.attributes?.state!==DRAFT)fail('Version is not Prepare for Submission')
  const link=version.relationships?.[kind==='achievements'?'achievement':kind==='activities'?'activity':'challenge']?.data
  if(link&& (link.id!==component.id||link.type!==component.type))fail('Unexpected component/version relationship')
}
async function currentImage(request,target){
  const link=await request('GET',target.base+'/relationships/'+target.relationship)
  // Only a positive relationship response containing an explicit null proves absence.
  // A 404, 403, omitted key, malformed resource or array never authorizes writes.
  if(!Object.hasOwn(link,'data'))fail('Missing explicit image linkage')
  if(link.data===null)return null
  const id=one(link.data,target.spec.imageType).id
  const image=one((await request('GET',target.spec.imageBase+'/'+id)).data,target.spec.imageType)
  if(image.id!==id)fail('Image resource does not match its parent linkage')
  return image
}
function existingStatus(image,target){
  if(!image)return 'missing'
  const a=image.attributes??{}, state=a.assetDeliveryState?.state
  if(state==='COMPLETE'){
    const own=a.fileName===target.art.fileName&&a.fileSize===target.art.bytes.length&&a.imageAsset?.width===target.art.dimensions[0]&&a.imageAsset?.height===target.art.dimensions[1]
    return own?'existing-complete-matches-reservation':'existing-complete-preserved'
  }
  return state==='FAILED'?'existing-failed-preserved':'existing-pending-preserved'
}
function receipt(target,image){
  if(image?.id===undefined)return {id:target.art.id,status:'missing'}
  const a=image.attributes??{}, status=existingStatus(image,target)
  return {id:target.art.id,locale:target.locale,assetId:image.id,status,state:knownState(a.assetDeliveryState?.state),
    fileNameMatches:a.fileName===target.art.fileName,fileSizeMatches:a.fileSize===target.art.bytes.length,
    dimensionsMatch:a.imageAsset?.width===target.art.dimensions[0]&&a.imageAsset?.height===target.art.dimensions[1],
    sourceSha256:target.art.sha256}
}
const knownState=state=>['AWAITING_UPLOAD','UPLOAD_COMPLETE','PROCESSING','COMPLETE','FAILED'].includes(state)?state:'UNKNOWN'
const boundedNumber=value=>Number.isSafeInteger(value)&&value>=0?value:null
function describeAsset(target,image){
  if(!image)return null
  const a=image.attributes??{},size=boundedNumber(a.fileSize)
  const dimensionsPresent=a.imageAsset!==undefined&&a.imageAsset!==null
  const dimensions=dimensionsPresent?[boundedNumber(a.imageAsset?.width),boundedNumber(a.imageAsset?.height)]:null
  return {assetId:safeID(image.id),state:knownState(a.assetDeliveryState?.state),
    expectedFileName:target.art.fileName,fileNameMatches:a.fileName===target.art.fileName,
    // Provider filenames may be untrusted text. Bind their digest, never print
    // the received string; the expected SHA-bearing filename is safe.
    providerFileNameSha256:typeof a.fileName==='string'&&a.fileName.length<=1024?hash(a.fileName):null,
    fileSize:size,expectedFileSize:target.art.bytes.length,
    dimensions,expectedDimensions:target.art.dimensions,
    upload:inspectUploadOperations(a.uploadOperations,size)}
}
function resumeEligible(asset){
  // The authenticated API returned [0,0] for an unprocessed AWAITING_UPLOAD
  // reservation. Treat only that exact sentinel as no processed dimensions;
  // a COMPLETE receipt still requires the real expected width and height.
  return asset?.state==='AWAITING_UPLOAD'&&asset.fileNameMatches&&asset.fileSize===asset.expectedFileSize&&
    (asset.dimensions===null||JSON.stringify(asset.dimensions)===JSON.stringify(asset.expectedDimensions)||
      (Array.isArray(asset.dimensions)&&asset.dimensions.length===2&&asset.dimensions[0]===0&&asset.dimensions[1]===0))&&
    asset.upload.shapeValid&&asset.upload.hostsAllowed
}
function rowOf(t){
  return {id:t.art.id,locale:t.locale,componentId:t.componentId,versionId:t.versionId,parentId:t.parent.id,
    sourceSha256:t.art.sha256,existingAssetId:t.image?.id??null,status:t.status,asset:describeAsset(t,t.image)}
}
const protectedPlanSha=(manifestSha256,excluded,rows,resume)=>jsonHash({appId:EXPECTED_ID,manifestSha256,excluded,rows,resume})
const validResumeId=id=>typeof id==='string'&&/^[A-Za-z0-9_-]{1,128}$/.test(id)
/** Read everything before any write. Never create versions or localizations; protect active app/version and images. */
export async function preflight({request,art,includeToday=false,resumeAssetId=null}){
  if(resumeAssetId!==null&&!validResumeId(resumeAssetId))fail('Invalid explicit resume asset ID')
  if(requireFreshAppId()!==EXPECTED_ID||BUNDLE!==EXPECTED_BUNDLE)fail('Refusing non-canonical Puzzall identity')
  const apps=await all(request,'/v1/apps?filter[bundleId]='+encodeURIComponent(EXPECTED_BUNDLE),'apps')
  const app=unique(apps,a=>a.id===EXPECTED_ID&&a.attributes?.bundleId===EXPECTED_BUNDLE,'canonical Puzzall app')
  const detail=one((await request('GET','/v1/apps/'+app.id+'/gameCenterDetail')).data,'gameCenterDetails')
  const targets=[],excluded=[]
  for(const [kind,spec] of Object.entries(SPECS)){
    const components=await all(request,'/v1/gameCenterDetails/'+detail.id+'/'+spec.name+'?limit=200',spec.componentType)
    for(const entry of art.artifacts.filter(e=>e.kind===kind)){
      // Today's puzzles may already be processing from the portal. Do not even try to reserve it.
      if(entry.id===TODAY&&!includeToday){excluded.push(entry.id);continue}
      const item=unique(components,c=>c.attributes?.vendorIdentifier===entry.id&&!c.attributes?.archived,'catalog component '+entry.id)
      const version=unique(await all(request,spec.versionBase+'/'+item.id+'/versions?limit=200',spec.versionType),v=>v.attributes?.state===DRAFT,'editable draft version '+entry.id)
      linkedVersion(version,item,kind)
      const versionBase=(kind==='achievements'?'/v2/':'/v1/')+spec.versionType+'/'+version.id
      const bases=[]
      if(kind==='achievements'){
        const locals=await all(request,versionBase+'/localizations?limit=200','gameCenterAchievementLocalizations')
        if(!locals.length)fail('Cannot add image without existing achievement localization')
        const locales=new Set()
        for(const loc of locals){
          const locale=loc.attributes?.locale
          if(typeof locale!=='string'||!/^[-A-Za-z0-9]+$/.test(locale)||locales.has(locale))fail('Invalid or duplicate achievement locale')
          if(loc.relationships?.version?.data&&loc.relationships.version.data.id!==version.id)fail('Wrong achievement localization version')
          locales.add(locale)
          bases.push({base:'/v2/gameCenterAchievementLocalizations/'+loc.id,parent:resource(loc.type,loc.id),parentKey:'localization',locale})
        }
      }else bases.push({base:versionBase,parent:resource(version.type,version.id),parentKey:'version',locale:'default'})
      for(const base of bases){
        const target={art:entry,spec,...base,componentId:item.id,versionId:version.id,versionBase,relationship:spec.imageRelationship}
        const image=await currentImage(request,target)
        targets.push({...target,image,status:existingStatus(image,target)})
      }
    }
  }
  targets.sort((a,b)=>a.art.id.localeCompare(b.art.id)||a.locale.localeCompare(b.locale))
  const rows=targets.map(rowOf)
  const matches=resumeAssetId===null?[]:rows.filter(r=>r.existingAssetId===resumeAssetId)
  const resume=resumeAssetId===null?null:{assetId:resumeAssetId,matchCount:matches.length,
    eligible:matches.length===1&&resumeEligible(matches[0].asset)}
  return {manifestSha256:art.manifestSha256,planSha256:protectedPlanSha(art.manifestSha256,excluded,rows,resume),targets,excluded,rows,resume}
}
export async function applyMissing({request,plan,expectedManifestSha256,expectedPlanSha256,resumeAssetId=null,upload=uploadChunks,wait=sleep,pollRounds=8,pollMs=15000}){
  if(!/^[0-9a-f]{64}$/.test(expectedManifestSha256??'')||expectedManifestSha256!==plan.manifestSha256||
     !/^[0-9a-f]{64}$/.test(expectedPlanSha256??'')||expectedPlanSha256!==plan.planSha256)fail('Protected preflight digests do not match; no writes')
  if(protectedPlanSha(plan.manifestSha256,plan.excluded,plan.targets.map(rowOf),plan.resume)!==plan.planSha256)fail('Protected preflight target evidence changed; no writes')
  if(resumeAssetId!==(plan.resume?.assetId??null))fail('Protected resume asset ID does not match preflight; no writes')
  const pending=[],results=[]
  if(resumeAssetId!==null){
    if(!validResumeId(resumeAssetId)||plan.resume?.matchCount!==1||plan.resume?.eligible!==true)fail('Protected resume requires exactly one linked matching awaiting upload on an allowed host; no writes')
    const t=unique(plan.targets,v=>v.image?.id===resumeAssetId,'resume target')
    const expected=describeAsset(t,t.image)
    if(!resumeEligible(expected)||hash(t.art.bytes)!==t.art.sha256)fail('Protected resume image or local artwork mismatch; no writes')
    async function fresh(){
      const version=one((await request('GET',t.versionBase)).data,t.spec.versionType)
      if(version.id!==t.versionId||version.attributes?.state!==DRAFT)fail('Draft version changed since preflight; stop and reconcile')
      linkedVersion(version,{id:t.componentId,type:t.spec.componentType},t.art.kind)
      if(t.art.kind==='achievements'){
        const loc=unique(await all(request,t.versionBase+'/localizations?limit=200','gameCenterAchievementLocalizations'),l=>l.id===t.parent.id&&l.attributes?.locale===t.locale,'resume localization')
        if(loc.relationships?.version?.data&&loc.relationships.version.data.id!==t.versionId)fail('Wrong achievement localization version')
      }
      const image=await currentImage(request,t)
      const current=describeAsset(t,image)
      if(!image||image.id!==resumeAssetId||!resumeEligible(current)||jsonHash(current)!==jsonHash(expected))fail('Image reservation changed since preflight; stop and reconcile')
      return image
    }
    const reservation=await fresh()
    // Independent validation here, even when the upload function is injected.
    validateUploadOperations(reservation.attributes.uploadOperations,t.art.bytes.length)
    await upload(reservation.attributes.uploadOperations,t.art.bytes)
    await fresh() // Draft and link must still be exactly the authorized reservation.
    if(hash(t.art.bytes)!==t.art.sha256)fail('Artwork changed after preflight; stop')
    const committed=one((await request('PATCH',t.spec.imageBase+'/'+resumeAssetId,
      {data:{type:t.spec.imageType,id:resumeAssetId,attributes:{uploaded:true}}})).data,t.spec.imageType)
    if(committed.id!==resumeAssetId)fail('Commit response differs from reserved image')
    pending.push({target:t,id:resumeAssetId})
  } else for(const t of plan.targets){
    if(t.image){results.push(receipt(t,t.image));continue}
    // Detect portal edits and version state changes immediately before reservation.
    const version=one((await request('GET',t.versionBase)).data,t.spec.versionType)
    if(version.id!==t.versionId||version.attributes?.state!==DRAFT)fail('Draft version changed since preflight; stop and reconcile')
    const image=await currentImage(request,t)
    if(image)fail('Image appeared since preflight; stop and reconcile, preserve existing image')
    const bytes=t.art.bytes
    if(hash(bytes)!==t.art.sha256)fail('Artwork changed after preflight; stop')
    const reservation=one((await request('POST',t.spec.imageBase,{data:{type:t.spec.imageType,
      attributes:{fileName:t.art.fileName,fileSize:bytes.length},relationships:{[t.parentKey]:{data:t.parent}}}})).data,t.spec.imageType)
    if(reservation.attributes?.fileName!==t.art.fileName||reservation.attributes?.fileSize!==bytes.length||reservation.attributes?.assetDeliveryState?.state!=='AWAITING_UPLOAD')fail('Unexpected upload reservation; do not transfer or commit')
    await upload(reservation.attributes.uploadOperations,bytes)
    // OpenAPI 4.6.1 Game Center image commits contain uploaded only; no checksum attribute.
    // SHA-256 is verified on local exact bytes and bound through reservation filename/size.
    const committed=one((await request('PATCH',t.spec.imageBase+'/'+reservation.id,
      {data:{type:t.spec.imageType,id:reservation.id,attributes:{uploaded:true}}})).data,t.spec.imageType)
    if(committed.id!==reservation.id)fail('Commit response differs from reserved image')
    pending.push({target:t,id:reservation.id})
  }
  // Processing is asynchronous. Poll only the exact linked resource; keep elapsed
  // time bounded, fail on FAILED/mismatch, never delete or retry reservations.
  for(let round=0;pending.length&&round<pollRounds;round++){
    for(let i=pending.length-1;i>=0;i--){
      const {target:t,id}=pending[i]
      const image=await currentImage(request,t)
      if(!image||image.id!==id)fail('Reserved image is not linked; reconcile')
      const r=receipt(t,image)
      if(r.state==='FAILED')fail('Asset processing failed for '+t.art.id)
      if(r.state==='COMPLETE'){
        if(!r.fileNameMatches||!r.fileSizeMatches||!r.dimensionsMatch)fail('Completed asset identity/size/dimensions mismatch '+t.art.id)
        results.push({...r,status:'uploaded-and-verified-complete'})
        pending.splice(i,1)
      }
    }
    if(pending.length&&round+1<pollRounds)await wait(pollMs)
  }
  for(const {target,id} of pending)results.push({id:target.art.id,locale:target.locale,assetId:id,status:'uploaded-processing',sourceSha256:target.art.sha256})
  return {results,processing:pending.length,excluded:plan.excluded}
}
function argsOf(args){
  const out={apply:false,includeToday:false}
  for(let i=0;i<args.length;i++){
    const x=args[i]
    if(x==='--apply')out.apply=true
    else if(x==='--include-today')out.includeToday=true
    else if(['--directory','--expect-manifest','--expect-plan','--resume-asset-id'].includes(x)){const next=args[++i];if(!next||next.startsWith('--'))fail('Missing option value');out[x.slice(2)]=next}
    else fail('Unknown command-line option')
  }
  if(!out.directory)fail('Specify --directory')
  if(out['resume-asset-id']!==undefined&&!validResumeId(out['resume-asset-id']))fail('Invalid explicit resume asset ID')
  if(out.apply&&(!out['expect-manifest']||!out['expect-plan']))fail('Live apply requires reviewed preflight manifest and plan digests')
  return out
}
if(import.meta.url===pathToFileURL(process.argv[1]??'').href){
  // Only sanitized output (no raw request URLs, headers, provider error bodies or credential).
  try {
    const opts=argsOf(process.argv.slice(2)),art=loadArt(opts.directory)
    const {ASC_KEY_ID:keyId,ASC_ISSUER_ID:issuerId,ASC_KEY_P8:key}=process.env
    if(!keyId||!issuerId||!key)fail('Existing authorized ASC credentials required')
    if(process.env.BUNDLE_ID&&process.env.BUNDLE_ID!==EXPECTED_BUNDLE)fail('Refusing different app identity')
    const request=apiClient({keyId,issuerId,key:key.includes('BEGIN')?key:Buffer.from(key,'base64').toString()})
    const resumeAssetId=opts['resume-asset-id']??null
    const plan=await preflight({request,art,includeToday:opts.includeToday,resumeAssetId})
    console.log(JSON.stringify({appId:EXPECTED_ID,manifestSha256:plan.manifestSha256,planSha256:plan.planSha256,excluded:plan.excluded,
      items:plan.rows,resume:plan.resume,apply:opts.apply},null,2))
    if(opts.apply){
      const outcome=await applyMissing({request,plan,expectedManifestSha256:opts['expect-manifest'],expectedPlanSha256:opts['expect-plan'],resumeAssetId})
      console.log(JSON.stringify(outcome,null,2))
      if(outcome.processing)process.exitCode=1
    }
  }catch(error){
    // Our fixed messages contain only known catalog IDs, status numbers, or app identity.
    // Unexpected Node/OpenSSL/path errors are not printed (could include external data).
    console.error('Game Center artwork operation stopped: '+(error instanceof Error && /^(Refusing|Expected|Manifest|Missing|Invalid|Unexpected|Duplicate|Artwork|Upload|Binary|Untrusted|Draft|Image|Asset|Completed|Reserved|Commit|Protected|Cannot|App Store Connect|Version|Wrong|JPEG|Specify|Live apply|Existing authorized|Unknown command-line)/.test(error.message)?error.message:'unclassified failure; reconcile before retry'))
    process.exitCode=1
  }
}
