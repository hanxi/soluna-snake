import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"

const dir=path.resolve(process.argv[2])
const read=file=>fs.readFileSync(path.join(dir,file),"utf8")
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
assert.equal(cache.has(scope+"snake_net.wasm?v="+version),read("index.html").includes("snake_net.wasm"))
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

let reloads=0
globalThis.location={reload(){reloads++}}
const frames=await import("../web/frames.js")
frames.activity("[Pebble] frame play")
frames.reloadOnMenu()
frames.activity("[Pebble] frame paused")
assert.equal(reloads,0)
frames.activity("[Pebble] frame menu")
assert.equal(reloads,1)
console.log("PWA package, offline routes, isolation and deferred update passed")
