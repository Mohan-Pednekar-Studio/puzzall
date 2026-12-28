// Read-only, scoped Xcode Cloud product discovery. Never creates workflow,
// changes settings, grants access, starts a build, or touches TestFlight.
import { pathToFileURL } from 'node:url';
import { token } from './store-setup.mjs';

const origin = 'https://api.appstoreconnect.apple.com';
const apps = Object.freeze([
  { id: '6841083265', bundleId: 'com.mohanpednekar.tens' },
  { id: '6853097681', bundleId: 'com.mohanpednekar.sutark' },
]);
const safeId = id => typeof id === 'string' && /^[a-zA-Z0-9-]+$/.test(id);
function checkURL(path) {
  const url = new URL(path, origin);
  if (url.origin !== origin || !url.pathname.startsWith('/v1/') || url.username || url.password || url.hash) throw new Error('Unexpected API navigation');
  return url.toString();
}
export async function discover(request) {
  const results = [];
  for (const app of apps) {
    const record = await request('/v1/apps/'+app.id+'?fields[apps]=bundleId,name');
    if (record?.data?.type !== 'apps' || record.data.id !== app.id || record.data.attributes?.bundleId !== app.bundleId)
      throw new Error('App identity mismatch: '+app.id);
    const link = await request('/v1/apps/'+app.id+'/relationships/ciProduct');
    if (!link || !Object.hasOwn(link,'data')) throw new Error('Unknown Xcode Cloud relationship: '+app.id);
    if (link.data === null) {
      results.push({...app, status:'not-onboarded', workflows:[]});
      continue;
    }
    if (link.data.type !== 'ciProducts' || !safeId(link.data.id)) throw new Error('Invalid CI product relationship');
    const workflows=[], seen=new Set();
    const workflowPath='/v1/ciProducts/'+link.data.id+'/workflows';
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
    results.push({...app,status:'onboarded',productId:link.data.id,workflows});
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
