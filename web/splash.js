// Approved constellation geometry lives in index.html. Animation advances
// only to real engine/restore milestones; it never estimates a load duration.
const clamp=n=>Math.max(0,Math.min(1,n))
const ease=n=>1-Math.pow(1-n,3)

export function createStartupSplash(){
  const panel=document.getElementById('startupSplash')
  const main=document.querySelector('main')
  const status=document.getElementById('startupStatus')
  const edges=[...panel.querySelectorAll('.startup-edge')]
  const nodes=[...panel.querySelectorAll('.startup-node')]
  const word=document.getElementById('startupWord')
  const media=matchMedia('(prefers-reduced-motion: reduce)')
  let progress=0,target=.10,frame=0,finished=false
  function render(value){
    progress=value
    for(const edge of edges){
      const t=clamp((value-Number(edge.dataset.start))/(Number(edge.dataset.end)-Number(edge.dataset.start)))
      edge.style.strokeDashoffset=String(1-t);edge.style.opacity=t>0?'1':'0'
    }
    for(const node of nodes){
      const t=ease(clamp((value-Number(node.dataset.at))/.055))
      node.style.opacity=String(t);node.style.transform='scale('+(.66+.34*t)+')'
    }
    const t=ease(clamp((value-.79)/.21))
    word.style.opacity=String(t);word.style.transform='translateY('+7*(1-t)+'px)'
  }
  function reveal(){
    if(finished)return
    if(media.matches){
      render(1);panel.classList.remove('startup-waiting')
    }else {
      // Real completed work bounds every frame. There is no simulated
      // progress or load percentage when the network, decode or compile waits.
      if(progress>target)render(target)
      else render(Math.min(target,progress+.025))
      panel.classList.toggle('startup-waiting',progress>=target)
    }
    frame=requestAnimationFrame(reveal)
  }
  function milestone(stage,fraction=0){
    if(finished)return
    const stages={fetch:.10+.44*clamp(fraction),verified:.60,decoded:.70,compiled:.82,restoring:.88}
    const messages={fetch:'Loading game engine',verified:'Verifying and unpacking engine',decoded:'Preparing puzzle engine',compiled:'Opening saved game',restoring:'Restoring local game'}
    if(!(stage in stages))return
    target=Math.max(target,stages[stage])
    if(status.textContent!==messages[stage])status.textContent=messages[stage]
    if(panel.dataset.stage!==stage)panel.dataset.stage=stage
  }
  function dismiss(){
    panel.hidden=true;main.inert=false
  }
  async function finish(reducedMotion=false){
    if(finished)return
    finished=true;cancelAnimationFrame(frame)
    panel.classList.remove('startup-waiting');panel.dataset.stage='ready'
    status.textContent='Game ready'
    if(media.matches||reducedMotion||document.hidden||progress>=.999){
      render(1);dismiss();return
    }
    // Readiness, not a fixed dwell, starts the last bounded animation.
    const from=progress,duration=240,start=performance.now()
    await new Promise(resolve=>{
      let done=false,timer
      function complete(){
        if(done)return;done=true;clearTimeout(timer);cancelAnimationFrame(frame);render(1);resolve()
      }
      function tick(now){
        if(done)return
        const t=clamp((now-start)/duration)
        render(from+(1-from)*ease(t))
        if(t>=1)complete();else frame=requestAnimationFrame(tick)
      }
      frame=requestAnimationFrame(tick)
      // Background tabs can suspend animation frames; never block readiness.
      timer=setTimeout(complete,320)
    })
    dismiss()
  }
  function fail(){
    finished=true;cancelAnimationFrame(frame);panel.classList.remove('startup-waiting')
    panel.dataset.stage='failed'
    for(const control of main.querySelectorAll('button,input,select'))control.disabled=true
    dismiss()
  }
  if(media.matches)render(1)
  else render(0)
  panel.dataset.stage='fetch';frame=requestAnimationFrame(reveal)
  return {milestone,finish,fail}
}
