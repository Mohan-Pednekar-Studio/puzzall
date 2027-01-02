import {test,expect} from '@playwright/test'
import {createHash} from 'node:crypto'
import {readFileSync} from 'node:fs'
import {gunzipSync} from 'node:zlib'
import {leagueArtPaths} from './league-art-files.mjs'

test('exact nested /web/ runtime respects production CSP, installs and preserves a real solve edit offline',async({page,context})=>{
  const foreign=[],errors=[]
  page.on('request',request=>{const url=new URL(request.url());if(!['http://127.0.0.1:4173','null'].includes(url.origin))foreign.push(url.origin)})
  page.on('pageerror',error=>errors.push(error.message))
  page.on('console',message=>{if(message.type()==='error'&&/content.security.policy|refused to (load|execute|connect)|violates.*directive/i.test(message.text()))errors.push({message:message.text(),location:message.location()})})
  // The real host redirects the explicit index.html to the canonical launch URL.
  for(const path of ['/web','/web/index.html']){
    const redirect=await page.request.get(path,{maxRedirects:0})
    expect(redirect.status()).toBe(308)
    expect(redirect.headers().location).toBe('/web/')
  }
  const response=await page.goto('/web/?seed=42')
  expect(response.status()).toBe(200)
  expect(response.headers()['cache-control']).toContain('no-transform')
  const csp=response.headers()['content-security-policy']
  expect(csp).toContain("default-src 'none'")
  expect(csp).toContain("script-src 'self' 'wasm-unsafe-eval'")
  expect(csp).toContain("connect-src 'self'")
  expect(csp).not.toContain("'unsafe-eval'")
  expect(csp).not.toContain('google')
  await expect(page.getByRole('button',{name:'Atlas',exact:true})).toBeEnabled({timeout:60000})
  await page.getByRole('button',{name:'Atlas',exact:true}).click()
  await expect(page.getByRole('button',{name:/^All \d+ puzzles$/})).toBeEnabled()
  const manifestResponse=await page.request.get('/web/manifest.webmanifest')
  expect(manifestResponse.ok()).toBe(true)
  const manifest=await manifestResponse.json()
  expect(manifest.display).toBe('standalone')
  expect(manifest.name).toBe('Puzzall: Logic Puzzles')
  expect(manifest.short_name).toBe('Puzzall')
  for(const size of [192,512,1024]){
    const icon=manifest.icons.find(i=>i.sizes===size+'x'+size)
    expect(icon).toBeTruthy()
    const png=await page.request.get(new URL(icon.src,manifestResponse.url()).href)
    expect(png.ok()).toBe(true)
    const bytes=await png.body()
    expect(bytes.readUInt32BE(16)).toBe(size);expect(bytes.readUInt32BE(20)).toBe(size)
    expect(bytes.equals(readFileSync(new URL('./brand/app-icon-dark-'+size+'.png',import.meta.url)))).toBe(true)
  }
  const favicon=await page.request.get('/web/icon-32.png')
  expect(favicon.ok()).toBe(true)
  expect((await favicon.body()).equals(readFileSync(new URL('./brand/app-icon-dark-32.png',import.meta.url)))).toBe(true)
  const touch=await page.request.get('/web/icon-180.png')
  expect(touch.ok()).toBe(true)
  const touchBytes=await touch.body()
  expect(touchBytes.readUInt32BE(16)).toBe(180);expect(touchBytes.readUInt32BE(20)).toBe(180)
  expect(new URL(manifest.start_url,manifestResponse.url()).pathname).toBe('/web/')
  const scope=await page.evaluate(async()=>{const registration=await navigator.serviceWorker.getRegistration();return registration?.scope??null})
  if(scope)expect(new URL(scope).pathname).toBe('/web/')
  await expect.poll(()=>page.evaluate(()=>navigator.serviceWorker.controller?.scriptURL??''),{timeout:60000}).toContain('/web/service-worker.js')
  // The worker must cache the verified index under its stable inventory key,
  // but fetch it without a redirected response or mismatched URL metadata.
  const cachedIndex=await page.evaluate(async()=>{
    const registration=await navigator.serviceWorker.getRegistration()
    const prefix='puzzall-preview-'+registration.scope+'-'
    const keys=(await caches.keys()).filter(key=>key.startsWith(prefix))
    if(keys.length!==1)return null
    const response=await (await caches.open(keys[0])).match(new URL('index.html',registration.scope).href)
    return response?{redirected:response.redirected,url:response.url,csp:response.headers.get('content-security-policy')}:null
  })
  expect(cachedIndex).toEqual({redirected:false,url:'http://127.0.0.1:4173/web/',csp})
  const payloadResponse=await page.request.get('/web/engine/wasm-payload.json')
  expect(payloadResponse.ok()).toBe(true)
  const payload=await payloadResponse.json(),parts=[]
  expect(payload.encoding).toBe('gzip')
  for(const part of payload.parts){
    const response=await page.request.get(new URL(part.file,payloadResponse.url()).href)
    expect(response.ok()).toBe(true)
    const bytes=await response.body()
    expect(bytes.length).toBe(part.bytes)
    expect(bytes.length).toBeLessThan(25*1024*1024)
    expect(createHash('sha256').update(bytes).digest('hex')).toBe(part.sha256)
    parts.push(bytes)
  }
  const compressed=Buffer.concat(parts)
  expect(compressed.length).toBe(payload.compressedBytes)
  const raw=gunzipSync(compressed)
  expect(raw.length).toBe(payload.sourceBytes)
  expect(createHash('sha256').update(raw).digest('hex')).toBe(payload.sourceSha256)
  expect(raw.subarray(0,4).toString('hex')).toBe('0061736d')
  const rawResponse=await page.request.get('/web/engine/PuzzallWeb.wasm')
  expect(rawResponse.status()).toBe(404)
  const worker=await page.request.get('/web/service-worker.js')
  expect(worker.ok()).toBe(true)
  const workerSource=await worker.text()
  for(const path of ['./engine/index.js','./engine/wasm-payload.json','./wasm-payload.js','./splash.js','./brand-license.txt','./icon-32.png','./engine/vendor/browser_wasi_shim/dist/index.js','./icon-192.png','./icon-512.png',...leagueArtPaths.map(path=>'./'+path),...payload.parts.map(p=>'./engine/'+p.file)])expect(workerSource).toContain(path)
  expect(workerSource).not.toContain('/test/adapters/')
  expect(workerSource).not.toContain('package.json')
  expect(workerSource).not.toContain('PuzzallWeb.wasm')
  await page.getByRole('button',{name:'Sudoku planet',exact:true}).click()
  await page.getByRole('dialog',{name:'Sudoku',exact:true}).getByRole('button',{name:'Lunar',exact:true}).click()
  await page.getByRole('button',{name:'Got it',exact:true}).click()
  const board=page.getByRole('group',{name:'Sudoku board',exact:true})
  const first=board.getByRole('button',{name:/^Row \d+, column \d+, empty$/}).first()
  const label=await first.getAttribute('aria-label')
  await first.click()
  await page.getByRole('button',{name:'Enter 1',exact:true}).click()
  await expect(page.getByLabel('Photon Core')).toHaveText('9/10')
  // Do not screenshot under strict CSP: WebKit's screenshot instrumentation injects a
  // stylesheet even with caret:'initial'. Keep the actual game free of all violations.
  expect(errors).toEqual([])
  await context.setOffline(true)
  // Like an installed home-screen relaunch, navigate to the manifest start URL.
  // Returning a redirected response here previously broke WebKit/Safari.
  const offlineResponse=await page.goto('/web/')
  expect(offlineResponse.status()).toBe(200)
  expect(offlineResponse.fromServiceWorker()).toBe(true)
  expect(offlineResponse.request().redirectedFrom()).toBeNull()
  expect(offlineResponse.headers()['content-security-policy']).toBe(csp)
  for(const header of ['x-content-type-options','referrer-policy','permissions-policy','cache-control'])
    expect(offlineResponse.headers()[header]).toBe(response.headers()[header])
  await expect(page.getByRole('button',{name:'Resume',exact:true})).toBeEnabled({timeout:60000})
  await page.getByRole('button',{name:'Resume',exact:true}).click()
  await expect(board.getByRole('button',{name:label.replace('empty','1'),exact:true})).toBeVisible()
  await expect(page.getByLabel('Photon Core')).toHaveText('9/10')
  await expect(page.getByRole('button',{name:/^Undo/})).toBeEnabled()
  await page.getByRole('button',{name:/^Undo/}).click()
  await expect(board.getByRole('button',{name:label,exact:true})).toBeVisible()
  await expect(page.getByLabel('Photon Core')).toHaveText('9/10')
  // The actual League screen remains fully illustrated while offline.
  await page.getByRole('button',{name:'Back to puzzles',exact:true}).click()
  await page.getByRole('button',{name:'League practice',exact:true}).click()
  await expect(page.locator('#leagueTiles').getByRole('button')).toHaveCount(10)
  await expect.poll(()=>page.locator('#leagueTiles img').evaluateAll(images=>images.filter(i=>i.complete&&i.naturalWidth>0).length)).toBe(10)
  expect(await page.locator('.league-carousel').evaluate(async e=>{
    const css=getComputedStyle(e,'::before').backgroundImage
    const url=css.slice(4,-1).replace(/^["']|["']$/g,'')
    const image=new Image();image.src=url
    try{await image.decode();return image.naturalWidth>0}catch{return false}
  })).toBe(true)
  expect(foreign).toEqual([])
  expect(errors).toEqual([])
})

test('production CSP rejects an unlisted inline script instead of running it',async({page})=>{
  const response=await page.goto('/web/csp-probe')
  expect(response.status()).toBe(200)
  expect(response.headers()['content-security-policy']).toContain("script-src 'self'")
  await expect(page.locator('#probe')).toHaveText('Not executed')
  await expect(page.getByText('Unexpected execution',{exact:true})).toHaveCount(0)
})

test('corrupted same-size compressed engine bytes fail closed through the actual app',async({page})=>{
  let intercepted=false
  await page.route('**/engine/payload-000.bin',async route=>{
    // Technical integrity fault only, not game state manipulation.
    const original=await route.fetch()
    const bytes=await original.body()
    expect(bytes.length).toBeGreaterThan(0)
    bytes[0]^=1;intercepted=true
    await route.fulfill({response:original,body:bytes})
  })
  await page.goto('/web/')
  await expect(page.locator('#status')).toContainText('Web preview unavailable',{timeout:60000})
  await expect(page.getByRole('button',{name:'Atlas',exact:true})).toBeDisabled()
  await expect(page.locator('#startupSplash')).toBeHidden()
  await expect(page.locator('#clockRow')).toBeHidden()
  await expect(page.locator('#status')).toContainText('This preview version is incomplete')
  await expect(page.getByRole('button',{name:'Retry',exact:true})).toBeEnabled()
  expect(intercepted).toBe(true)
})

test('mobile transport abort recovers on the next verified part fetch',async({page})=>{
  let attempts=0
  await page.route('**/engine/payload-000.bin',async route=>{
    if(++attempts===1)await route.abort('failed')
    else await route.continue()
  })
  await page.goto('/web/')
  await expect(page.getByRole('button',{name:'Atlas',exact:true})).toBeEnabled({timeout:60000})
  await expect(page.locator('#startupSplash')).toBeHidden()
  expect(attempts).toBeGreaterThanOrEqual(2)
})

test('permanent network failure keeps real Retry visible without overlapping the clock',async({page})=>{
  let recover=false,attempts=0
  await page.route('**/engine/payload-000.bin',async route=>{
    if(!recover){attempts++;await route.abort('failed')}
    else await route.continue()
  })
  await page.goto('/web/')
  await expect(page.locator('#status')).toContainText('Web preview unavailable',{timeout:60000})
  await expect(page.locator('#clockRow')).toBeHidden()
  await expect(page.locator('#gameArea')).toBeHidden()
  await expect(page.locator('#status')).toContainText('Check your connection')
  await expect(page.getByRole('button',{name:'Atlas',exact:true})).toBeDisabled()
  await expect(page.getByRole('button',{name:'Retry',exact:true})).toBeEnabled()
  expect(attempts).toBe(3)
  recover=true
  await page.getByRole('button',{name:'Retry',exact:true}).click()
  await expect(page.getByRole('button',{name:'Atlas',exact:true})).toBeEnabled({timeout:60000})
  await expect(page.getByRole('button',{name:'Retry',exact:true})).toBeHidden()
})

test('an injected analytics beacon blocks the upgrade; clean HTML recovers the installed legacy redirected shell and real save',async({page,context})=>{
  test.setTimeout(240000)
  const testCookie={name:'puzzall-test-worker',value:'legacy',url:'http://127.0.0.1:4173'}
  await context.addCookies([testCookie])
  await page.goto('/web/?seed=42')
  await expect(page.getByRole('button',{name:'Atlas',exact:true})).toBeEnabled({timeout:60000})
  await expect.poll(()=>page.evaluate(()=>navigator.serviceWorker.controller?.scriptURL??''),{timeout:60000}).toContain('/web/service-worker.js')
  // Prove the previous installed worker actually cached the 308-followed
  // Response, not a simulated error or a manually edited game save.
  const oldKey=await page.evaluate(async()=>{
    const registration=await navigator.serviceWorker.getRegistration()
    const prefix='puzzall-preview-'+registration.scope+'-'
    const keys=(await caches.keys()).filter(key=>key.startsWith(prefix))
    if(keys.length!==1)return null
    const cached=await (await caches.open(keys[0])).match(new URL('index.html',registration.scope).href)
    return cached?.redirected?keys[0]:null
  })
  expect(oldKey).toBeTruthy()
  await page.getByRole('button',{name:'Atlas',exact:true}).click()
  await page.getByRole('button',{name:'Sudoku planet',exact:true}).click()
  await page.getByRole('dialog',{name:'Sudoku',exact:true}).getByRole('button',{name:'Lunar',exact:true}).click()
  await page.getByRole('button',{name:'Got it',exact:true}).click()
  const first=page.getByRole('group',{name:'Sudoku board'}).getByRole('button',{name:/^Row \d+, column \d+, empty$/}).first()
  const label=await first.getAttribute('aria-label')
  await first.click()
  await page.getByRole('button',{name:'Enter 1',exact:true}).click()
  await expect(page.getByLabel('Photon Core')).toHaveText('9/10')
  const probe=await context.newPage()
  await probe.goto('/upgrade-probe')
  // The actual custom domain injected an analytics beacon into otherwise
  // correct HTML. The new worker must refuse these mismatched bytes, leaving
  // the legacy worker and saved game untouched rather than weakening hashes.
  const clean=await page.request.get('/web/')
  expect(clean.ok()).toBe(true)
  const cleanHash=createHash('sha256').update(await clean.body()).digest('hex')
  const transformCookie={name:'puzzall-test-transform',value:'beacon',url:'http://127.0.0.1:4173'}
  await context.addCookies([{...testCookie,value:'current'},transformCookie])
  const transformed=await page.request.get('/web/')
  expect(transformed.ok()).toBe(true)
  const mutated=await transformed.body()
  expect(mutated.toString()).toContain('static.cloudflareinsights.com/beacon.min.js')
  expect(createHash('sha256').update(mutated).digest('hex')).not.toBe(cleanHash)
  const installationOutcome=await page.evaluate(async()=>{
    const reg=await navigator.serviceWorker.getRegistration()
    const outcome=new Promise(resolve=>{
      const timeout=setTimeout(()=>resolve('timeout'),90000)
      reg.addEventListener('updatefound',()=>{
        const worker=reg.installing
        if(!worker){clearTimeout(timeout);resolve('missing-worker');return}
        const observe=()=>{
          if(['redundant','installed','activated'].includes(worker.state)){
            clearTimeout(timeout);resolve(worker.state)
          }
        }
        worker.addEventListener('statechange',observe);observe()
      },{once:true})
    })
    // The API may reject an unsuccessful install; either way require the
    // actual installing worker's redundant state, not an artificial fault.
    await reg.update().catch(()=>{})
    return outcome
  })
  expect(installationOutcome).toBe('redundant')
  await expect.poll(()=>probe.evaluate(async old=>{
    const reg=await navigator.serviceWorker.getRegistration('/web/')
    const keys=(await caches.keys()).filter(key=>key.startsWith('puzzall-preview-'+reg.scope+'-'))
    return !reg.installing&&!reg.waiting&&keys.length===1&&keys[0]===old
  },oldKey),{timeout:60000}).toBe(true)
  await expect(page.getByLabel('Photon Core')).toHaveText('9/10')
  // Same origin, URL and registration: remove the host transformation and
  // verify the exact original bytes before retrying the normal update.
  await context.addCookies([{...transformCookie,value:'off'}])
  const restored=await page.request.get('/web/')
  expect(createHash('sha256').update(await restored.body()).digest('hex')).toBe(cleanHash)
  await page.evaluate(async()=>{const reg=await navigator.serviceWorker.getRegistration();await reg.update()})
  await expect.poll(()=>page.evaluate(async()=>{const reg=await navigator.serviceWorker.getRegistration();return reg?.waiting?.state??null}),{timeout:90000}).toBe('installed')
  // No skipWaiting, unregister, or site-data clearing: close the old client as
  // a player would, and wait outside the scope for ordinary activation.
  await page.close()
  await expect.poll(()=>probe.evaluate(async old=>{
    const registration=await navigator.serviceWorker.getRegistration('/web/')
    if(!registration||registration.waiting||registration.active?.state!=='activated')return false
    const keys=(await caches.keys()).filter(key=>key.startsWith('puzzall-preview-'+registration.scope+'-'))
    if(keys.length!==1||keys[0]===old)return false
    const cached=await (await caches.open(keys[0])).match(new URL('index.html',registration.scope).href)
    return cached?.redirected===false
  },oldKey),{timeout:90000}).toBe(true)
  // Reopen via the installed start URL; an offline launch establishes that
  // the fixed worker, not the network alone, has recovered the old save.
  await context.setOffline(true)
  const response=await probe.goto('/web/')
  expect(response.status()).toBe(200)
  expect(response.request().redirectedFrom()).toBeNull()
  await expect(probe.getByRole('button',{name:'Resume',exact:true})).toBeEnabled({timeout:60000})
  await probe.getByRole('button',{name:'Resume',exact:true}).click()
  await expect(probe.getByRole('group',{name:'Sudoku board'}).getByRole('button',{name:label.replace('empty','1'),exact:true})).toBeVisible()
  await expect(probe.getByLabel('Photon Core')).toHaveText('9/10')
})
