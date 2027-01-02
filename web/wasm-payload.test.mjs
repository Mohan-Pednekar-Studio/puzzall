import test from 'node:test'
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {gzipSync} from 'node:zlib'
import {loadWasm,loadFailureCopy} from './wasm-payload.js'

const sha=bytes=>createHash('sha256').update(bytes).digest('hex')
const raw=Buffer.from([0,97,115,109,1,0,0,0])
const gzip=gzipSync(raw)
const split=Math.floor(gzip.length/2)
const parts=[gzip.subarray(0,split),gzip.subarray(split)]
const manifest={encoding:'gzip',sourceBytes:raw.length,sourceSha256:sha(raw),compressedBytes:gzip.length,
  parts:parts.map((bytes,i)=>({file:'payload-'+String(i).padStart(3,'0')+'.bin',bytes:bytes.length,sha256:sha(bytes)}))}

function withPayload(t,{metadata=manifest,mutate=bytes=>bytes}={}){
  const original=globalThis.fetch
  globalThis.fetch=async url=>{
    const path=new URL(url).pathname
    if(path.endsWith('/wasm-payload.json'))return Response.json(metadata)
    const position=Number(path.match(/payload-(\d{3})\.bin$/)?.[1])
    assert.ok(Number.isInteger(position)&&parts[position])
    const bytes=mutate(Buffer.from(parts[position]),position)
    return new Response(new ReadableStream({
      start(controller){
        controller.enqueue(bytes.subarray(0,1))
        controller.enqueue(bytes.subarray(1))
        controller.close()
      }
    }))
  }
  t.after(()=>{globalThis.fetch=original})
}

test('streamed bytes report real bounded progress, then verify, then decode',async t=>{
  withPayload(t)
  const events=[]
  const response=await loadWasm((stage,fraction)=>events.push({stage,fraction}))
  assert.equal(response.headers.get('Content-Type'),'application/wasm')
  assert.deepEqual(Buffer.from(await response.arrayBuffer()),raw)
  const fetches=events.filter(e=>e.stage==='fetch').map(e=>e.fraction)
  assert.ok(fetches.length>1)
  assert.ok(fetches.every((fraction,i)=>fraction>0&&fraction<=1&&(i===0||fraction>fetches[i-1])))
  assert.equal(fetches.at(-1),1)
  assert.deepEqual(events.slice(-2).map(e=>e.stage),['verified','decoded'])
})

test('corrupt same-size part never reaches verified or decoded milestones',async t=>{
  withPayload(t,{mutate:(bytes,i)=>{if(i===0)bytes[0]^=1;return bytes}})
  const stages=[]
  const response=await loadWasm(stage=>stages.push(stage))
  await assert.rejects(response.arrayBuffer(),/integrity check/)
  assert.ok(!stages.includes('verified')&&!stages.includes('decoded'))
})

test('oversized response cannot cross manifest bounds or report over-completion',async t=>{
  withPayload(t,{mutate:(bytes,i)=>i===0?Buffer.concat([bytes,Buffer.of(0)]):bytes})
  const fractions=[]
  const response=await loadWasm((stage,fraction)=>{if(stage==='fetch')fractions.push(fraction)})
  await assert.rejects(response.arrayBuffer(),/integrity check/)
  assert.ok(fractions.every(n=>n<=1))
})

test('mismatched expanded length still fails before decoded milestone',async t=>{
  withPayload(t,{metadata:{...manifest,sourceBytes:raw.length+1}})
  const stages=[]
  const response=await loadWasm(stage=>stages.push(stage))
  await assert.rejects(response.arrayBuffer(),/Incomplete expanded game engine/)
  assert.ok(!stages.includes('decoded'))
})

test('manifest and interrupted part retry safely; progress counts only the highest actual offset',async t=>{
  const original=globalThis.fetch
  const attempts=new Map()
  globalThis.fetch=async url=>{
    const path=new URL(url).pathname
    const count=(attempts.get(path)??0)+1
    attempts.set(path,count)
    if(path.endsWith('/wasm-payload.json')){
      if(count===1)throw new TypeError('Load failed')
      if(count===2)return new Response(null,{status:503})
      return Response.json(manifest)
    }
    const position=Number(path.match(/payload-(\d{3})\.bin$/)?.[1])
    const bytes=parts[position]
    if(position===0&&count===1){
      let step=0
      return new Response(new ReadableStream({pull(controller){
        if(step++===0)controller.enqueue(bytes.subarray(0,Math.max(1,bytes.length-1)))
        else controller.error(new TypeError('Load failed'))
      }}))
    }
    return new Response(new ReadableStream({start(controller){
      controller.enqueue(bytes.subarray(0,1));controller.enqueue(bytes.subarray(1));controller.close()
    }}))
  }
  t.after(()=>{globalThis.fetch=original})
  const fractions=[]
  const response=await loadWasm((stage,fraction)=>{if(stage==='fetch')fractions.push(fraction)})
  assert.deepEqual(Buffer.from(await response.arrayBuffer()),raw)
  assert.equal([...attempts.entries()].find(([path])=>path.endsWith('wasm-payload.json'))[1],3)
  assert.equal([...attempts.entries()].find(([path])=>path.endsWith('payload-000.bin'))[1],2)
  assert.ok(fractions.every((n,i)=>n<=1&&(i===0||n>fractions[i-1])))
  assert.equal(fractions.at(-1),1)
})

test('permanent transport errors are bounded and verified corruption never retries',async t=>{
  const original=globalThis.fetch
  let requests=0, corrupt=false
  globalThis.fetch=async url=>{
    const path=new URL(url).pathname
    if(path.endsWith('wasm-payload.json'))return Response.json(manifest)
    requests++
    if(!corrupt)throw new TypeError('Load failed')
    const bytes=Buffer.from(parts[0]);bytes[0]^=1
    return new Response(bytes)
  }
  t.after(()=>{globalThis.fetch=original})
  const unavailable=await loadWasm()
  await assert.rejects(unavailable.arrayBuffer(),/Load failed/)
  assert.equal(requests,3)
  requests=0;corrupt=true
  const invalid=await loadWasm()
  await assert.rejects(invalid.arrayBuffer(),/integrity check/)
  assert.equal(requests,1)
})

function counting(t,respond){
  const original=globalThis.fetch,calls=[]
  globalThis.fetch=async(url,options)=>{
    const path=new URL(url).pathname
    calls.push(path)
    return respond(path,options)??(path.endsWith('wasm-payload.json')?Response.json(manifest):new Response(parts[Number(path.match(/payload-(\d{3})/)[1])]))
  }
  t.after(()=>{globalThis.fetch=original})
  return calls
}

test('a throwing progress callback is not a network failure and is not retried',async t=>{
  const calls=counting(t,()=>undefined),failures=[]
  const response=await loadWasm(()=>{throw new TypeError('callback bug')},{onError:e=>failures.push(e)})
  await assert.rejects(response.arrayBuffer(),/callback bug/)
  assert.equal(calls.filter(path=>path.endsWith('payload-000.bin')).length,1)
  assert.equal(failures[0].kind,undefined)
})

test('a missing or version-mismatched part fails closed without retrying',async t=>{
  for(const answer of [new Response(null,{status:404}),new Response(null,{status:503,headers:{'X-Puzzall-Offline':'version'}})]){
    const calls=counting(t,path=>path.endsWith('.bin')?answer:undefined),failures=[]
    const response=await loadWasm(undefined,{onError:e=>failures.push(e)})
    await assert.rejects(response.arrayBuffer())
    assert.equal(calls.filter(path=>path.endsWith('payload-000.bin')).length,1)
    assert.equal(failures[0].kind,'version')
    assert.match(loadFailureCopy(failures[0]),/version is incomplete/)
  }
})

test('aborting stops the retry delay before another request',async t=>{
  const abort=new AbortController()
  const calls=counting(t,()=>{setTimeout(()=>abort.abort(),10);throw new TypeError('Load failed')})
  await assert.rejects(loadWasm(undefined,{signal:abort.signal}),{name:'AbortError'})
  assert.equal(calls.length,1)
})

test('cancelling the engine response cancels the part being read',async t=>{
  let cancelled=false,started
  const reading=new Promise(resolve=>{started=resolve})
  const calls=counting(t,path=>path.endsWith('.bin')?new Response(new ReadableStream({
    pull(){started()},cancel(){cancelled=true}
  })):undefined)
  const response=await loadWasm()
  await reading
  await response.body.cancel()
  await new Promise(resolve=>setTimeout(resolve,20))
  assert.ok(cancelled)
  assert.equal(calls.filter(path=>path.endsWith('.bin')).length,1)
})
