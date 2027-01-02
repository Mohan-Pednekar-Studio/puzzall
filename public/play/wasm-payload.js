// Load only the exact compressed Swift/WASM payload. The build proves its uncompressed
// SHA-256 matches the compiler output; each downloaded compressed part is verified before
// native gzip stream decompression. No second raw WASM download or backend.
const limit=25*1024*1024
const sha=async bytes=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),v=>v.toString(16).padStart(2,'0')).join('')
const isHash=value=>typeof value==='string'&&/^[a-f0-9]{64}$/.test(value)
// kind: 'transport' (network, retryable), 'version' (missing, mismatched or corrupt
// release; never retried) or 'unsupported' (browser).
export class EngineLoadError extends Error {
  constructor(kind,message,options){super(message,options);this.name='EngineLoadError';this.kind=kind}
}
export function loadFailureCopy(error){
  if(error?.kind==='version')return 'This preview version is incomplete. Reconnect and reopen after the update. Your local save is unchanged.'
  if(error?.kind==='unsupported')return 'This browser cannot load the game engine. Update your browser. Your local save is unchanged.'
  return 'The game could not be downloaded. Check your connection and retry. Your local save is unchanged.'
}
const integrity=(message='Game engine payload failed integrity check')=>new EngineLoadError('version',message)
const retriableStatus=status=>status===408||status===429||status>=500
// Only fetch and body reads count as transport failures. Exceptions from callers'
// callbacks and from verification are never converted, so never retried.
async function network(operation,signal){
  try{return await operation()}
  catch(error){
    signal.throwIfAborted()
    throw new EngineLoadError('transport',error?.message??'Game engine network failure',{cause:error})
  }
}
const pause=(ms,signal)=>new Promise((resolve,reject)=>{
  signal.throwIfAborted()
  const abort=()=>{clearTimeout(timer);reject(signal.reason)}
  const timer=setTimeout(()=>{signal.removeEventListener('abort',abort);resolve()},ms)
  signal.addEventListener('abort',abort,{once:true})
})
async function recoverTransport(operation,signal){
  // At most three attempts, and never keep partial bytes across attempts.
  for(let attempt=1;;attempt++){
    signal.throwIfAborted()
    try{return await operation()}
    catch(error){
      if(error?.kind!=='transport'||attempt===3)throw error
      await pause(250*attempt,signal)
    }
  }
}
async function request(url,signal){
  const response=await network(()=>fetch(url,{signal}),signal)
  if(response.ok)return response
  response.body?.cancel().catch(()=>{})
  // The offline worker marks a release that no longer matches the installed one.
  if(response.headers.get('X-Puzzall-Offline')!=='version'&&retriableStatus(response.status))
    throw new EngineLoadError('transport','Game engine network temporarily unavailable')
  throw integrity('Game engine payload unavailable')
}

export async function loadWasm(onProgress=()=>{},{signal,onError=()=>{}}={}){
  const abort=new AbortController()
  const forward=()=>abort.abort(signal.reason)
  if(signal?.aborted)forward()
  else signal?.addEventListener('abort',forward,{once:true})
  const fail=error=>{onError(error);throw error}
  try{return await openPayload(onProgress,abort,fail)}
  catch(error){return fail(error)}
}

async function openPayload(onProgress,abort,fail){
  const signal=abort.signal
  if(typeof DecompressionStream!=='function')throw new EngineLoadError('unsupported','This browser cannot load the compressed game engine. Update your browser.')
  const manifestURL=new URL('./engine/wasm-payload.json',import.meta.url)
  const text=await recoverTransport(async()=>{
    const response=await request(manifestURL,signal)
    return network(()=>response.text(),signal)
  },signal)
  let metadata
  try{metadata=JSON.parse(text)}catch{throw integrity('Invalid game engine payload inventory')}
  if(metadata?.encoding!=='gzip'||!isHash(metadata.sourceSha256)||
    !Number.isSafeInteger(metadata.sourceBytes)||metadata.sourceBytes<=0||metadata.sourceBytes>256*1024*1024||
    !Number.isSafeInteger(metadata.compressedBytes)||metadata.compressedBytes<=0||metadata.compressedBytes>256*1024*1024||
    !Array.isArray(metadata.parts)||metadata.parts.length<1||metadata.parts.length>32||
    !metadata.parts.every((p,index)=>p?.file==='payload-'+String(index).padStart(3,'0')+'.bin'&&
      Number.isSafeInteger(p.bytes)&&p.bytes>0&&p.bytes<limit&&isHash(p.sha256))||
    metadata.parts.reduce((n,p)=>n+p.bytes,0)!==metadata.compressedBytes)throw integrity('Invalid game engine payload inventory')
  let index=0,expanded=0,received=0,highWater=0
  async function part(position){
    const expected=metadata.parts[position]
    const result=await request(new URL('payload-'+String(position).padStart(3,'0')+'.bin',manifestURL),signal)
    // Report bounded actual bytes without counting a failed attempt twice.
    // Each attempt gets a fresh buffer and SHA-256 before release.
    const bytes=new Uint8Array(expected.bytes)
    let offset=0
    function report(){
      const total=received+offset
      if(total>highWater){highWater=total;onProgress('fetch',highWater/metadata.compressedBytes)}
    }
    if(result.body){
      const reader=result.body.getReader()
      const cancel=()=>{reader.cancel().catch(()=>{})}
      signal.addEventListener('abort',cancel,{once:true})
      try{
        while(true){
          const {done,value}=await network(()=>reader.read(),signal)
          signal.throwIfAborted()
          if(done)break
          if(offset+value.byteLength>expected.bytes)throw integrity()
          bytes.set(value,offset);offset+=value.byteLength
          report()
        }
      }catch(error){cancel();throw error}
      finally{signal.removeEventListener('abort',cancel);reader.releaseLock()}
    }else{
      const value=new Uint8Array(await network(()=>result.arrayBuffer(),signal))
      if(value.byteLength!==expected.bytes)throw integrity()
      bytes.set(value);offset=value.byteLength
      report()
    }
    if(offset!==expected.bytes)throw integrity()
    return bytes
  }
  const verified=new ReadableStream({
    async pull(controller){
      try{
        if(index>=metadata.parts.length){controller.close();return}
        const position=index++,expected=metadata.parts[position]
        const bytes=await recoverTransport(()=>part(position),signal)
        if(await sha(bytes)!==expected.sha256)throw integrity()
        signal.throwIfAborted()
        received+=expected.bytes
        if(position===metadata.parts.length-1)onProgress('verified')
        controller.enqueue(bytes)
      }catch(error){fail(error)}
    },
    cancel(reason){abort.abort(reason)}
  })
  const decoded=verified.pipeThrough(new DecompressionStream('gzip')).pipeThrough(new TransformStream({
    transform(chunk,controller){
      expanded+=chunk.byteLength
      if(expanded>metadata.sourceBytes)fail(integrity('Invalid expanded game engine size'))
      controller.enqueue(chunk)
    },
    flush(){
      if(expanded!==metadata.sourceBytes)fail(integrity('Incomplete expanded game engine'))
      onProgress('decoded')
    }
  }))
  return new Response(decoded,{headers:{'Content-Type':'application/wasm'}})
}
