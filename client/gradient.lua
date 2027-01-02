-- Adapted from hanxi/soluna_playground/view/svg_gradient.lua (Apache-2.0).
-- The game keeps all masks live. Group them by resolution, paint each page
-- once, and sample the ramp under each tile on subsequent frames.
local soluna = require "soluna"
local shape = require "soluna.material.shape"
local quad = require "soluna.material.quad"
local material = require "snake.material.gradient"

-- Soluna scales targets by the device pixel ratio. At fractional DPI a
-- single logical row can sample transparent neighbors. Pad both sides.
local ramp_height <const> = 3

local function lerp(a,b,t)
    local color=0
    for shift=0,24,8 do
        local x,y=(a>>shift)&255,(b>>shift)&255
        color=color | (math.floor(x+(y-x)*t+.5)<<shift)
    end
    return color
end

local function ramp(batch,x,y,size,stops)
    local i=1
    for j=0,size-1 do
        local t=j/(size-1)
        while stops[i+1] and stops[i+1][1]<=t do i=i+1 end
        local a,b=stops[i],stops[i+1]
        local color=a[2]
        if b and t>a[1] then color=lerp(a[2],b[2],(t-a[1])/(b[1]-a[1])) end
        -- A zero alpha byte is shorthand for opaque RGB in matquad.
        if color>>24~=0 then batch:add(quad.quad(1,ramp_height,color),x+j,y) end
    end
end

local M={}
function M.new()
    return {current={}}
end

function M.add(pages,part)
    local x0,y0,x1,y1=table.unpack(part.bbox)
    local span=math.max(x1-x0,y1-y0)
    local size=span>200 and 256 or span>120 and 160 or 96
    local page=pages.current[size]
    if not page or #page==8 then
        page={size=size}
        pages.current[size]=page
        pages[#pages+1]=page
    end
    part.cx,part.cy=(x0+x1)/2,(y0+y1)/2
    part.unit=span/(size-8)
    page[#page+1]=part
end

function M.compile(pages)
    for _,page in ipairs(pages) do
        local size=page.size
        local pass,sprite=soluna.target{width=size*4,height=(size+ramp_height)*math.ceil(#page/4)}
        page.pass=pass
        for i,p in ipairs(page) do
            local a,b,c,d,e,f=table.unpack(p.paint.xform)
            local radial=p.paint.type=="radial"
            if not radial then a,c,e=0,0,0 end
            local side=size*p.unit
            p.command=material.draw(sprite,radial,p.paint.spread,
                a*side,c*side,a*p.cx+c*p.cy+e,
                b*side,d*side,b*p.cx+d*p.cy+f,i-1)
        end
    end
    return function(batch)
        for _,page in ipairs(pages) do
            batch:pass(page.pass)
            local size=page.size
            for i,p in ipairs(page) do
                local x,y=((i-1)%4)*size,((i-1)//4)*(size+ramp_height)
                batch:layer(1/p.unit,x+size/2,y+size/2)
                batch:add(shape.shape(p.id,p.color),-p.cx,-p.cy)
                batch:layer()
                ramp(batch,x,y+size,size,p.paint.stops)
                p.paint=nil
            end
        end
    end
end
return M
