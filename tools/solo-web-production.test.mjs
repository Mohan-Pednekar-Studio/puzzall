import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync,mkdtempSync,mkdirSync,writeFileSync,rmSync,renameSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {gzipSync} from 'node:zlib'
import {createHash} from 'node:crypto'
import {gate,triggerIdentity,CHECKS,verifyPriorRun} from '../solo-web/production-gate.mjs'
import {REPO,REPO_ID,expectedHeaders,legacyHeaders,ROOT_REDIRECT,LANDING_FILES,createCandidate,verifyCandidate,makeBrowserReceipt,verifyRelease,validReceipt,verifyPublished} from '../solo-web/production-proof.mjs'
const source='a'.repeat(40),prior='b'.repeat(40),branch='c'.repeat(40)
const repo={id:REPO_ID,full_name:REPO,private:false,default_branch:'main'}
const hash=b=>createHash('sha256').update(b).digest('hex')
const identity={repository:REPO,repositoryId:REPO_ID,sourceSha:source,runId:10,attempt:1}
const candidate={schema:1,profile:'solo-v1',identity:{...identity,sourceSha:prior},files:['_headers','_redirects','web/index.html'].map(path=>({path,bytes:1,sha256:'c'.repeat(64)}))}
const receipt={schema:1,profile:'solo-v1',candidate,browser:{schema:1,identity:candidate.identity,candidateSha256:hash(JSON.stringify(candidate)),passed:true,projects:['chromium','webkit']}}
function fixture(){const map=new Map([['',structuredClone(repo)],['/branches/main',{name:'main',protected:true,commit:{sha:source}}],['/branches/web-production',null]])
 const runs=CHECKS.map((c,i)=>({id:40+i,run_number:30+i,run_attempt:1,workflow_id:c.id,path:c.path,head_sha:source,head_branch:'main',event:'push',repository:structuredClone(repo),head_repository:structuredClone(repo),status:'completed',conclusion:'success'}))
 for(const [i,c] of CHECKS.entries()){const r=runs[i];map.set('/actions/workflows/'+c.id,{id:c.id,path:c.path,state:'active'});map.set('/actions/workflows/'+c.id+'/runs?head_sha='+source+'&branch=main&event=push&per_page=100',{total_count:1,workflow_runs:[r]});map.set('/actions/runs/'+r.id+'/jobs?filter=latest&per_page=100',{total_count:c.jobs.length,jobs:c.jobs.map(name=>({name,run_id:r.id,run_attempt:r.run_attempt,head_sha:source,status:'completed',conclusion:'success'}))})}
 const requests=[];const request=async(path,missing=false)=>{requests.push(path);if(!map.has(path))throw Error('Missing '+path);const value=map.get(path);if(value===null&&!missing)throw Error('Unexpected 404');return value}
 const event={action:'completed',workflow_run:runs[0]},args={request,source,event,eventName:'workflow_run',head:source,changed:()=>true,publishedCheck:async()=>true,priorCheck:async()=>true}
 return {map,runs,requests,args,request,run:()=>gate(args)}
}
test('production only exact canonical protected current main, latest green exact jobs; rejects PR and stale events before evidence reads',async()=>{
 const f=fixture();assert.deepEqual(await f.run(),{eligible:true,sourceSha:source})
 for(const edit of [x=>x.event.workflow_run.event='pull_request',x=>x.event.workflow_run.head_repository.full_name='other/puzzall',x=>x.event.workflow_run.head_repository.id=1,x=>x.event.workflow_run.head_sha=prior,x=>x.head=prior,x=>x.event.workflow_run.conclusion='failure']){const y=fixture();edit(y.args);assert.equal((await y.run()).eligible,false);assert.deepEqual(y.requests,[])}
 const y=fixture();y.map.get('/branches/main').protected=false;assert.equal((await y.run()).eligible,false)
 const z=fixture();z.map.get('/branches/main').commit.sha=prior;assert.equal((await z.run()).eligible,false)
 assert.equal(triggerIdentity({ref:'refs/heads/main'},'workflow_dispatch',source),true);assert.equal(triggerIdentity({ref:'refs/heads/other'},'workflow_dispatch',source),false)
})
test('missing, truncated, wrong job attempt, newer failed and pending checks cannot admit',async()=>{
 const c=CHECKS[0],runsPath='/actions/workflows/'+c.id+'/runs?head_sha='+source+'&branch=main&event=push&per_page=100',jobsPath='/actions/runs/40/jobs?filter=latest&per_page=100';
 for(const edit of [x=>x.map.get(runsPath).workflow_runs[0].status='in_progress',x=>x.map.get(jobsPath).jobs[0].run_attempt=2,x=>x.map.get(jobsPath).jobs[0].head_sha=prior,x=>x.map.get(jobsPath).jobs[0].conclusion='failure',x=>{const p=x.map.get(runsPath);p.workflow_runs.push({...p.workflow_runs[0],id:41,run_number:31,conclusion:'failure'});p.total_count=2}]){const f=fixture();edit(f);assert.equal((await f.run()).eligible,false)}
 const f=fixture();f.map.get(runsPath).total_count=3;await assert.rejects(f.run(),/Incomplete/)
 const g=fixture();g.map.get('/actions/workflows/'+c.id).state='disabled_manually';await assert.rejects(g.run(),/Missing or changed/)
})
test('verified previous receipt required before duplicate or documentation-only skip; genuine changed inputs eligible',async()=>{
 for(const changed of [true,false]){const f=fixture();f.map.set('/branches/web-production',{name:'web-production',commit:{sha:branch}});f.map.set('/contents/public/release-receipt.json?ref='+branch,{encoding:'base64',content:Buffer.from(JSON.stringify(receipt)).toString('base64')});f.args.changed=()=>changed;let verified=0;f.args.publishedCheck=async()=>{verified++;return true};assert.equal((await f.run()).eligible,changed);assert.equal(verified,changed?0:1);if(!changed){f.args.publishedCheck=async()=>false;await assert.rejects(f.run(),/cannot be verified/)}}
 const f=fixture();f.map.set('/branches/web-production',{name:'web-production',commit:{sha:branch}});f.map.set('/contents/public/release-receipt.json?ref='+branch,{encoding:'base64',content:'e30='});await assert.rejects(f.run(),/Unrecognized/);f.map.set('/contents/public/release-receipt.json?ref='+branch,{encoding:'base64',content:Buffer.from(JSON.stringify(receipt)).toString('base64')});f.args.priorCheck=async()=>false;await assert.rejects(f.run(),/not independently verified/)
})
test('candidate and tested browser receipt bind every byte; altered source, test identity, headers and published tree fail closed',async()=>{
 const dir=mkdtempSync(join(tmpdir(),'puzzall-static-receipt-')),web=join(dir,'play'),engine=join(web,'engine'),proof=join(dir,'..','browser-'+Math.random()+'.json'),sourceRoot=new URL('..',import.meta.url)
 try{mkdirSync(engine,{recursive:true});const files=['app.js','board.css','solo.css','boards.js','wasm-payload.js','icon-32.png','wordmark-dark.svg','brand-license.txt'];for(const name of files)writeFileSync(join(web,name),'fixture only '+name)
 const html=readFileSync(new URL('../solo-web/index.html',import.meta.url),'utf8');writeFileSync(join(web,'index.html'),html);writeFileSync(join(dir,'_headers'),expectedHeaders(html));for(const path of ['web','ios','android','watch'])mkdirSync(join(dir,path));for(const [file,path] of Object.entries(LANDING_FILES))writeFileSync(join(dir,file),readFileSync(new URL('../'+path,import.meta.url)));writeFileSync(join(web,'release-features.json'),readFileSync(new URL('../release-features.json',import.meta.url)))
 const raw=Buffer.from([0,97,115,109,1,0,0,0]),gz=gzipSync(raw);writeFileSync(join(engine,'payload-000.bin'),gz);writeFileSync(join(engine,'index.js'),'// test-only transport fixture');writeFileSync(join(engine,'wasm-payload.json'),JSON.stringify({encoding:'gzip',sourceBytes:raw.length,sourceSha256:hash(raw),compressedBytes:gz.length,parts:[{file:'payload-000.bin',bytes:gz.length,sha256:hash(gz)}]}))
 const root=sourceRoot.pathname,c=await createCandidate(dir,identity,root);writeFileSync(join(dir,'_redirects'),ROOT_REDIRECT);await assert.rejects(createCandidate(dir,identity,root),/Invalid candidate inventory/);rmSync(join(dir,'_redirects'));assert.deepEqual(await verifyCandidate(dir,identity,root),c);await assert.rejects(verifyCandidate(dir,{...identity,attempt:2},root),/identity/)
 await makeBrowserReceipt(dir,identity,proof,root);const r=await verifyRelease(dir,identity,proof,root);assert.ok(validReceipt(r));assert.equal(r.browser.candidateSha256,hash(JSON.stringify(c)))
 writeFileSync(join(web,'app.js'),'tampered');await assert.rejects(verifyRelease(dir,identity,proof,root),/hash mismatch/);writeFileSync(join(web,'app.js'),'fixture only app.js')
 writeFileSync(join(dir,'_headers'),'unsafe');await assert.rejects(verifyRelease(dir,identity,proof,root),/hash mismatch/);writeFileSync(join(dir,'_headers'),expectedHeaders(html))
 rmSync(join(dir,'candidate-proof.json'));writeFileSync(join(dir,'release-receipt.json'),JSON.stringify(r));assert.deepEqual(await verifyPublished(dir),r);writeFileSync(join(dir,'unexpected'),'no');await assert.rejects(verifyPublished(dir),/Unexpected static file/);rmSync(join(dir,'unexpected'))
 // A genuine old-layout receipt may be read as historical evidence, but cannot become a new candidate.
 for(const path of Object.keys(LANDING_FILES).filter(x=>x!=='web/index.html'))rmSync(join(dir,path));for(const path of ['web','ios','android','watch'])rmSync(join(dir,path),{recursive:true});renameSync(join(dir,'play'),join(dir,'web'))
 writeFileSync(join(dir,'_headers'),legacyHeaders(html));writeFileSync(join(dir,'_redirects'),ROOT_REDIRECT)
 const oldPaths=['_headers','_redirects',...c.files.filter(f=>f.path.startsWith('play/')).map(f=>f.path.replace('play/','web/'))].sort()
 const oldCandidate={...c,identity:{...identity,sourceSha:prior},files:oldPaths.map(path=>{const bytes=readFileSync(join(dir,path));return {path,bytes:bytes.length,sha256:hash(bytes)}})}
 const oldReceipt={schema:1,profile:'solo-v1',candidate:oldCandidate,browser:{...r.browser,identity:oldCandidate.identity,candidateSha256:hash(JSON.stringify(oldCandidate))}}
 writeFileSync(join(dir,'release-receipt.json'),JSON.stringify(oldReceipt));assert.deepEqual(await verifyPublished(dir),oldReceipt);await assert.rejects(createCandidate(dir,identity,root))
 }finally{rmSync(dir,{recursive:true,force:true});rmSync(proof,{force:true})}
})
test('contract uses default-off exact same-run read-only proof; only generated branch publisher holds write token',()=>{
 const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8'),wf=read('.github/workflows/solo-web-production.yml'),proof=read('.github/workflows/solo-web-proof.yml'),publish=read('solo-web/publish-production.sh');
 assert.match(wf,/PUZZALL_PUBLIC_WEB_PRODUCTION_READY == 'true'/);assert.match(wf,/github\.event\.workflow_run\.event == 'push'/);assert.match(wf,/github\.repository_id == '1504612837'/);assert.match(wf,/uses: \.\/\.github\/workflows\/solo-web-proof\.yml/);assert.equal((wf.match(/contents: write/g)||[]).length,1);assert.doesNotMatch(wf,/macos|secrets\./);assert.match(proof,/workflow_call:/);assert.match(proof,/ref: \$\{\{ inputs\.source_sha \|\| github\.sha \}\}/);assert.match(proof,/browser-proof-\$\{\{ github\.run_attempt \}\}/);assert.match(publish,/branch=web-production/);assert.match(publish,/node solo-web\/production-gate\.mjs final/);assert.doesNotMatch(publish,/git .*push .*--force|puzzall-web-public|sutark-web-public/)
})

test('prior release is authenticated by exact actual production run, successful jobs and identical unexpired proof artifact',async()=>{
 const path='.github/workflows/solo-web-production.yml',run={id:10,run_attempt:1,workflow_id:99,path,head_sha:prior,head_branch:'main',event:'workflow_run',repository:repo,head_repository:repo,status:'completed',conclusion:'success'}
 const jobs=['gate','prove / build','prove / browser','publish'].map(name=>({name,run_id:10,run_attempt:1,head_sha:prior,status:'completed',conclusion:'success'})),artifact={id:120,name:'puzzall-solo-browser-proof-1',expired:false,size_in_bytes:240,digest:'sha256:'+'d'.repeat(64)}
 const map=new Map([['/actions/workflows/solo-web-production.yml',{id:99,path,state:'active'}],['/actions/runs/10',run],['/actions/runs/10/attempts/1/jobs?per_page=100',{total_count:4,jobs}],['/actions/runs/10/artifacts?per_page=100',{total_count:1,artifacts:[artifact]}]])
 const request=async p=>map.get(p),download=async()=>receipt.browser
 assert.equal(await verifyPriorRun({request,download,receipt}),true);assert.equal(await verifyPriorRun({request,download:async()=>({...receipt.browser,passed:false}),receipt}),false)
 run.event='pull_request';assert.equal(await verifyPriorRun({request,download,receipt}),false);run.event='workflow_run';artifact.expired=true;assert.equal(await verifyPriorRun({request,download,receipt}),false);artifact.expired=false;jobs[2].conclusion='failure';assert.equal(await verifyPriorRun({request,download,receipt}),false)
})

// The actual Swift container checkout is owned by the runner. Trust only the
// exact workspace in the binding shell, never all directories or a substituted SHA.
test('artifact identity binding uses a single exact container checkout trust exception',()=>{
 const wf=readFileSync(new URL('../.github/workflows/solo-web-proof.yml',import.meta.url),'utf8');
 assert.match(wf,/git config --global --add safe\.directory "\$GITHUB_WORKSPACE"\n          node solo-web\/production-proof\.mjs create solo-web\/site/);
 assert.equal((wf.match(/safe\.directory/g)||[]).length,1);assert.doesNotMatch(wf,/safe\.directory ["']?\*/);
 assert.match(readFileSync(new URL('../solo-web/production-proof.mjs',import.meta.url),'utf8'),/actual!==expected\|\|!validIdentity\(identity\)/);
})
