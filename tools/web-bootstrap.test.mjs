import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {spawnSync} from 'node:child_process'
import {fileURLToPath} from 'node:url'

test('one-time bootstrap is manual-only, isolated and refuses an existing ref',()=>{
  const workflow=readFileSync(new URL('../.github/workflows/bootstrap-sutark-web.yml',import.meta.url),'utf8')
  assert.match(workflow,/on:\s*workflow_dispatch:/)
  assert.doesNotMatch(workflow,/^  (?:push|schedule|pull_request):/m)
  for(const fence of ["github.repository == 'mohanpednekar/sutark'", "github.ref == 'refs/heads/main'", "inputs.confirm_isolated_hosting == 'STAGE SUTARK ONLY'", "vars.SUTARK_PUBLIC_WEB_READY != 'true'", 'test "$rc" = 2','--force-with-lease=refs/heads/sutark-web-public:', 'refs/heads/web-public','bootstrap-origin.git','bash tools/publish-web-branch.sh'])assert.ok(workflow.includes(fence),fence)
})

test('bootstrap rejects ambiguous provenance, archive paths and changed beta profile before extraction',()=>{
  const module=fileURLToPath(new URL('./verify-web-bootstrap.py',import.meta.url))
  const code=`
import copy, importlib.util, io, json, stat, sys, zipfile
spec=importlib.util.spec_from_file_location("verification", sys.argv[1])
v=importlib.util.module_from_spec(spec); spec.loader.exec_module(v)
run=dict(id=v.RUN,path=".github/workflows/web-preview.yml",status="completed",conclusion="success",event="push",head_branch="main",head_sha=v.SOURCE,run_attempt=1,repository={"id":v.REPOSITORY},head_repository={"id":v.REPOSITORY})
artifact=dict(id=v.ARTIFACT,name="sutark-public-site",size_in_bytes=v.SIZE,digest="sha256:"+v.DIGEST,expired=False,workflow_run=dict(id=v.RUN,head_sha=v.SOURCE,head_branch="main",repository_id=v.REPOSITORY,head_repository_id=v.REPOSITORY))
listed=dict(total_count=1,artifacts=[artifact])
v.verify_metadata(run,listed)
def rejects(fn):
 try: fn()
 except ValueError: return
 raise AssertionError("invalid evidence accepted")
for key,value in [("conclusion","failure"),("head_branch","other"),("head_sha","0"*40),("run_attempt",2),("event","pull_request")]:
 rejects(lambda: v.verify_metadata({**run,key:value},listed))
for key,value in [("id",1),("name","internal"),("expired",True),("digest","sha256:"+"0"*64),("size_in_bytes",1)]:
 rejects(lambda: v.verify_metadata(run,dict(total_count=1,artifacts=[{**artifact,key:value}])))
rejects(lambda: v.verify_metadata(run,dict(total_count=2,artifacts=[artifact,artifact])))
def check(name,mode=stat.S_IFREG):
 buffer=io.BytesIO()
 with zipfile.ZipFile(buffer,"w") as z:
  member=zipfile.ZipInfo(name); member.external_attr=mode<<16; z.writestr(member,b"test")
 with zipfile.ZipFile(buffer) as z: v.checked_entries(z)
check("web/index.html")
for name in ["../bad","/absolute","web/../bad","web/.git/config","web/raw.wasm","web//bad","web\\\\bad"]:
 rejects(lambda: check(name))
rejects(lambda: check("web/symlink",stat.S_IFLNK))
class Payload:
 def read(self,name): return json.dumps({"profile":"internal","sourceSha":v.SOURCE}).encode()
rejects(lambda: v.verify_payload(Payload()))
`
  const result=spawnSync('python3',['-B','-c',code,module],{encoding:'utf8'})
  assert.equal(result.status,0,result.stdout+result.stderr)
})
