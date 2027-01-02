import assert from "node:assert/strict"
import {selectRenderer,updateControls,fitViewport} from "../web/display.js"

{
  const env=new EventTarget(),style={},sizes=[]
  const view=env.visualViewport=Object.assign(new EventTarget(),{
    width:390,height:844,offsetTop:0,offsetLeft:0
  })
  env.document=new EventTarget()
  let frame,inset=34,observe
  env.requestAnimationFrame=fn=>{frame=fn}
  env.ResizeObserver=class {
    constructor(fn){observe=fn}
    observe(){}
  }
  const canvas={
    parentElement:{style},
    get clientWidth(){return parseFloat(style.width)},
    get clientHeight(){return parseFloat(style.height)-inset}
  }
  fitViewport(canvas,env)
  assert.equal(canvas.clientHeight,810)
  env.addEventListener("resize",()=>sizes.push([canvas.clientWidth,canvas.clientHeight]))
  env.document.hidden=true
  env.document.dispatchEvent(new Event("visibilitychange"))
  view.height=780
  env.document.hidden=false
  env.document.dispatchEvent(new Event("visibilitychange"))
  frame()
  assert.deepEqual(sizes,[[390,746]])
  Object.assign(view,{width:844,height:390,offsetTop:8})
  view.dispatchEvent(new Event("resize"))
  frame()
  assert.equal(style.top,"8px")
  assert.deepEqual(sizes.at(-1),[844,356])
  inset=20
  observe()
  frame()
  assert.deepEqual(sizes.at(-1),[844,370])
  observe()
  frame()
  assert.equal(sizes.length,3)
}

function browser() {
  const memory=new Map()
  return {
    navigator:{
      userAgent:"Chrome",
      connection:{effectiveType:"4g",saveData:false},
      gpu:{requestAdapter:async()=>({info:{isFallbackAdapter:false}})}
    },
    isSecureContext:true,
    crossOriginIsolated:true,
    OffscreenCanvas:class {
      getContext(type) {
        assert.equal(type,"2d")
        return {getImageData(){}}
      }
    },
    SharedArrayBuffer,
    sessionStorage:{
      getItem:key=>memory.get(key),
      setItem:(key,value)=>memory.set(key,value),
      removeItem:key=>memory.delete(key)
    }
  }
}
const choose=(env,query)=>selectRenderer(env,new URLSearchParams(query))
async function check(env,renderer,reason,query) {
  const actual=await choose(env,query)
  assert.equal(actual.renderer,renderer)
  if (renderer==="canvas") assert.match(actual.reason,reason)
  else assert.equal(actual.reason,undefined)
}
const chrome=browser()
for (const speed of ["slow-2g","2g","3g","4g"]) {
  chrome.navigator.connection.effectiveType=speed
  await check(chrome,"webgpu")
}
for (const query of ["?lite","?lite=0","?lite=false","?quality=high"]) {
  await check(chrome,"webgpu",undefined,query)
}
await check(chrome,"canvas",/链接/,"?lite=1")
assert.ok((await choose(chrome,"?lite=1")).retry)
chrome.navigator.connection.saveData=true
await check(chrome,"canvas",/节省流量/)
assert.ok((await choose(chrome)).retry)
await check(chrome,"webgpu",undefined,"?lite=0")
delete chrome.navigator.connection
await check(chrome,"webgpu")

const noFont=browser()
delete noFont.OffscreenCanvas
await check(noFont,"canvas",/系统字体/)
noFont.OffscreenCanvas=class {getContext(){return null}}
await check(noFont,"canvas",/系统字体/)
noFont.OffscreenCanvas=class {getContext(){return {getImageData(){throw Error("denied")}}}}
await check(noFont,"canvas",/系统字体/)
const limited=browser()
delete limited.SharedArrayBuffer
await check(limited,"canvas",/共享内存/)
for (const adapter of [{info:{isFallbackAdapter:true}},{isFallbackAdapter:true}]) {
  limited.navigator.gpu.requestAdapter=async()=>adapter
  await check(limited,"canvas",/软件渲染/,"?lite=0")
}
limited.navigator.gpu.requestAdapter=async()=>null
await check(limited,"canvas",/图形设备/)
limited.navigator.gpu.requestAdapter=async()=>{ throw Error("device") }
await check(limited,"canvas",/无法启动/)
delete limited.navigator.gpu
await check(limited,"canvas",/未提供/)
limited.isSecureContext=false
await check(limited,"canvas",/HTTPS/)

const sw=browser()
sw.crossOriginIsolated=false
await check(sw,"canvas",/跨源隔离/)
let registrations=0
sw.navigator.serviceWorker={
  controller:{},
  async register(url) {
    assert.equal(url,"./isolate.js")
    registrations++
    return {active:null}
  },
  ready:Promise.resolve({})
}
await check(sw,"reload")
await check(sw,"canvas",/重新加载/)
assert.equal(registrations,1)
await check(sw,"reload")
sw.crossOriginIsolated=true
await check(sw,"webgpu")
assert.equal(sw.sessionStorage.getItem("pebble.isolating"),undefined)
sw.navigator.userAgent="MicroMessenger/8"
await check(sw,"webgpu")
sw.crossOriginIsolated=false
await check(sw,"canvas",/微信/)
assert.equal(registrations,2)
sw.navigator.userAgent="Chrome"
sw.navigator.serviceWorker.register=async()=>{ throw Error("blocked") }
await check(sw,"canvas",/跨源隔离/)
Object.defineProperty(sw,"sessionStorage",{get(){throw Error("blocked")}})
await check(sw,"canvas",/跨源隔离/)
sw.crossOriginIsolated=true
await check(sw,"webgpu")
console.log("renderer selection, download preferences and bounded isolation retry passed")

// A link can preview High without replacing the local preference. When the
// user chooses a setting, remove just the preview from the current URL.
const saved=new Map([["pebble.quality","low"]])
Object.defineProperty(globalThis,"localStorage",{configurable:true,value:{
  getItem:key=>saved.get(key),
  setItem:(key,value)=>saved.set(key,value)
}})
globalThis.window=new EventTarget()
globalThis.location=new URL("https://example.org/game/?lite=1&quality=high#start")
globalThis.history={replaceState(_,title,url){ globalThis.location=url }}
let changes=0
window.addEventListener("resize",()=>changes++)
const settings=await import("../web/frames.js?preview")
assert.equal(settings.quality,"high")
assert.equal(saved.get("pebble.quality"),"low")
settings.setQuality("auto")
assert.equal(changes,1)
assert.equal(location.href,"https://example.org/game/?lite=1#start")
assert.equal(saved.get("pebble.quality"),"auto")
settings.setQuality("low")
location.search="?quality=unknown"
const stored=await import("../web/frames.js?stored")
assert.equal(stored.quality,"low")
Object.defineProperty(globalThis,"localStorage",{get(){throw Error("blocked")}})
const privateTab=await import("../web/frames.js?private")
assert.equal(privateTab.quality,"auto")
privateTab.setQuality("high")
assert.equal(privateTab.quality,"high")
console.log("quality preview, URL preservation and storage restrictions passed")

{
  const button={hidden:true},status={}
  let revision="first",requests=0,installs=0,probes=0
  const worker=Object.assign(new EventTarget(),{
    scriptURL:"https://example.org/game/isolate.js?v=second",state:"installing"
  })
  const env={
    document:{hidden:false},
    navigator:{onLine:true,serviceWorker:{controller:{postMessage(message){
      assert.equal(message,"revision")
      probes++
    }}}},
    async fetch(url,opts){
      requests++
      assert.match(url,/^\.\/revision\.txt\?t=\d+$/)
      assert.equal(opts.cache,"no-store")
      return new Response(revision)
    }
  }
  const background=updateControls(env,"?v=first",async latest=>{
    assert.equal(latest,"second")
    installs++
    return {installing:worker}
  },button,status)
  assert.equal(button.hidden,false)
  env.document.hidden=true
  await background()
  assert.equal(requests,0)
  env.document.hidden=false
  env.navigator.onLine=false
  await button.onclick()
  assert.match(status.textContent,/离线/)
  env.navigator.onLine=true
  await button.onclick()
  assert.match(status.textContent,/最新/)
  assert.equal(installs,0)
  revision="<html>"
  await button.onclick()
  assert.match(status.textContent,/重试/)
  assert.equal(installs,0)
  revision="second"
  worker.state="redundant"
  await button.onclick()
  assert.match(status.textContent,/失败/)
  assert.equal(button.disabled,false)
  worker.state="installing"
  const pending=background()
  assert.equal(button.onclick(),pending)
  await new Promise(resolve=>setImmediate(resolve))
  assert.equal(button.disabled,true)
  assert.match(status.textContent,/下载/)
  assert.equal(probes,0)
  worker.state="activated"
  worker.dispatchEvent(new Event("statechange"))
  await pending
  assert.equal(probes,1)
  assert.equal(installs,2)
  assert.equal(button.disabled,false)
  assert.match(status.textContent,/就绪/)
  console.log("manual update, offline, retry, deduplication and worker activation passed")
}
