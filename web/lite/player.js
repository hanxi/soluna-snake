// Canvas adapter for the same game files embedded in the single-threaded build.
export async function play(canvas, status, version) {
  const {default: create} = await import("./lite.js" + version)
  const ctx = canvas.getContext("2d", {alpha:false})
  if (!ctx) throw Error("当前浏览器无法创建画布，请在系统浏览器打开")
  const images = Object.create(null)
  const sounds = new Map()
  const module = await create({
    locateFile: file => file + version,
    print(line) {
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
  module.canvasGame={
    images,
    texture(key,bytes,w,h) {
      const target=surface(key,w,h)
      const data=target.createImageData(w,h)
      data.data.set(bytes)
      target.putImageData(data,0,0)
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
      ctx.drawImage(img,x-w/2,y-h/2,w,h)
    },
    label(text,x,y,w,h,size,color,align) {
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
  function resize() {
    const ratio=Math.min(2,devicePixelRatio||1)
    canvas.width=Math.max(1,Math.round(canvas.clientWidth*ratio))
    canvas.height=Math.max(1,Math.round(canvas.clientHeight*ratio))
  }
  resize()
  if (!module._boot(canvas.width,canvas.height)) throw Error("游戏启动失败，请在系统浏览器打开")
  window.addEventListener("resize",()=>{
    resize()
    dispatch("window_resize",canvas.width,canvas.height)
  })
  let pointer=null
  function point(type,e) {
    const r=canvas.getBoundingClientRect()
    dispatch(type,(e.clientX-r.left)*canvas.width/r.width,(e.clientY-r.top)*canvas.height/r.height)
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
  function frame(time) {
    ctx.fillStyle="#e5eaf2"
    ctx.fillRect(0,0,canvas.width,canvas.height)
    dispatch("frame",time)
    if (running) requestAnimationFrame(frame)
  }
  requestAnimationFrame(frame)
}
