// Run the built game and real Lua WASM against an in-memory WeChat API.
const assert=require("node:assert/strict")
const fs=require("node:fs")
const path=require("node:path")
const root=path.resolve(process.argv[2])
const handlers={},sprites=new Set()
let tick,error,connected=false,applied=false,sent=false
let gradients=0,triangles=0,corners=0
const gradient=()=>({addColorStop(offset,color){
  assert.ok(offset>=0 && offset<=1 && color.startsWith("rgba("))
  gradients++
}})
const context=new Proxy({
  createLinearGradient:gradient,createRadialGradient:gradient,
  transform(...values){assert.ok(values.every(Number.isFinite))},
  closePath(){triangles++},
  arcTo(x1,y1,x2,y2,radius) {
    assert.ok([x1,y1,x2,y2,radius].every(Number.isFinite) && radius>0)
    corners++
  },
  createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),
  drawImage:image=>sprites.add(image.src||image.width+"x"+image.height)
},{get:(obj,key)=>key==="roundRect"?undefined:obj[key]||(()=>{})})
const surface=({width,height}={})=>({width,height,getContext:()=>context})
global.WXWebAssembly={instantiate:(name,imports)=>WebAssembly.instantiate(fs.readFileSync(path.join(root,name)),imports)}
global.requestAnimationFrame=callback=>{tick=callback}
global.wx={
  createCanvas:surface,createOffscreenCanvas:surface,
  getWindowInfo:()=>({windowWidth:400,windowHeight:844,pixelRatio:2}),
  getMenuButtonBoundingClientRect:()=>({bottom:40}),
  createImage:()=>({set src(key){
    const data=fs.readFileSync(path.join(root,key))
    this.width=data.readUInt32BE(16)
    this.height=data.readUInt32BE(20)
    this.key=key
    this.onload()
  },get src(){return this.key}}),
  createInnerAudioContext:()=>({play(){},stop(){}}),
  getStorageSync(){},setStorageSync(){},showToast(){},
  showModal:m=>{error=m.title},
  getUpdateManager:()=>({onUpdateReady:f=>{handlers.update=f},applyUpdate:()=>{applied=true}}),
  connectSocket:()=>{
    connected=true
    return {
      onOpen(f){ handlers.open=f },onError(){},onMessage(){},onClose(){},close(){},
      send({data,complete}) {
        assert.ok(data instanceof ArrayBuffer && data.byteLength>0)
        sent=true
        complete()
      }
    }
  }
}
for (const event of ["Hide","Show","TouchStart","TouchMove","TouchEnd","TouchCancel","KeyboardConfirm"]) {
  wx["on"+event]=fn=>{ handlers[event]=fn }
}
require(path.join(root,"game.js"))
async function check() {
  for (let i=0;i<100&&!tick&&!error;i++) await new Promise(r=>setTimeout(r,30))
  assert.equal(error,undefined)
  assert.ok(tick)
  if (process.argv[3]==="engine") {
    assert.ok(sprites.size)
    return
  }
  const online=process.argv[3]==="online"
  const wasm=fs.readFileSync(path.join(root,"soluna.wasm"))
  assert.ok(wasm.includes("soluna_canvas.lua"))
  const shared=["web/lite/canvas.lua","main.lua","game.lua","shared/rules.lua","client/menu.lua","client/vector.lua","art/shapes.lua","art/paths.lua","3rd/soluna-vg/vg/paint.lua"]
  assert.ok(!wasm.includes(fs.readFileSync(path.resolve(__dirname,"../3rd/soluna-vg/vg/gradient.lua"))))
  if (online) shared.push("client/online.lua","client/lobby.lua","client/account.lua","client/routes.lua","client/hud.lua")
  for (const file of shared) {
    assert.ok(wasm.includes(fs.readFileSync(path.resolve(__dirname,"..",file))),file+" differs from source")
  }
  assert.equal(connected,online)
  if (online) {
    handlers.open()
    for (let i=0;i<8&&!sent;i++) tick()
    assert.ok(sent,"expected a binary probe or login request")
  }
  assert.ok(!fs.readdirSync(path.join(root,"art")).some(n=>/\.(png|svg|ttf|ttc|otf|otc|woff2?)$/i.test(n)))
  assert.ok(!wasm.includes(Buffer.from("client/fonts/")))
  assert.ok(gradients>0 && triangles>1000)
  assert.ok(sprites.has(online?"168x168":"984x368")) // padIcon / offline
  sprites.clear()
  const tap=(x,y)=>{
    const e={changedTouches:[{identifier:1,clientX:x,clientY:y}]}
    handlers.TouchStart(e)
    handlers.TouchEnd(e)
    tick()
  }
  if (online) {
    // Before login a nickname change must reach Lua and show a rounded notification.
    const before=corners
    handlers.KeyboardConfirm({value:"小蛇"})
    tick()
    assert.ok(corners>before && (corners-before)%4===0,"expected rounded panels from the engine host")
  }
  tap(online?303:200,444+(online?228:58))
  assert.ok(sprites.has("96x96") && sprites.has("440x440")) // home and globe
  handlers.update()
  assert.equal(applied,false)
  handlers.Hide()
  handlers.Show()
  tap(362,82)
  assert.equal(applied,true)
}
check().then(()=>console.log("WeChat smoke test passed")).catch(e=>{console.error(e);process.exitCode=1})
