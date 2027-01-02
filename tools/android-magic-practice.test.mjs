import test from 'node:test';
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
const read=p=>readFileSync(new URL('../'+p,import.meta.url),'utf8');
const src='android/app/src/main/java/com/mohanpednekar/puzzall/';
test('Puzzall Android has a separate simple launcher and no providers or permissions',()=>{
  const manifest=read('android/app/src/main/AndroidManifest.xml'),gradle=read('android/app/build.gradle.kts');
  assert.match(manifest,/android:allowBackup="false"/);assert.match(manifest,/android:name="\.MainActivity" android:exported="true"/);
  assert.equal((manifest.match(/<activity /g)||[]).length,3);
  assert.match(manifest,/android:name="\.MovePracticeActivity" android:exported="false"/);
  assert.match(manifest,/android:name="\.SpatialPracticeActivity" android:exported="false"/);
  assert.equal((manifest.match(/android.intent.category.LAUNCHER/g)||[]).length,1);
  assert.doesNotMatch(manifest,/uses-permission|<provider|<service|<receiver|pancha/i);
  assert.match(gradle,/applicationId = "com.mohanpednekar.puzzall"/);
  assert.match(gradle,/enginePin = "4e5ae011275da2b02eecf4e22c4875e299e4bfde"/);
  assert.match(gradle,/preBuild.*dependsOn\(verifyPuzzleCore\)/);
});
test('only actual shared input-only numeric mechanics and independent local records are admitted',()=>{
  const wire=read(src+'NumericPracticeWire.java'),record=read(src+'NumericPracticeRecord.java'),store=read(src+'NumericPracticeStore.java'),family=read(src+'NumericPracticeFamily.java');
  assert.match(wire,/PuzzleMechanicsNative::handlePracticeV2/);
  assert.doesNotMatch(wire,/PuzzleMechanicsNative::handle(?:Practice)?\b/);
  assert.match(family,/MAGIC\("magicSquare","PUZZALL-MAGIC\/1","puzzall-magic-practice-v1",256\)/);assert.match(family,/SUDOKU\("sudoku","PUZZALL-SUDOKU\/1","puzzall-sudoku-practice-v1",320\)/);assert.match(wire,/RECIPE=2/);
 assert.ok(family.includes('return NumericPracticeCapabilities.supports(this,band)'));
  assert.match(wire,/StrictJson\.requireObject\(raw\)/);
  assert.match(record,/family\.recordHeader/);assert.match(record,/family\.wireName/);assert.match(store,/candidate\.board\.family!=wire\.family/);
  assert.match(store,/Arrays\.equals\(expected\.bytes,readBounded\(\)\)/);
  assert.match(store,/Arrays\.equals\(encoded,readBounded\(\)\)/);
  assert.doesNotMatch(record,/panchatarka|solution|provider/i);
});
test('visible local board uses real controller operations and safe recovery, not hidden test controls',()=>{
  const main=read(src+'MainActivity.java'),controller=read(src+'NumericPracticeController.java');
  assert.match(main,/label\("Puzzall",28\)/);assert.match(main,/button\("Magic Square",\(\)->open\(NumericPracticeFamily\.MAGIC\)\)/);assert.match(main,/button\(name\(NumericPracticeFamily\.SUDOKU\),\(\)->open\(NumericPracticeFamily\.SUDOKU\)\)/);
  assert.match(main,/button\("Lunar · Beginner",\(\)->propose\("beginner"\)\)/);
  assert.match(main,/button\("Solar · Easy",\(\)->propose\("easy"\)\)/);assert.match(main,/button\("Stellar · Medium",\(\)->propose\("medium"\)\)/);
  assert.match(main,/NumericPracticeAtomicFile\.openPrivate\(getNoBackupFilesDir\(\),wire\)/);
  assert.match(main,/new HorizontalScrollView\(this\)/);assert.match(main,/p\.width=fixedWidth\?dp\(52\):0;p\.height=dp\(56\)/);
  assert.match(main,/button\("Select square",this::chooseSquare\)/);assert.match(main,/visible\.canEdit\(i\)/);
  assert.match(main,/controller\.edit\(index,value\)/);assert.match(main,/controller::undo/);
  assert.match(main,/controller\.restart\(true\)/);assert.match(main,/controller::reload/);
  assert.match(main,/visible\.needsReplacementConfirmation\(\)/);
  assert.match(main,/session\.board\.conflicts\(\)/);assert.match(main,/session\.board\.solved/);
  assert.match(controller,/committed=null;\s*try \{committed=store\.commitProgress/);
  assert.equal((main.match(/startActivity\(new android\.content\.Intent\(this,MovePracticeActivity\.class\)\)/g)||[]).length,1);
  assert.equal((main.match(/startActivity\(new android\.content\.Intent\(this,SpatialPracticeActivity\.class\)\)/g)||[]).length,1);
  assert.doesNotMatch(main.replace(/startActivity\(new android\.content\.Intent\(this,(?:MovePracticeActivity|SpatialPracticeActivity)\.class\)\)/g,""),/getIntent\(\)|SharedPreferences|startActivity\(|performHapticFeedback|Vibrator/);
  assert.match(main,/setSoundEffectsEnabled\(false\);b\.setHapticFeedbackEnabled\(false\)/);
});

test('Sudoku uses exact region geometry and nine symbols, independent of the 81 cells',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java');
 assert.match(family,/this==SUDOKU\?count==81/);
 assert.match(family,/this==SUDOKU\?9:count/);
 assert.match(family,/"JP"\.equalsIgnoreCase\(locale\.getCountry\(\)\)\?"Number Place":"Sudoku"/);
 assert.match(wire,/keys\(b,"size","symbols","regions","givens","conflicts","solved"\)/);
 assert.match(wire,/Arrays\.equals\(regions,other\.regions\)/);
 assert.match(main,/keyCount=model\.symbols\(\)\.length/);
 assert.match(main,/numbers=new Button\[keyCount\]/);
 assert.match(main,/regions\[index\]!=regions\[index-1\]/);
 assert.match(main,/regions\[index\]!=regions\[index-columns\]/);
 assert.match(main,/regionLabel\(regions,i\)/);assert.match(main,/\", box \"\)\+\(regions\[cell\]\+1\)/);
});

test('Knight’s Tour is separate, bounded and follows the actual neutral five-band admission',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java'),record=read(src+'NumericPracticeRecord.java');
 assert.match(family,/KNIGHT\("knightsTour","PUZZALL-KNIGHT\/1","puzzall-knight-practice-v1",320\)/);
 assert.ok(family.includes('return NumericPracticeCapabilities.supports(this,band)'));
 assert.match(family,/this==KNIGHT\?count==25\|\|count==36/);
 assert.match(wire,/else if\(knight\|\|latin\|\|binary\)keys\(b,"size","symbols","givens","conflicts","solved"\)/);
 assert.match(wire,/sudoku\?9:knight\|\|latin\?5:3,sudoku\?9:knight\?6:latin\?8:5/);
 assert.match(record,/family\.maxSymbol\(entries\.length\)/);
 assert.match(main,/button\(name\(NumericPracticeFamily\.KNIGHT\),\(\)->open\(NumericPracticeFamily\.KNIGHT\)\)/);
 assert.match(main,/button\("Galactic · Hard",\(\)->propose\("hard"\)\)/);
 assert.match(main,/galactic\.setVisibility\(family\.supports\("hard"\)/);
 assert.match(main,/Used/);
 assert.match(main,/already placed/);
 assert.match(main,/boardSize\+" × "\+boardSize/);
});

test('Latin Square uses only the existing two calibrated bands and true 5–8 row/column geometry',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java'),record=read(src+'NumericPracticeRecord.java');
 assert.match(family,/LATIN\("latinSquare","PUZZALL-LATIN\/1","puzzall-latin-practice-v1",320\)/);
 assert.match(family,/this==LATIN\?count==25\|\|count==36\|\|count==49\|\|count==64/);
 assert.match(family,/if\(count==25\)return 5;if\(count==36\)return 6;if\(count==49\)return 7;if\(count==64\)return 8/);
 assert.match(wire,/else if\(knight\|\|latin\|\|binary\)keys\(b,"size","symbols","givens","conflicts","solved"\)/);
 assert.match(wire,/if\(latin\)for\(int i=0;i<max;i\+\+\)if\(symbols\[i\]!=i\+1\)/);
 assert.match(record,/family\.maxSymbol\(entries\.length\)/);
 assert.match(main,/button\(name\(NumericPracticeFamily\.LATIN\),\(\)->open\(NumericPracticeFamily\.LATIN\)\)/);
 assert.match(main,/setScrollbarFadingEnabled\(family!=NumericPracticeFamily\.LATIN&&family!=NumericPracticeFamily\.BINARY&&family!=NumericPracticeFamily\.FUTOSHIKI&&family!=NumericPracticeFamily\.SKYSCRAPERS&&family!=NumericPracticeFamily\.DOTS&&family!=NumericPracticeFamily\.JIGSAW_SUDOKU&&family!=NumericPracticeFamily\.SUM_CAGES&&family!=NumericPracticeFamily\.CAGE_MATH&&!family\.usesMarkGrid\(\)\)/);
 assert.match(main,/boardHint\.setVisibility\(hasBoard&&\(family==NumericPracticeFamily\.LATIN\|\|family==NumericPracticeFamily\.BINARY\|\|family==NumericPracticeFamily\.FUTOSHIKI\|\|family==NumericPracticeFamily\.SKYSCRAPERS\|\|family==NumericPracticeFamily\.DOTS\|\|family==NumericPracticeFamily\.JIGSAW_SUDOKU\|\|family==NumericPracticeFamily\.SUM_CAGES\|\|family==NumericPracticeFamily\.CAGE_MATH\|\|family\.usesMarkGrid\(\)\)\?View\.VISIBLE:View\.GONE\)/);
 assert.match(main,/keyCount=model\.symbols\(\)\.length/);
 assert.match(main,/p\.width=fixedWidth\?dp\(52\):0;p\.height=dp\(56\)/);
 assert.match(main,/Latin Square|Fill every row and column/);
});

test('Binary Puzzle preserves zero as a symbol, null as blank and independent bounded records',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java'),record=read(src+'NumericPracticeRecord.java');
 assert.match(family,/BINARY\("binaryPuzzle","PUZZALL-BINARY\/1","puzzall-binary-practice-v1",512\)/);
 assert.ok(family.includes('return NumericPracticeCapabilities.supports(this,band)'));
 assert.ok(family.includes('count==36||count==64:"expert".equals(band)?count==144:count>=100'));
 assert.match(family,/return usesZero\(\)\?0:1/);assert.match(family,/return this==BINARY\|\|usesMarkGrid\(\)/);
 assert.match(wire,/!family\.validCount\(band,entries\.length\)/);
 assert.match(wire,/if\(binary&&!family\.validCount\(band,count\)\)/);
 assert.match(wire,/binary\?ints\(b\.getJSONArray\("symbols"\),2,2,0,1\)/);
 assert.match(wire,/if\(binary&&\(symbols\[0\]!=0\|\|symbols\[1\]!=1\)\)/);
 assert.match(wire,/exactInt\(values\.get\(i\),family\.minSymbol\(\),max\)/);
 assert.match(record,/family\.usesZero\(\)\?"\[01\]":"\[1-9\]\|\[1-3\]\[0-9\]"/);
 assert.match(record,/entries\[i\]==null\?"-":entries\[i\]\.toString\(\)/);
 assert.match(main,/button\(name\(NumericPracticeFamily\.BINARY\),\(\)->open\(NumericPracticeFamily\.BINARY\)\)/);
 assert.match(main,/solar\.setVisibility\(family\.supports\("easy"\)/);
 assert.match(main,/family\.usesZero\(\)\?2:family==NumericPracticeFamily\.SUDOKU\?3:4/);
 assert.match(main,/page\.addView\(playControls,boardIndex\+\(tallBoard\?1:2\)\)/);
 assert.match(main,/clear=button\("Clear",\(\)->edit\(null\)\)/);
 assert.match(main,/String value=family\.usesMarkGrid\(\)\?markValue\(session\.board,i,entries\[i\]\):entries\[i\]==null\?"·":entries\[i\]\.toString\(\)/);
 assert.match(main,/page\.addView\(boardScroll,new LinearLayout\.LayoutParams\(-1,-2\)\)/);
 assert.match(main,/Zero is a symbol; Clear makes a square empty/);
});

test('Futoshiki is genuine directed adjacent clues with visible and spoken geometry',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java'),record=read(src+'NumericPracticeRecord.java');
 assert.match(family,/FUTOSHIKI\("futoshiki","PUZZALL-FUTOSHIKI\/1","puzzall-futoshiki-practice-v1",320\)/);
 assert.ok(family.includes('count==16||count==25:"easy".equals(band)?count>=25:count>=36'));
 assert.match(family,/if\(count==16\)return 4;if\(count==25\)return 5;if\(count==36\)return 6;if\(count==49\)return 7/);
 assert.match(wire,/else if\(futoshiki\)keys\(b,"size","symbols","inequalities","givens","conflicts","solved"\)/);
 assert.match(wire,/Arrays\.equals\(inequalities,other\.inequalities\)/);
 assert.match(wire,/keys\(sign,"less","greater"\)/);
 assert.match(wire,/Math\.abs\(less\/size-greater\/size\)\+Math\.abs\(less%size-greater%size\)!=1/);
 assert.match(wire,/pairs\.add\(Math\.min\(less,greater\)\*count\+Math\.max\(less,greater\)\)/);
 assert.match(wire,/horizontal\(size\)\?\(lesserFirst\?"<":">"\):\(lesserFirst\?"∧":"∨"\)/);
 assert.match(record,/family\.validCount\(band,values\.length\)/);
 assert.match(main,/button\(name\(NumericPracticeFamily\.FUTOSHIKI\),\(\)->open\(NumericPracticeFamily\.FUTOSHIKI\)\)/);
 assert.match(main,/board\.setColumnCount\(adjacent\?2\*size-1:sightlines\?size\+2:runs\?size\+1:size\);board\.setRowCount\(adjacent\?2\*size-1:sightlines\?size\+2:runs\?size\+1:size\)/);
 assert.match(main,/p\.width=dp\(52\);p\.height=dp\(56\)/);
 assert.match(main,/addAdjacentSign\(2\*\(i\/size\),2\*\(i%size\)\+1,true\)/);
 assert.match(main,/addAdjacentSign\(2\*\(i\/size\)\+1,2\*\(i%size\),false\)/);
 assert.match(main,/sign\.setTextDirection\(View\.TEXT_DIRECTION_LTR\)/);
 assert.match(main,/sign\.setImportantForAccessibility\(View\.IMPORTANT_FOR_ACCESSIBILITY_NO\)/);
 assert.match(main,/p\.width=dp\(horizontal\?24:52\);p\.height=dp\(horizontal\?56:24\);p\.setGravity\(Gravity\.CENTER\);board\.addView\(sign,p\)/);
 assert.match(main,/for\(TextView sign:horizontalSigns\)if\(sign!=null\)sign\.setText\(""\)/);
 assert.match(main,/for\(TextView sign:verticalSigns\)if\(sign!=null\)sign\.setText\(""\)/);
 assert.match(main,/ensureGeometry\(session\.board\);updateFutoshikiSigns\(session\.board\)/);
 assert.match(main,/visible\.session\.board\.inequalityRelations\(i\)/);
 assert.match(main,/session\.board\.inequalityRelations\(i\)/);
 assert.match(main,/point faces the smaller number, horizontally or vertically/);
});

 test('Skyscrapers adds authentic four-edge clues without exposing a solution',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java');
 assert.match(family,/SKYSCRAPERS\("skyscrapers","PUZZALL-SKYSCRAPERS\/1","puzzall-skyscrapers-practice-v1",320\)/);
 assert.match(wire,/keys\(b,"size","symbols","rowClues","columnClues","givens","conflicts","solved"\)/);
 assert.match(wire,/Arrays\.deepEquals\(rowClues,other\.rowClues\)/);
 assert.match(wire,/Arrays\.deepEquals\(columnClues,other\.columnClues\)/);
 assert.match(main,/skyClues\[0\]\[i\]=addSightlineClue\(i\+1,0,true\)/);
 assert.match(main,/skyClues\[1\]\[i\]=addSightlineClue\(i\+1,size\+1,true\)/);
 assert.match(main,/skyClues\[2\]\[i\]=addSightlineClue\(0,i\+1,false\)/);
 assert.match(main,/skyClues\[3\]\[i\]=addSightlineClue\(size\+1,i\+1,false\)/);
 assert.match(main,/values\[side\]==0\?"":Integer\.toString\(values\[side\]\)/);
 assert.match(main,/session\.board\.sightlineRelations\(i\)/);
 });

 test('family picker leaves every other family reachable once loading finishes',()=>{
 const main=read(src+'MainActivity.java');
 for(const [control,family] of [['magic','MAGIC'],['sudoku','SUDOKU'],['knight','KNIGHT'],['latin','LATIN'],['binary','BINARY'],['futoshiki','FUTOSHIKI'],['skyscrapers','SKYSCRAPERS'],['dots','DOTS'],['jigsaw','JIGSAW_SUDOKU'],['sumCages','SUM_CAGES']]){
   assert.ok(main.includes(control+'.setEnabled(!busy&&family!=NumericPracticeFamily.'+family+');'),control+' must only disable itself or a busy operation');
 }
 });

test('Dots displays exact visible and spoken adjacency including absent edges',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java');
 assert.ok(family.includes('DOTS("dots","PUZZALL-DOTS/1","puzzall-dots-practice-v1",320)'));
 assert.ok(family.includes('if(this==DOTS)return "beginner".equals(band)?count==16||count==25:"easy".equals(band)||count>=36'));
 assert.ok(wire.includes('keys(b,"size","symbols","dotLayout","givens","conflicts","solved")'));
 assert.ok(wire.includes('!Arrays.equals(dotLayout,other.dotLayout)'));
 assert.ok(wire.includes('i%size==size-1&&code%3!=0')&&wire.includes('i/size==size-1&&code/3!=0'));
 assert.ok(main.includes('button(name(NumericPracticeFamily.DOTS),()->open(NumericPracticeFamily.DOTS))'));
 assert.ok(main.includes('horizontalSigns[i].setText(dotGlyph(layout[i]%3))'));
 assert.ok(main.includes('verticalSigns[i].setText(dotGlyph(layout[i]/3))'));
 assert.ok(main.includes('code==1?"○":code==2?"●":""'));
 assert.ok(main.includes('visible.session.board.dotRelations(i)')&&main.includes('session.board.dotRelations(i)'));
 assert.ok(main.includes('The pair 1 and 2 always uses a hollow dot'));
});

test('Jigsaw Sudoku exposes connected irregular regions, visible independent borders and local records',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java');
 assert.ok(family.includes('JIGSAW_SUDOKU("jigsawSudoku","PUZZALL-JIGSAW-SUDOKU/1","puzzall-jigsaw-sudoku-practice-v1",320)'));
 assert.ok(family.includes('if(this==JIGSAW_SUDOKU)return "beginner".equals(band)?count==36:"easy".equals(band)?count!=81:"medium".equals(band)?count==64:count>=64'));
 assert.ok(wire.includes('validateJigsawRegions(regions,size)')&&wire.includes('Disconnected Jigsaw region'));
 assert.ok(main.includes('button(name(NumericPracticeFamily.JIGSAW_SUDOKU),()->open(NumericPracticeFamily.JIGSAW_SUDOKU))'));
 assert.ok(main.includes('p.setMargins(0,0,0,0)')&&main.includes('new JigsawCellDrawable(regions,boardSize,i,chosen,dp(1),dp(3))'));
 assert.ok(main.includes('regions[index-1]!=region')&&main.includes('regions[index+1]!=region')&&main.includes('regions[index-size]!=region')&&main.includes('regions[index+size]!=region'));
 assert.ok(main.includes('Region boundaries are visible even without their colours'));
});

test('Sum Cages has separate true box and sum-cage geometry and spoken clues',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java');
 assert.ok(family.includes('SUM_CAGES("sumCages","PUZZALL-SUM-CAGES/1","puzzall-sum-cages-practice-v1",320)'));
 assert.ok(family.includes('if(this==SUM_CAGES)return !"beginner".equals(band)||count==36'));
 assert.ok(wire.includes('parseCages(b.getJSONArray("cages"),size,false,band)')&&wire.includes('Disconnected Sum Cages')&&wire.includes('Overlapping Sum Cages')&&wire.includes('Incomplete Sum Cages partition'));
 assert.ok(wire.includes('!Arrays.equals(cages,other.cages)'));
 assert.ok(main.includes('button(name(NumericPracticeFamily.SUM_CAGES),()->open(NumericPracticeFamily.SUM_CAGES))'));
 assert.ok(main.includes('new SumCageCellDrawable(regions,cageAt,cages,boardSize,i,chosen'));
 assert.ok(main.includes('DashPathEffect')&&main.includes('if(!clue.isEmpty())canvas.drawText(clue'));
 assert.ok(main.includes('visible.session.board.cageRelations(i)')&&main.includes('session.board.cageRelations(i)'));
});

test('Cage Math presents independent arithmetic practice and explicit count-only Check',()=>{
 const main=read(src+'MainActivity.java'), wire=read(src+'NumericPracticeCheckWire.java'), ctl=read(src+'NumericPracticeController.java'), store=read(src+'NumericPracticeStore.java');
 assert.ok(main.includes('page.addView(familyTitle)')&&main.includes('page.addView(cageTitleActions)'));
 assert.ok(main.includes('button("How to play",this::rules)')&&main.includes('button("Restart",this::confirmRestart)'));
 assert.ok(main.includes('check=button("Check",this::previewCheck)')&&main.includes('cageTitleActions.addView(check,new LinearLayout.LayoutParams(0,-2,1f))'));
 assert.ok(!main.includes('playControls.addView(check)'));
 assert.ok(main.indexOf('cageTitleActions.addView(check')<main.indexOf('page.addView(cageTitleActions)'));
 assert.ok(main.indexOf('page.addView(cageTitleActions)')<main.indexOf('page.addView(boardScroll'));
 assert.ok(main.includes('check.setVisibility(hasBoard&&cageRoute?View.VISIBLE:View.GONE);check.setEnabled(hasBoard&&cageRoute&&!busy)'));
 assert.ok(main.includes('Cost: 0 seconds (untimed practice)')&&main.includes('dialog.setNegativeButton("Keep",null)'));
 assert.ok(main.includes('dialog.setPositiveButton("Remove"')&&main.includes('captured.removeChecked(preview,true)'));
 assert.ok(wire.includes('PuzzleMechanicsNative::handlePracticeCheckV1')&&wire.includes('result.length()!=2||!result.has("wrongCount")'));
 assert.ok(wire.includes('preview.original!=current')&&wire.includes('removed!=preview.wrongCount'));
 assert.ok(ctl.includes('committed!=report.expected')&&ctl.includes('new Edit(previous,sanitized)'));
 assert.ok(store.includes('checkIdentity(Observation expected)')&&store.includes('SHA-256'));
});

test('Four mark-grid families share the existing engine controller and bounded player records',()=>{
 const main=read(src+'MainActivity.java'),wire=read(src+'NumericPracticeWire.java'),family=read(src+'NumericPracticeFamily.java'),record=read(src+'NumericPracticeRecord.java');
 for(const [value,id] of [['NONOGRAM','nonogram'],['QUEENS','queens'],['LIGHT_UP','lightUp'],['LONE_NUMBERS','loneNumbers']]){
  assert.ok(family.includes(value+'("'+id+'"'));
  assert.ok(main.includes('NumericPracticeFamily.'+value));
 }
 assert.ok(wire.includes('family.usesMarkGrid()?"markGrid":"numeric"'));
 assert.ok(wire.includes('parseMarkGrid(r.getJSONObject("markGrid")'));
 assert.ok(wire.includes('Arrays.equals(markLayout,other.markLayout)'));
 assert.ok(wire.includes('Arrays.equals(litCells,other.litCells)'));
 assert.ok(record.includes('family.usesZero()?"[01]"'));
 assert.ok(main.includes('cosmic.setVisibility(family.supports("expert")'));
 assert.ok(main.includes('lunar.setVisibility(family.supports("beginner")'));
 assert.ok(main.includes('markRows[i].setText(visibleRuns(rows[i]'));
 assert.ok(main.includes('markColumns[i].setText(visibleRuns(cols[i]'));
 assert.ok(main.includes('session.board.markRelations(i)'));
 assert.ok(main.includes('controller.edit(index,value)'));
 assert.doesNotMatch(wire,/get\("solution"\)|getJSONArray\("solution"\)/);
});

test('Android obtains difficulty bands from the linked engine and released product manifest',()=>{
 const capabilities=read(src+'NumericPracticeCapabilities.java'),family=read(src+'NumericPracticeFamily.java');
 assert.ok(family.includes('return NumericPracticeCapabilities.supports(this,band)'));
 assert.ok(capabilities.includes('PuzzleMechanicsNative.readPracticeCapabilitiesV1()'));
 assert.ok(capabilities.includes('PuzzleProductCatalogue.isAdmitted(id,internalPreview)'));
 assert.ok(capabilities.includes('qualified.containsAll(bands)'));
 assert.ok(capabilities.includes('Collections.emptyMap()'));
});
