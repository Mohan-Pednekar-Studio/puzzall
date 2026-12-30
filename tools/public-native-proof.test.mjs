import test from 'node:test'
import assert from 'node:assert/strict'
import {spawnSync} from 'node:child_process'
test('public simulator cache accepts only a same-identity completed run with actual passing test and matching receipt',()=>{
 const result=spawnSync('python3',['-c', String.raw`
import importlib.util, io, json, zipfile, copy, hashlib
spec=importlib.util.spec_from_file_location("proof","tools/public-native-proof.py")
p=importlib.util.module_from_spec(spec); spec.loader.exec_module(p)
fingerprint="a"*64; run=dict(id=123,run_attempt=2,head_sha="d"*40,path=p.WORKFLOW,event="workflow_dispatch",head_branch="main",status="completed",conclusion="success",repository={"id":p.REPO_ID},head_repository={"id":p.REPO_ID})
receipt=dict(schema=1,repository_id=p.REPO_ID,source="b"*40,fingerprint=fingerprint,run_id=123,run_attempt=2)
artifact=dict(id=456,name=p.ARTIFACT,expired=False,size_in_bytes=400,workflow_run=dict(id=123,repository_id=p.REPO_ID,head_repository_id=p.REPO_ID,head_branch="main",head_sha=run["head_sha"]))
step=dict(number=8,name="Prove public solo app on disposable iPhone simulator",status="completed",conclusion="success")
job=dict(id=789,name="native-tests / iPhone and Apple Watch simulator tests",run_id=123,head_sha=run["head_sha"],head_branch="main",status="completed",conclusion="success",steps=[step])
def zipbytes(r):
    output=io.BytesIO()
    with zipfile.ZipFile(output,"w") as z: z.writestr("public-native-simulator-proof.json",json.dumps(r))
    return output.getvalue()
def fixture(r=run,a=artifact,rc=receipt,j=job,latest=None,run_count=1,art_count=1,job_count=1,duplicate=None,evidence_digest=True):
    data=zipbytes(rc)
    a=dict(a)
    if evidence_digest: a["digest"]="sha256:"+hashlib.sha256(data).hexdigest()
    def api(path,raw=False):
        if "workflows/" in path: return {"total_count":run_count,"workflow_runs":[r]+([r] if duplicate=="run" else [])}
        if "/jobs?" in path:
            assert "/runs/"+str(r["id"])+"/attempts/"+str(r["run_attempt"])+"/jobs?" in path
            return {"total_count":job_count,"jobs":[j]+([j] if duplicate=="job" else [])}
        if path.endswith("/zip"): return data
        if "/artifacts?" in path: return {"total_count":art_count,"artifacts":[a]+([a] if duplicate=="artifact" else [])}
        if path.endswith("/actions/runs/123"): return r if latest is None else latest
        raise AssertionError(path)
    return api
trusted=lambda receipt,run: True
assert p.prior_proof(fingerprint,999,fixture(),trusted)
assert not p.prior_proof(fingerprint,999,fixture(),lambda receipt,run: False)
assert not p.prior_proof(fingerprint,123,fixture(),trusted)
assert not p.prior_proof("c"*64,999,fixture(),trusted)
def reject(**kwargs): assert not p.prior_proof(fingerprint,999,fixture(**kwargs),trusted),kwargs
reject(r=dict(run,conclusion="failure"))
reject(r=dict(run,repository={"id":9}))
reject(r=dict(run,head_repository={"id":9}))
reject(r=dict(run,run_attempt=3))
reject(r=dict(run,id=True))
reject(r=dict(run,run_attempt=True))
reject(a=dict(artifact,expired=True))
reject(a=dict(artifact,workflow_run=dict(artifact["workflow_run"],id=999)))
reject(a=dict(artifact,digest="sha256:"+"0"*64),evidence_digest=False)
reject(evidence_digest=False)
reject(rc=dict(receipt,run_id=999))
reject(rc=dict(receipt,source="not-a-sha"))
reject(rc=dict(receipt,schema=True))
reject(rc=dict(receipt,run_attempt=True))
reject(j=dict(job,steps=[dict(step,conclusion="skipped")]))
reject(j=dict(job,steps=[step,step]))
reject(j=dict(job,run_id=999))
reject(j=dict(job,head_sha="e"*40))
reject(j=dict(job,head_branch="not-main"))
assert p.prior_proof(fingerprint,999,fixture(j=dict(job,run_attempt=2)),trusted)
reject(j=dict(job,run_attempt=3))
reject(j=dict(job,run_attempt=True))
reject(j=dict(job,name="Unexpected / iPhone and Apple Watch simulator tests"))
reject(j=dict(job,status="in_progress"))
reject(latest=dict(run,run_attempt=3))
reject(latest=dict(run,head_sha="f"*40))
reject(latest=dict(run,status="in_progress"))
reject(run_count=0)
reject(art_count=0)
reject(art_count=2)
reject(job_count=0)
reject(job_count=2)
reject(run_count=True)
reject(duplicate="run",run_count=2)
reject(duplicate="artifact",art_count=2)
reject(duplicate="job",job_count=2)
assert not p.prior_proof(fingerprint,999,lambda *a,**k: (_ for _ in ()).throw(ValueError("missing")),trusted)
`],{encoding:'utf8',env:{...process.env,PYTHONDONTWRITEBYTECODE:'1'},cwd:new URL('..',import.meta.url)})
 assert.equal(result.status,0,result.stderr)
})
test('actual immutable Git tree fingerprints ignore unrelated files and change on public source, proof workflow or SDK input',()=>{
 const result=spawnSync('python3',['-c', String.raw`
import importlib.util, tempfile, os, subprocess, pathlib
spec=importlib.util.spec_from_file_location("proof","tools/public-native-proof.py")
p=importlib.util.module_from_spec(spec); spec.loader.exec_module(p)
def git(*args): return subprocess.check_output(["git",*args],stderr=subprocess.DEVNULL).decode().strip()
def put(name,content):
    path=pathlib.Path(name); path.parent.mkdir(parents=True,exist_ok=True); path.write_text(content)
def commit():
    git("add","."); git("commit","-m","fixture"); return git("rev-parse","HEAD")
with tempfile.TemporaryDirectory() as d:
    os.chdir(d); git("init"); git("config","user.name","Fixture"); git("config","user.email","fixture@example.invalid")
    for path in p.INPUTS:
        put(path if "." in pathlib.Path(path).name else path+"/fixture","initial")
    for path in (p.WORKFLOW,".github/workflows/native-tests.yml","tools/public-native-proof.py"):
        put(path,"workflow")
    first=commit()
    platform=dict(xcode="26",runtime="iOS-26",device_type="iPhone",runner="ARM64",xcodegen="1")
    a=p.fingerprint(first,first,platform)
    put("docs/readme.md","unrelated"); put("PuzzleCore/Tests/test.swift","unrelated"); second=commit()
    assert p.fingerprint(second,second,platform)==a
    put("ios/PuzzallPublic/fixture","new public host source"); third=commit()
    assert p.fingerprint(third,third,platform)!=a
    assert p.fingerprint(second,second,dict(platform,xcode="27"))!=a
    put(".github/workflows/native-tests.yml","new proof semantics"); fourth=commit()
    assert p.fingerprint(second,fourth,platform)!=a
    put("PuzzleCore/Sources/fixture","new engine source"); fifth=commit()
    assert p.fingerprint(fifth,fourth,platform)!=p.fingerprint(fourth,fourth,platform)
`],{encoding:'utf8',env:{...process.env,PYTHONDONTWRITEBYTECODE:'1'},cwd:new URL('..',import.meta.url)})
 assert.equal(result.status,0,result.stderr)
})
