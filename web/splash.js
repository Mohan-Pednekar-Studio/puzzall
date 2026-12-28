// This is a cinematic introduction, not an estimate of loading progress.
// The status describes actual loader stages; only actual readiness can dismiss.
const clamp=n=>Math.max(0,Math.min(1,n))
const smooth=n=>n*n*(3-2*n)
const segment=(value,start,end)=>clamp((value-start)/(end-start))
export const introMotionMs=2600
export const readyMotionMs=380

export function createIntroMotion(start){
  let value=0,accelerated=null
  return {
    accelerate(now){
      if(accelerated)return accelerated.duration
      // Never extend an already completed nominal intro.
      if(now-start>=introMotionMs||value>=1)return 0
      const duration=Math.min(readyMotionMs,(1-value)*introMotionMs,introMotionMs-(now-start))
      if(duration<=0)return 0
      accelerated={start:now,from:value,duration}
      return duration
    },
    sample(now){
      if(!accelerated)value=Math.max(value,clamp((now-start)/introMotionMs))
      else{
        const {start,from,duration}=accelerated
        const t=clamp((now-start)/duration)
        // Hermite interpolation starts at nominal velocity and settles to
        // zero. The bounded tangent prevents overshoot and discontinuity.
        const m=clamp(duration/(introMotionMs*(1-from)))
        const eased=(m-2)*t*t*t+(3-2*m)*t*t+m*t
        value=Math.max(value,Math.min(1,from+(1-from)*eased))
        if(t===1)value=1
      }
      return value
    },
    get value(){return value},
    get settled(){return value===1}
  }
}

export function createStartupSplash(){
  const panel=document.getElementById('startupSplash')
  const main=document.querySelector('main')
  const status=document.getElementById('startupStatus')
  const edges=[...panel.querySelectorAll('.startup-edge')]
  const nodes=[...panel.querySelectorAll('.startup-node')]
  const word=document.getElementById('startupWord')
  const wipe=document.getElementById('startupLatinWipe')
  const light=document.getElementById('startupLatinLight')
  const hindi=document.getElementById('startupHindi')
  const subtitle=document.getElementById('startupSubtitle')
  const comet=document.getElementById('startupComet')
  const media=matchMedia('(prefers-reduced-motion: reduce)')
  const motion=createIntroMotion(performance.now())
  let phase='loading',staticMode=media.matches,frame=null,timer=null,finishPromise=null,resolveFinish=null,stageIndex=0
  function render(value){
    const constellation=segment(value,0,.47)
    for(const edge of edges){
      const t=segment(constellation,Number(edge.dataset.start),Number(edge.dataset.end))
      edge.style.strokeDashoffset=String(1-smooth(t));edge.style.opacity=String(smooth(clamp(t/.12)))
    }
    for(const node of nodes){
      const t=smooth(segment(constellation,Number(node.dataset.at),Number(node.dataset.at)+.055))
      node.style.opacity=String(t);node.style.transform='scale('+(.86+.14*t)+')'
    }
    word.style.opacity=String(smooth(segment(value,.40,.46)));word.style.transform='none'
    const latin=smooth(segment(value,.43,.81))
    wipe.setAttribute('width',String(1050*latin))
    light.setAttribute('x',String(388+1050*latin-60))
    light.setAttribute('opacity',String(smooth(clamp(latin/.10))*smooth(clamp((1-latin)/.12))))
    const hindiProgress=smooth(segment(value,.74,.923))
    hindi.style.opacity=String(hindiProgress);hindi.style.transform='translateY('+4*(1-hindiProgress)+'px)'
    const subtitleProgress=smooth(segment(value,.88,1))
    subtitle.style.opacity=String(subtitleProgress)
    comet.style.opacity=String(smooth(segment(value,.90,1)))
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
      // Completed cinematic: hold the full logo; no redraw or fake progress.
      return
    }
    schedule()
  }
  function motionPreferenceChanged(){
    if(!media.matches)return
    staticMode=true;cancelFrame();panel.classList.remove('startup-waiting')
    if(phase==='finishing')complete()
    else if(phase==='loading')render(1)
  }
  function visibilityChanged(){
    if(document.hidden&&phase==='finishing')complete()
  }
  function milestone(stage){
    if(phase!=='loading')return
    const messages={fetch:'Loading game engine',verified:'Verifying and unpacking engine',decoded:'Preparing puzzle engine',compiled:'Opening saved game',restoring:'Restoring local game'}
    if(!Object.hasOwn(messages,stage))return
    const index=Object.keys(messages).indexOf(stage)
    if(index<stageIndex)return
    stageIndex=index
    if(status.textContent!==messages[stage])status.textContent=messages[stage]
    if(panel.dataset.stage!==stage)panel.dataset.stage=stage
  }
  function finish(reducedMotion=false){
    if(finishPromise)return finishPromise
    if(phase!=='loading')return Promise.resolve()
    phase='finishing'
    finishPromise=new Promise(resolve=>{resolveFinish=resolve})
    panel.classList.remove('startup-waiting');panel.dataset.stage='ready'
    status.textContent='Game ready'
    if(staticMode||media.matches||reducedMotion||document.hidden||motion.settled){
      complete();return finishPromise
    }
    const duration=motion.accelerate(performance.now())
    if(!duration){complete();return finishPromise}
    timer=setTimeout(complete,duration)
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
  else {render(0);schedule()}
  return {milestone,finish,fail}
}
