import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {createHash} from 'node:crypto'
const root=new URL('../',import.meta.url)
const read=path=>readFileSync(new URL(path,root))
const vectors='ios/PentaStellar/Resources/Brand/'
const xc='ios/PentaStellar/Resources/Assets.xcassets/'
const digest=bytes=>createHash('sha256').update(bytes).digest('hex')
const paths=svg=>[...svg.matchAll(/<path\b[^>]*\bd="([^"]+)"/g)].map(m=>m[1])
test('all PentaStellar outlined variants use clean equal outlines, not raster or fonts',()=>{
  for(const kind of ['wordmark','logo']){
    let geometry
    for(const palette of ['dark','light','tinted']){
      const svg=read(vectors+kind+'-'+palette+'.svg').toString()
      assert.match(svg, /aria-label="PentaStellar — Logic Puzzles/)
      assert.doesNotMatch(svg,/<(?:image|text|script|foreignObject)\b|data:image/i)
      const outlines=paths(svg)
      assert.ok(outlines.length>=25)
      if(geometry===undefined)geometry=outlines
      else assert.deepEqual(outlines,geometry,kind+' '+palette)
      const ids=[...svg.matchAll(/\bid="([^"]+)"/g)].map(m=>m[1])
      assert.equal(ids.length,new Set(ids).size)
    }
  }
  for(const kind of ['wordmark','logo'])
    assert.deepEqual(read('site/brand/'+kind+'-dark.svg'),read(vectors+kind+'-dark.svg'))
  const html=read('web/index.html').toString()
  const inline=html.match(/<svg id="startupWord"[\s\S]*?<\/svg>/)?.[0]
  assert.ok(inline)
  assert.deepEqual(paths(inline),paths(read(vectors+'wordmark-dark.svg').toString()))
  assert.match(html,/aria-label="PentaStellar loading"/)
})
test('new native transparent wordmark keeps the original approved constellation and icon bytes',()=>{
  const png=read(xc+'BrandWordmark.imageset/Wordmark.png')
  assert.equal(png.subarray(0,8).toString('hex'),'89504e470d0a1a0a')
  assert.equal(png.readUInt32BE(16),1200)
  assert.equal(png.readUInt32BE(20),629)
  assert.equal(png[25],6)
  const originals={
    'BrandMark.imageset/Mark.png':'54b51d5379ea3ef14df82225ae5c614f70b58b890160a273ec58118f534ff8de',
    'AppIcon.appiconset/AppIcon.png':'c6b0fd1e7f2087d06a652b29566c71f3c12dfcbc30d882642c7236bc0f22354c',
    'AppIcon.appiconset/AppIconDark.png':'d66d095ac1a16d19c211a03edd0e40c5ce9bc0f68a6d576f57d6cde4bcb4a97e',
    'AppIcon.appiconset/AppIconTinted.png':'ef2a9a2d1ca003eb96b20d7b002d515879e58a60896407049d8920f2f703eb5f'
  }
  for(const [path,sha] of Object.entries(originals))assert.equal(digest(read(xc+path)),sha,path)
  for(const [palette,sha] of Object.entries({
    dark:'3dccb39cf4e7ab334cadb372f768e72b6c91575682dab210aaa260102272827f',
    light:'df7c198a3d02a3d875e9ee8d03d5693661ee71ba38e26d61f2d975ddaac1d83a',
    tinted:'38a5795ed6ad670e9e3ca24df93eac64802f45d0ca4b89d1be7134b1ab181337'}))
    assert.equal(digest(read(vectors+'mark-'+palette+'.svg')),sha)
  assert.match(read('ios/PentaStellar/App/BrandLoadingView.swift').toString(),/accessibilityLabel\("PentaStellar — Logic Puzzles"\)/)
})

test('cinematic native layers preserve the exact approved wordmark canvas and stroke order',()=>{
  const parts=[]
  for(const layer of ['Roman','Accents','Descriptor']){
    const svg=read(vectors+'wordmark-layer-'+layer.toLowerCase()+'.svg').toString()
    assert.match(svg,/viewBox="0 0 1200 629"/)
    assert.doesNotMatch(svg,/<(?:image|text|script|foreignObject)\b|data:image/i)
    parts.push(...paths(svg))
    const png=read(xc+'BrandWordmark'+layer+'.imageset/'+layer+'.png')
    assert.equal(png.readUInt32BE(16),1200)
    assert.equal(png.readUInt32BE(20),629)
    assert.equal(png[25],6)
  }
  assert.deepEqual(parts,paths(read(vectors+'wordmark-dark.svg').toString()))
  const native=read('ios/PentaStellar/App/BrandLoadingView.swift').toString()
  assert.match(native,/static let nominalDuration = 2\.60/)
  assert.doesNotMatch(native,/acceleratedDuration|accelerate\(at:/)
  assert.match(native,/motion\?\.pause\(at: now\)/)
  assert.match(native,/guard BrandIntroMotion\.canEnter\(ready: readyConfirmed, introComplete: introCompleted/)
  assert.match(native,/\.onDisappear \{\s*visible = false\s*cancelWake\(\)/)
})

// Axis-aligned SVG segments have degenerate object bounding boxes. A
// fixed user-space gradient matches the approved connected static mark.
test('animated constellation has a paintable gradient for every straight segment and aligns the portrait wordmark',()=>{
  const html=read('web/index.html').toString()
  const mark=html.match(/<svg id="startupMark"[\s\S]*?<\/svg>/)[0]
  assert.match(mark, /id="startup-line" gradientUnits="userSpaceOnUse" x1="240" y1="282" x2="746" y2="737"/)
  const straight=[...mark.matchAll(/<path class="startup-edge"[^>]*d="([^"]+)"[^>]*stroke="url\(#startup-line\)"/g)]
  assert.equal(straight.length,7)
  assert.ok(straight.every(([,path])=>/ [HV] /.test(path)))
  assert.match(mark,/d="M 566 282 Q 678 158 796 191"[^>]*stroke="url\(#startup-comet-line\)"/)
  const css=read('web/style.css').toString()
  assert.match(css,/#startupWord\{position:relative;left:0/)
  const native=read('ios/PentaStellar/App/BrandLoadingView.swift').toString()
  assert.match(native,/lettering\.padding\(\.top, -wordmarkWidth \* 0\.10\)/)
})

test('custom Roman wordmark fits its authored compact crop and five-star sweep',()=>{
  const native=read('ios/PentaStellar/App/BrandLaunchSweep.swift').toString()
  assert.match(native,/CGRect\(x: 58, y: 193, width: 1084, height: 225\)/)
  const roman=read(vectors+'wordmark-layer-roman.svg').toString()
  const accents=read(vectors+'wordmark-layer-accents.svg').toString()
  // Five detached stars plus the independent upper orbital flourish.
  assert.equal(paths(accents).length,6)
  const web=read('web/index.html').toString()
  const group=web.match(/<g id="startupComet">[\s\S]*?<\/g>/)?.[0]
  assert.ok(group)
  assert.equal([...group.matchAll(/data-brand-accent="star"/g)].length,5)
  assert.equal([...group.matchAll(/data-brand-accent="orbit"/g)].length,1)
  assert.ok(paths(roman).length>=10)
  assert.match(read(vectors+'wordmark-layer-descriptor.svg').toString(),/translate\(0 30\)/)
})
