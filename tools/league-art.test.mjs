import {test} from 'node:test'
import assert from 'node:assert/strict'
import {mkdtemp,readFile,rm,readdir} from 'node:fs/promises'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {fileURLToPath} from 'node:url'
import {stageLeagueArt} from '../web/stage-league-art.mjs'
import {leagueArtFiles} from '../web/league-art-files.mjs'
test('League sprites stage exact native RGBA PNG bytes, all ten stable ids plus atmosphere',async t=>{
  const destination=await mkdtemp(join(tmpdir(),'league-art-'))
  t.after(()=>rm(destination,{recursive:true,force:true}))
  await stageLeagueArt(destination)
  assert.deepEqual((await readdir(destination)).sort(),[...leagueArtFiles].sort())
  let total=0
  for(const file of leagueArtFiles){
    const bytes=await readFile(join(destination,file))
    const name=file==='mist.png'?'Mist':file.slice(0,-4)
    const source=fileURLToPath(new URL('../ios/PuzzleUniverse/Resources/Assets.xcassets/LeagueOrbit'+name+'.imageset/image.png',import.meta.url))
    assert.deepEqual(bytes,await readFile(source))
    assert.equal(bytes[25],6,'RGBA alpha channel')
    const w=bytes.readUInt32BE(16),h=bytes.readUInt32BE(20)
    assert.ok(w>0&&h>0&&w<=1200&&h<=1200)
    if(file!=='mist.png')assert.equal(w,h,'sprite square preserves the true perspective diameter')
    total+=bytes.length
  }
  assert.ok(total<3*1024*1024,'budget for all original art')
})
