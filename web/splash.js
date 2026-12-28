// Approved constellation geometry lives in index.html. Animation advances
// only to real engine/restore milestones; it never estimates a load duration.
const clamp=n=>Math.max(0,Math.min(1,n))
const easeOut=n=>1-Math.pow(1-n,3)
const smooth=n=>n*n*(3-2*n)

export const readyMotionMs=280

// A retarget starts at the last *displayed* value, not a speculative sample.
// Wall-clock interpolation makes the same earned segment independent of the
// refresh rate, and repeated/stale milestones cannot move it backwards.
export function createEarnedMotion(){
  let value=0,from=0,target=0,start=0,duration=0
  return {
    retarget(next,now,ms=220){
      if(!Number.isFinite(next))return false
      next=clamp(next)
      if(next<=target)return false
      from=value;target=next;start=now;duration=ms
      return true
    },
    sample(now){
      const t=duration>0?clamp((now-start)/duration):1
      value=Math.max(value,Math.min(target,from+(target-from)*easeOut(t)))
      if(t===1)value=target
      return value
    },
    get value(){return value},
    get settled(){return value===target}
  }
}

export function createStartupSplash(){
  const panel=document.getElementById('startupSplash')
  const main=document.querySelector('main')
  const status=document.getElementById('startupStatus')
  const edges=[...panel.querySelectorAll('.startup-edge')]
  const nodes=[...panel.querySelectorAll('.startup-node')]
  const word=document.getElementById('startupWord')
  const media=matchMedia('(prefers-reduced-motion: reduce)')
  const motion=createEarnedMotion()
  let phase='loading',staticMode=media.matches,frame=null,timer=null,finishPromise=null,resolveFinish=null,stageIndex=0
  function render(value){
    for(const edge of edges){
      const t=clamp((value-Number(edge.dataset.start))/(Number(edge.dataset.end)-Number(edge.dataset.start)))
      edge.style.strokeDashoffset=String(1-smooth(t));edge.style.opacity=String(smooth(clamp(t/.12)))
    }
    for(const node of nodes){
      const t=smooth(clamp((value-Number(node.dataset.at))/.055))
      node.style.opacity=String(t);node.style.transform='scale('+(.86+.14*t)+')'
    }
    const t=smooth(clamp((value-.79)/.21))
    word.style.opacity=String(t);word.style.transform='translateY('+7*(1-t)+'px)'
  }
  function cancelFrame(){
    if(frame!==null){cancelAnimationFrame(frame);frame=null}
  }
  function cleanup(){
    cancelFrame()
    if(timer!==null){clearTimeout(timer);timer=null}
    media.removeEventListener('change',motionPreferenceChanged)
    document.removeEventListener('visibilitychange',visibilityChanged)
    panel.classList.remove('startup-waiting')
  }
  function dismiss(){
    panel.hidden=true;main.inert=false
  }
  function complete(){
    if(phase!=='finishing')return
    phase='done';cleanup();render(1);dismiss();resolveFinish?.()
  }
  function schedule(){
    if(frame===null&&(phase==='loading'||phase==='finishing')&&!staticMode)frame=requestAnimationFrame(reveal)
  }
  function reveal(now){
    frame=null
    if(staticMode||(phase!=='loading'&&phase!=='finishing'))return
    render(motion.sample(now))
    if(motion.settled){
      if(phase==='finishing'){complete();return}
      panel.classList.add('startup-waiting')
      // Settled animation does no work until the next real milestone.
      return
    }
    schedule()
  }
  function motionPreferenceChanged(){
    // Once the static artwork has been exposed, do not reverse or replay it
    // if the operating-system preference changes before startup completes.
    if(!media.matches)return
    staticMode=true;cancelFrame();panel.classList.remove('startup-waiting')
    if(phase==='finishing')complete()
    else if(phase==='loading')render(1)
  }
  function visibilityChanged(){
    if(document.hidden&&phase==='finishing')complete()
  }
  function milestone(stage,fraction=0){
    if(phase!=='loading')return
    const stages={fetch:.10+.44*clamp(fraction),verified:.60,decoded:.70,compiled:.82,restoring:.88}
    const messages={fetch:'Loading game engine',verified:'Verifying and unpacking engine',decoded:'Preparing puzzle engine',compiled:'Opening saved game',restoring:'Restoring local game'}
    if(!Object.hasOwn(stages,stage))return
    const index=Object.keys(stages).indexOf(stage)
    if(index<stageIndex)return
    stageIndex=index
    if(status.textContent!==messages[stage])status.textContent=messages[stage]
    if(panel.dataset.stage!==stage)panel.dataset.stage=stage
    if(!staticMode&&motion.retarget(stages[stage],performance.now())){
      panel.classList.remove('startup-waiting');schedule()
    }
  }
  function finish(reducedMotion=false){
    if(finishPromise)return finishPromise
    if(phase!=='loading')return Promise.resolve()
    phase='finishing'
    finishPromise=new Promise(resolve=>{resolveFinish=resolve})
    panel.classList.remove('startup-waiting');panel.dataset.stage='ready'
    status.textContent='Game ready'
    if(staticMode||media.matches||reducedMotion||document.hidden||motion.value>=.999){
      complete();return finishPromise
    }
    // The final animation starts on real readiness, without a minimum dwell.
    // The timeout and visibility handling also cover suspended animation frames.
    motion.retarget(1,performance.now(),readyMotionMs)
    timer=setTimeout(complete,readyMotionMs)
    schedule()
    return finishPromise
  }
  function fail(){
    if(phase==='failed')return
    phase='failed';cleanup()
    panel.dataset.stage='failed'
    for(const control of main.querySelectorAll('button,input,select'))control.disabled=true
    dismiss();resolveFinish?.()
  }
  media.addEventListener('change',motionPreferenceChanged)
  document.addEventListener('visibilitychange',visibilityChanged)
  panel.dataset.stage='fetch'
  if(staticMode)render(1)
  else {render(0);motion.retarget(.10,performance.now());schedule()}
  return {milestone,finish,fail}
}
