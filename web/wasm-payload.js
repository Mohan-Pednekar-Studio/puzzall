// Load only the exact compressed Swift/WASM payload. The build proves its uncompressed
// SHA-256 matches the compiler output; each downloaded compressed part is verified before
// native gzip stream decompression. No second raw WASM download or backend.
const limit=25*1024*1024
const sha=async bytes=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',bytes)),v=>v.toString(16).padStart(2,'0')).join('')
const isHash=value=>typeof value==='string'&&/^[a-f0-9]{64}$/.test(value)
class TransientTransportError extends Error {}
const retriableStatus=status=>status===408||status===429||status>=500
const transient=error=>error instanceof TransientTransportError||error instanceof TypeError||error?.name==='NetworkError'
async function recoverTransport(operation){
  // At most three attempts. Never retry an integrity/metadata/decoding failure,
  // and never retain partially downloaded bytes across attempts.
  for(let attempt=0;attempt<3;attempt++){
    try{return await operation()}
    catch(error){
      if(!transient(error)||attempt===2)throw error
      await new Promise(resolve=>setTimeout(resolve,250*(attempt+1)))
    }
  }
}
async function request(url){
  const response=await fetch(url)
  if(!response.ok){
    if(retriableStatus(response.status))throw new TransientTransportError('Game engine network temporarily unavailable')
    throw Error('Game engine payload unavailable')
  }
  return response
}

export async function loadWasm(onProgress=()=>{}){
  if(typeof DecompressionStream!=='function')throw Error('This browser cannot load the compressed game engine. Update your browser.')
  const manifestURL=new URL('./engine/wasm-payload.json',import.meta.url)
  const metadata=await recoverTransport(async()=> (await request(manifestURL)).json())
  if(metadata?.encoding!=='gzip'||!isHash(metadata.sourceSha256)||
    !Number.isSafeInteger(metadata.sourceBytes)||metadata.sourceBytes<=0||metadata.sourceBytes>256*1024*1024||
    !Number.isSafeInteger(metadata.compressedBytes)||metadata.compressedBytes<=0||metadata.compressedBytes>256*1024*1024||
    !Array.isArray(metadata.parts)||metadata.parts.length<1||metadata.parts.length>32||
    !metadata.parts.every((p,index)=>p?.file==='payload-'+String(index).padStart(3,'0')+'.bin'&&
      Number.isSafeInteger(p.bytes)&&p.bytes>0&&p.bytes<limit&&isHash(p.sha256))||
    metadata.parts.reduce((n,p)=>n+p.bytes,0)!==metadata.compressedBytes)throw Error('Invalid game engine payload inventory')
  let index=0,expanded=0,received=0,highWater=0
  const verified=new ReadableStream({
    async pull(controller){
      if(index>=metadata.parts.length){controller.close();return}
      const position=index++,part=metadata.parts[position]
      const bytes=await recoverTransport(async()=>{
        const result=await request(new URL('payload-'+String(position).padStart(3,'0')+'.bin',manifestURL))
        // Report bounded actual bytes without counting a failed attempt twice.
        // Each attempt gets a fresh buffer and SHA-256 before release.
        const partBytes=new Uint8Array(part.bytes)
        let offset=0
        function report(){
          const total=received+offset
          if(total>highWater){highWater=total;onProgress('fetch',highWater/metadata.compressedBytes)}
        }
        if(result.body){
          const reader=result.body.getReader()
          try{
            while(true){
              const {done,value}=await reader.read()
              if(done)break
              if(offset+value.byteLength>part.bytes){await reader.cancel();throw Error('Game engine payload failed integrity check')}
              partBytes.set(value,offset);offset+=value.byteLength
              report()
            }
          }finally{reader.releaseLock()}
        }else{
          const value=new Uint8Array(await result.arrayBuffer())
          if(value.byteLength!==part.bytes)throw Error('Game engine payload failed integrity check')
          partBytes.set(value);offset=value.byteLength
          report()
        }
        if(offset!==part.bytes)throw Error('Game engine payload failed integrity check')
        return partBytes
      })
      if(await sha(bytes)!==part.sha256)throw Error('Game engine payload failed integrity check')
      received+=part.bytes
      if(position===metadata.parts.length-1)onProgress('verified')
      controller.enqueue(bytes)
    }
  })
  const decoded=verified.pipeThrough(new DecompressionStream('gzip')).pipeThrough(new TransformStream({
    transform(chunk,controller){
      expanded+=chunk.byteLength
      if(expanded>metadata.sourceBytes)throw Error('Invalid expanded game engine size')
      controller.enqueue(chunk)
    },
    flush(){if(expanded!==metadata.sourceBytes)throw Error('Incomplete expanded game engine');onProgress('decoded')}
  }))
  return new Response(decoded,{headers:{'Content-Type':'application/wasm'}})
}
