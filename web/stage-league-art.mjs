// Copy the exact reviewed native PNGs, not a duplicate web artwork source.
import {mkdir,readFile,writeFile} from 'node:fs/promises'
import {resolve,join} from 'node:path'
import {fileURLToPath,pathToFileURL} from 'node:url'
import {leagueArtFiles} from './league-art-files.mjs'
const native=fileURLToPath(new URL('../ios/PuzzleUniverse/Resources/Assets.xcassets/',import.meta.url))
export async function stageLeagueArt(destination=resolve('dist/league-art')){
  await mkdir(destination,{recursive:true})
  for(const file of leagueArtFiles){
    const name=file==='mist.png'?'Mist':file.slice(0,-4)
    const folder=join(native,'LeagueOrbit'+name+'.imageset')
    const manifest=JSON.parse(await readFile(join(folder,'Contents.json'),'utf8'))
    if(manifest.images?.length!==1||manifest.images[0].filename!=='image.png')throw Error('Invalid native League art manifest '+name)
    const bytes=await readFile(join(folder,'image.png'))
    // Validate native asset format and bound size; sprite PNGs have genuine alpha.
    if(bytes.length<26||bytes.length>2*1024*1024||bytes.subarray(0,8).toString('hex')!=='89504e470d0a1a0a'||bytes[25]!==6)
      throw Error('Invalid League RGBA PNG '+name)
    await writeFile(join(destination,file),bytes)
  }
}
if(process.argv[1]&&pathToFileURL(resolve(process.argv[1])).href===import.meta.url)await stageLeagueArt()
