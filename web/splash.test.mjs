import test from 'node:test'
import assert from 'node:assert/strict'
import {createIntroMotion,createStartupSplash,introMotionMs,readyMotionMs} from './splash.js'

test('nominal intro is independent of loader milestones and refresh rate',()=>{
  const a=createIntroMotion(0),b=createIntroMotion(0)
  for(const now of [100,200,500,1000,2000])b.sample(now)
  assert.equal(a.sample(2000),b.value)
  assert.equal(a.sample(2600),1);assert.equal(a.sample(5000),1)
  assert.equal(introMotionMs,2600)
})

test('early readiness smoothly accelerates remaining displayed motion without overshoot',()=>{
  for(const now of [0,500,1300,2450]){
    const motion=createIntroMotion(0),displayed=motion.sample(now)
    const duration=motion.accelerate(now)
    assert.ok(duration<=380&&duration>0)
    assert.equal(motion.sample(now),displayed)
    let previous=displayed
    for(let i=1;i<=10;i++){
      const value=motion.sample(now+duration*i/10)
      assert.ok(value>=previous&&value<=1)
      previous=value
    }
    assert.equal(motion.value,1)
  }
  assert.equal(createIntroMotion(0).accelerate(2600),0)
  assert.equal(readyMotionMs,380)
})

// Deterministic lifecycle unit harness only. The actual browser held-engine
// regression separately verifies the user-visible splash and real save readiness.
function harness(t,initialReduced=false){
  let now=0,next=1
  const frames=new Map(),timers=new Map(),mediaListeners=new Set(),documentListeners=new Set()
  const control={disabled:false},main={inert:true,querySelectorAll:()=>[control]}
  const edge={dataset:{start:0,end:1},style:{}},node={dataset:{at:0},style:{}}
  const classes=new Set(),word={style:{}},status={textContent:''}
  const element=()=>({style:{},attrs:{},setAttribute(k,v){this.attrs[k]=v}})
  const wipe=element(),light=element(),hindi=element(),subtitle=element(),comet=element()
  const panel={hidden:false,dataset:{},classList:{add:k=>classes.add(k),remove:k=>classes.delete(k)},querySelectorAll:key=>key==='.startup-edge'?[edge]:[node]}
  const media={matches:initialReduced,addEventListener:(_,fn)=>mediaListeners.add(fn),removeEventListener:(_,fn)=>mediaListeners.delete(fn)}
  const document={hidden:false,getElementById:key=>({startupSplash:panel,startupStatus:status,startupWord:word,startupLatinWipe:wipe,startupLatinLight:light,startupHindi:hindi,startupSubtitle:subtitle,startupComet:comet})[key],querySelector:()=>main,addEventListener:(_,fn)=>documentListeners.add(fn),removeEventListener:(_,fn)=>documentListeners.delete(fn)}
  const overrides={document,matchMedia:()=>media,performance:{now:()=>now},
    requestAnimationFrame:fn=>{const id=next++;frames.set(id,fn);return id},
    cancelAnimationFrame:id=>frames.delete(id),setTimeout:(fn,ms)=>{const id=next++;timers.set(id,{fn,due:now+ms});return id},
    clearTimeout:id=>timers.delete(id)}
  for(const [key,value] of Object.entries(overrides)){
    const descriptor=Object.getOwnPropertyDescriptor(globalThis,key)
    Object.defineProperty(globalThis,key,{configurable:true,writable:true,value})
    t.after(()=>{if(descriptor)Object.defineProperty(globalThis,key,descriptor);else delete globalThis[key]})
  }
  const startup=createStartupSplash()
  function tick(time,draw=true){
    now=time
    if(draw){const pending=[...frames.values()];frames.clear();for(const fn of pending)fn(time)}
    for(const [id,{fn,due}] of [...timers])if(due<=now&&timers.delete(id))fn()
  }
  return {startup,tick,frames,timers,mediaListeners,documentListeners,media,document,panel,main,control,word,edge,status,classes,wipe,light,hindi,subtitle,comet}
}

test('held loading draws constellation, Latin, Hindi/subtitle and comet in order, then holds without false readiness',async t=>{
  const h=harness(t)
  h.tick(850)
  assert.equal(h.wipe.attrs.width,'0');assert.equal(h.hindi.style.opacity,'0')
  h.tick(1300)
  assert.ok(Number(h.wipe.attrs.width)>0&&Number(h.wipe.attrs.width)<1050)
  assert.ok(Number(h.light.attrs.opacity)>0);assert.equal(h.hindi.style.opacity,'0')
  h.tick(2120)
  assert.equal(h.wipe.attrs.width,'1050');assert.equal(h.light.attrs.opacity,'0')
  assert.ok(Number(h.hindi.style.opacity)>0);assert.equal(h.comet.style.opacity,'0')
  h.tick(2600)
  assert.equal(h.subtitle.style.opacity,'1');assert.equal(h.comet.style.opacity,'1')
  assert.equal(h.frames.size,0);assert.ok(h.classes.has('startup-waiting'))
  assert.equal(h.panel.dataset.stage,'fetch');assert.equal(h.main.inert,true);assert.equal(h.panel.hidden,false)
  h.startup.milestone('verified');h.startup.milestone('fetch')
  assert.equal(h.panel.dataset.stage,'verified');assert.equal(h.frames.size,0)
  h.tick(3000)
  await h.startup.finish()
  assert.equal(h.panel.hidden,true);assert.equal(h.main.inert,false)
  assert.equal(h.frames.size,0);assert.equal(h.timers.size,0)
  assert.equal(h.mediaListeners.size,0);assert.equal(h.documentListeners.size,0)
})

test('immediate real readiness accelerates even without an initial frame; timeout cap no forced dwell',async t=>{
  const h=harness(t)
  const p=h.startup.finish()
  assert.equal(h.panel.dataset.stage,'ready');assert.equal(h.main.inert,true)
  assert.equal(h.startup.finish(),p)
  h.tick(379,false);assert.equal(h.panel.hidden,false)
  h.tick(380,false);await p
  assert.equal(h.panel.hidden,true);assert.equal(h.main.inert,false);assert.equal(h.word.style.opacity,'1')
  assert.equal(h.frames.size,0);assert.equal(h.timers.size,0)
})

test('late readiness dismisses immediately even if the nominal animation frame was suspended',async t=>{
  const h=harness(t);h.tick(3000,false)
  await h.startup.finish()
  assert.equal(h.panel.hidden,true);assert.equal(h.frames.size,0);assert.equal(h.timers.size,0)
})

test('OS Reduce Motion dismisses immediately, with no replay or extra wait',async t=>{
  const h=harness(t,true)
  assert.equal(h.word.style.opacity,'1');assert.equal(h.frames.size,0)
  h.media.matches=false;for(const fn of h.mediaListeners)fn()
  h.startup.milestone('verified');assert.equal(h.word.style.opacity,'1')
  await h.startup.finish()
  assert.equal(h.panel.hidden,true);assert.equal(h.timers.size,0)
})

test('failure cancels pending completion and cannot reopen or enable controls',async t=>{
  const h=harness(t)
  const p=h.startup.finish()
  const oldFrame=[...h.frames.values()][0]
  const oldTimer=[...h.timers.values()][0].fn
  h.startup.fail();await p
  oldFrame(999);oldTimer()
  assert.equal(h.panel.dataset.stage,'failed');assert.equal(h.control.disabled,true)
  assert.equal(h.panel.hidden,true);assert.equal(h.frames.size,0);assert.equal(h.timers.size,0)
})

test('switching Reduce Motion during finish cancels the frame and dismisses immediately',async t=>{
  const h=harness(t)
  const p=h.startup.finish()
  h.media.matches=true;for(const fn of h.mediaListeners)fn()
  await p
  assert.equal(h.panel.hidden,true);assert.equal(h.word.style.opacity,'1')
  assert.equal(h.frames.size,0);assert.equal(h.timers.size,0)
})

test('validated saved Reduce Motion dismisses immediately despite OS animated preference',async t=>{
  const h=harness(t)
  h.tick(100)
  assert.equal(h.panel.hidden,false)
  await h.startup.finish(true)
  assert.equal(h.panel.hidden,true);assert.equal(h.word.style.opacity,'1')
  assert.equal(h.frames.size,0);assert.equal(h.timers.size,0)
})

test('a hidden page finishes without a delayed callback or replay',async t=>{
  const h=harness(t)
  const p=h.startup.finish()
  h.document.hidden=true;for(const fn of h.documentListeners)fn()
  await p
  assert.equal(h.panel.hidden,true);assert.equal(h.frames.size,0);assert.equal(h.timers.size,0)
})
