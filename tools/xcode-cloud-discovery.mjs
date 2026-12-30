// Read-only, scoped Xcode Cloud product discovery. Never creates workflow,
// changes settings, grants access, starts a build, or touches TestFlight.
import { pathToFileURL } from 'node:url';
import { token } from './store-setup.mjs';

const origin = 'https://api.appstoreconnect.apple.com';
import {APP_ID,BUNDLE,requireFreshAppId} from './app-identity.mjs';
const safeId = id => typeof id === 'string' && /^[a-zA-Z0-9-]+$/.test(id);
function checkURL(path) {
  const url = new URL(path, origin);
  if (url.origin !== origin || !url.pathname.startsWith('/v1/') || url.username || url.password || url.hash) throw new Error('Unexpected API navigation');
  return url.toString();
}
export async function discover(request,{appId=APP_ID}={}) {
  const apps = Object.freeze([
    { id: '6841083265', bundleId: 'com.mohanpednekar.tens' },
    { id: requireFreshAppId(appId), bundleId: BUNDLE },
  ]);
  const results = [];
  for (const app of apps) {
    const record = await request('/v1/apps/'+app.id+'?fields[apps]=bundleId,name');
    if (record?.data?.type !== 'apps' || record.data.id !== app.id || record.data.attributes?.bundleId !== app.bundleId)
      throw new Error('App identity mismatch: '+app.id);
    // Apple returned HTTP 404 for the app linkage even when the app itself was verified.
    // Use the documented filtered collection instead: a successful, exhaustive empty
    // response is evidence of no visible product; an HTTP failure remains unknown.
    const products=[], productPages=new Set();
    let productNext='/v1/ciProducts?filter[app]='+app.id+'&limit=100&fields[ciProducts]=app&include=app&fields[apps]=bundleId';
    while(productNext) {
      const url=checkURL(productNext), parsed=new URL(url);
      if(parsed.pathname!=='/v1/ciProducts' || parsed.searchParams.get('filter[app]')!==app.id || productPages.has(url)) throw new Error('Invalid product pagination');
      productPages.add(url);
      const page=await request(url);
      if(!Array.isArray(page?.data)) throw new Error('Incomplete product evidence');
      for(const row of page.data) {
        // CiProduct.bundleId is a relationship, not an attribute. The included
        // App is the authoritative bundle identifier and must match exactly.
        const includedApps=Array.isArray(page.included)?page.included.filter(x=>x.type==='apps'&&x.id===app.id):[];
        if(row.type!=='ciProducts'||!safeId(row.id)||row.relationships?.app?.data?.id!==app.id||row.relationships.app.data.type!=='apps'||includedApps.length!==1||includedApps[0].attributes?.bundleId!==app.bundleId||products.some(p=>p.id===row.id)) throw new Error('Invalid CI product evidence');
        products.push(row);
      }
      productNext=page.links?.next??null;
    }
    if (!products.length) {
      results.push({...app,status:'no-visible-product',workflows:[]});
      continue;
    }
    if(products.length!==1) throw new Error('Ambiguous CI products');
    const product=products[0];
    const workflows=[], seen=new Set();
    const workflowPath='/v1/ciProducts/'+product.id+'/workflows';
    let next=workflowPath+'?limit=100&fields[ciWorkflows]=name,isEnabled,containerFilePath,tagStartCondition,branchStartCondition,pullRequestStartCondition,scheduledStartCondition';
    while(next) {
      const url=checkURL(next);
      if(new URL(url).pathname!==workflowPath || seen.has(url)) throw new Error('Invalid workflows pagination');
      seen.add(url);
      const page=await request(url);
      if(!Array.isArray(page.data)) throw new Error('Incomplete workflows response');
      for(const row of page.data) {
        if(row.type!=='ciWorkflows'||!safeId(row.id)||typeof row.attributes?.name!=='string'||typeof row.attributes?.isEnabled!=='boolean'||workflows.some(w=>w.id===row.id)) throw new Error('Invalid workflow evidence');
        workflows.push({id:row.id,name:row.attributes.name,enabled:row.attributes.isEnabled,
          container:row.attributes.containerFilePath??null,conditions:{
            tag:row.attributes.tagStartCondition??null,branch:row.attributes.branchStartCondition??null,
            pullRequest:row.attributes.pullRequestStartCondition??null,scheduled:row.attributes.scheduledStartCondition??null}});
      }
      next=page.links?.next??null;
    }
    results.push({...app,status:'onboarded',productId:product.id,workflows});
  }
  return results;
}
if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  const keyId=process.env.ASC_KEY_ID, issuerId=process.env.ASC_ISSUER_ID, key=process.env.ASC_KEY_P8?.replaceAll('\\n','\n');
  if(!keyId||!issuerId||!key) throw new Error('Missing existing App Store Connect credentials');
  const result=await discover(async path=>{
    const url=checkURL(path);
    const reply=await fetch(url,{method:'GET',headers:{Authorization:'Bearer '+token({keyId,issuerId,key})},redirect:'error',signal:AbortSignal.timeout(20000)});
    if(!reply.ok) throw new Error('Read-only Apple API request failed: HTTP '+reply.status+' '+new URL(url).pathname);
    return reply.json();
  });
  // Public repository logs expose only readiness/counts, not provider IDs or workflow details.
  console.log(JSON.stringify(result.map(({bundleId,status,workflows})=>({bundleId,status,workflowCount:workflows.length,enabledWorkflowCount:workflows.filter(w=>w.enabled).length})),null,2));
}
