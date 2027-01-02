// Shared by the Canvas host and Soluna display callbacks. Never replace the
// browser's global frame scheduler or change the page's input coordinates.
export const touch=globalThis.matchMedia?.("(pointer: coarse)").matches
const knownQuality=value=>["auto","high","low"].includes(value)
const storageKey="pebble.quality"
function preference() {
  const option=new URLSearchParams(globalThis.location?.search).get("quality")
  if (knownQuality(option)) return option
  try {
    const saved=globalThis.localStorage?.getItem(storageKey)
    if (knownQuality(saved)) return saved
  } catch {}
  return "auto"
}
export let quality=preference()

// Supersample a 1x desktop to smooth curves. Cap the total pixel count,
// keeping large desktops at least at CSS size through 4K in Auto.
export function renderRatio(w,h,dpr,touch,quality) {
  const area=Math.max(1,w*h)
  let budget,target
  if (quality==="low") {
    budget=touch ? 720*1280 : 1600*900
    target=Math.min(1,dpr)
  } else if (quality==="high") {
    budget=touch ? 1440*2560 : 3840*2160
    target=Math.max(1.5,Math.min(3,dpr))
  } else {
    budget=touch ? 900*1600 : Math.min(3840*2160,Math.max(2560*1440,area))
    target=Math.min(2,Math.max(touch ? 1 : 1.25,dpr))
  }
  return Math.min(target,Math.sqrt(budget/area),8192/Math.max(w,h))
}
function ratio() {
  return renderRatio(globalThis.innerWidth||1,globalThis.innerHeight||1,
    globalThis.devicePixelRatio||1,touch,quality)
}
export function setQuality(value) {
  if (!knownQuality(value)) return
  const changed=value!==quality
  quality=value
  try { localStorage.setItem(storageKey,value) } catch {}
  try {
    const url=new URL(location.href)
    if (url.searchParams.has("quality")) {
      url.searchParams.delete("quality")
      history.replaceState(history.state,"",url)
    }
  } catch {}
  // Both renderers query the current pixel ratio on resize.
  if (changed) window.dispatchEvent(new Event("resize"))
}

export let pixelRatio=ratio()
export let mode="boot"
let pending,ticket,deadline=0,redraw=false
let modeChanged
let updateState="idle"
export function reloadOnMenu() {
  // A second revision message can arrive while the new page is loading.
  if (updateState==="reloading") return
  if (mode!=="menu") {
    updateState="pending"
    return
  }
  updateState="reloading"
  location.reload()
}
export function onModeChange(listener) {
  modeChanged=listener
  listener(mode)
}

function schedule() {
  if (pending && ticket===undefined && !document.hidden && (mode!=="paused" || redraw)) {
    ticket=globalThis.requestAnimationFrame(tick)
  }
}
function tick(time) {
  ticket=undefined
  if (document.hidden) return
  if (!redraw && time<deadline-1) return schedule()
  const fps=mode==="menu" ? 20 : mode==="waiting" ? 30 : touch || quality==="low" ? 60 : 120
  const period=1000/fps
  // Carry the fractional frame across refreshes, but never chase missed frames.
  deadline=(redraw || !deadline || time-deadline>=period ? time : deadline)+period
  redraw=false
  const fn=pending
  pending=undefined
  fn(time)
}
export function requestFrame(callback) {
  pending=callback
  schedule()
}
// Resume only contexts that were running before we hid the page. A context
// still waiting for the first user gesture must remain locked.
export function suspendInBackground(contexts) {
  const suspended=new Set()
  document.addEventListener("visibilitychange",()=>{
    if (document.hidden) {
      for (const audio of contexts()) {
        if (audio?.state!=="running" || suspended.has(audio)) continue
        suspended.add(audio)
        audio.suspend().catch(()=>{})
      }
    } else {
      for (const audio of suspended) audio.resume().catch(()=>{})
      suspended.clear()
    }
  })
}
export function activity(line) {
  const match=/\[Pebble\] frame (menu|play|waiting|paused)$/.exec(line)
  if (!match) return false
  mode=match[1]
  if (updateState==="pending" && mode==="menu") reloadOnMenu()
  modeChanged?.(mode)
  if (mode==="paused" && ticket!==undefined) {
    cancelAnimationFrame(ticket)
    ticket=undefined
  }
  deadline=0
  schedule()
  return true
}
function wake() {
  if (mode!=="play") {
    redraw=true
    schedule()
  }
}
if (typeof document!=="undefined") {
  for (const event of ["keydown","keyup","pointerdown","pointerup","pointercancel","input"]) {
    window.addEventListener(event,wake,true)
  }
  // After a reset, the first swipe starts play only once it moves far
  // enough. Wake on a held drag, leaving idle mouse hover asleep.
  window.addEventListener("pointermove",e=>{
    if (mode==="paused" && e.buttons) wake()
  },true)
  window.addEventListener("resize",()=>{
    pixelRatio=ratio()
    wake()
  })
  // Dragging a window between monitors can change DPR without resizing it.
  function watchDPI() {
    const screen=globalThis.matchMedia?.(`(resolution: ${globalThis.devicePixelRatio}dppx)`)
    screen?.addEventListener?.("change",()=>{
      watchDPI()
      if (pixelRatio!==ratio()) window.dispatchEvent(new Event("resize"))
    },{once:true})
  }
  watchDPI()
  document.addEventListener("visibilitychange",()=>{
    if (ticket!==undefined) cancelAnimationFrame(ticket)
    ticket=undefined
    deadline=0
    redraw=true
    schedule()
  })
}
