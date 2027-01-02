// Canvas adapter for the same game files embedded in the single-threaded build.
export async function play(canvas, status, create, wasmBinary, pacing) {
  const ctx = canvas.getContext("2d", {alpha:false})
  if (!ctx) throw Error("当前浏览器无法创建画布，请在系统浏览器打开")
  const images = Object.create(null)
  const sounds = new Map()
  const skins = []
  const module = await create({
    wasmBinary,
    print(line) {
      if (pacing.activity(line)) return
      if (line !== "[Pebble] guest saved") return console.log(line)
      try {
        localStorage.setItem("pebble.guest",module.FS.readFile("/guest",{encoding:"utf8"}))
      } catch {
        const warning=document.getElementById("storage-warning")
        warning.hidden=false
        setTimeout(()=>{warning.hidden=true},8000)
      }
    }
  })
  const {drawTrail,vectorCache,shadows,noShadows,softShadows}=module.snakeVectors
  const fs = module.FS
  try {
    const saved = localStorage.getItem("pebble.guest")
    if (saved) fs.writeFile("/guest",saved)
  } catch {}
  function surface(key,w,h) {
    const item = document.createElement("canvas")
    item.width=w
    item.height=h
    images[key]=item
    return item.getContext("2d")
  }
  // Some VG canvases use 3x design coordinates for the large title art.
  // Prefilter them once for small heads and markings. Bilinear sampling
  // from the full image would lose the eye glints on a phone.
  const small=Object.create(null)
  function downsample(path,factor) {
    const source=images[path]
    const target=surface("small/"+path,source.width/factor,source.height/factor)
    target.imageSmoothingQuality="high"
    target.drawImage(source,0,0,target.canvas.width,target.canvas.height)
    small[path]={image:target.canvas,factor}
  }
  let audio
  function unlock() {
    try {
      if (!audio) {
        audio=new AudioContext()
        for (const name of ["bite","tap","burst"]) {
          audio.decodeAudioData(fs.readFile("art/"+name+".wav").buffer,
            data=>sounds.set(name,data),()=>{})
        }
      }
      if (audio.state==="suspended") audio.resume()
    } catch {}
  }
  pacing.suspendInBackground(()=>[audio])
  const input=document.createElement("input")
  input.maxLength=12
  input.placeholder="输入昵称"
  input.enterKeyHint="done"
  input.setAttribute("aria-label","游戏昵称")
  input.style.cssText="position:fixed;left:50%;top:50%;transform:translate(-50%,-50%);width:min(74vw,360px);padding:12px;border-radius:32px;border:1px solid #b9c6d9;background:#edf2fa;color:#405777;text-align:center;font-size:18px"
  input.hidden=true
  document.body.append(input)
  input.onkeydown=e=>{
    if (e.isComposing) return
    if (e.key==="Escape") input.value=""
    if (e.key==="Escape" || e.key==="Enter") input.blur()
  }
  input.onblur=()=>{
    input.hidden=true
    dispatch("nickname",0,0,input.value)
  }
  // Keep fine print sharp without rendering the whole world at high DPI.
  // Only the small leaderboard changes with the server's snapshot clock.
  let board,boardTick,usedBoard,pen=ctx
  // These sprites are axis-aligned and have a fixed set of sizes. On a
  // large canvas, filter them once at display size, then copy 1:1. Keep
  // moving heads, rotated details and pulsing fruit on the smooth path.
  const fixed=new Set(["food/orange","food/pear","food/grapes","well","pad","padShadow","score","button"])
  let cache,transform
  function stamp(key,img,x,y,k) {
    const id=key+k
    let bitmap=cache[id]
    if (!bitmap) {
      bitmap=cache[id]=document.createElement("canvas")
      bitmap.width=Math.round(img.width*scale*k)
      bitmap.height=Math.round(img.height*scale*k)
      const paint=bitmap.getContext("2d")
      paint.imageSmoothingQuality="high"
      paint.drawImage(img,0,0,bitmap.width,bitmap.height)
    }
    const m=transform ||= ctx.getTransform()
    ctx.save()
    ctx.resetTransform()
    ctx.drawImage(bitmap,Math.round(x*m.a+m.e-bitmap.width/2),Math.round(y*m.d+m.f-bitmap.height/2))
    ctx.restore()
  }
  module.canvasGame={
    ...vectorCache(surface,skins),
    trail(points,id) {
      // Reduce other snakes first, retaining the rim and the highlight.
      const reduced=pacing.mode!=="menu" && (quality<1 || pacing.quality==="low")
      const light=reduced && id!==1
      const soft=pacing.mode==="menu" || (!reduced && id===1)
      const shade=soft ? softShadows : light ? noShadows : shadows
      drawTrail(ctx,points,skins[id],light ? 3 : 1,shade)
    },
    layer(push,k,angle,x,y) {
      transform=undefined
      if (!push) return ctx.restore()
      ctx.save()
      ctx.translate(x,y)
      if (angle) ctx.rotate(angle)
      if (k!==1) ctx.scale(k,k)
    },
    sprite(key,x,y,k) {
      const img=images[key]
      if (cache && pacing.mode!=="menu" && fixed.has(key)) return stamp(key,img,x,y,k)
      const w=img.width*k,h=img.height*k
      const alt=small[key]
      const use=alt && (alt.factor===3 ? pacing.mode!=="menu" && scale<=1.25 : scale*k<.65)
      ctx.drawImage(use ? alt.image : img,x-w/2,y-h/2,w,h)
    },
    panel(x,y,w,h,viewW,viewH,tick) {
      if (x===undefined) {
        pen=ctx
        return
      }
      usedBoard=true
      if (!board) {
        board=document.createElement("canvas")
        board.style.cssText="position:absolute;pointer-events:none"
        canvas.after(board)
      }
      const k=Math.min(2,globalThis.devicePixelRatio||1)
      const width=Math.ceil(w*cssW/viewW*k),height=Math.ceil(h*cssH/viewH*k)
      if (board.hidden || boardTick===undefined || board.width!==width || board.height!==height) {
        board.hidden=false
        board.width=width
        board.height=height
        Object.assign(board.style,{left:canvas.offsetLeft+x*cssW/viewW+"px",top:canvas.offsetTop+y*cssH/viewH+"px",
          width:w*cssW/viewW+"px",height:h*cssH/viewH+"px"})
        board.getContext("2d").setTransform(width/w,0,0,height/h,-x*width/w,-y*height/h)
      } else if (boardTick===tick) return false
      boardTick=tick
      pen=board.getContext("2d")
      pen.clearRect(x,y,w,h)
      return true
    },
    label(text,x,y,w,h,size,color,align) {
      module.solunaCanvasLabel(pen,"system-ui,sans-serif",text,x,y,w,h,size,color,align)
    },
    action(type,value) {
      if (type==="open") window.open(value,"_blank","noopener")
      if (type==="edit") {
        input.value=value
        input.hidden=false
        input.focus()
        input.select()
      }
      if (type==="sound" && sounds.has(value)) {
        const source=audio.createBufferSource()
        const gain=audio.createGain()
        gain.gain.value={tap:.42,bite:.8,burst:1}[value]
        source.buffer=sounds.get(value)
        source.connect(gain).connect(audio.destination)
        source.start()
      }
    }
  }
  let running=true
  function dispatch(type,x=0,y=0,str="") {
    if (!running) return
    if (!module.ccall("event","number",["string","number","number","string"],[type,x,y,str])) {
      running=false
      status.textContent="游戏运行中断，请刷新页面重试"
    }
  }
  // Keep logical coordinates fixed while reducing the backing store on
  // consistently slow frames. A resize must not move a held thumbstick.
  let width,height,cssW,cssH,quality=1,chooseScale,scale
  function resolution(k) {
    quality=k
    canvas.width=Math.max(1,Math.round(width*k))
    canvas.height=Math.max(1,Math.round(height*k))
    scale=Math.min(canvas.width,canvas.height)/800
    transform=undefined
    cache=scale>=1.2 && ctx.getTransform && ctx.resetTransform ? Object.create(null) : null
    // Bilinear filtering on cached images keeps the frame loop inexpensive.
    ctx.imageSmoothingEnabled=true
    ctx.setTransform(canvas.width/width,0,0,canvas.height/height,0,0)
  }
  function resize() {
    const ratio=pacing.pixelRatio
    cssW=canvas.clientWidth
    cssH=canvas.clientHeight
    boardTick=undefined
    width=Math.max(1,Math.round(cssW*ratio))
    height=Math.max(1,Math.round(cssH*ratio))
    chooseScale=adaptiveScale(width,height,pacing.quality)
    resolution(1)
  }
  resize()
  if (!module._boot(width,height)) throw Error("游戏启动失败，请在系统浏览器打开")
  for (const key of ["face","blink","tongue","scarf","lagoon","spots"]) downsample(key,3)
  for (const key of ["wordmark","mode","online","offline","home","github","score"]) downsample(key,2)
  for (let i=0;i<=9;i++) downsample(String(i),2)
  // Scale the fruit, shadow and glow together, including the pulse.
  for (const key of ["orange","pear","grapes","berry"]) {
    const target=surface("food/"+key,80,80)
    if (key==="grapes" || key==="berry") target.drawImage(images.halo,0,0)
    target.drawImage(images.fruitShade,6,6)
    target.drawImage(images[key],6,4)
    downsample("food/"+key,2)
  }
  window.addEventListener("resize",()=>{
    resize()
    dispatch("window_resize",width,height)
  })
  let pointer=null
  window.addEventListener("blur",()=>{
    pointer=null
    dispatch("blur")
  })
  function point(type,e) {
    const r=canvas.getBoundingClientRect()
    dispatch(type,(e.clientX-r.left)*width/r.width,(e.clientY-r.top)*height/r.height)
  }
  canvas.onpointerdown=e=>{
    if (e.button!==0) return
    if (pointer!==null) {
      if(e.pointerType==="touch" && pointer!==e.pointerId) point("secondary",e)
      return
    }
    if (!input.hidden) input.blur()
    unlock()
    pointer=e.pointerId
    canvas.setPointerCapture(pointer)
    point("touch_begin",e)
  }
  canvas.onpointermove=e=>{if (pointer===e.pointerId) point("touch_moved",e)}
  canvas.onpointerup=e=>{
    if (pointer!==e.pointerId) return
    pointer=null
    point("touch_end",e)
  }
  canvas.onlostpointercapture=canvas.onpointercancel=e=>{
    if (pointer!==e.pointerId) return
    pointer=null
    dispatch("touch_cancelled")
  }
  const keys={ArrowRight:262,ArrowLeft:263,ArrowDown:264,ArrowUp:265,
    KeyW:87,KeyA:65,KeyS:83,KeyD:68,KeyO:79,KeyR:82,ShiftLeft:340,ShiftRight:344,Enter:257,Space:32,Escape:256}
  function key(e) {
    const code=keys[e.code]
    if (!code || e.repeat || e.target===input || e.ctrlKey || e.metaKey) return
    e.preventDefault()
    if (e.type==="keydown") unlock()
    dispatch("key",code,e.type==="keydown"?1:0)
  }
  window.addEventListener("keydown",key)
  window.addEventListener("keyup",key)
  status.textContent=""
  let last
  function frame(time) {
    const next=chooseScale(pacing.mode,time-last)
    last=time
    if (next!==quality) resolution(next)
    ctx.fillStyle="#e5eaf2"
    ctx.fillRect(0,0,width,height)
    usedBoard=false
    dispatch("frame",time)
    if (board && !usedBoard && !board.hidden) board.hidden=true
    if (running) pacing.requestFrame(frame)
  }
  pacing.requestFrame(frame)
}

// Only Auto can change resolution in play. Avoid a lasting downgrade
// after one busy patch, and back off if an upgrade immediately misses.
export function adaptiveScale(width,height,quality="auto") {
  const floor=Math.min(1,Math.max(.8,Math.sqrt(640000/(width*height))))
  if (quality!=="auto" || floor===1) return ()=>1
  let scale=1,elapsed=0,frames=0,stable=0,retry=6000
  let limit=floor,previous=1,cost=0
  return (mode,dt)=>{
    if (mode==="menu") {
      scale=1
      limit=floor
      cost=0
      retry=6000
    }
    if (mode!=="play" || !(dt>0 && dt<500)) {
      elapsed=frames=stable=0
      return scale
    }
    elapsed+=Math.min(dt,75)
    frames++
    if (elapsed>=(cost ? 750 : 1500)) {
      const average=elapsed/frames
      // Software compositing can make scaling a large screen *slower*.
      // Undo an ineffective reduction and avoid repeating it in this game.
      if (cost && average>19 && average>=cost*.95) {
        limit=scale=previous
        cost=0
      } else if (average>19 && scale>limit) {
        cost=average
        previous=scale
        scale=Math.max(limit,scale-.125)
      } else cost=0
      stable=average<17.4 && scale<1 ? stable+elapsed : 0
      if (stable>=retry) {
        scale=scale<.875 ? .875 : 1
        retry=Math.min(30000,retry*2)
        stable=0
      }
      elapsed=frames=0
    }
    return scale
  }
}
