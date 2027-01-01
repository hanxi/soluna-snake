const start=require("./host.js")
const drawTrail=require("./trail.js")
let mode,update,fs
if (wx.getUpdateManager) {
  const manager=wx.getUpdateManager()
  manager.onUpdateReady(()=>{
    update=()=>manager.applyUpdate()
    if (mode==="menu") update()
  })
}
start({
  background:"#e5eaf2",
  images:require("./images.js"),
  sounds:{tap:"art/tap.wav",bite:"art/bite.wav",burst:"art/burst.wav"},
  beforeBoot(files) {
    fs=files
    try {
      const guest=wx.getStorageSync("pebble.guest")
      if (guest) fs.writeFile("/guest",guest)
    } catch { wx.showToast({title:"无法读取本地账号",icon:"none"}) }
  },
  print(message) {
    if (message==="[Pebble] guest saved") {
      try { wx.setStorageSync("pebble.guest",fs.readFile("/guest",{encoding:"utf8"})) }
      catch { wx.showToast({title:"账号未保存，请勿退出",icon:"none"}) }
      return
    }
    const match=/^\[Pebble\] frame (\w+)$/.exec(message)
    if (!match) return console.log(message)
    mode=match[1]
    if (mode==="menu" && update) update()
  },
  configure(bridge,ctx) {
    const skins={},texture=bridge.texture
    const sprite=bridge.sprite
    bridge.sprite=(key,x,y,k)=>{
      if (!["orange","pear","grapes","berry"].includes(key)) return sprite(key,x,y,k)
      if (key==="grapes" || key==="berry") sprite("@halo",x,y,k)
      sprite("art/fruitShade.png",x,y,k)
      sprite("art/"+key+".png",x,y-2*k,k)
    }
    bridge.texture=(key,bytes,w,h)=>{
      const silk=/^@silk(\d+)_/.exec(key)
      if (!silk) return texture(key,bytes,w,h)
      const id=silk[1]
      if (!skins[id]) skins[id]=[]
      skins[id].push("rgb("+bytes.subarray(0,3).join(",")+")")
    }
    bridge.trail=(points,id)=>drawTrail(ctx,points,skins[id],id===1?1:3)
  }
}).catch(error=>{
  console.error(error)
  wx.showModal({title:"加载失败",content:"请升级微信后重试",showCancel:false})
})
