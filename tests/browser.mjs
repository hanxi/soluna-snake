import assert from "node:assert/strict"
import {selectRenderer} from "../web/display.js"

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
