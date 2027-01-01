// Shared by the Canvas host and the Soluna ES module. Never replace the
// browser's global frame scheduler or change the page's input coordinates.
export const touch=globalThis.matchMedia?.("(pointer: coarse)").matches
function ratio() {
  const area=(globalThis.innerWidth||1)*(globalThis.innerHeight||1)
  const budget=touch ? 900*1600 : 2560*1440
  return Math.min(touch ? 1.5 : 2,globalThis.devicePixelRatio||1,Math.sqrt(budget/area))
}
export let pixelRatio=ratio()
export let mode="boot"
let pending,ticket,deadline=0,redraw=false

function schedule() {
  if (pending && ticket===undefined && !document.hidden && (mode!=="paused" || redraw)) {
    ticket=globalThis.requestAnimationFrame(tick)
  }
}
function tick(time) {
  ticket=undefined
  if (document.hidden) return
  if (!redraw && time<deadline-1) return schedule()
  const fps=mode==="menu" ? 20 : mode==="waiting" ? 30 : touch ? 60 : 120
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
  document.addEventListener("visibilitychange",()=>{
    if (ticket!==undefined) cancelAnimationFrame(ticket)
    ticket=undefined
    deadline=0
    redraw=true
    schedule()
  })
}
