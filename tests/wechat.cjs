// Run the built game and real Lua WASM against an in-memory WeChat API.
const assert=require("node:assert/strict")
const fs=require("node:fs")
const path=require("node:path")
const root=path.resolve(process.argv[2])
const handlers={},sprites=new Set()
let tick,error,connected=false,applied=false,sent=false
const context=new Proxy({
  createImageData:(w,h)=>({data:new Uint8ClampedArray(w*h*4)}),
  drawImage:image=>sprites.add(image.src)
},{get:(obj,key)=>obj[key]||(()=>{})})
const surface=()=>({getContext:()=>context})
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
  const shared=["main.lua","game.lua","shared/rules.lua","client/menu.lua"]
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
  assert.ok(sprites.has(online?"art/padIcon.png":"art/offline.png"))
  const tap=(x,y)=>{
    const e={changedTouches:[{identifier:1,clientX:x,clientY:y}]}
    handlers.TouchStart(e)
    handlers.TouchEnd(e)
    tick()
  }
  tap(online?303:200,444+(online?228:58))
  assert.ok(sprites.has("art/home.png"))
  handlers.update()
  assert.equal(applied,false)
  handlers.Hide()
  handlers.Show()
  tap(362,82)
  assert.equal(applied,true)
}
check().then(()=>console.log("WeChat smoke test passed")).catch(e=>{console.error(e);process.exitCode=1})
