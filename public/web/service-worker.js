// Generated from the exact staged static WebAssembly preview. Do not edit.
const VERSION="a146c45a3690ccbdddc0", FILES=["./app.js","./boards.js","./brand-license.txt","./engine/bridge-js.js","./engine/index.js","./engine/instantiate.js","./engine/payload-000.bin","./engine/platforms/browser.js","./engine/platforms/browser.worker.js","./engine/platforms/node.js","./engine/runtime.js","./engine/vendor/browser_wasi_shim/dist/debug.js","./engine/vendor/browser_wasi_shim/dist/fd.js","./engine/vendor/browser_wasi_shim/dist/fs_mem.js","./engine/vendor/browser_wasi_shim/dist/fs_opfs.js","./engine/vendor/browser_wasi_shim/dist/index.js","./engine/vendor/browser_wasi_shim/dist/strace.js","./engine/vendor/browser_wasi_shim/dist/wasi.js","./engine/vendor/browser_wasi_shim/dist/wasi_defs.js","./engine/wasm-payload.json","./h5-test.js","./icon-180.png","./icon-192.png","./icon-32.png","./icon-512.png","./icon.png","./index.html","./league-art/1.png","./league-art/10.png","./league-art/2.png","./league-art/3.png","./league-art/4.png","./league-art/5.png","./league-art/6.png","./league-art/7.png","./league-art/8.png","./league-art/9.png","./league-art/mist.png","./manifest.webmanifest","./rewarded.js","./splash.js","./style.css","./tutorial.js","./wasm-payload.js"], CHECKS={"./app.js":"4f5a1bc3a4bf919facb6d4b34a48556e80054a51e572ef2982b015a083afc952","./boards.js":"f90812c5f95a44f1d20f97119a5718d0be2d71587ab030eaece5d777213ee280","./brand-license.txt":"861d64229728cd65a98d119612c12769582574d1a092f0b63c8b0fd474e7065f","./engine/bridge-js.js":"34d1da0cdc15c3962eb29c678fe5704087f3b47cf83549e6f8a58a3cae3edd26","./engine/index.js":"b0f2e3dcc7bc59100dd90373842110849bf6369544eee842839aac69243e9d9b","./engine/instantiate.js":"e821e2baf1e2f5490b454f29d281d8592d7db7aae4ff36adc70dfbca0908125a","./engine/payload-000.bin":"be04e30b8d8607ee41bea29c383aa69b4f2452d793b2e5434cd5f1d1a52d04f0","./engine/platforms/browser.js":"7f829a2f4839dfe24ca8e2692358f3dffd0fe7b97889e9c08bfad30e7aea7767","./engine/platforms/browser.worker.js":"5cf73217888d7f80a58d10568f924bb97d2d8840bf1b31ab89df6ddaf790f686","./engine/platforms/node.js":"5cff308fc8d64cff7c31f8c3e17baab7d44cbd09d0e0f8f26e8ff56b29679fa5","./engine/runtime.js":"523de5d094d571f25001d7c79cd4fa30be5db9208e7fb777464290a74e0ef868","./engine/vendor/browser_wasi_shim/dist/debug.js":"a91848ee180529e2a60c05dfb9584cad19cd4e1c6f391fdb76a938bcae4c0328","./engine/vendor/browser_wasi_shim/dist/fd.js":"c15cdb56ab9f88b0de0197aee6e67c47fb4baf56c62b78357f0b3dcb843c96ff","./engine/vendor/browser_wasi_shim/dist/fs_mem.js":"7cdfdd5634807c5aa1bfe5ebda703bee0209128528b3150a03030fbe4e344fba","./engine/vendor/browser_wasi_shim/dist/fs_opfs.js":"fbfedac5731817063421f69b40af9ed72dc700ac8e6b452461582d804bb2299e","./engine/vendor/browser_wasi_shim/dist/index.js":"7e2fd52ee3f728bb0b1d6e449724e0f13e3d586bb25bde6e02a66366175b5605","./engine/vendor/browser_wasi_shim/dist/strace.js":"ece435d3784d928d02bff4d015b7cb686f8c06de8536ff9f8ebc38a8f403a3be","./engine/vendor/browser_wasi_shim/dist/wasi.js":"70ee1f86ca95ac0783d97e081163905f05f288085647cea9ff9d296308e4944b","./engine/vendor/browser_wasi_shim/dist/wasi_defs.js":"23dd11802b72ce94c1aa60cbe1d645a9cd3b20988e649d528f598c46f30a4701","./engine/wasm-payload.json":"fe7cf51f2960d74daf44086694c5d50bfd9a88dc5babd1cf9eeb005e2ca067fb","./h5-test.js":"1dd1b25036a017a4cf60cf7530b790ca504209bf41a875df23c578cdf62a1103","./icon-180.png":"3db98baf1a561233160a13518961ec9296deb49379582bf718a25ed3339b9455","./icon-192.png":"df63c396f8ac9ddb761acc185d429cdb6d948890b8f7a58146ff5e0f0df36745","./icon-32.png":"6b01508c306a69cd2543a50648aad04f61731641478f0a9d163ef1b716b7e2e8","./icon-512.png":"2b4017385b11e81f2073e43973725bdd91b1a06404ed0378fc5d2b50b9196a0d","./icon.png":"d66d095ac1a16d19c211a03edd0e40c5ce9bc0f68a6d576f57d6cde4bcb4a97e","./index.html":"f1cab83839b2b9ae89bc1dc2bd1ef7466a13a301e507060e3f7c7e126f893eb7","./league-art/1.png":"26cfc9c6735efbd79288abc103fde5b15e00374325f6ad8db0329744921b96bf","./league-art/10.png":"881d5d1d2d18e3673e915755e78644fd6991ef49003ad1b4119f20854809db03","./league-art/2.png":"6a029f52be54d90ee387cdb4ad2ce1d4ea718164e699e6fde22e74da84e11c23","./league-art/3.png":"bc409e57fe6d5cc21780c9507f8df103e42c68379bf5678f05083364c1807c92","./league-art/4.png":"ed5b9d8988ece1c8898c5fa21a592154d5e2381353141240523d28fa2f351d9a","./league-art/5.png":"07d27e317d92b3745baabfc7d3c3a12798521bc8d91d327231f7b458535b4d46","./league-art/6.png":"d3ec991e0d0f8f30d86b1045a5c59f4a9193bd5fe30066b1f0946714f7efeda2","./league-art/7.png":"def3c68c5b9a0bc3484cec0a5a76d51d20d63cb0d3e2ea016a36af67ece4185c","./league-art/8.png":"72f19c5f513a770dccc15b73e7d046553e0accb27ea70d36f10004b1860ae7f1","./league-art/9.png":"207e9ab6de6ee2436009a48446f933dfe2aa7dead3ffa107b576fc88ba23d624","./league-art/mist.png":"75777728eb205ce3b3a17274c8ccc47e756a26be8431b3e54bdf4792d246aa53","./manifest.webmanifest":"c1909f955c011ba399e96bdd55ab0423b8b433d3b7318732ffc60f96e040ba86","./rewarded.js":"dee4de60034094c09d1c42500bdc0df31c0c9109b081921e5ca1a7037e7de30b","./splash.js":"435d8b7d8cf8f648dfccb3546419a0553a0a839936b303ece560e35bfdc3b600","./style.css":"c970a3b7200befb1d2e81ca6a140279b91b60a76e40f294c2086bee5bea949fc","./tutorial.js":"30f75701433e65c3547bb06c3fb0b397fefdd41d81d0b9cd9eb8bd8bb82e805a","./wasm-payload.js":"542276c14f1a64c5b75efee03bbea831c31900608155c0581d1c416dd81fdedf"}
const scope=self.registration.scope
const prefix='sutark-preview-'+scope+'-'
const key=prefix+VERSION
const pathsByURL=new Map(FILES.map(path=>[new URL(path,scope).pathname,path]))
async function verifiedResponse(path){
  // Pages serves a directory index at its trailing-slash URL and redirects
  // index.html to it. The hash still covers the staged index.html bytes.
  const url=path==='./index.html'?scope:new URL(path,scope)
  const request=new Request(url,{cache:'reload',redirect:'error'})
  const response=await fetch(request)
  if(!response.ok)throw Error('Offline asset unavailable')
  const digest=new Uint8Array(await crypto.subtle.digest('SHA-256',await response.clone().arrayBuffer()))
  const actual=Array.from(digest,v=>v.toString(16).padStart(2,'0')).join('')
  if(actual!==CHECKS[path])throw Error('Offline asset version mismatch')
  return response
}
function unavailable(){return new Response('This preview version is unavailable. Reconnect and reopen after the update. Your local save is unchanged.',{status:503,headers:{'Content-Type':'text/plain; charset=utf-8','Cache-Control':'no-store'}})}
async function verifiedAsset(path){
  try{
    const cache=await caches.open(key),url=new URL(path,scope).href
    const cached=await cache.match(url)
    if(cached)return cached
    // A browser may evict one file while this worker still controls a page.
    // Only the exact installed version can refill that entry; a newer deployment
    // is never mixed with the current engine/UI.
    const response=await verifiedResponse(path)
    try{await cache.put(url,response.clone())}catch{/* Verified bytes remain safe if storage is full. */}
    return response
  }catch{return unavailable()}
}
async function navigationResponse(){
  const response=await verifiedAsset('./index.html')
  if(!response.ok)return response
  // Safari rejects a redirected Fetch Response for a navigation request even
  // after a successful follow. Return a fresh response without a URL list,
  // keeping the verified body and exact security headers. The body is already
  // decoded, so transport encoding/length headers must not be propagated.
  const headers=new Headers(response.headers)
  for(const name of ['content-encoding','content-length','transfer-encoding'])headers.delete(name)
  return new Response(response.body,{status:response.status,statusText:response.statusText,headers})
}
self.addEventListener('install', e=>e.waitUntil((async()=>{
  const cache=await caches.open(key)
  try{
    // A new offline shell must be complete before activation. Reload requests
    // bypass the HTTP cache so this release cannot mix old JS and new WASM.
    for(const path of FILES){
      await cache.put(new URL(path,scope).href,await verifiedResponse(path))
    }
  }catch(error){await caches.delete(key);throw error}
})()))
self.addEventListener('activate', e=>e.waitUntil((async()=>{
  for(const cache of await caches.keys())if(cache.startsWith(prefix)&&cache!==key)await caches.delete(cache)
  await self.clients.claim()
})()))
self.addEventListener('fetch', e=>{
  if(e.request.method!=='GET')return
  const url=new URL(e.request.url)
  if(url.origin!==new URL(scope).origin)return
  if(e.request.mode==='navigate'){
    // While this worker is active, navigation and assets use one coherent,
    // complete version. Updates activate after old clients close.
    if(url.pathname===new URL(scope).pathname||url.pathname===new URL('index.html',scope).pathname){
      e.respondWith(navigationResponse())
    }
    return
  }
  const path=pathsByURL.get(url.pathname)
  if(path)e.respondWith(verifiedAsset(path))
})
