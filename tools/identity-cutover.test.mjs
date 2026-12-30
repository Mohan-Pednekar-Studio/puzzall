import test from 'node:test'
import assert from 'node:assert/strict'
import {readFileSync} from 'node:fs'
import {spawnSync} from 'node:child_process'
const read = path => readFileSync(new URL('../'+path, import.meta.url),'utf8')
const oldBrand = ['Logi','verse'].join('')
const priorBrands = [oldBrand,['Logi','cosm'].join(''),['Su','tark'].join(''),['Penta','Stellar'].join('')]
const priorBundles = priorBrands.map(name=>'com.mohanpednekar.'+name.toLowerCase())
const bundle = 'com.mohanpednekar.puzzall'
const appIdentity = JSON.parse(read('tools/app-identity.json'))
const parse = path => JSON.parse(read(path))
test('fresh phone, Watch, widgets, link and hosted PWA identities are consistent',()=>{
  const project=read('ios/project.yml'), manifest=parse('web/manifest.webmanifest')
  assert.match(project,/^name: Puzzall$/m)
  assert.match(project,/PUZZALL_BUNDLE_ID: com\.mohanpednekar\.puzzall/)
  for(const target of ['Puzzall','PuzzallWatch','PuzzallWidgets','PuzzallMessages','PuzzallTests','PuzzallUITests','PuzzallWatchUITests'])
    assert.match(project,new RegExp('^  '+target+':$','m'))
  assert.match(project,/CFBundleDisplayName: Puzzall/);
  assert.match(project,/CFBundleURLSchemes: \[puzzall\]/)
  assert.match(project,/\$\(PUZZALL_BUNDLE_ID\)\.watchkitapp/)
  assert.match(project,/\$\(PUZZALL_BUNDLE_ID\)\.widgets/)
  assert.match(project,/\$\(PUZZALL_BUNDLE_ID\)\.messages/)
  for(const prior of priorBrands)assert.doesNotMatch(project,new RegExp(prior,'i'))
  assert.equal(manifest.name,'Puzzall: Logic Puzzles')
  assert.equal(manifest.short_name,'Puzzall')
  for(const field of ['id','scope','start_url'])assert.equal(manifest[field],'./')
})
test('fresh storefront and Game Center catalogs do not target prior app',()=>{
  const products=parse('tools/store-products.json')
  for(const item of [...products.purchases,...products.subscriptions])assert.ok(item.productId.startsWith(bundle+'.'))
  const gamecenter=parse('PuzzleCore/Sources/PuzzleCore/Resources/gamecenter.json')
  for(const items of Object.values(gamecenter))for(const item of items)assert.ok(item.id.startsWith('puzzall.'),item.id)
  for(const script of ['store-setup','game-center-setup'])for(const oldBundle of priorBundles){
    const result=spawnSync(process.execPath,[new URL('../tools/'+script+'.mjs',import.meta.url).pathname],{
      env:{PATH:process.env.PATH,BUNDLE_ID:oldBundle},encoding:'utf8'
    })
    assert.notEqual(result.status,0)
    assert.match(result.stderr,/Refusing a different app identity/)
  }
})
test('new release and native entrypoints fail closed before external cutover',()=>{
  for(const name of ['testflight','native-validation','swift-review','screenshots']){
    const workflow=read('.github/workflows/'+name+'.yml')
    assert.ok(workflow.includes('case "$GITHUB_REPOSITORY" in mohanpednekar/puzzall|Mohan-Pednekar-Studio/puzzall) ;; *) exit 1 ;; esac'))
    assert.ok(workflow.includes('test "$GITHUB_REPOSITORY_ID" = \'1504612837\''))
    assert.match(workflow,/actions\/mac-admission@9b568cce8d3dbc5af970f83313abdb6c00933f05/)
    if(['testflight','native-validation'].includes(name)){
      assert.match(workflow,/test "\$APP_BUNDLE" = com\.mohanpednekar\.puzzall[\s\S]*test "\$DEV_GROUP" = 'Puzzall Dev'/)
      assert.match(workflow,/jq -e [^\n]+appStoreConnectId[^\n]+tools\/app-identity\.json/)
    }
  }
  const identity="(github.repository == 'mohanpednekar/puzzall' || github.repository == 'Mohan-Pednekar-Studio/puzzall') && github.repository_id == '1504612837'"
  for(const name of ['testflight-bootstrap','web-preview','store-setup','game-center-setup','xcode-cloud-discovery'])assert.ok(read('.github/workflows/'+name+'.yml').includes(identity),name)
  assert.ok(read('.github/workflows/web-preview.yml').includes(identity+" && vars.PUZZALL_PUBLIC_WEB_READY == 'true'"))
  assert.match(read('tools/publish-web-branch.sh'),/^branch=puzzall-web-public$/m)
  for(const page of ['site/index.html','site/ios/index.html','site/watch/index.html','site/README.md']){
    const source=read(page)
    assert.doesNotMatch(source,/testflight\.apple\.com\/join\//)
    for(const match of source.matchAll(/apps\.apple\.com\/app\/id(\d+)/g))assert.equal(match[1],appIdentity.appStoreConnectId)
    for(const prior of priorBrands)assert.doesNotMatch(source,new RegExp(prior,'i'))
  }
})

test('fresh Apple record is the exact verified ID and never a historical record',()=>{assert.equal(appIdentity.bundleId,bundle);assert.equal(appIdentity.displayName,'Puzzall');assert.equal(appIdentity.appStoreConnectId,'6854122195');assert.ok(!appIdentity.historicalAppStoreConnectIds.includes(appIdentity.appStoreConnectId))})

test('Studio transfer preserves the original maintainer-only auto-merge author',()=>{
  const workflow=read('.github/workflows/auto-merge.yml')
  assert.match(workflow,/^      authors: mohanpednekar(?:\s+#.*)?$/m)
  assert.equal(workflow.match(/^      authors:/gm).length,1)
  assert.match(workflow,/^      ci-workflows: CI$/m)
  assert.match(workflow,/^      merge-method: squash$/m)
})
