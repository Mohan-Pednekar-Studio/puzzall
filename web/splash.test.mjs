import test from 'node:test'
import assert from 'node:assert/strict'
import {createEarnedMotion,createStartupSplash,readyMotionMs} from './splash.js'

test('earned milestone motion is refresh-rate independent and never exceeds earned target',()=>{
  const sample=steps=>{
    const motion=createEarnedMotion()
    motion.retarget(.54,0)
    let previous=0
    for(const now of steps){const value=motion.sample(now);assert.ok(value>=previous&&value<=.54);previous=value}
    return motion.value
  }
  assert.equal(sample([120]),sample([30,60,90,120]))
  assert.equal(sample([220]),.54)
  assert.equal(sample([5000]),.54)
})

test('retarget starts from displayed value, ignores stale targets and settles exactly',()=>{
  const motion=createEarnedMotion()
  motion.retarget(.10,0)
  const displayed=motion.sample(50)
  assert.ok(displayed>0&&displayed<.10)
  assert.equal(motion.retarget(.70,55),true)
  assert.equal(motion.value,displayed)
  assert.equal(motion.sample(55),displayed)
  assert.equal(motion.retarget(.60,60),false)
  assert.equal(motion.retarget(.70,61),false)
  assert.equal(motion.retarget(NaN,61),false)
  assert.ok(motion.sample(120)>displayed)
  assert.equal(motion.sample(275),.70)
  assert.equal(motion.settled,true)
  assert.equal(motion.retarget(1,300,readyMotionMs),true)
  assert.ok(motion.sample(579)<1)
  assert.equal(motion.sample(580),1)
  assert.equal(readyMotionMs,280)
})

// Deterministic lifecycle unit harness only. The actual browser held-engine
// regression separately verifies the user-visible splash and real save readiness.
function harness(t,initialReduced=false){
  let now=0,next=1
  const frames=new Map(),timers=new Map(),mediaListeners=new Set(),documentListeners=new Set()
  const control={disabled:false},main={inert:true,querySelectorAll:()=>[control]}
  const edge={dataset:{start:0,end:1},style:{}},node={dataset:{at:0},style:{}}
  const classes=new Set(),word={style:{}},status={textContent:''}
  const panel={hidden:false,dataset:{},classList:{add:k=>classes.add(k),remove:k=>classes.delete(k)},querySelectorAll:key=>key==='.startup-edge'?[edge]:[node]}
  const media={matches:initialReduced,addEventListener:(_,fn)=>mediaListeners.add(fn),removeEventListener:(_,fn)=>mediaListeners.delete(fn)}
  const document={hidden:false,getElementById:key=>({startupSplash:panel,startupStatus:status,startupWord:word})[key],querySelector:()=>main,addEventListener:(_,fn)=>documentListeners.add(fn),removeEventListener:(_,fn)=>documentListeners.delete(fn)}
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
  return {startup,tick,frames,timers,mediaListeners,documentListeners,media,document,panel,main,control,word,edge,status,classes}
}

test('waiting settles without frame work; only real readiness starts bounded final motion',async t=>{
  const h=harness(t)
  h.tick(220)
  assert.equal(h.frames.size,0);assert.ok(h.classes.has('startup-waiting'))
  h.startup.milestone('fetch',.5);h.tick(300)
  assert.equal(h.frames.size,1);assert.equal(h.panel.hidden,false)
  h.startup.milestone('verified');h.startup.milestone('fetch',1)
  assert.equal(h.panel.dataset.stage,'verified')
  h.tick(520)
  assert.equal(h.frames.size,0);assert.equal(h.panel.hidden,false)
  const p=h.startup.finish()
  assert.equal(h.panel.dataset.stage,'ready');assert.equal(h.main.inert,true)
  assert.equal(h.startup.finish(),p)
  h.tick(799,false);assert.equal(h.panel.hidden,false)
  h.tick(800,false);await p
  assert.equal(h.panel.hidden,true);assert.equal(h.main.inert,false);assert.equal(h.word.style.opacity,'1')
  assert.equal(h.frames.size,0);assert.equal(h.timers.size,0)
  assert.equal(h.mediaListeners.size,0);assert.equal(h.documentListeners.size,0)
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
