// Simulate browser refreshes deterministically, including a high-refresh phone.
import assert from "node:assert/strict"
import {adaptiveScale,drawTrail} from "../web/lite/player.js"

globalThis.window=new EventTarget()
globalThis.document=new EventTarget()
globalThis.devicePixelRatio=3
globalThis.matchMedia=()=>({matches:true})
let next,id=0
globalThis.requestAnimationFrame=fn=>{
  assert.equal(next,undefined)
  next=fn
  return ++id
}
globalThis.cancelAnimationFrame=key=>{
  assert.equal(key,id)
  next=undefined
}
let frames=await import("../web/frames.js")
const activity=mode=>assert.ok(frames.activity("[Pebble] frame "+mode))
let draws=0,now=0
function paint() {
  draws++
  frames.requestFrame(paint)
}
function refresh(rate) {
  draws=0
  for (let i=0;i<rate;i++) {
    now+=1000/rate
    const callback=next
    next=undefined
    if (callback) callback(now)
  }
  return draws
}
assert.equal(frames.pixelRatio,1.5)
assert.equal(frames.activity("unrelated log"),false)
frames.requestFrame(paint)
for (const rate of [60,90,120,144]) {
  activity("menu")
  assert.equal(refresh(rate),20)
  activity("play")
  assert.equal(refresh(rate),60)
  activity("waiting")
  assert.equal(refresh(rate),30)
}
activity("paused")
refresh(120)
assert.equal(next,undefined)
assert.equal(refresh(120),0)
window.dispatchEvent(new Event("pointermove"))
assert.equal(refresh(120),0)
window.dispatchEvent(Object.assign(new Event("pointermove"),{buttons:1}))
assert.equal(refresh(120),1)
window.dispatchEvent(new Event("keydown"))
assert.equal(refresh(120),1)
const active={
  state:"running",
  async suspend() { this.state="suspended" },
  async resume() { this.state="running" },
}
const locked={...active,state:"suspended"}
frames.suspendInBackground(()=>[active,locked,undefined])
activity("play")
document.hidden=true
document.dispatchEvent(new Event("visibilitychange"))
assert.equal(next,undefined)
assert.equal(refresh(120),0)
assert.equal(active.state,"suspended")
document.hidden=false
document.dispatchEvent(new Event("visibilitychange"))
assert.equal(refresh(120),60)
assert.equal(active.state,"running")
assert.equal(locked.state,"suspended")
globalThis.innerWidth=1200
globalThis.innerHeight=1200
window.dispatchEvent(new Event("resize"))
assert.equal(frames.pixelRatio,1)
activity("paused")

// An ordinary desktop can use a high refresh rate, but a 4K or HiDPI
// screen shouldn't create an unbounded backing store.
globalThis.window=new EventTarget()
globalThis.document=new EventTarget()
globalThis.matchMedia=()=>({matches:false})
globalThis.innerWidth=3840
globalThis.innerHeight=2160
frames=await import("../web/frames.js?desktop")
assert.equal(frames.pixelRatio,2/3)
globalThis.innerWidth=1280
globalThis.innerHeight=720
window.dispatchEvent(new Event("resize"))
assert.equal(frames.pixelRatio,2)
frames.requestFrame(paint)
activity("play")
for (const rate of [60,90,120,144]) {
  activity("play")
  assert.equal(refresh(rate),Math.min(rate,120))
}
console.log("frame pacing, DPI budgets, input wake, pause and visibility passed")

function sample(scale,dt,n) {
  let result
  for(let i=0;i<n;i++) result=scale("play",dt)
  return result
}
const large=adaptiveScale(2560,1440)
assert.equal(sample(large,1000/60,200),1)
assert.equal(large("play",2000),1)
assert.equal(sample(large,25,59),1)
assert.equal(large("play",25),.8)
assert.equal(sample(large,1000/60,900),.8)
assert.equal(sample(large,25,60),.5)
assert.equal(large("paused",1000),.5)
assert.equal(large("menu",100),1)
assert.equal(sample(adaptiveScale(1280,720),25,120),.7)
assert.equal(sample(adaptiveScale(390,844),25,120),1)
console.log("sustained slow frames, stable resolution and reset passed")

// Exercise the Canvas geometry without a browser. Inspect the outer layer
// before the highlight, since its radii are exactly the input radii.
function outlines(points) {
  const paths=[]
  const ctx={
    beginPath() { this.lines=[]; this.caps=[] },
    lineTo(x,y) { this.lines.push([x,y]) },
    arc(x,y,r) { this.caps.push([x,y,r]) },
    fill() { if (this.fillStyle==="rim") paths.push({lines:this.lines,caps:this.caps}) }
  }
  drawTrail(ctx,Float32Array.from(points.flat()),["rim","light"])
  return paths
}
const straight=Array.from({length:33},(_,i)=>[4*i,0,20])
const [line]=outlines(straight)
assert.ok(line.lines.length<straight.length)
assert.deepEqual(line.caps,[[128,0,20],[0,0,20]])
const bent=straight.map(p=>p.slice())
bent[5][1]=1
bent[13][2]=26
bent[32][2]=5
const [curve,point]=outlines([...bent,[400,50,25]])
assert.deepEqual(curve.caps,[[128,0,5],[0,0,20]])
assert.ok(curve.lines.some(([x,y])=>x===20 && y===-19))
assert.ok(curve.lines.some(([x,y])=>x===52 && y===-26))
assert.deepEqual(point.caps,[[400,50,25],[400,50,25]])
console.log("trail simplification, bends, meal, taper and disconnected caps passed")
