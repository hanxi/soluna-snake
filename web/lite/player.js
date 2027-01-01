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
      if (line !== "[Pebble] nickname saved") return console.log(line)
      try {
        localStorage.setItem("pebble.nickname",module.FS.readFile("/nickname",{encoding:"utf8"}))
      } catch {}
    }
  })
  const fs = module.FS
  try {
    const saved = localStorage.getItem("pebble.nickname")
    if (saved) fs.writeFile("/nickname",saved)
  } catch {}
  function surface(key,w,h) {
    const item = document.createElement("canvas")
    item.width=w
    item.height=h
    images[key]=item
    return item.getContext("2d")
  }
  const art=fs.readdir("art")
  await Promise.all(art.filter(name=>name.endsWith(".png")).map(async name=>{
    const path="art/"+name
    const url=URL.createObjectURL(new Blob([fs.readFile(path)],{type:"image/png"}))
    const image=new Image()
    try {
      await new Promise((resolve,reject)=>{
        image.onload=resolve
        image.onerror=()=>reject(Error("无法加载 "+name))
        image.src=url
      })
      surface(path,image.width,image.height).drawImage(image,0,0)
    } finally { URL.revokeObjectURL(url) }
  }))
  // The vector originals were rasterized at 3x for the large title art.
  // Prefilter them once for small heads and markings. Bilinear sampling
  // from the full image would lose the eye glints on a phone.
  const small=Object.create(null)
  for (const key of ["face","blink","tongue","scarf","lagoon","spots"]) {
    const path="art/"+key+".png",source=images[path]
    const target=surface("small/"+key,source.width/3,source.height/3)
    target.imageSmoothingQuality="high"
    target.drawImage(source,0,0,target.canvas.width,target.canvas.height)
    small[path]=target.canvas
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
  module.canvasGame={
    images,
    texture(key,bytes,w,h) {
      // The pearl textures are solid discs. Keep their exact layer colors.
      const silk=/^@silk(\d+)_/.exec(key)
      if (silk) {
        const colors=skins[silk[1]] ||= []
        colors.push("rgb("+bytes.subarray(0,3).join(",")+")")
        return
      }
      const target=surface(key,w,h)
      const data=target.createImageData(w,h)
      data.data.set(bytes)
      target.putImageData(data,0,0)
    },
    trail(points,id) {
      // Reduce other snakes first, retaining the rim and the highlight.
      const light=quality<1 && id!==1
      const shade=pacing.mode==="menu" ? softShadows : light ? lightShadows : shadows
      drawTrail(ctx,points,skins[id],light || quality===.5 ? 2 : 1,shade)
    },
    layer(push,k,angle,x,y) {
      if (!push) return ctx.restore()
      ctx.save()
      ctx.translate(x,y)
      if (angle) ctx.rotate(angle)
      if (k!==1) ctx.scale(k,k)
    },
    sprite(key,x,y,k) {
      const img=images[key]
      const w=img.width*k,h=img.height*k
      const source=useSmall && pacing.mode!=="menu" && small[key] || img
      ctx.drawImage(source,x-w/2,y-h/2,w,h)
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
        Object.assign(board.style,{left:x*cssW/viewW+"px",top:y*cssH/viewH+"px",
          width:w*cssW/viewW+"px",height:h*cssH/viewH+"px"})
        board.getContext("2d").setTransform(width/w,0,0,height/h,-x*width/w,-y*height/h)
      } else if (boardTick===tick) return false
      boardTick=tick
      pen=board.getContext("2d")
      pen.clearRect(x,y,w,h)
      return true
    },
    label(text,x,y,w,h,size,color,align) {
      const ctx=pen
      ctx.fillStyle="#"+((color<<8|color>>>24)>>>0).toString(16).padStart(8,"0")
      if (!size) return ctx.fillRect(x,y,w,h)
      ctx.textBaseline="middle"
      ctx.font=size+"px system-ui,sans-serif"
      ctx.textAlign=align==="C"?"center":align==="R"?"right":"left"
      ctx.fillText(text,x+(align==="C"?w/2:align==="R"?w:0),y+h/2,w)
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
  let width,height,cssW,cssH,quality=1,chooseScale,useSmall
  function resolution(k) {
    quality=k
    canvas.width=Math.max(1,Math.round(width*k))
    canvas.height=Math.max(1,Math.round(height*k))
    useSmall=Math.min(canvas.width,canvas.height)<=800
    // At the lowest setting an integer enlargement can copy whole pixels.
    // Fractional enlargements still need filtering to avoid uneven edges.
    const zoom=cssW*(globalThis.devicePixelRatio||1)/canvas.width
    canvas.style.imageRendering=k===.5 && Math.abs(zoom-Math.round(zoom))<.01 ? "pixelated" : "auto"
    ctx.setTransform(canvas.width/width,0,0,canvas.height/height,0,0)
  }
  function resize() {
    const ratio=pacing.touch ? Math.min(1,pacing.pixelRatio) : pacing.pixelRatio
    cssW=canvas.clientWidth
    cssH=canvas.clientHeight
    boardTick=undefined
    width=Math.max(1,Math.round(cssW*ratio))
    height=Math.max(1,Math.round(cssH*ratio))
    chooseScale=adaptiveScale(width,height)
    resolution(1)
  }
  resize()
  if (!module._boot(width,height)) throw Error("游戏启动失败，请在系统浏览器打开")
  // Scale the fruit, shadow and glow together, including the pulse.
  for (const key of ["fruit","brightFruit"]) {
    const target=surface(key,80,80)
    if (key==="brightFruit") target.drawImage(images["@halo"],0,0)
    target.drawImage(images["art/fruitShade.png"],6,6)
    target.drawImage(images["art/fruit.png"],6,4)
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
    if (pointer!==null || e.button!==0) return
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
    KeyW:87,KeyA:65,KeyS:83,KeyD:68,KeyO:79,KeyR:82,Enter:257,Space:32,Escape:256}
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

// Step down only on sustained misses. Hold until the menu or resize so a
// smooth run at reduced cost doesn't repeatedly trigger expensive upgrades.
export function adaptiveScale(width,height) {
  const pixels=width*height
  const floor=Math.max(.5,Math.min(.7,Math.sqrt(640000/pixels)))
  let scale=1,elapsed=0,frames=0
  return (mode,dt)=>{
    if (mode==="menu") scale=1
    if (mode==="play" && scale>floor && pixels*scale*scale>500000 && dt>0 && dt<500) {
      elapsed+=Math.min(dt,75)
      frames++
      if (elapsed>=1500) {
        if (elapsed/frames>18.5) scale=scale===1 ? .8 : floor
        elapsed=frames=0
      }
    } else elapsed=frames=0
    return scale
  }
}

const shadows=["#34486d0c","#34486d16","#34486d1e"]
const lightShadows=["#34486d12","#34486d29"]
const softShadows=[2,4,5,7,9,10,12,14].map(alpha=>"rgba(52,72,109,"+alpha/255+")")
let normals=new Float32Array(0)

// Fit a chord to no more than eight steps. Bound both center and radius
// error at each skipped point so the neck, meal and taper keep their shape.
function nextPoint(p,a,end,tolerance) {
  for (let n=Math.min(8,(end-a)/3);n>1;n>>=1) {
    const b=a+3*n
    const dx=(p[b]-p[a])/n,dy=(p[b+1]-p[a+1])/n,dr=(p[b+2]-p[a+2])/n
    let j=1
    for (;j<n;j++) {
      const k=a+3*j
      const error=Math.abs(p[k]-p[a]-dx*j)+Math.abs(p[k+1]-p[a+1]-dy*j)+Math.abs(p[k+2]-p[a+2]-dr*j)
      if (error>tolerance) break
    }
    if (j===n) return b
  }
  return a+3
}

// Sweep each layer along the centerline, splitting at gaps left by
// viewport culling or a wrapped map. Each run gets its own round caps.
export function drawTrail(ctx,p,colors,stride=1,shade=shadows) {
  if (normals.length<p.length) normals=new Float32Array(p.length*2)
  let start=0
  while (start<p.length) {
    let end=start
    while (end+3<p.length && Math.abs(p[end+3]-p[end])<12 && Math.abs(p[end+4]-p[end+1])<12) end+=3
    let count=0
    const tolerance=shade===softShadows ? .1 : .42
    for (let i=start;i<=end;i=nextPoint(p,i,end,tolerance)) {
      const a=Math.max(start,i-3),b=Math.min(end,i+3)
      const x=p[b]-p[a],y=p[b+1]-p[a+1]
      const length=Math.sqrt(x*x+y*y)||1
      normals[count++]=y/length
      normals[count++]=-x/length
      normals[count++]=i
    }
    const first=Math.atan2(normals[1],normals[0])
    const last=Math.atan2(normals[count-2],normals[count-3])
    // Fade the cast shadow outwards with the same contours. This avoids
    // hundreds of overlapping, scaled, translucent bitmaps on long snakes.
    for (let j=-shade.length;j<colors.length;j+=(j<0 ? 1 : stride)) {
      const t=j/(colors.length-1)
      const k=t*(.5+.5*t)
      const scale=j<0 ? .69-.615*j/shade.length : 1-.67*k
      const ox=j<0 ? -.215 : .26*k,oy=j<0 ? -.265 : .44*k
      ctx.fillStyle=j<0 ? shade[j+shade.length] : colors[j]
      ctx.beginPath()
      for (let n=0;n<count;n+=3) {
        const i=normals[n+2],r=p[i+2]
        ctx.lineTo(p[i]+r*(normals[n]*scale-ox),p[i+1]+r*(normals[n+1]*scale-oy))
      }
      const tail=p[end+2]
      ctx.arc(p[end]-ox*tail,p[end+1]-oy*tail,tail*scale,last,last+Math.PI)
      for (let n=count-6;n>=0;n-=3) {
        const i=normals[n+2],r=p[i+2]
        ctx.lineTo(p[i]-r*(normals[n]*scale+ox),p[i+1]-r*(normals[n+1]*scale+oy))
      }
      const head=p[start+2]
      ctx.arc(p[start]-ox*head,p[start+1]-oy*head,head*scale,first+Math.PI,first+2*Math.PI)
      ctx.fill()
    }
    start=end+3
  }
}
