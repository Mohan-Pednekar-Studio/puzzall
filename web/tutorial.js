import { renderBoard, renderPad } from './boards.js'

// The actual engine owns the lesson and validates every action. This controller keeps the
// opaque practice transcript only in memory: never in the main save or its Photon wallet.
export function createTutorialFlow({api, save, model, claim, now, notice}) {
  const $=id=>document.getElementById(id), dialog=$('tutorialDialog'), grid=$('tutorialBoard'), pad=$('tutorialPad')
  let state='', result=null, board=null, selected=null, brush=1, pencil=false, stroke=null, suppress=false
  const empty=()=>{state='';result=null;board=null;selected=null;brush=1;pencil=false;stroke=null;suppress=false}
  const active=()=>dialog.open&&board&&!result.complete
  function send(type,extra={}){
    try {
      const next=JSON.parse(api().webTutorialCommand(save(),state,JSON.stringify({type,...extra}),now()))
      if(!next.practice||!next.board)throw Error('Practice is unavailable. Your save is unchanged.')
      state=next.practice;result=next;board=JSON.parse(next.board);render();return true
    }catch(e){$('tutorialResult').textContent=String(e.message??e);return false}
  }
  function open(kind,starter=false){
    if(!api()||!model()?.tutorialsAvailable||model().size&&!model().completed||model().mode==='practice')return false
    empty();$('tutorialResult').textContent=''
    const seed=(crypto.getRandomValues(new BigUint64Array(1))[0]||1n).toString()
    if(!send('start',{kind,starter,seed})){notice('Practice unavailable. Your save is unchanged.');return false}
    if($('quickGameDialog').open)$('quickGameDialog').close()
    if($('tutorialCatalog').open)$('tutorialCatalog').close()
    dialog.showModal();render();return true
  }
  function catalog(){
    if(!model()?.tutorialsAvailable||model().size&&!model().completed)return
    $('tutorialStarter').textContent=model().initialTutorialClaimed?'First steps · Replay':'First steps · Fill your Core'
    $('tutorialKinds').replaceChildren(...model().catalog.map(k=>{
      const button=document.createElement('button');button.type='button';button.textContent=k.name;button.onclick=()=>open(k.id);return button
    }))
    $('tutorialCatalog').showModal()
  }
  function select(i){
    if(!active()||suppress)return
    if(board.moveBased){
      const moves=board.legalMoves,direct=moves.find(m=>m.from===i&&(m.to===i||board.kind==='slidingTiles'))
      if(!direct&&i===selected){selected=null;render();return}
      const into=moves.filter(m=>m.to===i),next=direct??moves.find(m=>m.from===selected&&m.to===i)??(board.kind==='pegSolitaire'&&selected==null&&into.length===1?into[0]:null)
      if(next){selected=null;send('move',{cell:next.from,to:next.to})}
      else{selected=moves.some(m=>m.from===i)?i:null;render()}
    }else if(board.usesNumberPad||board.kind==='maze'){selected=i;render();grid.querySelector(`[data-cell="${i}"]`)?.focus()}
    else{
      selected=i;let v=board.entries[i]
      if(['nonogram','shapeFit','mapColouring'].includes(board.kind))v=v===brush?null:brush
      else v=v==null?1:v===1?0:null
      send('set',{cell:i,value:v})
    }
  }
  function enter(v){if(active()&&selected!=null)send(pencil?'note':'set',{cell:selected,value:pencil?v:board.entries[selected]===v?null:v})}
  function render(){
    if(!result||!board)return
    $('tutorialTitle').textContent=result.starter?'First steps':board.kindName+' · Guided practice'
    $('tutorialPhotons').textContent=`${result.freePhotons}/2 free tutorial Photons · Wallet unchanged`
    $('tutorialRule').textContent=board.rules?.[0]??''
    $('tutorialGuidance').textContent=result.complete?'Lesson complete.':!result.usedHint?'1 · Tap Hint to find a clue.':!result.madeMove?'2 · Try a move on the board.':result.usedCheck&&result.currentMistakes?'3 · Correct the remaining mistakes or Undo.':'3 · Tap Check to see what needs correcting.'
    $('tutorialHintText').textContent=board.hint??''
    $('tutorialCheckResult').textContent=result.usedCheck?(result.currentMistakes?`Check found ${result.currentMistakes} to reconsider.`:'No mistakes detected.') : ''
    $('tutorialFix').hidden=!result.checkOpen||!board.checkCount||result.complete
    $('tutorialHint').disabled=result.complete||(result.usedHint&&!result.canDeepen)
    $('tutorialHint').textContent=result.canDeepen?'Hint · Reveal rule':'Hint · Free practice'
    $('tutorialCheck').disabled=result.complete||result.usedCheck
    $('tutorialUndo').disabled=result.complete||!board.canUndo
    $('tutorialErase').hidden=!board.usesNumberPad;$('tutorialErase').disabled=result.complete||selected==null
    $('tutorialNotes').hidden=!board.usesNumberPad;$('tutorialNotes').disabled=result.complete;$('tutorialNotes').setAttribute('aria-pressed',String(pencil))
    $('tutorialFinish').hidden=!result.complete
    $('tutorialFinish').textContent=result.starter&&!result.initialClaimed?'Finish tutorial · Fill Core':'Finish tutorial'
    renderBoard(grid,board,{selected,hintCells:board.hintCells??[],blocked:result.complete,onCell:select})
    renderPad(pad,board,{selected,brush,blocked:result.complete,onValue:enter,onBrush:v=>{brush=v;render()}})
    if(board.kind==='maze'&&selected!=null&&!result.complete){
      for(const [direction,delta,bit] of [['north',-board.size,1],['east',1,2],['south',board.size,4],['west',-1,8]]){
        const to=selected+delta
        if(!(board.layout[selected]&bit)||to<0||to>=board.size**2||(bit===2&&selected%board.size===board.size-1)||(bit===8&&selected%board.size===0))continue
        const edge={from:Math.min(selected,to),to:Math.max(selected,to)},drawn=board.mazeEdges.some(e=>e.from===edge.from&&e.to===edge.to)
        const b=document.createElement('button');b.type='button';b.textContent=(drawn?'Remove ':'Draw ')+direction
        b.onclick=()=>{const from=selected;selected=to;send(drawn?'mazeRemove':'mazeDraw',drawn?{mazeEdge:edge}:{cells:[from,to]})};pad.append(b)
      }
    }
  }
  $('tutorialHint').onclick=()=>send('hint');$('tutorialCheck').onclick=()=>send('check');$('tutorialFix').onclick=()=>send('fix');$('tutorialUndo').onclick=()=>send('undo')
  $('tutorialErase').onclick=()=>{if(selected!=null)send('set',{cell:selected,value:null})}
  $('tutorialNotes').onclick=()=>{pencil=!pencil;render()}
  $('tutorialClose').onclick=()=>dialog.close();dialog.addEventListener('close',empty)
  $('tutorialCatalogClose').onclick=()=>$('tutorialCatalog').close()
  $('tutorialStarter').onclick=()=>open('latinSquare',true)
  $('tutorialFinish').onclick=()=>{
    if(!result?.complete)return
    if(result.starter&&!result.initialClaimed){
      if(!result.proof||!claim(result.proof)){ $('tutorialResult').textContent='Practice complete. Core refill could not be saved. Try again.';return }
      dialog.close();notice('Photon Core full!')
    }else{dialog.close();notice('Practice complete. Your wallet is unchanged.')}
  }
  // Same gesture semantics as native: painting chooses its direction at the first cell,
  // Maze swipes submit traced open corridors, taps only remove an existing edge.
  function point(e){const r=grid.getBoundingClientRect();return {x:(e.clientX-r.left-grid.clientLeft)*board.size/grid.clientWidth,y:(e.clientY-r.top-grid.clientTop)*board.size/grid.clientHeight}}
  grid.addEventListener('pointerdown',e=>{
    if(!active()||!['maze','nonogram','shapeFit'].includes(board.kind))return
    const cell=Number(e.target.closest('[data-cell]')?.dataset.cell)
    if(!Number.isInteger(cell))return
    if(board.kind==='maze')stroke={id:e.pointerId,maze:true,x:e.clientX,y:e.clientY,points:[point(e)],cell,moved:false}
    else stroke={id:e.pointerId,maze:false,cells:new Set([cell]),value:board.entries[cell]===brush?null:brush}
    grid.setPointerCapture(e.pointerId);e.preventDefault()
  })
  grid.addEventListener('pointermove',e=>{
    if(stroke?.id!==e.pointerId||!active())return
    if(stroke.maze){if(Math.hypot(e.clientX-stroke.x,e.clientY-stroke.y)>5)stroke.moved=true;if(stroke.points.length<8192)stroke.points.push(point(e))}
    else{const target=document.elementFromPoint(e.clientX,e.clientY)?.closest('[data-cell]');if(target&&grid.contains(target))stroke.cells.add(Number(target.dataset.cell))}
  })
  grid.addEventListener('pointerup',e=>{
    if(stroke?.id!==e.pointerId)return
    const current=stroke;stroke=null;suppress=true
    if(current.maze){selected=current.cell;send(current.moved?'mazeStroke':'mazeTap',{mazePoints:current.moved?[...current.points,point(e)]:[point(e)]})}
    else{const cells=[...current.cells].filter(i=>Number.isInteger(i)&&board.givens[i]==null&&board.entries[i]!==current.value);if(cells.length)send('paint',{cells,value:current.value})}
    setTimeout(()=>{suppress=false},0)
  })
  grid.addEventListener('pointercancel',()=>{stroke=null;suppress=false})
  return {open,catalog}
}
