// Standalone windows can resume with a different visible area without
// firing window.resize. Both engines measure the canvas on that event.
export function fitViewport(canvas,env=window) {
  const view=env.visualViewport
  const style=canvas.parentElement.style
  let width,height,pending=false
  function measure() {
    if (view && view.width>0 && view.height>0) {
      style.width=view.width+"px"
      style.height=view.height+"px"
      style.left=view.offsetLeft+"px"
      style.top=view.offsetTop+"px"
    }
    const w=canvas.clientWidth,h=canvas.clientHeight
    if (!w || !h || (w===width && h===height)) return false
    width=w
    height=h
    return true
  }
  function refresh() {
    if (pending || env.document.hidden) return
    pending=true
    env.requestAnimationFrame(()=>{
      pending=false
      if (!env.document.hidden && measure()) env.dispatchEvent(new Event("resize"))
    })
  }
  measure()
  env.addEventListener("resize",()=>{
    if (!env.document.hidden) measure()
  },true)
  view?.addEventListener("resize",refresh)
  view?.addEventListener("scroll",refresh)
  env.addEventListener("pageshow",refresh)
  env.addEventListener("orientationchange",refresh)
  env.document.addEventListener("visibilitychange",()=>{
    if (!env.document.hidden) {
      width=height=undefined
      refresh()
    }
  })
  if (env.ResizeObserver) new env.ResizeObserver(refresh).observe(canvas)
}

// Return a reason for Canvas so the menu can explain the decision even
// after a cached download has cleared the loading message.
const lite=(reason,retry=false)=>({renderer:"canvas",reason,retry})
const isolationKey="pebble.isolating"
export async function selectRenderer(env,params,version="") {
  const nav=env.navigator
  const preference=params.get("lite")
  if (preference==="1") return lite("当前链接指定了兼容版",true)
  // Only an explicit data-saving preference selects the smaller download.
  if (nav.connection?.saveData && preference!=="0") return lite("浏览器已开启节省流量",true)
  if (!env.isSecureContext) return lite("当前页面不是安全上下文，请用 HTTPS 打开")
  if (!nav.gpu) return lite("浏览器未提供 WebGPU")
  let adapter
  try { adapter=await nav.gpu.requestAdapter() }
  catch { return lite("浏览器无法启动 WebGPU") }
  if (!adapter) return lite("WebGPU 未找到可用的图形设备")
  if (adapter.info?.isFallbackAdapter ?? adapter.isFallbackAdapter) {
    return lite("WebGPU 仅提供软件渲染")
  }
  // The threaded host rasterizes system glyphs on an OffscreenCanvas.
  try {
    const ctx=new env.OffscreenCanvas(1,1).getContext("2d",{willReadFrequently:true})
    ctx.getImageData(0,0,1,1)
  } catch {
    return lite("浏览器无法在后台绘制系统字体")
  }
  if (!env.crossOriginIsolated) {
    if (/MicroMessenger/i.test(nav.userAgent)) return lite("微信内的页面未开启跨源隔离")
    return isolate(env,version)
  }
  try { env.sessionStorage.removeItem(isolationKey) } catch {}
  if (typeof env.SharedArrayBuffer==="undefined") return lite("浏览器未开放共享内存")
  return {renderer:"webgpu"}
}

// A controller can be attached after navigation or belong to another
// scope. Wait for our registration, then retry the navigation just once.
async function isolate(env,version) {
  let timer
  try {
    const sw=env.navigator.serviceWorker
    if (!sw) return lite("浏览器不支持页面跨源隔离")
    if (env.sessionStorage.getItem(isolationKey)==="1") {
      env.sessionStorage.removeItem(isolationKey)
      return lite("重新加载后仍未开启跨源隔离")
    }
    const ready=async()=>{
      const reg=await sw.register("./isolate.js"+version,{updateViaCache:"none"})
      if (!reg.active) await sw.ready
    }
    await Promise.race([ready(),new Promise((_,reject)=>{
      timer=setTimeout(reject,4000)
    })])
    env.sessionStorage.setItem(isolationKey,"1")
    return {renderer:"reload"}
  } catch {
    return lite("浏览器未能开启跨源隔离")
  } finally {
    clearTimeout(timer)
  }
}

export function displayControls(canvas,frames,choice) {
  const menu=document.getElementById("quality")
  const buttons=menu.querySelectorAll("button[data-quality]")
  const resolution=document.getElementById("resolution")
  const reason=document.getElementById("reason")
  const hint=document.getElementById("hint")
  const label=document.getElementById("quality-name")
  const renderer=choice.renderer==="canvas" ? "Canvas 兼容版" : "WebGPU 多线程"
  let retry
  if (choice.reason) {
    reason.hidden=false
    reason.textContent=choice.reason
    if (choice.retry) {
      retry=document.createElement("a")
      retry.textContent="尝试 WebGPU"
      reason.append(" · ",retry)
    }
  }
  const dimensions=()=>{
    resolution.textContent=renderer+" · "+canvas.width+" × "+canvas.height
  }
  new MutationObserver(dimensions).observe(canvas,{attributeFilter:["width","height"]})
  dimensions()
  function update() {
    if (retry) {
      const url=new URL(location.href)
      url.searchParams.set("lite","0")
      url.searchParams.set("quality",frames.quality)
      retry.href=url.href
    }
    hint.textContent={
      auto:"根据屏幕和性能平衡清晰度与流畅度",
      low:"降低分辨率，减少耗电",
      high:"优先保持清晰，耗电和发热可能增加"
    }[frames.quality]
    for (const b of buttons) {
      const selected=b.dataset.quality===frames.quality
      b.setAttribute("aria-pressed",selected)
      if (selected) label.textContent=b.textContent
    }
  }
  for (const b of buttons) b.onclick=()=>{
    frames.setQuality(b.dataset.quality)
    update()
  }
  update()
  frames.onModeChange(mode=>{
    menu.hidden=mode!=="menu"
    if (menu.hidden) menu.open=false
  })
  menu.addEventListener("toggle",()=>{
    if (!menu.open && menu.contains(document.activeElement)) canvas.focus()
  })
  window.addEventListener("pointerdown",e=>{
    if (menu.open && !menu.contains(e.target)) menu.open=false
  },true)
  // The game also uses Space, Enter and Escape. Let the browser handle
  // these keys while the user is operating the display menu.
  function key(e) {
    if (menu.hidden) return
    if (e.key==="Escape" && menu.open) {
      e.stopImmediatePropagation()
      menu.open=false
      canvas.focus()
    } else if (menu.open && e.key.startsWith("Arrow")) {
      e.preventDefault()
      e.stopImmediatePropagation()
      if (e.type!=="keydown") return
      const step=e.key==="ArrowRight" || e.key==="ArrowDown" ? 1 : -1
      const current=Array.from(buttons).findIndex(b=>b.dataset.quality===frames.quality)
      const next=buttons[(current+step+buttons.length)%buttons.length]
      next.focus()
      next.click()
    } else if (menu.open || menu.contains(e.target) && ["Enter"," "].includes(e.key)) {
      e.stopImmediatePropagation()
    }
  }
  window.addEventListener("keydown",key,true)
  window.addEventListener("keyup",key,true)
}

// Manual checks share the background check and installation. The controller
// revision message remains the only trigger for reloading the game.
export function updateControls(env,version,install,button,status) {
  const current=version.slice(3)
  let pending
  const check=async()=>{
    if (!env.navigator.onLine) return "当前离线，联网后重试"
    const controller=new AbortController()
    const timer=setTimeout(()=>controller.abort(),12000)
    let latest
    try {
      const response=await env.fetch("./revision.txt?t="+Date.now(),{cache:"no-store",signal:controller.signal})
      if (!response.ok) throw Error("release marker unavailable")
      latest=(await response.text()).trim()
      if (!/^[a-zA-Z0-9_-]+$/.test(latest)) throw Error("invalid release marker")
    } finally {
      clearTimeout(timer)
    }
    if (latest===current) return "已是最新版本"
    status.textContent="正在下载新版本…"
    const reg=await install(latest)
    const worker=reg.installing || reg.waiting || reg.active
    if (!worker || new URL(worker.scriptURL).searchParams.get("v")!==latest) {
      throw Error("release not registered")
    }
    await new Promise((resolve,reject)=>{
      const finish=ok=>{
        clearTimeout(timeout)
        worker.removeEventListener("statechange",changed)
        if (ok) resolve()
        else reject(Error("release not activated"))
      }
      const changed=()=>{
        if (worker.state==="activated") finish(true)
        if (worker.state==="redundant") finish(false)
      }
      const timeout=setTimeout(()=>finish(false),120000)
      worker.addEventListener("statechange",changed)
      changed()
    })
    env.navigator.serviceWorker.controller?.postMessage("revision")
    return "更新已就绪，回到大厅后生效"
  }
  function update() {
    if (pending) return pending
    button.disabled=true
    status.textContent="正在检查更新…"
    pending=check().then(message=>{status.textContent=message},()=>{
      status.textContent="更新失败，可继续使用当前版本并重试"
    }).finally(()=>{
      button.disabled=false
      pending=null
    })
    return pending
  }
  button.onclick=update
  button.hidden=false
  button.textContent="检查更新 · "+current.slice(0,7)
  return ()=>{if (!env.document.hidden && env.navigator.onLine) return update()}
}
