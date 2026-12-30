import {readFile,readdir,lstat} from 'node:fs/promises'
import {createHash} from 'node:crypto'
import {gunzipSync} from 'node:zlib'
import {join} from 'node:path'
const root=process.argv[2]??'dist'
const paths=[]
async function visit(p,rel=''){for(const e of await readdir(p,{withFileTypes:true})){const name=rel+e.name,f=join(p,e.name);if(e.isDirectory()){await visit(f,name+'/');continue}if(!e.isFile()||(await lstat(f)).size>=25*1024*1024||name.endsWith('.wasm')||name.endsWith('.wasm.gz'))throw Error('Unexpected deployable asset '+name);paths.push(name)}}
await visit(root)
const fixed=['index.html','app.js','board.css','solo.css','boards.js','wasm-payload.js','icon-32.png','wordmark-dark.svg','brand-license.txt','release-features.json','engine/index.js','engine/wasm-payload.json']
for(const f of fixed)if(!paths.includes(f))throw Error('Missing runtime '+f)
for(const f of paths)if(!fixed.includes(f)&&!/^engine\/(?:payload-\d{3}\.bin|[\w.-]+\.(?:js|mjs)|platforms\/[\w.-]+\.(?:js|mjs)|vendor\/browser_wasi_shim\/dist\/[\w./-]+\.(?:js|mjs))$/.test(f))throw Error('Unreviewed runtime '+f)
const hash=b=>createHash('sha256').update(b).digest('hex')
const meta=JSON.parse(await readFile(join(root,'engine/wasm-payload.json'),'utf8'))
if(meta.encoding!=='gzip'||!Array.isArray(meta.parts)||meta.parts.length<1||meta.parts.length>32||!Number.isInteger(meta.sourceBytes)||meta.sourceBytes<1||meta.sourceBytes>256*1024*1024)throw Error('Invalid engine inventory')
const parts=[]
for(const [i,p] of meta.parts.entries()){const name='payload-'+String(i).padStart(3,'0')+'.bin';if(p.file!==name)throw Error('Invalid part path');const bytes=await readFile(join(root,'engine',name));if(bytes.length!==p.bytes||hash(bytes)!==p.sha256)throw Error('Engine part mismatch');parts.push(bytes)}
const compressed=Buffer.concat(parts),raw=gunzipSync(compressed,{maxOutputLength:meta.sourceBytes});if(compressed.length!==meta.compressedBytes||raw.length!==meta.sourceBytes||hash(raw)!==meta.sourceSha256||raw.subarray(0,4).toString('hex')!=='0061736d')throw Error('Exact engine digest mismatch')
console.log(`${paths.length} static runtime files; verified ${raw.length} WASM bytes, ${compressed.length} compressed bytes, SHA-256 ${meta.sourceSha256}`)
