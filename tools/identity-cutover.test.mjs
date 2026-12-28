import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {spawnSync} from 'node:child_process'
const read = path => readFileSync(new URL('../'+path, import.meta.url),'utf8')
const oldBrand = ['Logi','verse'].join('')
const priorBrands = [oldBrand,['Logi','cosm'].join('')]
const priorBundles = priorBrands.map(name=>'com.mohanpednekar.'+name.toLowerCase())
const bundle = 'com.mohanpednekar.sutark'
const parse = path => JSON.parse(read(path))
test('fresh phone, Watch, widgets, link and hosted PWA identities are consistent',()=>{
  const project=read('ios/project.yml'), manifest=parse('web/manifest.webmanifest')
  assert.match(project,/^name: Sutark$/m)
  assert.match(project,/SUTARK_BUNDLE_ID: com\.mohanpednekar\.sutark/)
  for(const target of ['Sutark','SutarkWatch','SutarkWidgets','SutarkTests','SutarkUITests','SutarkWatchUITests'])
    assert.match(project,new RegExp('^  '+target+':$','m'))
  assert.match(project,/CFBundleDisplayName: SuTark/);
  assert.match(project,/CFBundleURLSchemes: \[sutark\]/)
  assert.match(project,/\$\(SUTARK_BUNDLE_ID\)\.watchkitapp/)
  assert.match(project,/\$\(SUTARK_BUNDLE_ID\)\.widgets/)
  for(const prior of priorBrands)assert.doesNotMatch(project,new RegExp(prior,'i'))
  assert.equal(manifest.name,'SuTark: Logic Puzzles')
  assert.equal(manifest.short_name,'SuTark')
  for(const field of ['id','scope','start_url'])assert.equal(manifest[field],'./')
})
test('fresh storefront and Game Center catalogs do not target prior app',()=>{
  const products=parse('tools/store-products.json')
  for(const item of [...products.purchases,...products.subscriptions])assert.ok(item.productId.startsWith(bundle+'.'))
  const gamecenter=parse('PuzzleCore/Sources/PuzzleCore/Resources/gamecenter.json')
  for(const items of Object.values(gamecenter))for(const item of items)assert.ok(item.id.startsWith('sutark.'),item.id)
  for(const script of ['store-setup','game-center-setup'])for(const oldBundle of priorBundles){
    const result=spawnSync(process.execPath,[new URL('../tools/'+script+'.mjs',import.meta.url).pathname],{
      env:{PATH:process.env.PATH,BUNDLE_ID:oldBundle},encoding:'utf8'
    })
    assert.notEqual(result.status,0)
    assert.match(result.stderr,/Refusing a different app identity/)
  }
})
test('new release and native entrypoints fail closed before external cutover',()=>{
  for(const name of ['testflight','native-validation']){
    const workflow=read('.github/workflows/'+name+'.yml')
    assert.match(workflow,/test "\$GITHUB_REPOSITORY" = mohanpednekar\/sutark[\s\S]*test "\$APP_BUNDLE" = com\.mohanpednekar\.sutark[\s\S]*test "\$DEV_GROUP" = 'Sutark Dev'[\s\S]*actions\/mac-admission@c0d77a668d6353e35ab4d1fc9d43cda1a06c0b56/)
  }
  assert.match(read('.github/workflows/web-preview.yml'),/github\.repository == 'mohanpednekar\/sutark' && vars\.SUTARK_PUBLIC_WEB_READY == 'true'/)
  assert.match(read('tools/publish-web-branch.sh'),/^branch=sutark-web-public$/m)
  for(const page of ['site/index.html','site/ios/index.html','site/watch/index.html','site/README.md']){
    const source=read(page)
    assert.doesNotMatch(source,/testflight\.apple\.com\/join\//)
    for(const match of source.matchAll(/apps\.apple\.com\/app\/id(\d+)/g))assert.equal(match[1],'6853097681')
    for(const prior of priorBrands)assert.doesNotMatch(source,new RegExp(prior,'i'))
  }
})
