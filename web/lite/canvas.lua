-- Adapt the game's callbacks and pre-tessellated VG meshes to Canvas.
local width,height=...
local start=require "soluna_canvas"
package.loaded["client.label"]=function(_,value,x,y,w,h,size,color,align)
    canvas.label(tostring(value),x,y,w,h,size,color,align)
end

canvas.paint=require("ext.vg.canvas").paint
local function food(name,x,y,scale)
    canvas.sprite("food/"..name,x,y,scale)
end
start("main.lua",{
    width=width,height=height,canvas=canvas,trail=canvas.trail,food=food,panel=canvas.panel,round=canvas.label
})
local social=package.loaded["client.social"]
if social then
    local edit=social.edit
    social.edit=function() canvas.action("edit",social.name) end
    function callbacks.nickname(_,_,name)
        edit()
        social.char(name)
        social.finish()
    end
end
