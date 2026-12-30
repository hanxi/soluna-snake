const canvas=document.querySelector("canvas")
canvas.width=800
canvas.height=1100
const ctx=canvas.getContext("2d")
const images={},loads=[]
const spine=[]
window.mealGlow=(x,y,fade)=>{
  ctx.save()
  ctx.globalAlpha=fade
  const size=43*(.8+.2*fade)
  ctx.drawImage(images.glow,x-size/2,y-size/2,size,size)
  ctx.restore()
}
window.spinePoint=(x,y,r)=>spine.push({x,y,r})
window.paintSnake=()=>{
  ctx.save()
  ctx.shadowColor="rgba(49,70,112,.4)"
  ctx.shadowBlur=10
  ctx.shadowOffsetX=5
  ctx.shadowOffsetY=8
  for(let j=0;j<=12;j++){
    const t=j/12, v=1-(1-t)**3
    ctx.fillStyle=`rgb(${163+90*v},${181+73*v},${209+46*v})`
    ctx.beginPath()
    for(const p of spine){
      const x=p.x-p.r*t*.26,y=p.y-p.r*t*.44,r=p.r*(1-.67*t)
      ctx.moveTo(x+r,y)
      ctx.arc(x,y,r,0,2*Math.PI)
    }
    ctx.fill()
    ctx.shadowColor="transparent"
  }
  ctx.restore()
  spine.length=0
}
window.registerSprite=(name,url)=>{
  const img=images[name]=new Image()
  img.src=url
  loads.push(img.decode())
}
window.pushLayer=(s,x,y)=>{
  ctx.save()
  ctx.translate(x,y)
  ctx.scale(s,s)
}
window.popLayer=()=>ctx.restore()
window.sprite=(name)=>{
  const img=images[name]
  ctx.drawImage(img,-img.width/2,-img.height/2)
}
const [game,main]=await Promise.all(["game.lua","main.lua"].map(async path=>(await fetch(path)).text()))
fengari.load(`
local w=require("js").global
package.loaded["soluna.file"]={load=function() return [==[${game}]==] end}
package.loaded.soluna={
 set_window_title=function() end,
 load_sprites=function(items)
  local ids={}
  for _,v in ipairs(items) do
   w:registerSprite(v.name,v.filename)
   ids[v.name]=v.name
  end
  return ids
 end
}
package.loaded.ltask={now=function() return 0,w.performance:now()/10 end}
local batch={}
function batch:layer(s,x,y)
 if s then w:pushLayer(s,x,y) else w:popLayer() end
end
function batch:add(name) w:sprite(name) end
local function ribbon(points)
 for _,p in ipairs(points) do w:spinePoint(p[1],p[2],p[3]) end
 w:paintSnake()
end
local cb=assert(load([==[${main}]==])){glow=function(x,y,f) w:mealGlow(x,y,f) end,ribbon=ribbon,batch=batch,width=800,height=1100}
w.gameEvent=function(_,name,...) cb[name](...) end
`)()
await Promise.all(loads)
const codes={ArrowRight:262,ArrowLeft:263,ArrowDown:264,ArrowUp:265,Enter:257}
window.onkeydown=e=>{
 if(e.ctrlKey||e.metaKey||e.altKey||!([...Object.keys(codes)," ","w","a","s","d","r"].includes(e.key)))return
 if(e.repeat)return
 e.preventDefault()
 window.gameEvent('key',codes[e.key]??e.keyCode,1)
}
function pointer(e,type){
 const rect=canvas.getBoundingClientRect()
 window.gameEvent(type,(e.clientX-rect.left)*800/rect.width,(e.clientY-rect.top)*1100/rect.height)
}
canvas.onpointerdown=e=>{canvas.setPointerCapture(e.pointerId);pointer(e,'touch_begin')}
canvas.onpointermove=e=>pointer(e,'touch_moved')
canvas.onlostpointercapture=()=>window.gameEvent('touch_end')
function frame(){
 window.gameEvent('frame')
 requestAnimationFrame(frame)
}
frame()
