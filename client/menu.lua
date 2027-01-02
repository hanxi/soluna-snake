local M={}
local function layout(height)
    -- Keep the controls reachable in both portrait and landscape.
    return math.min(1.16,height/840)
end

function M.hit(x,y,width,height,online)
    if (x-width+76)^2+(y-height+76)^2<=54^2 then return "github" end
    local scale=layout(height)
    x,y=(x-width/2)/scale,(y-height/2)/scale
    local function inside(center)
        return math.max(0,math.abs(x)-149)^2+(y-center)^2<=54^2
    end
    if online and math.max(0,math.abs(x)-164)^2+y*y<=38^2 then return "nickname" end
    if online and inside(118) then return "online" end
    if inside(online and 254 or 100) then return "offline" end
end

-- Use the same trail renderer and pearl lighting as a live game.
local trails={}
local function ribbon(batch,snake,id,x,y,scale,angle,phase,role)
    local s=trails[id] or {body={},dx=1,dy=0}
    trails[id]=s
    s.role=role
    for i=1,92 do
        local p=s.body[i] or {}
        p.x=74-i*1.98
        p.y=21*math.sin((i-1)*.065+phase)
        s.body[i]=p
    end
    local a,b=s.body[1],s.body[2]
    local dir=math.atan(a.y-b.y,a.x-b.x)*.4
    s.dx,s.dy=math.cos(dir),math.sin(dir)
    batch:layer(scale,angle,x,y)
    snake(s,{x=0,y=0},id,1)
    batch:layer()
end

M.ribbon=ribbon

local varieties={"orange","pear","grapes","berry"}
local fruit={
    {-265,-260,.85},{-292,-58,1.15},{238,-122,.8},{276,130,1.25},
    {-257,198,.82},{-108,347,.95},{233,284,.7},{-18,-344,.7},
}

function M.draw(batch,draw,snake,w,h,t,online,failed,pressed,scale)
    local k=layout(h)
    batch:layer(k,w/2,h/2)
    local x,y=w/(2*k),h/(2*k)
    for i=-math.floor(x/88),math.floor(x/88) do
        for j=-math.floor(y/88),math.floor(y/88) do draw("dot",i*88,j*88) end
    end
    local narrow=math.max(0,math.min(1,(550-x)/120))
    ribbon(batch,snake,3,-x+12-51*narrow,y*.57+176*narrow,2.45-.5*narrow,-1.05,1.7+.4*math.sin(t))
    ribbon(batch,snake,4,x-8+57*narrow,-y*.60-182*narrow,2.65-.55*narrow,2.18,1.9+.4*math.sin(t+.9))
    for i,p in ipairs(fruit) do
        draw("fruitShade",p[1],p[2],p[3])
        draw(varieties[(i-1)%#varieties+1],p[1],p[2]-4+3*math.sin(t*1.6+i),p[3])
    end
    batch:layer(1,0,online and -54 or 0)
    local wave=.31*math.sin(t*1.8)
    ribbon(batch,snake,1,-46,-233,1.72,-.07,wave)
    draw("fruitShade",181,-246,1.7)
    draw("berry",181,-254+wave*12,1.7)
    draw("wordmark",0,-68,.5)
    batch:layer()
    if online then online.field(batch,draw,t,k*scale,w*scale/2,h*scale/2) end
    local function mode(name,top)
        local down=pressed==name
        local y,s=top+(down and 4 or 0),down and .48 or .5
        draw("mode",0,y,s)
        draw(name,0,y,s)
    end
    if online then mode("online",118) end
    mode("offline",online and 254 or 100)
    if failed then draw("unavailable",0,348,.5) end
    batch:layer()
end
return M
