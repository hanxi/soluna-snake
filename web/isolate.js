const revision="BUILD_REVISION"
const online="BUILD_ONLINE"==="yes"
const prefix="pebble:"+self.registration.scope+":"
const current=prefix+revision
const assetURL=path=>self.registration.scope+path+"?v="+revision
const assets=[
  "index.html","frames.js","display.js","manifest.webmanifest",
  "icons/180.png","icons/192.png","icons/512.png",
  "player.js","lite.js","lite.wasm","main.zip","asset.zip","soluna.js","soluna.wasm"
]
if (online) assets.push("snake_net.wasm")

self.addEventListener("install",event=>event.waitUntil((async()=>{
  const cache=await caches.open(current)
  try {
    await cache.addAll(assets.map(path=>new Request(assetURL(path),{cache:"reload"})))
  } catch (error) {
    if (!(await cache.keys()).length) await caches.delete(current)
    throw error
  }
  const page=await cache.match(assetURL("index.html"))
  if (!(await page.text()).includes("?v="+revision+"'")) {
    await caches.delete(current)
    throw Error("Release changed during installation")
  }
  await self.skipWaiting()
})()))
self.addEventListener("activate",event=>event.waitUntil((async()=>{
  await self.clients.claim()
  for (const key of await caches.keys()) {
    if (key.startsWith(prefix) && key!==current) await caches.delete(key)
  }
})()))
self.addEventListener("message",event=>{
  if (event.data==="revision") event.source.postMessage({pebbleRevision:revision})
})
self.addEventListener("fetch",event=>{
  const request=event.request
  const scope=self.registration.scope
  if (request.method!=="GET" || !request.url.startsWith(scope)) return
  const path=request.url.slice(scope.length).split("?")[0] || "index.html"
  if (!assets.includes(path)) return
  event.respondWith((async()=>{
    const response=await caches.match(assetURL(path),{cacheName:current}) || await fetch(request)
    if (request.mode!=="navigate" && request.destination!=="worker") return response
    const headers=new Headers(response.headers)
    headers.set("Cross-Origin-Opener-Policy","same-origin")
    headers.set("Cross-Origin-Embedder-Policy","require-corp")
    return new Response(response.body,{headers,status:response.status,statusText:response.statusText})
  })())
})
