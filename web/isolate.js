self.addEventListener("install", () => self.skipWaiting())
self.addEventListener("activate", event => event.waitUntil(self.clients.claim()))
self.addEventListener("fetch", event => {
  const request = event.request
  if (request.method !== "GET" || !request.url.startsWith(self.registration.scope)) return
  if (request.mode !== "navigate" && request.destination !== "worker") return
  event.respondWith(fetch(event.request).then(response => {
    const headers = new Headers(response.headers)
    headers.set("Cross-Origin-Opener-Policy", "same-origin")
    headers.set("Cross-Origin-Embedder-Policy", "require-corp")
    return new Response(response.body, {
      headers, status: response.status, statusText: response.statusText
    })
  }))
})
