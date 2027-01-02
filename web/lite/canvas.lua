-- Adapt the game's callbacks and pre-tessellated VG meshes to Canvas.
local width,height=...
local now=0
local function noop() end
local function loadFile(path)
    local f=io.open(path,"rb")
    if not f then return end
    local data=f:read("a")
    f:close()
    return data
end
package.loaded.ltask={counter=function() return now end}
package.loaded.soluna={
    platform="wasm",set_window_title=noop,load_sounds=noop,
    play_sound=function(name) canvas.action("sound",name) end,
}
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
    canvas.label("",x,y,item.w,item.h,0,item.color,"")
end

-- Send paint parameters only during initialization. Positions stay in the
-- VG buffer, so no per-vertex Lua objects cross the WASM boundary.
function canvas.paint(geometry,color,paint)
    if paint then
        assert(not paint.spread or paint.spread=="pad")
        canvas.gradient(paint.type=="radial",table.unpack(paint.xform))
        for _,stop in ipairs(paint.stops) do canvas.stop(stop[1],stop[2]) end
    end
    canvas.mesh(geometry,color)
end
local function food(name,x,y,scale)
    canvas.sprite("food/"..name,x,y,scale)
end
local game=assert(loadfile("main.lua")){
    width=width,height=height,batch=batch,canvas=canvas,trail=canvas.trail,food=food,panel=canvas.panel,round=canvas.label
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
