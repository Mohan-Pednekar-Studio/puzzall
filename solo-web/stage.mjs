import {readFile,writeFile,copyFile,mkdir,readdir,lstat} from 'node:fs/promises'
import {createHash} from 'node:crypto'
import {join} from 'node:path'
const profile=JSON.parse(await readFile('../release-features.json','utf8'))
const expected=['soloFreePlay','calibratedDifficulty','localProgress','rules','undo','notes','restart']
if(profile.schema!==1||profile.game!=='puzzall'||profile.publicRelease?.profile!=='solo-v1'||profile.publicRelease?.catalogue!=='releasedKindsV1'||JSON.stringify(profile.publicRelease?.enabled)!==JSON.stringify(expected)||!profile.publicRelease?.platforms.includes('web')||profile.internalDev?.overrideIndependentSafetyGates!==false)throw Error('Public release profile changed; review exact bridge and native parity before building')
await mkdir('dist',{recursive:true})
for(const file of ['index.html','app.js','solo.css'])await copyFile(file,join('dist',file))
for(const file of ['boards.js','wasm-payload.js'])await copyFile('../web/'+file,'dist/'+file)
await copyFile('../site/brand/wordmark-dark.svg','dist/wordmark-dark.svg')
await copyFile('../web/brand/app-icon-dark-32.png','dist/icon-32.png')
await copyFile('../web/brand/Montserrat-OFL.txt','dist/brand-license.txt')
const css=await readFile('../web/style.css','utf8')
// Exact shared renderer rules; fail closed if the source layout changes unexpectedly.
const first=css.split('\n')
if(!first[0].startsWith(':root')||!first[2].startsWith(':is(#board,#tutorialBoard)')||![4,5,6,26,27,28,29].every(i=>first[i]?.startsWith(':is(#board,#tutorialBoard)')))throw Error('Board CSS changed; update approved shared selection')
const lines=[first[0],first[2],first[4],first[5],first[6],first[26],first[27],first[28],first[29]].filter(Boolean)
if(lines.some(line=>line.includes('url(')))throw Error('Unexpected external/shared board asset')
await writeFile('dist/board.css',lines.join('\n')+'\n[hidden]{display:none!important}\n')
const html=await readFile('dist/index.html','utf8'),block=html.split('<script type="importmap">')[1]?.split('</script>')[0]
if(!block||html.match(/<script\b/g)?.length!==2)throw Error('Unexpected script inventory')
const hash=createHash('sha256').update(block).digest('base64')
await copyFile('../release-features.json','dist/release-features.json')
await mkdir('site',{recursive:true})
await writeFile('site/_headers',`/web/*\n  Content-Security-Policy: default-src 'none'; script-src 'self' 'wasm-unsafe-eval' 'sha256-${hash}'; style-src 'self'; connect-src 'self'; img-src 'self' data:; frame-ancestors 'none'; base-uri 'none'; object-src 'none'; form-action 'none'\n  X-Content-Type-Options: nosniff\n  Referrer-Policy: no-referrer\n  Permissions-Policy: camera=(), microphone=(), geolocation=(), payment=()\n  Cache-Control: no-cache, no-transform\n`)
