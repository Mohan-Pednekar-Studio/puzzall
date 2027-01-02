import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
test('one released and internal manifest, separate compile-gated product routes',()=>{
 const manifest=JSON.parse(read('config/puzzle-catalogue.json'));
 const id=manifest.families.filter(x=>x.profile==='internalPreview').map(x=>x.id);
 assert.deepEqual(id,['slidingTiles','mineLogic']);
 const app=read('ios/PuzzallWindowed/PuzzallWindowedApp.swift'),store=read('ios/PuzzallPublic/PublicSoloStore.swift'),tv=read('ios/PuzzallTV/TVPracticeCatalogue.swift'),watch=read('ios/PuzzallWatch/PuzzallWatchApp.swift');
 assert.match(app,/#if PUZZALL_DEV_MODE[\s\S]*internalPreview:true[\s\S]*#else[\s\S]*PublicSoloStore\(windowedPractice:true\)/);
 assert.match(store,/preview=windowedPractice && internalPreview/);
 assert.match(store,/puzzall.windowed.internal-practice.v1/);
 assert.match(tv,/#if PUZZALL_DEV_MODE\s*true\s*#else\s*false/);
 assert.match(tv,/internalPreview \? PuzzleKind\.internalSoloKindsV1/);
 assert.match(watch,/TinyPuzzle\.legacyCases\.contains\(state.type\)/);
 assert.match(watch,/WatchQualifiedPractice\.families\(internalPreview:WatchPracticeAccess\.internalPreview\)/);
 const full=read('ios/project.yml'),publicSpec=read('ios/project-public.yml');
 assert.match(full,/PUZZALL_DEV_MODE: "NO"/);
 assert.doesNotMatch(publicSpec,/PUZZALL_DEV_MODE_CONDITION_YES|INTERNAL_PUZZLE_PREVIEWS/);
 const gradle=read('android/app/build.gradle.kts'),main=read('android/app/src/main/java/com/mohanpednekar/puzzall/MainActivity.java'),move=read('android/app/src/main/java/com/mohanpednekar/puzzall/MovePracticeActivity.java');
 assert.match(gradle,/buildConfigField\("boolean", "INTERNAL_PUZZLE_PREVIEWS", "false"\)/);
 assert.match(gradle,/getByName\("debug"\) \{ buildConfigField\("boolean", "INTERNAL_PUZZLE_PREVIEWS", "true"\)/);
 assert.match(main,/if\(BuildConfig.INTERNAL_PUZZLE_PREVIEWS\)/);
 assert.match(main,/next==NumericPracticeFamily\.MINE&&!BuildConfig.INTERNAL_PUZZLE_PREVIEWS/);
 assert.match(move,/isAdmitted\(next.wire,BuildConfig.INTERNAL_PUZZLE_PREVIEWS\)/);
});
test('native Watch and TV reuse the same actual preview artwork and input engine',()=>{
 const face=read('ios/Puzzall/Views/Boards/MineLogicBoard.swift'),watch=read('ios/PuzzallWatch/PuzzallWatchApp.swift'),tv=read('ios/PuzzallTV/TVBoard.swift'),move=read('ios/PuzzallWatch/TinyMoveBoard.swift'),play=read('ios/PuzzallTV/TVPlayScreen.swift'),spec=read('ios/project.yml');
 assert.match(face,/struct MineCellArtwork/);assert.match(watch,/MineCellArtwork\(clue:display.layout\[index\]/);
 assert.match(tv,/MineCellArtwork\(clue:puzzle.layout\?/);
 assert.match(move,/case \.slidingTiles: sliding/);assert.match(move,/enabled:selectable\(i\)/);
 assert.match(watch,/case \.sowing, \.storehouse, \.sliding:/);
 assert.match(play,/kind == \.slidingTiles/);
 assert.ok(spec.split('Puzzall/Views/Boards/MineLogicBoard.swift').length>=3);
});

test('Watch must retain explicit existing Sliding Tiles clearance exclusion',()=>{
 const gate=read('PuzzallKit/Sources/PuzzallKit/WatchQualifiedPractice.swift'),tv=read('ios/PuzzallTV/TVPracticeCatalogue.swift');
 assert.match(read('docs/puzzle-clearance.md'),/no Daily, World, Journey, friend, Watch or ranked distribution/);
 assert.match(gate,/surface:Surface = \.watch/);
 assert.match(gate,/surface == \.watch && \$0 == \.sliding/);
 assert.match(tv,/internalPreview:internalPreview,surface:\.television/);
});
