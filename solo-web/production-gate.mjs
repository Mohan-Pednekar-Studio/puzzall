// Read-only canonical protected-main gate. Exact workflow IDs/jobs are the same
// independently reviewed post-merge Linux checks; no reliance on a PR status.
import {readFile,appendFile,mkdtemp,rm,writeFile} from 'node:fs/promises'
import {createHash} from 'node:crypto'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {execFileSync,spawnSync} from 'node:child_process'
import {resolve} from 'node:path'
import {fileURLToPath} from 'node:url'
import {REPO,REPO_ID,validReceipt,verifyPublished} from './production-proof.mjs'
export const CHECKS=[{id:461589360,path:'.github/workflows/ci.yml',jobs:['Puzzle engine tests','Script tests']},{id:462143716,path:'.github/workflows/codeql.yml',jobs:['Analyze (actions)','Analyze (javascript-typescript)','Analyze (python)']}]
export const INPUTS=['solo-web/','release-features.json','PuzzleCore/','web/boards.js','web/style.css','web/wasm-payload.js','web/pack-wasm.mjs','web/embed-resources.mjs','web/brand/','site/brand/wordmark-dark.svg','site/brand/mark-dark.svg','site/favicon.svg','.github/workflows/solo-web-proof.yml','.github/workflows/solo-web-production.yml','tools/solo-public-release.test.mjs','tools/solo-web-production.test.mjs']
const sha=v=>typeof v==='string'&&/^[a-f0-9]{40}$/.test(v),positive=v=>Number.isSafeInteger(v)&&v>0
const exact=r=>r?.id===REPO_ID&&r.full_name===REPO
const green=r=>r?.status==='completed'&&r.conclusion==='success'
const fail=m=>{throw Error(m)}
const runIdentity=(r,source,check)=>positive(r?.id)&&positive(r.run_attempt)&&positive(r.run_number)&&r.workflow_id===check.id&&r.path===check.path&&r.head_sha===source&&r.head_branch==='main'&&r.event==='push'&&exact(r.repository)&&exact(r.head_repository)
export function triggerIdentity(event,name,source){if(name==='workflow_dispatch')return event.ref==='refs/heads/main'||event.ref==='main';if(name!=='workflow_run'||event.action!=='completed')return false;const r=event.workflow_run,check=CHECKS.find(c=>c.id===r?.workflow_id);return !!check&&runIdentity(r,source,check)&&green(r)}
export async function gate({request,source,event,eventName,head,changed,publishedCheck,priorCheck,alreadyCheck=true}){
 if(!sha(source)||source!==head||!triggerIdentity(event,eventName,source))return {eligible:false,reason:'not an exact eligible main event'}
 const repo=await request(''),main=await request('/branches/main')
 if(!exact(repo)||repo.private!==false||repo.default_branch!=='main'||main.name!=='main'||main.protected!==true||main.commit?.sha!==source)return {eligible:false,reason:'canonical protected main moved or unverified'}
 for(const check of CHECKS){const workflow=await request('/actions/workflows/'+check.id);if(workflow.id!==check.id||workflow.path!==check.path||workflow.state!=='active')fail('Missing or changed required workflow '+check.path)
 const page=await request('/actions/workflows/'+check.id+'/runs?head_sha='+source+'&branch=main&event=push&per_page=100');const runs=page.workflow_runs
 if(!Array.isArray(runs)||page.total_count!==runs.length||runs.length>100)fail('Incomplete exact workflow inventory')
 if(!runs.length||!runs.every(r=>runIdentity(r,source,check)))return {eligible:false,reason:'No exact canonical '+check.path+' push result'}
 const latest=[...runs].sort((a,b)=>b.run_number-a.run_number||b.id-a.id)[0];if(!green(latest))return {eligible:false,reason:'Latest exact '+check.path+' is not green'}
 const pageJobs=await request('/actions/runs/'+latest.id+'/jobs?filter=latest&per_page=100');const jobs=pageJobs.jobs
 if(!Array.isArray(jobs)||pageJobs.total_count!==jobs.length||jobs.length>100)fail('Incomplete required job inventory')
 for(const name of check.jobs){const matching=jobs.filter(j=>j.name===name);if(matching.length!==1||!green(matching[0])||matching[0].run_id!==latest.id||matching[0].head_sha!==source||matching[0].run_attempt!==latest.run_attempt)return {eligible:false,reason:'Exact required job not green: '+name}}
 }
 if(alreadyCheck){const branch=await request('/branches/web-production',true);if(branch){if(branch.name!=='web-production'||!sha(branch.commit?.sha))fail('Invalid generated branch metadata')
 const blob=await request('/contents/public/release-receipt.json?ref='+branch.commit.sha);if(blob.encoding!=='base64'||typeof blob.content!=='string')fail('Missing generated branch receipt');const r=JSON.parse(Buffer.from(blob.content,'base64').toString('utf8'));if(!validReceipt(r))fail('Unrecognized generated branch receipt')
 if(typeof priorCheck!=='function'||!await priorCheck(r))fail('Previous release proof is not independently verified')
 const previous=r.candidate.identity.sourceSha;const noChange=previous===source||!changed(previous,source);if(noChange){if(typeof publishedCheck!=='function'||!await publishedCheck(branch.commit.sha,previous))fail('Previous published bytes cannot be verified');return {eligible:false,reason:previous===source?'Exact source already published':'No static recipe change since actual published source'}}
 }}
 return {eligible:true,sourceSha:source}
}
export async function verifyPriorRun({request,download,receipt}){
 if(!validReceipt(receipt))return false
 const identity=receipt.candidate.identity,w=await request('/actions/workflows/solo-web-production.yml')
 if(!positive(w.id)||w.path!=='.github/workflows/solo-web-production.yml'||w.state!=='active')return false
 const run=await request('/actions/runs/'+identity.runId)
 if(!green(run)||run.id!==identity.runId||run.run_attempt!==identity.attempt||run.workflow_id!==w.id||run.path!==w.path||run.head_sha!==identity.sourceSha||run.head_branch!=='main'||!['workflow_run','workflow_dispatch'].includes(run.event)||!exact(run.repository)||!exact(run.head_repository))return false
 const page=await request('/actions/runs/'+run.id+'/attempts/'+identity.attempt+'/jobs?per_page=100'),jobs=page.jobs
 if(!Array.isArray(jobs)||page.total_count!==jobs.length||jobs.length>100)return false
 for(const name of ['gate','prove / build','prove / browser','publish']){const matching=jobs.filter(j=>j.name===name);if(matching.length!==1||!green(matching[0])||matching[0].run_id!==run.id||matching[0].run_attempt!==identity.attempt||matching[0].head_sha!==identity.sourceSha)return false}
 const artifactPage=await request('/actions/runs/'+run.id+'/artifacts?per_page=100'),artifacts=artifactPage.artifacts
 if(!Array.isArray(artifacts)||artifactPage.total_count!==artifacts.length||artifacts.length>100)return false
 const matches=artifacts.filter(a=>a.name==='puzzall-solo-browser-proof-'+identity.attempt)
 if(matches.length!==1)return false;const a=matches[0]
 if(!positive(a.id)||a.expired!==false||!positive(a.size_in_bytes)||a.size_in_bytes>1024*1024||!/^sha256:[a-f0-9]{64}$/.test(a.digest||''))return false
 const observed=await download(a);return JSON.stringify(observed)===JSON.stringify(receipt.browser)
}
function inputDiff(previous,source){if(!sha(previous)||!sha(source))fail('Invalid prior source');const ancestor=spawnSync('git',['merge-base','--is-ancestor',previous,source]);if(ancestor.status!==0)fail('Generated source history missing or diverged');const diff=spawnSync('git',['diff','--quiet',previous,source,'--',...INPUTS]);if(diff.status===0)return false;if(diff.status===1)return true;fail('Cannot compare static inputs')}
async function publishedCheck(branchSha,previous){
 const dir=await mkdtemp(join(tmpdir(),'puzzall-published-check-')),worktree=join(dir,'tree');let added=false
 try{execFileSync('git',['fetch','--no-tags','origin','refs/heads/web-production'],{stdio:'ignore'});const actual=execFileSync('git',['rev-parse','FETCH_HEAD'],{encoding:'utf8'}).trim();if(actual!==branchSha)return false
 execFileSync('git',['worktree','add','--detach',worktree,actual],{stdio:'ignore'});added=true
 if(execFileSync('git',['-C',worktree,'ls-tree','--name-only','HEAD'],{encoding:'utf8'}).trim()!=='public')return false
 const r=await verifyPublished(join(worktree,'public'));return r.candidate.identity.sourceSha===previous
 }finally{if(added)spawnSync('git',['worktree','remove','--force',worktree],{stdio:'ignore'});await rm(dir,{recursive:true,force:true})}
}
function api(token){if(!token)fail('Missing GitHub token');return async(path,allowMissing=false)=>{const r=await fetch('https://api.github.com/repos/'+REPO+path,{headers:{Accept:'application/vnd.github+json',Authorization:'Bearer '+token,'X-GitHub-Api-Version':'2022-11-28'},redirect:'error'});if(allowMissing&&r.status===404)return null;if(!r.ok)fail('GitHub evidence read failed: '+r.status+' '+path.split('?')[0]);return r.json()}}
async function downloadBrowserProof(token,artifact){
 const url='https://api.github.com/repos/'+REPO+'/actions/artifacts/'+artifact.id+'/zip'
 // Never forward the GitHub token to the storage redirect; only fetch the short-lived signed HTTPS URL.
 const redirect=await fetch(url,{headers:{Accept:'application/vnd.github+json',Authorization:'Bearer '+token,'X-GitHub-Api-Version':'2022-11-28'},redirect:'manual'})
 if(redirect.status!==302)fail('Browser proof archive inaccessible')
 const location=new URL(redirect.headers.get('location'))
 if(location.protocol!=='https:'||location.username||location.password||!/(?:\.blob\.core\.windows\.net|\.actions\.githubusercontent\.com|\.githubusercontent\.com)$/.test(location.hostname))fail('Unexpected GitHub artifact storage redirect')
 const response=await fetch(location,{redirect:'error'});if(!response.ok||!response.body)fail('Browser proof archive download failed')
 const reader=response.body.getReader(),parts=[];let size=0
 try{for(;;){const {done,value}=await reader.read();if(done)break;size+=value.length;if(size>1024*1024){await reader.cancel();fail('Browser proof archive exceeds limit')}parts.push(Buffer.from(value))}}finally{reader.releaseLock()}
 const bytes=Buffer.concat(parts);if(size!==artifact.size_in_bytes||'sha256:'+createHash('sha256').update(bytes).digest('hex')!==artifact.digest)fail('Browser proof archive digest mismatch')
 const dir=await mkdtemp(join(tmpdir(),'puzzall-prior-proof-')),zip=join(dir,'proof.zip')
 try{await writeFile(zip,bytes);const listing=execFileSync('unzip',['-Z1',zip],{encoding:'utf8',maxBuffer:8192}).trim();if(listing!=='browser-proof.json')fail('Unexpected browser proof ZIP inventory');const json=execFileSync('unzip',['-p',zip,'browser-proof.json'],{encoding:'utf8',maxBuffer:64*1024});return JSON.parse(json)}finally{await rm(dir,{recursive:true,force:true})}
}
if(process.argv[1]&&resolve(process.argv[1])===resolve(fileURLToPath(import.meta.url))){
 if(process.env.GITHUB_REPOSITORY!==REPO||Number(process.env.GITHUB_REPOSITORY_ID)!==REPO_ID||process.env.GITHUB_REF!=='refs/heads/main')fail('Wrong canonical workflow context')
 const source=process.env.EXPECTED_SOURCE_SHA,head=execFileSync('git',['rev-parse','HEAD'],{encoding:'utf8'}).trim(),event=JSON.parse(await readFile(process.env.GITHUB_EVENT_PATH,'utf8'))
 const final=process.argv[2]==='final',token=process.env.GITHUB_TOKEN,request=api(token);const result=await gate({request,source,event,eventName:process.env.GITHUB_EVENT_NAME,head,changed:inputDiff,publishedCheck,priorCheck:receipt=>verifyPriorRun({request,download:a=>downloadBrowserProof(token,a),receipt})})
 console.log(result.eligible?'Exact protected source eligible':result.reason)
 if(final&&!result.eligible)fail('Final release gate rejected source')
 if(!final)await appendFile(process.env.GITHUB_OUTPUT,`eligible=${result.eligible}\nsource_sha=${result.eligible?source:''}\n`)
}
