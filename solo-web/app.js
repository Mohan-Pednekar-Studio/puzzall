import {init} from './engine/index.js'
import {loadWasm,loadFailureCopy,EngineLoadError} from './wasm-payload.js'
import {renderBoard,renderPad} from './boards.js'
const $=id=>document.getElementById(id), saveKey='puzzall.web.solo.v1'
const levels={beginner:'Lunar',easy:'Solar',medium:'Stellar',hard:'Galactic',expert:'Cosmic'}
let api,catalog=[],model=null,saved='',selected=null,pencil=false,brush=1,pieceTransforms={},stale=false
const status=text=>{$('status').textContent=text}
// A document-scoped notice: no persistent acknowledgement, and no SPA route hook.
const launchNotice=$('launchNotice')
launchNotice.addEventListener('close',()=>{const main=document.querySelector('main');main.inert=false;main.hidden=false;if(catalog.length)updateSearch()},{once:true})
$('noticeContinue').onclick=()=>launchNotice.close()
launchNotice.showModal()
const list=(id,values)=>$(id).replaceChildren(...values.map(text=>{const el=document.createElement('li');el.textContent=text;return el}))
function options(select,items){select.replaceChildren(...items.map(([value,label])=>new Option(label,value)))}
function current(){return catalog.find(k=>k.id===$('kind').value)}
function showLevels(){const k=current();options($('difficulty'),k.levels.map(v=>[v,levels[v]]));list('pickRules',k.rules);$('pickCredit').textContent=k.credit??''}
// Only the visible released catalogue names; never IDs, seeds or hidden metadata.
const searchKey=value=>value.normalize('NFKD').toLowerCase().replace(/\p{M}/gu,'').replace(/['’]/g,'').replace(/[^\p{L}\p{N}]+/gu,' ').trim()
function updateSearch(){
 if(stale||launchNotice.open)return
 const query=$('puzzleSearch').value,terms=searchKey(query).split(/ +/).filter(Boolean)
 const searching=terms.length>0
 $('searchClear').hidden=!query.length
 $('searchResults').hidden=!searching
 $('pickSelection').hidden=searching
 $('pickHelp').hidden=searching
 $('start').disabled=searching
 const choices=$('searchChoices');choices.replaceChildren()
 if(!searching){$('searchStatus').textContent='';return}
 const matches=catalog.filter(k=>terms.every(term=>searchKey(k.name).includes(term)))
 $('searchStatus').textContent=matches.length?matches.length+' matching puzzle'+(matches.length===1?'':'s'):'No matching puzzles. Try another name or clear the search.'
 for(const family of matches){
   const button=document.createElement('button');button.type='button';button.textContent=family.name
   button.onclick=()=>{if(stale||launchNotice.open)return;$('kind').value=family.id;showLevels();resetSearch();$('kind').focus()}
   choices.append(button)
 }
}
function resetSearch(){ $('puzzleSearch').value='';updateSearch() }
$('puzzleSearch').addEventListener('input',updateSearch)
$('searchClear').onclick=()=>{resetSearch();$('puzzleSearch').focus()}

function chooseScreen(){ resetSearch();$('game').hidden=true;$('pick').hidden=false;$('return').hidden=!model?.board;status('') }
function fail(message){stale=true;status(message);for(const el of document.querySelectorAll('main button:not(#retry),main select,main input'))el.disabled=true}
function apply(raw){
  const previous=saved,result=JSON.parse(raw)
  if(typeof result.save!=='string'||!result.save||!Number.isInteger(result.solved)||result.solved<0)throw Error('Invalid local save or game engine.')
  if(result.error){status(result.error);return false}
  if(localStorage.getItem(saveKey)!==(previous||null))throw Error('Progress changed in another tab. Reload to continue.')
  try{localStorage.setItem(saveKey,result.save)}catch{throw Error('Local save could not be written. Reload before continuing; previous progress is unchanged.')}
  saved=result.save;model=result;$('solved').textContent=`${result.solved} solved`;status(result.board?.completed?'Puzzle solved!':'');return true
}
function command(type,extra={},paint=true){
  if(stale||launchNotice.open)return false
  try{
    if(localStorage.getItem(saveKey)!==(saved||null))throw Error('Progress changed in another tab. Reload to continue.')
    const ok=apply(api.soloCommand(JSON.stringify({type,...extra})))
    if(ok&&paint)render();return ok
  }catch(e){fail(e.message??String(e));return false}
}
function resetSelection(){selected=null;pencil=false;brush=1;pieceTransforms={};stroke=null}
function render(){
 const b=model?.board;if(!b)return
 $('game').hidden=false;$('pick').hidden=true
 const k=catalog.find(k=>k.id===b.kind)
 $('title').textContent=`${k.name} · ${levels[b.difficulty]}`;$('board').setAttribute('aria-label',`${k.name} board`)
 $('board').dataset.completed=String(b.completed)
 list('rules',k.rules);$('credit').textContent=k.credit??''
 const blocked=stale||b.completed
 renderBoard($('board'),b,{selected,hintCells:[],blocked,onCell:choose})
 renderPad($('pad'),b,{selected,brush,pieceTransforms,blocked,onValue:move,onBrush:v=>{brush=v;render()}})
 $('undo').disabled=blocked||!b.canUndo;$('erase').hidden=$('notes').hidden=!b.usesNumberPad
 $('erase').disabled=blocked||selected===null;$('notes').disabled=blocked;$('notes').setAttribute('aria-pressed',String(pencil))
 $('rotate').hidden=$('flip').hidden=b.kind!=='shapeFit';$('rotate').disabled=$('flip').disabled=blocked
 $('restart').disabled=stale||b.completed
 $('info').textContent=[b.movesLeft!=null?`Moves left ${b.movesLeft}`:'',b.magicConstant!=null?`Target sum ${b.magicConstant}`:''].filter(Boolean).join(' · ')
 $('mazeControls').replaceChildren()
 if(b.kind==='maze'&&selected!=null&&!blocked){
   for(const name of ['north','east','south','west']){
     const next=mazeTarget(name);if(!next)continue
     const control=document.createElement('button');control.textContent=(next.drawn?'Remove ':'Draw ')+name;control.onclick=()=>mazeDirection(name,next.drawn?'remove':'draw');$('mazeControls').append(control)
   }
 }

}
function mazeTarget(name){
 const b=model?.board;if(!b||b.kind!=='maze'||selected==null||b.completed||stale)return null
 const direction={north:[-b.size,1],east:[1,2],south:[b.size,4],west:[-1,8]}[name];if(!direction)return null
 const [delta,bit]=direction,to=selected+delta;if(!(b.layout[selected]&bit)||to<0||to>=b.size*b.size||(bit===2&&selected%b.size===b.size-1)||(bit===8&&selected%b.size===0))return null
 const edge={from:Math.min(selected,to),to:Math.max(selected,to)},drawn=b.mazeEdges.some(e=>e.from===edge.from&&e.to===edge.to)
 return {to,edge,drawn}
}
function mazeDirection(name,action){
 const next=mazeTarget(name);if(!next||next.drawn!==(action==='remove'))return false
 if(!command(next.drawn?'mazeRemove':'mazeDraw',next.drawn?{edge:next.edge}:{cells:[selected,next.to]},false))return false
 selected=next.to;render();focusCell();return true
}
function focusCell(){if(selected!=null)$('board').querySelector(`[data-cell="${selected}"]`)?.focus()}
function choose(i){const b=model.board;if(stale||b.completed)return
 if(b.moveBased){const moves=b.legalMoves,direct=moves.find(m=>m.from===i&&m.to===i),incoming=moves.filter(m=>m.to===i)
   const target=direct??moves.find(m=>m.from===selected&&m.to===i)??(b.kind==='pegSolitaire'&&selected==null&&incoming.length===1?incoming[0]:null)
   if(target){selected=null;command('move',{cell:target.from,to:target.to})}else{selected=i===selected?null:moves.some(m=>m.from===i)?i:null;render()}
 }else if(b.usesNumberPad||b.kind==='maze'){selected=i;render();focusCell()}
 else{selected=i;const v=b.entries[i];move(['shapeFit','mapColouring','nonogram'].includes(b.kind)?(v===brush?null:brush):(v==null?1:v===1?0:null))}
}
function move(value){if(selected==null||stale||model.board.completed)return;const b=model.board;const note=b.usesNumberPad&&pencil&&value!=null;if(command(note?'note':'set',{cell:selected,value}))focusCell()}
let stroke=null,suppress=false
const board=$('board')
function cellAt(e){const el=document.elementFromPoint(e.clientX,e.clientY)?.closest('button[data-cell]');return el&&board.contains(el)&&!el.disabled?Number(el.dataset.cell):null}
function mazePoint(e){const r=board.getBoundingClientRect(),n=model.board.size;return {x:(e.clientX-r.left-board.clientLeft)*n/board.clientWidth,y:(e.clientY-r.top-board.clientTop)*n/board.clientHeight}}
board.addEventListener('pointerdown',e=>{const b=model?.board;if(!b||stale||b.completed||e.button!==0||!['maze','nonogram','shapeFit'].includes(b.kind))return;const cell=cellAt(e);if(cell==null)return
 stroke={pointer:e.pointerId,x:e.clientX,y:e.clientY,cells:new Set([cell]),points:[mazePoint(e)],maze:b.kind==='maze',value:b.entries[cell]===brush?null:brush,moved:false};board.setPointerCapture(e.pointerId)})
board.addEventListener('pointermove',e=>{if(stroke?.pointer!==e.pointerId)return;if(Math.hypot(e.clientX-stroke.x,e.clientY-stroke.y)>5)stroke.moved=true
 if(stroke.maze){if(stroke.points.length<999)stroke.points.push(mazePoint(e))}else{const i=cellAt(e);if(i!=null){stroke.cells.add(i);board.querySelector(`[data-cell="${i}"]`)?.classList.add('stroke-preview')}}})
board.addEventListener('pointerup',e=>{if(stroke?.pointer!==e.pointerId)return;const x=stroke;stroke=null;if(board.hasPointerCapture(e.pointerId))board.releasePointerCapture(e.pointerId)
 suppress=true;setTimeout(()=>{suppress=false},0)
 if(!x.moved){choose([...x.cells][0]);return}
 if(x.maze){if(x.points.length<1000)x.points.push(mazePoint(e));command('mazeStroke',{points:x.points})}else{const i=cellAt(e);if(i!=null)x.cells.add(i);command('paint',{cells:[...x.cells],value:x.value})}render()})
board.addEventListener('pointercancel',()=>{stroke=null;render()})
board.addEventListener('lostpointercapture',()=>{if(stroke){stroke=null;render()}})
board.addEventListener('click',e=>{if(suppress&&e.detail>0){e.preventDefault();e.stopImmediatePropagation()}},true)
$('kind').onchange=showLevels;$('choose').onclick=chooseScreen;$('return').onclick=render
$('start').onclick=()=>{if(stale||launchNotice.open||!$('searchResults').hidden)return;if(model?.board&&!model.board.completed&&!confirm('Replace the current unfinished puzzle?'))return
 const seed=crypto.getRandomValues(new BigUint64Array(1))[0].toString();resetSelection();command('start',{kind:$('kind').value,difficulty:$('difficulty').value,seed})}
$('restart').onclick=()=>{if(confirm('Restart this puzzle and discard its current moves?')){resetSelection();command('restart')}}
$('undo').onclick=()=>command('undo');$('erase').onclick=()=>move(null);$('notes').onclick=()=>{pencil=!pencil;render()}
$('rotate').onclick=()=>{const x=pieceTransforms[brush]??{turn:0,flip:false};pieceTransforms[brush]={...x,turn:(x.turn+1)%4};render()}
$('flip').onclick=()=>{const x=pieceTransforms[brush]??{turn:0,flip:false};pieceTransforms[brush]={...x,flip:!x.flip};render()}
document.addEventListener('keydown',e=>{if(stale||$('game').hidden||e.target instanceof HTMLSelectElement||e.target instanceof HTMLInputElement||e.defaultPrevented)return;const b=model?.board;if(!b)return;if(b.kind==='maze'&&board.contains(e.target)&&(e.shiftKey!==e.altKey)){const name={ArrowUp:'north',ArrowRight:'east',ArrowDown:'south',ArrowLeft:'west'}[e.key];if(name){e.preventDefault();mazeDirection(name,e.altKey?'remove':'draw')}return}if(!b.usesNumberPad)return;const v=Number(e.key);if(model.board.symbols.includes(v)&&e.key!==' '){e.preventDefault();move(v)}else if(e.key==='Backspace'||e.key==='Delete'){e.preventDefault();move(null)}})
window.addEventListener('storage',e=>{if(e.key===saveKey||e.key===null)fail('Progress changed in another tab. Reload to continue.')})
// A reload is the whole retry: the save is only read once a complete engine has loaded.
$('retry').onclick=()=>{$('retry').disabled=true;location.reload()}
async function loadEngine(){
 let failure
 try{
  api=(await init({module:loadWasm(()=>{},{onError:e=>{failure??=e}}),getImports:()=>({})})).exports
  if(typeof api.soloNamespace!=='function'||api.soloNamespace()!==saveKey)throw new EngineLoadError('version','Wrong game engine version')
 }catch(e){throw failure??e}
}
try{
 try{await loadEngine()}catch(e){console.warn('Game engine unavailable',e);$('retry').hidden=false;throw Error(loadFailureCopy(e))}
 let region='';try{const locale=new Intl.Locale(navigator.language);region=locale.region??locale.maximize().region??''}catch{}
 catalog=JSON.parse(api.soloCatalogue(region));if(!Array.isArray(catalog)||catalog.length!==23||catalog.some(k=>!k.levels.length))throw Error('Incomplete released puzzle catalogue.')
 saved=localStorage.getItem(saveKey)??'';const raw=api.soloRestore(saved)
 if(!apply(raw))throw Error('The local save is unavailable. No progress was overwritten.')
 options($('kind'),catalog.map(k=>[k.id,k.name]));if(model.board)$('kind').value=model.board.kind;showLevels()
 if(model.board){$('difficulty').value=model.board.difficulty;render()}else chooseScreen()
}catch(e){fail(e.message??String(e))}
