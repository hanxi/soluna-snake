-- Adapt the game's existing callbacks and sprite batch to a single Canvas.
local width,height=...
local now=0
local sprites={}
local function noop() end
local function loadFile(path)
    if path:sub(-4)==".png" then return path end -- decoded by the browser
    local f=io.open(path,"rb")
    if not f then return end
    local data=f:read("a")
    f:close()
    return data
end
package.loaded.ltask={counter=function() return now end}
package.loaded.soluna={
    platform="wasm", set_window_title=noop,load_sounds=noop,
    play_sound=function(name) canvas.action("sound",name) end,
    preload=function(list)
        for _,p in ipairs(list) do canvas.texture(p.filename,p.content,p.w,p.h) end
    end,
    load_sprites=function(list)
        for _,p in ipairs(list) do sprites[p.name]=p.filename end
        return sprites
    end,
}
package.loaded["soluna.image"]={load=canvas.texture}
package.loaded["soluna.file"]={load=loadFile,exist=function(path) return loadFile(path)~=nil end}
package.loaded["soluna.url"]={open=function(url) canvas.action("open",url) end}
package.loaded["soluna.app"]={set_ime_rect=noop}
package.loaded["soluna.material.quad"]={
    quad=function(w,h,color) return {w=w,h=h,color=color} end
}
package.loaded["client.label"]=function(_,value,x,y,w,h,size,color,align)
    canvas.label(tostring(value),x,y,w,h,size,color,align)
end

local batch={}
function batch:layer(...) canvas.layer(...) end
function batch:add(item,x,y)
    if type(item)=="table" then
        canvas.label("",x,y,item.w,item.h,0,item.color,"")
    else
        canvas.sprite(item,x or 0,y or 0,1)
    end
end

-- Avoid pushing a canvas transform for every bead in the trail.
local function draw(name,x,y,scale)
    canvas.sprite(sprites[name],x,y,scale or 1)
end
-- Only the final tier changes size every frame.
local fruits={"fruit","fruit","brightFruit","pulseFruit"}
local function food(tier,x,y,scale)
    canvas.sprite(fruits[tier],x,y,scale)
end
local game=assert(loadfile("main.lua")){
    width=width,height=height,batch=batch,draw=draw,trail=canvas.trail,food=food,panel=canvas.panel,round=canvas.label
}
local social=package.loaded["client.social"]
if social then
    local edit=social.edit
    social.edit=function() canvas.action("edit",social.name) end
    function game.nickname(_,_,name)
        edit()
        social.char(name)
        social.finish()
    end
end
callbacks={
    frame=function(t) now=t/1000 game.frame() end,
    blur=function() game.window_focus(false) end,
    window_resize=game.window_resize, key=game.key, nickname=game.nickname,
    secondary=game.secondary, touch_begin=game.touch_begin, touch_moved=game.touch_moved,
    touch_end=game.touch_end, touch_cancelled=game.touch_cancelled,
}
