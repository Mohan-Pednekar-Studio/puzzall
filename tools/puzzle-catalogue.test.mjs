import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { checkCatalogue, validateCatalogue,renderCatalogue } from './generate-puzzle-catalogue.mjs'
// Keep player-visible historic order unchanged during the migration. This is
// a test witness, not a second runtime catalogue.
const oldReleased=['sudoku','futoshiki','takuzu','nonogram','latinSquare','magicSquare','maze','pegSolitaire','shapeFit','sowing','queens','mapColouring','knightsTour','storehouseSowing','towerOfHanoi','waterJugs','skyscrapers','kropki','jigsawSudoku','sumCages','cageMath','lightUp','loneNumbers']
const manifest=JSON.parse(readFileSync(new URL('../config/puzzle-catalogue.json',import.meta.url),'utf8'))
const model=readFileSync(new URL('../PuzzallKit/Sources/PuzzallKit/Model.swift',import.meta.url),'utf8')
test('generated Swift uses the exact one product manifest and existing catalog order',()=>{
 const {released,preview}=validateCatalogue(manifest,model)
 assert.deepEqual(released,oldReleased)
 assert.deepEqual(preview,['slidingTiles','mineLogic'])
 assert.equal(checkCatalogue(),renderCatalogue(manifest,model))
 assert.ok(!model.includes('static let releasedKindsV1'))
})
test('unknown, duplicate and missing new kind, removed target or invalid profile fails closed',()=>{
 for(const mutate of [
  x=>x.families.pop(),x=>x.families[0].id='unknown',
  x=>x.families[0].id=x.families[1].id,x=>x.families[0].profile='publicPreview',
  x=>x.targetPlatforms.pop(),x=>x.targetPlatforms[0]=x.targetPlatforms[1],
 ]){
  const bad=structuredClone(manifest);mutate(bad);assert.throws(()=>validateCatalogue(bad,model))
 }
 assert.throws(()=>validateCatalogue(manifest,model.replace('    case mineLogic','    case mineLogic\n    case newKind')))
})

test('new internal web solo starts and exact replay use shared qualification before any charge',()=>{
 const source=readFileSync(new URL('../web/Sources/PuzzallWeb/main.swift',import.meta.url),'utf8')
 const start=source.slice(source.indexOf('if c.type == "start"'),source.indexOf('guard var session = state.session',source.indexOf('if c.type == "start"')))
 assert.match(start,/#if PUZZALL_INTERNAL_PUZZLES\s+\/\/[\s\S]*?guard let puzzle = SoloLevels\.generate\([\s\S]*?else \{\s*return reply\(/)
 assert.match(start,/#else\s+let puzzle = PuzzleGenerator\.generate\([\s\S]*?#endif/)
 assert.ok(start.indexOf('guard let puzzle = SoloLevels.generate')<start.indexOf('let cost = AccessPolicy'))
 assert.ok(start.indexOf('guard let puzzle = SoloLevels.generate')<start.indexOf('spending(cost'))
 assert.ok(start.indexOf('guard let puzzle = SoloLevels.generate')<start.indexOf('state.attempted.insert'))
 const valid=source.slice(source.indexOf('func validSoloSession'),source.indexOf('@JS func sudokuCommand'))
 assert.match(valid,/#if PUZZALL_INTERNAL_PUZZLES\s+\/\/[\s\S]*?if p\.calibratedRecipe != nil \{\s*guard let replay = CalibratedPuzzleGenerator\.replay\([\s\S]*?else \{ return false \}/)
 assert.match(valid,/reference = replay\s+\} else \{\s*reference = PuzzleGenerator\.generate\(/)
 assert.match(valid,/#else\s+reference = PuzzleGenerator\.generate\([\s\S]*?#endif\s+\}\s+guard reference == p else \{ return false \}/)
})
