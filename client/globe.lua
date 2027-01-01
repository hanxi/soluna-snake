-- An orthographic view of the nearby arena. Center on the local player,
-- choosing the shortest wrapped displacement before projecting each marker.
local M={radius=640}
function M.project(x,y,camera,size)
    local dx,dy=x-camera.x,y-camera.y
    if size then
        dx=(dx+size/2)%size-size/2
        dy=(dy+size/2)%size-size/2
    end
    local d=math.sqrt(dx*dx+dy*dy)
    if d>M.radius then return end
    if d<.001 then return 0,0 end
    local k=85*math.sin(math.pi*.5*d/M.radius)/d
    return dx*k,dy*k
end

local function layout(g,w,h)
    local k=g.largeMap and 1.5 or .94
    local x,y=28+110*k,h-38-110*k
    if w<960 and g.largeMap then y=y-170 end
    return x,y,k
end
function M.hit(g,w,h,u,v)
    local x,y,k=layout(g,w,h)
    return (x-u)^2+(y-v)^2<=(105*k)^2
end
function M.draw(batch,draw,g,w,h)
    local x,y,k=layout(g,w,h)
    batch:layer(k,x,y)
    draw("globe",0,0,.5)
    local center=g.camera or g.player.body[1]
    local function mark(p,icon,scale)
        local u,v=M.project(p.x,p.y,center,g.width)
        if u then draw(icon,u,v,scale) end
    end
    for _,f in pairs(g.items or g.food) do
        if f.tier>=3 then mark(f,"morsel",f.tier==4 and .28 or .18) end
    end
    for id,s in pairs(g.trails or g.snakes) do
        local me=s==g.player or id==g.life
        -- Keep offscreen tails on the globe, but sample the same moment
        -- as the viewport and use its interpolated head.
        if me then s=g.player end
        local offset=s.displayOffset or 0
        local n=s.view and s.view.pointCount or #s.body
        local function point(i)
            if i==1 and s.view then return s.view.body[1] end
            return s.body[math.max(1,i+offset)]
        end
        local icon,scale=me and "pointer" or "enemy",me and .065 or .10
        for i=1,n,14 do mark(point(i),icon,scale) end
        if (n-1)%14~=0 then mark(point(n),icon,scale) end
        if not me then mark(point(1),"enemy",.26) end
    end
    batch:layer(1,math.atan(g.player.dy,g.player.dx),0,0)
    draw("pointer",0,0,.34)
    batch:layer()
    batch:layer()
end
function M.flight(ui,g,elapsed)
    local w,h=ui.w,ui.h
    local x,y=w/2,h/2
    local r=math.min(w*.36,h*.32)
    ui.box(x,y,w,h,0xff0c1b39,0)
    for i=1,85 do
        ui.draw("spark",(i*317.6)%w,(i*i*47.1)%h,.025+.018*(1+math.sin(ui.time*2+i)))
    end
    if elapsed then
        local t=elapsed/.85
        if t<.38 then ui.draw("globe",x,y,r/200*(1+t)) end
        for i=1,32 do
            local angle=i*2.4
            local d=r*(.4+i%7*.25)*math.sqrt(t)
            ui.draw("nova",x+d*math.cos(angle),y+d*math.sin(angle),r/240*(1-t))
        end
        ui.text("全球轰炸",x,y,400,40,ui.white)
        return
    end
    ui.draw("globe",x,y,r/200)
    local data=g.stats.orbit
    local size=g.width
    for i=1,#data,4 do
        local u,v=string.unpack(">I2I2",data,i)
        local dx=(u/g.units-g.camera.x+size/2)%size-size/2
        local dy=(v/g.units-g.camera.y+size/2)%size-size/2
        local k=1.75*r/size
        ui.draw("enemy",x+k*dx*math.sqrt(1-2*(dy/size)^2),y+k*dy*math.sqrt(1-2*(dx/size)^2),.38)
    end
    ui.draw("power11",x,y,.43)
    ui.text("飞行模式",x,y-r-48,w*.6,34,ui.white)
    ui.text("按轰炸键引爆地球",x,y+r+42,w*.52,23,ui.white)
end
return M
