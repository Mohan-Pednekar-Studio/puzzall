import test from 'node:test'
import assert from 'node:assert/strict'
import {createHash} from 'node:crypto'
import {gzipSync} from 'node:zlib'
import {loadWasm} from './wasm-payload.js'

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
