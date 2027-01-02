import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=file=>readFileSync(new URL('../'+file,import.meta.url),'utf8');
test('TV routes derive qualified levels from the shared product catalogue and engine',()=>{
 const catalog=read('ios/PuzzallTV/TVPracticeCatalogue.swift'),root=read('ios/PuzzallTV/PuzzallTVApp.swift');
 assert.match(catalog,/PuzzleKind\.releasedKindsV1\.filter/);
 assert.match(catalog,/CalibratedPuzzleGenerator\.availableDifficulties\(for: kind\)/);
 assert.match(root,/ForEach\(TVCatalogue\.levels\(for: selection\)\)/);
 assert.match(root,/CalibratedPuzzleGenerator\.generate\(kind:kind,difficulty:chosenLevel,seed:seed\)/);
 assert.doesNotMatch(root,/PuzzleGenerator\.random/);
 assert.match(root,/Task\.detached\(priority:\.userInitiated\)/);
 assert.match(root,/generationID==id/);
 assert.match(root,/Your previous puzzle is unchanged/);
 assert.match(root,/PuzzleValidator\.validate\(session\.puzzle\)\.isValid/);
 assert.match(root,/Replace unfinished puzzle/);
 assert.match(root,/LazyVGrid/);
});
test('TV mark boards retain visible controls and describe actual shared clues, lighting and conflicts',()=>{
 const board=read('ios/PuzzallTV/TVBoard.swift'),play=read('ios/PuzzallTV/TVPlayScreen.swift');
 for(const kind of ['takuzu','nonogram','queens','lightUp','loneNumbers'])assert.ok(board.includes('case .'+kind+':'));
 assert.match(board,/Rules\.litCells\(in:puzzle,entries:session\.entries\)/);
 assert.match(board,/session\.conflicts/);
 assert.match(board,/Button \{ press\(index\) \}/);
 assert.match(board,/accessibilityLabel\(spoken/);
 assert.match(board,/row clues/);assert.match(board,/wall clue/);assert.match(board,/printed number/);
 assert.match(play,/next\.cycle\(cell, order: \[nil, 1, 0\]\)/);
 assert.match(play,/next\.set\(cell, to:/);
 assert.match(play,/ScrollView \{ keypad \}/);
 assert.match(play,/Line total/);
});

test('six additional TV numeric families literally reuse the existing shared UI with normal remote buttons',()=>{
 const catalog=read('ios/PuzzallTV/TVPracticeCatalogue.swift'),play=read('ios/PuzzallTV/TVPlayScreen.swift'),board=read('ios/Puzzall/Views/Boards/NumberGridBoard.swift'),project=read('ios/project.yml');
 for(const kind of ['futoshiki','skyscrapers','kropki','jigsawSudoku','sumCages','cageMath'])assert.ok(catalog.includes('.'+kind));
 assert.match(play,/TVCatalogue\.usesSharedNumberBoard\(kind\)[\s\S]*NumberGridBoard\(session:session,selected:nil,conflicts:session\.conflicts,highlightPeers:false,onTap:press\)/);
 assert.match(board,/#if os\(tvOS\)\s*Button \{ onTap\(i\) \}/);
 assert.match(board,/\.buttonStyle\(TVCellStyle\(\)\)/);
 assert.match(board,/\.accessibilityLabel\(NumberGridAccessibility\.label/);
 assert.match(board,/#if !os\(tvOS\)\s*\.gesture\(/);
 assert.match(project,/PuzzallTV\n\s+- path: Puzzall\/Views\/Boards\/NumberGridBoard\.swift/);
});

test('five released move families use the Watch board and actual shared legal move/session reducer',()=>{
 const catalog=read('ios/PuzzallTV/TVPracticeCatalogue.swift'),play=read('ios/PuzzallTV/TVPlayScreen.swift'),root=read('ios/PuzzallTV/PuzzallTVApp.swift'),board=read('ios/PuzzallWatch/TinyMoveBoard.swift'),project=read('ios/project.yml');
 for(const kind of ['pegSolitaire','sowing','storehouseSowing','towerOfHanoi','waterJugs'])assert.ok(catalog.includes('.'+kind));
 assert.match(play,/kind\.isMoveBased\s*\{\s*TinyMoveBoard/);
 assert.match(play,/let legal=session\.legalMoves/);
 assert.match(play,/guard let action,next\.make\(action\)/);
 assert.match(board,/#if os\(tvOS\)\s*\.buttonStyle\(TVCellStyle\(\)\)/);
 assert.match(project,/PuzzallWatch\/TinyMoveBoard\.swift/);
 assert.match(root,/TVCatalogue\.validSpecialSession\(session\)/);
 assert.match(catalog,/WatchQualifiedPractice\.valid\(session,type:type,internalPreview:internalPreview,surface:\.television\)/);
 assert.match(root,/Saved puzzle could not open\. It has not been replaced/);
});

test('TV renderer registry must admit the entire released product catalogue',()=>{
 const manifest=JSON.parse(read('config/puzzle-catalogue.json')), source=read('ios/PuzzallTV/TVPracticeCatalogue.swift'),sw=read('ios/PuzzallWatch/TinyMazeBoard.swift'),play=read('ios/PuzzallTV/TVPlayScreen.swift'),tv=read('ios/PuzzallTV/TVSpatialBoard.swift');
 const admitted=source.match(/switch \$0 \{([\s\S]*?)default: false/)[1];
 const kinds=[...admitted.matchAll(/\.([A-Za-z][A-Za-z0-9]*)/g)].map(x=>x[1]);
 assert.deepEqual(kinds.sort(),manifest.families.filter(x=>x.profile==='released').map(x=>x.id).sort());
 assert.match(play,/TinyShapeBoard\(session:session/);assert.match(play,/next\.setRegion/);
 assert.match(play,/next\.removeMaze\(edge\).*next\.drawMaze/);
 assert.match(tv,/TinyMazeArtwork\(session:session/);assert.match(sw,/struct TinyMazeArtwork/);
 assert.match(tv,/\.focused\(\$focused,equals:i\)/);
 assert.match(tv,/MazePath\.isOpen/);
});

test('TV maze keeps its compiler boundary and visible remote interaction intact',()=>{
 const tv=read('ios/PuzzallTV/TVSpatialBoard.swift').split('struct TVMazeBoard:View')[1];
 assert.match(tv,/private func selectCell\(_ i:Int\)/);
 assert.match(tv,/MazePath\.isOpen\(MazeEdge\(from,i\),in:session\.puzzle\)/);
 assert.match(tv,/edit\(MazeEdge\(from,i\)\);selected=i/);
 assert.match(tv,/else \{selected=selected==i \? nil:i\}/);
 assert.match(tv,/private func cellArtwork\(_ i:Int\)->some View/);
 assert.match(tv,/private func cellButton\(_ i:Int\)->some View/);
 assert.match(tv,/let tracedNeighbours = neighbours\.filter \{ session\.mazeEdges\.contains\(MazeEdge\(i,\$0\)\) \}/);
 assert.match(tv,/return Button \{ selectCell\(i\) \} label: \{ cellArtwork\(i\) \}/);
 assert.match(tv,/\.focused\(\$focused,equals:i\)\s*\.disabled\(session\.completed\)\s*\.position\(x:x,y:y\)\s*\.accessibilityLabel\(label\)\s*\.accessibilityValue\(value\)/);
 assert.match(tv,/ForEach\(0\.\.<session\.puzzle\.cellCount,id:\\\.self\)\{i in\s*cellButton\(i\)\s*\}/);
 assert.match(tv,/onChange\(of:session\.puzzle\.id\)\{_,_ in selected=nil\}/);
});
