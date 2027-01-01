-- Shared by the menu, Canvas and the native sprite renderer.
local M={roleSkin={1,5,4,9,8,1,1,3,7,5,8}}

-- Rim and midtone. Use a cool shadow on the white player so it stays
-- distinct from the pale board even on small screens.
M.palette={
    {0x5388a6,0xe1f5fc}, {0xbc5175,0xff9ba4}, {0x248d89,0x73debe},
    {0x795bc4,0xb6a2fb}, {0xcc822b,0xffd063}, {0x618f44,0xb4e272},
    {0xbc4f98,0xf694cc}, {0x377cbe,0x83c8f9}, {0xca6551,0xffb085},
}

function M.color(pair,t)
    local shadow,light=(1-t)^5,.68*t*t
    local function channel(shift)
        local rim,mid=(pair[1]>>shift)&255,(pair[2]>>shift)&255
        return math.floor(mid+(rim-mid)*shadow+(255-mid)*light+.5)
    end
    return string.char(channel(16),channel(8),channel(0))
end

-- The face sits on a rounded head that narrows just before the scarf.
-- These radii affect lighting and silhouette only, never collision tests.
M.head={25,24.7,23.7,22,19.6,18,17.6,18.1,19,19.7}
M.menuHead={}
for i,r in ipairs(M.head) do
    M.menuHead[i*2-1]=r
    M.menuHead[i*2]=(r+(M.head[i+1] or 20))*.5
end

-- Use the original sample indices, including across clipped runs. The
-- menu has two samples for each four-pixel step in a match.
function M.pattern(batch,draw,points,count,skin,step)
    local player=skin==1
    local gap=(player and 11 or 14)*step
    local first=(player and 15 or 11)*step+1
    local mark=player and "lagoon" or "spots"
    for i=1,count do
        local p=points[i]
        local offset=p.index-first
        if offset>=0 and offset%gap==0 then
            draw(mark,p.x,p.y,p.r/60)
        end
    end
    if not player then return end
    local scarf=6*step+1
    if count>=scarf and points[scarf].index==scarf then
        local p,q=points[scarf],points[scarf-step]
        batch:layer(p.r/54,math.atan(q.y-p.y,q.x-p.x),p.x,p.y)
        draw("scarf",0,0)
        batch:layer()
    end
end

function M.face(batch,draw,p,s,time,id,menu)
    local t=time+(id-1)*.79
    local blink=t%4.3>4.16
    if menu and id==1 then
        batch:layer(1/3,.08*s.dy,p.x,p.y)
        draw(blink and "wink" or "grin",0,0)
    else
        batch:layer(1,math.atan(s.dy,s.dx),p.x,p.y)
        local flick=math.max(0,math.sin(t*3.5))^6
        local size=.69+.31*flick
        draw("tongue",20+9*size,0,size/3)
        draw(blink and "blink" or "face",0,0,1/3)
    end
    batch:layer()
end

-- Keep identity legible when the head is outside the view.
function M.accessories(draw,points,count,role,step,menu)
    local p=points[1]
    if role and role>1 then
        for i=1,count do
            local point=points[i]
            if (point.index-1)%(step*13)==0 and point.index>1 then
                draw("power"..role,point.x,point.y,point.r/132)
            end
        end
        if p.index==1 then
            draw("hat"..role,p.x,p.y-(menu and 20 or 18),menu and .32 or .30)
        end
    end
end

return M
