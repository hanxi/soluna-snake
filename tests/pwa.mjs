import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import {execFileSync} from "node:child_process"
import vm from "node:vm"
import {pathToFileURL} from "node:url"

const dir=path.resolve(process.argv[2])
const read=file=>fs.readFileSync(path.join(dir,file),"utf8")
const files=execFileSync("unzip",["-Z1",path.join(dir,"main.zip")],{encoding:"utf8"}).split("\n")
assert.ok(files.includes("art/paths.lua") && files.includes("art/shapes.lua"))
assert.ok(!files.some(file=>/\.(png|svg|ttf|ttc|otf|otc|woff2?)$/i.test(file)))
assert.ok(!files.some(file=>/^client\/(fonts\/|material\/|gradient\.lua)/.test(file)))
if (files.includes("endpoint.txt")) assert.ok(files.includes("client/systemfont.lua"))
const liteWasm=fs.readFileSync(path.join(dir,"lite.wasm"))
assert.ok(!liteWasm.includes("client/fonts/"))
assert.ok(liteWasm.includes("soluna_canvas.lua"))
assert.ok(liteWasm.includes(fs.readFileSync(new URL("../web/lite/canvas.lua",import.meta.url))))
for (const file of ["vg/paint.lua","vg/gradient.lua","vg/material/gradient.lua"]) {
  assert.ok(files.includes(file),file+" missing from WebGPU package")
  const source=fs.readFileSync(new URL("../3rd/soluna-vg/"+file,import.meta.url))
  assert.equal(liteWasm.includes(source),file==="vg/paint.lua",file)
}
// libtess2 uses setjmp. A generic MAIN_MODULE=2 build can omit its exception tag.
const wasm=file=>new WebAssembly.Module(fs.readFileSync(path.join(dir,file)))
const symbols=WebAssembly.Module.exports(wasm("soluna.wasm"))
for (const symbol of WebAssembly.Module.imports(wasm("snake.wasm"))) {
  if (symbol.kind!=="tag") continue
  assert.ok(symbols.some(s=>s.kind==="tag" && s.name===symbol.name),"missing "+symbol.name)
}
// The page supplies the game policy. The engine has no game-specific imports.
const engine=read("soluna.js")
for (const callback of ["solunaRequestFrame","solunaGetPixelRatio"]) {
  assert.ok(engine.includes(callback) && read("index.html").includes(callback),callback)
}
assert.ok(!engine.includes("frames.js"))
const manifest=JSON.parse(read("manifest.webmanifest"))
for (const icon of manifest.icons) {
  const data=fs.readFileSync(path.join(dir,icon.src))
  assert.equal(icon.sizes,data.readUInt32BE(16)+"x"+data.readUInt32BE(20))
}
const scope="https://example.com/soluna-snake/"
const cache=new Map(),events={}
let activated=false
const self={
  registration:{scope},addEventListener:(name,fn)=>{events[name]=fn},
  async skipWaiting(){activated=true},clients:{async claim(){}}
}
const caches={
  async open(){return {async match(url){return new Response(read(cache.get(url)))},async addAll(requests){
    for (const request of requests) {
      const file=request.url.slice(scope.length).split("?")[0]
      assert.equal(new URL(request.url).searchParams.get("v"),read("revision.txt").trim())
      assert.ok(fs.statSync(path.join(dir,file)).size)
      cache.set(request.url,file)
    }
  }}},
  async keys(){return []},
  async match(url){
    if (cache.has(url)) return new Response(cache.get(url))
  }
}
class RelativeRequest extends Request {
  constructor(url,opts){super(new URL(url,scope),opts)}
}
vm.runInNewContext(read("isolate.js"),{self,caches,Request:RelativeRequest,Response,Headers})
const waitUntil=promise=>promise
await events.install({waitUntil})
assert.ok(activated)
await events.activate({waitUntil})
let version
events.message({data:"revision",source:{postMessage:m=>{version=m.pebbleRevision}}})
assert.ok(read("index.html").includes("?v="+version))
assert.ok(cache.has(scope+"snake.wasm?v="+version))
assert.ok(read("index.html").includes("snake.wasm"))
async function get(url,mode) {
  let response
  events.fetch({request:{method:"GET",url:scope+url,mode},respondWith:p=>{response=p}})
  return response
}
const page=await get("?lite=1&quality=high","navigate")
assert.equal(await page.text(),"index.html")
assert.equal(page.headers.get("Cross-Origin-Embedder-Policy"),"require-corp")
assert.equal(page.headers.get("Cross-Origin-Opener-Policy"),"same-origin")
assert.equal(await (await get("lite.wasm?v="+version)).text(),"lite.wasm")
assert.equal(await get("private"),undefined)

// A controller change and the installer can both announce the same revision.
for (const initial of ["play","menu"]) {
  let reloads=0
  globalThis.location={reload(){reloads++}}
  const url=pathToFileURL(path.join(dir,"frames.js"))
  url.search=initial
  const frames=await import(url.href)
  frames.activity("[Pebble] frame "+initial)
  frames.reloadOnMenu()
  frames.reloadOnMenu()
  if (initial==="play") {
    frames.activity("[Pebble] frame paused")
    assert.equal(reloads,0)
    frames.activity("[Pebble] frame menu")
  }
  assert.equal(reloads,1)
  frames.reloadOnMenu()
  frames.activity("[Pebble] frame menu")
  assert.equal(reloads,1)
}
console.log("PWA package, offline routes, isolation and deferred update passed")
