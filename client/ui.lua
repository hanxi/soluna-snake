-- Shared layout primitives. Hit areas use the same transforms as the artwork.
local quad=require "soluna.material.quad"
local label=require "client.label"
local U={ink=0xff354f72,muted=0xff637c9b,orange=0xffdb5524,teal=0xff127e86,white=0xffffffff,
    paper=0xfff6faff,blue=0xffe2ecf8,line=0xffd7e4f0,hot=0xfffa6b36,aqua=0xff16979e}
local batch,draw,w,h,pressed,ox,oy,k,targets
local pixelScale
function U.begin(b,d,width,height,down,time,round,scale)
    pixelScale=scale or 1
    U.round=round
    batch,draw,w,h,pressed=b,d,width,height,down
    U.time,U.batch,U.draw,U.w,U.h=time,b,d,w,h
    targets,ox,oy,k={},0,0,1
end
function U.group(x,y,scale)
    if x then
        ox,oy,k=x,y,scale or 1
        batch:layer(k,x,y)
    else
        batch:layer()
        ox,oy,k=0,0,1
    end
end
function U.block()
    targets={}
end
function U.target(id,x,y,width,height)
    if id then targets[#targets+1]={id,ox+x*k,oy+y*k,width*k/2,height*k/2} end
    return id and pressed==id
end
function U.hit(x,y)
    for i=#targets,1,-1 do
        local t=targets[i]
        if math.abs(x-t[2])<=t[4] and math.abs(y-t[3])<=t[5] then return t[1] end
    end
end
local function strip(x,y,width,height,color)
    batch:add(quad.quad(width,height,color),x,y)
end
-- Rasterize rounded corners in framebuffer pixels. Keep the straight middle
-- as one quad and mirror the corner coverage so translucent layers never overlap.
local shapes,count={},0
local function rounded(width,height,r,color)
    local key=string.pack("<I4I4I4I4",width,height,r,color)
    if shapes[key] then return shapes[key] end
    if count>=128 then shapes,count={},0 end
    local parts={}
    local function add(x,y,w,h,c)
        if w>0 and h>0 then
            parts[#parts+1]={quad.quad(w,h,c),x,y}
        end
    end
    add(0,r,width,height-2*r,color)
    for y=0,r-1 do
        local dy=r-y-.5
        local bottom=height-1-y
        local x=math.max(0,math.floor(r-math.sqrt((r+.5)^2-dy^2)))
        while x<r do
            local coverage=r+.5-math.sqrt((r-x-.5)^2+dy^2)
            if coverage>=1 then break end
            local alpha=math.floor((color>>24)*coverage+.5)
            if alpha>0 then
                local edge=(color&0xffffff)|(alpha<<24)
                add(x,y,1,1,edge)
                add(width-1-x,y,1,1,edge)
                add(x,bottom,1,1,edge)
                add(width-1-x,bottom,1,1,edge)
            end
            x=x+1
        end
        add(x,y,width-2*x,1,color)
        add(x,bottom,width-2*x,1,color)
    end
    shapes[key],count=parts,count+1
    return parts
end

function U.box(x,y,width,height,color,radius)
    local r=math.min(radius or 24,width/2,height/2)
    x,y=x-width/2,y-height/2
    if U.round then return U.round("",x,y,width,height,-math.floor(r),color,"") end
    if r==0 then return strip(x,y,width,height,color) end
    local s=pixelScale*k
    local pw=math.max(1,math.floor(width*s+.5))
    local ph=math.max(1,math.floor(height*s+.5))
    local pr=math.min(math.floor(r*s+.5),pw//2,ph//2)
    local parts=rounded(pw,ph,pr,color)
    -- Cancel the outer scale, allowing for Soluna's fixed-point truncation.
    batch:layer(1.0001/s,x,y)
    for _,part in ipairs(parts) do batch:add(part[1],part[2],part[3]) end
    batch:layer()
end
function U.text(value,x,y,width,size,color,align)
    width=math.floor(width)
    local hh=size+18
    label(batch,tostring(value),x-width/2,y-hh/2,width,hh,size,color or U.ink,align or "C")
end
function U.plate(x,y,width,height,color,r)
    r=r or 30
    U.box(x+2,y+7,width,height,0x15506b93,r)
    U.box(x,y+3,width,height,0x20506b93,r)
    U.box(x,y,width,height,color or U.paper,r)
end
function U.button(id,text,x,y,width,height,color,icon,size)
    local down=U.target(id,x,y,width,height)
    local strong=color==U.hot or color==U.aqua
    local r=math.min(38,height//2)
    y=y+(down and 4 or 0)
    if not down then
        U.box(x+2,y+7,width,height,0x18506b93,r)
        U.box(x,y+4,width,height,color==U.hot and 0xffd64d24 or color==U.aqua and U.teal or 0xffcad9ea,r)
    end
    U.box(x,y,width,height,color or U.paper,r)
    local offset=0
    if icon then
        local side=math.min(height*.63,60)
        offset=side*.52
        draw(icon,x-width/2+side*.84,y,side/168)
    end
    U.text(text,x+offset,y,width-offset*2-20,size or 29,
        strong and U.white or not id and U.muted or color==U.blue and U.teal or U.ink)
end
function U.icon(id,icon,x,y,size,angle)
    local down=U.target(id,x,y,size,size)
    y=y+(down and 3 or 0)
    draw("button",x,y,size/228)
    batch:layer(1,angle or 0,x,y)
    draw(icon,0,0,icon=="home" and size/192 or size/216)
    batch:layer()
end
function U.wallet(p,x,y)
    if U.target("coins",x,y,224,70) then y=y+3 end
    U.plate(x,y,224,66,U.paper,33)
    draw("coin",x-78,y,.34)
    local coins=p and p.coins or "..."
    U.text(coins,x+2,y,100,#tostring(coins)>5 and 21 or 29,U.ink)
    draw("plus",x+80,y,.31)
end
function U.modal(width,height)
    U.block()
    strip(0,0,math.ceil(w),math.ceil(h),0x66456081)
    U.group(w/2,h/2,math.min(1.16,(w-48)/width,(h-66)/height))
    U.plate(0,0,width,height,U.paper,42)
end
function U.toast(text)
    if not text then return end
    local width=math.min(w-48,utf8.len(text)*26+64)
    U.box(w/2,h*.19,math.floor(width),62,0xf9344e70,30)
    U.text(text,w/2,h*.19,math.floor(width)-24,25,U.white)
end
return U
