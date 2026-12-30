// The build and actual browser jobs share one immutable workflow run. A receipt is
// evidence of that run's verified bytes, not an Apple release or a PR promotion.
import {readFile,writeFile,readdir,lstat} from 'node:fs/promises'
import {createHash} from 'node:crypto'
import {resolve,join} from 'node:path'
import {execFileSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'
export const REPO='Mohan-Pednekar-Studio/puzzall',REPO_ID=1504612837
export const CANDIDATE='candidate-proof.json',RECEIPT='release-receipt.json'
const sha=v=>typeof v==='string'&&/^[a-f0-9]{40}$/.test(v),positive=v=>Number.isSafeInteger(v)&&v>0
const digest=v=>createHash('sha256').update(v).digest('hex')
const self=fileURLToPath(import.meta.url)
const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b)
const fail=m=>{throw Error(m)}
export function validIdentity(x){return x?.repository===REPO&&x.repositoryId===REPO_ID&&sha(x.sourceSha)&&positive(x.runId)&&positive(x.attempt)}
export function validCandidate(c){return c?.schema===1&&c.profile==='solo-v1'&&validIdentity(c.identity)&&Array.isArray(c.files)&&c.files.length>0&&c.files.length<500&&c.files.every(x=>typeof x.path==='string'&&/^(?:_headers|_redirects|web\/[\w./-]+)$/.test(x.path)&&x.path.split('/').every(p=>p!=='.'&&p!=='..'&&!p.startsWith('.'))&&positive(x.bytes)&&x.bytes<25*1024*1024&&/^[a-f0-9]{64}$/.test(x.sha256))&&new Set(c.files.map(x=>x.path)).size===c.files.length}
export function validReceipt(r){return r?.schema===1&&r.profile==='solo-v1'&&validCandidate(r.candidate)&&r.browser?.schema===1&&same(r.browser.identity,r.candidate.identity)&&r.browser.passed===true&&same(r.browser.projects,['chromium','webkit'])&&r.browser.candidateSha256===digest(JSON.stringify(r.candidate))}
async function inventory(root,marker){
 const files=[];async function walk(dir,rel=''){for(const el of await readdir(dir,{withFileTypes:true})){const path=rel+el.name,abs=join(dir,el.name);if(!rel&&path===marker){if(!el.isFile())fail('Invalid proof marker');continue}if(el.isDirectory()){if(!rel&&path!=='web')fail('Unexpected site directory');await walk(abs,path+'/');continue}if(!el.isFile()||!(/^(?:_headers|_redirects|web\/[\w./-]+)$/).test(path)||path.split('/').some(p=>p.startsWith('.')))fail('Unexpected static file '+path);const st=await lstat(abs);if(st.size<=0||st.size>=25*1024*1024)fail('Invalid static size '+path);const content=await readFile(abs);files.push({path,bytes:content.length,sha256:digest(content)})}}
 await walk(root);return files.sort((a,b)=>a.path<b.path?-1:a.path>b.path?1:0)
}
export function expectedHeaders(html){const block=html.split('<script type="importmap">')[1]?.split('</script>')[0];if(!block||html.match(/<script\b/g)?.length!==2)fail('Unexpected script inventory');const hash=createHash('sha256').update(block).digest('base64');return `/web/*\n  Content-Security-Policy: default-src 'none'; script-src 'self' 'wasm-unsafe-eval' 'sha256-${hash}'; style-src 'self'; connect-src 'self'; img-src 'self' data:; frame-ancestors 'none'; base-uri 'none'; object-src 'none'; form-action 'none'\n  X-Content-Type-Options: nosniff\n  Referrer-Policy: no-referrer\n  Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=()\n  Cache-Control: no-cache, no-transform\n`}
export const ROOT_REDIRECT='/ /web/ 302\n'
async function validateRuntime(root,sourceRoot){
 const html=await readFile(join(root,'web/index.html'),'utf8');if(await readFile(join(root,'_headers'),'utf8')!==expectedHeaders(html))fail('Static CSP headers mismatch')
 if(await readFile(join(root,'_redirects'),'utf8')!==ROOT_REDIRECT)fail('Unexpected root route')
 const manifest=await readFile(join(root,'web/release-features.json'))
 if(sourceRoot&&!manifest.equals(await readFile(join(sourceRoot,'release-features.json'))))fail('Runtime feature manifest differs from exact source')
 const p=JSON.parse(manifest);if(p.schema!==1||p.game!=='puzzall'||p.publicRelease?.profile!=='solo-v1'||p.publicRelease?.catalogue!=='releasedKindsV1')fail('Invalid public profile')
 for(const feature of ['accounts','nativeSync','crossPlatformSync','leaguePractice','rankedCompetition','multiplayer','purchases','subscriptions','ads','internalPuzzles'])if(!p.publicRelease.disabled.includes(feature)||p.publicRelease.enabled.includes(feature))fail('Unexpected public feature '+feature)
 execFileSync(process.execPath,[fileURLToPath(new URL('./verify-artifact.mjs',import.meta.url)),join(root,'web')],{stdio:'inherit'})
}
const readJson=async path=>JSON.parse(await readFile(path,'utf8'))
const writeJson=(path,value)=>writeFile(path,JSON.stringify(value,null,2)+'\n')
export async function createCandidate(root,identity,sourceRoot){if(!validIdentity(identity))fail('Invalid proof identity');await validateRuntime(root,sourceRoot);const c={schema:1,profile:'solo-v1',identity,files:await inventory(root,CANDIDATE)};if(!validCandidate(c))fail('Invalid candidate inventory');await writeJson(join(root,CANDIDATE),c);return c}
export async function verifyCandidate(root,identity,sourceRoot){const c=await readJson(join(root,CANDIDATE));if(!validCandidate(c)||!same(c.identity,identity)||!same(c.files,await inventory(root,CANDIDATE)))fail('Candidate identity or artifact hash mismatch');await validateRuntime(root,sourceRoot);return c}
export async function makeBrowserReceipt(root,identity,out,sourceRoot){const c=await verifyCandidate(root,identity,sourceRoot);const receipt={schema:1,identity,candidateSha256:digest(JSON.stringify(c)),projects:['chromium','webkit'],passed:true};await writeJson(out,receipt);return receipt}
export async function verifyRelease(root,identity,proofFile,sourceRoot){const c=await verifyCandidate(root,identity,sourceRoot),b=await readJson(proofFile);const receipt={schema:1,profile:'solo-v1',candidate:c,browser:b};if(!validReceipt(receipt))fail('Browser proof does not bind exact candidate');return receipt}
export async function verifyPublished(root){const receipt=await readJson(join(root,RECEIPT));if(!validReceipt(receipt)||!same(receipt.candidate.files,await inventory(root,RECEIPT)))fail('Unrecognized or changed generated branch');await validateRuntime(root,null);return receipt}
function envIdentity(sourceRoot){const actual=execFileSync('git',['rev-parse','HEAD'],{cwd:sourceRoot,encoding:'utf8'}).trim(),expected=process.env.EXPECTED_SOURCE_SHA;const identity={repository:process.env.GITHUB_REPOSITORY,repositoryId:Number(process.env.GITHUB_REPOSITORY_ID),sourceSha:actual,runId:Number(process.env.GITHUB_RUN_ID),attempt:Number(process.env.GITHUB_RUN_ATTEMPT)};if(actual!==expected||!validIdentity(identity))fail('Source checkout identity mismatch');return identity}
if(process.argv[1]&&resolve(process.argv[1])===resolve(self)){
 const [mode,site,arg]=process.argv.slice(2),root=resolve(site),sourceRoot=resolve(fileURLToPath(new URL('..',import.meta.url)))
 if(mode==='published'){const r=await verifyPublished(root);console.log(r.candidate.identity.sourceSha)}
 else{const identity=envIdentity(sourceRoot);if(mode==='create')await createCandidate(root,identity,sourceRoot);else if(mode==='verify')await verifyCandidate(root,identity,sourceRoot);else if(mode==='browser')await makeBrowserReceipt(root,identity,resolve(arg),sourceRoot);else if(mode==='release'){const r=await verifyRelease(root,identity,resolve(arg),sourceRoot);await writeJson(join(root,RECEIPT),r)}else fail('Unknown proof mode')}
}
