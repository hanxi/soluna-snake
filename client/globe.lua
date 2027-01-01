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
        if f.tier>=3 and (g.dead or not f.hideUntil or f.hideUntil<=g.presentationTime) then mark(f,"morsel",f.tier==4 and .28 or .18) end
    end
    for id,s in pairs(g.trails or g.snakes) do
        local me=s==g.player or id==g.life
        local n=g.trails and s.length or #s.body
        local icon,scale=me and "pointer" or "enemy",me and .065 or .10
        for i=1,n,14 do mark(s.body[i],icon,scale) end
        if (n-1)%14~=0 then mark(s.body[n],icon,scale) end
        if not me then mark(s.body[1],"enemy",.26) end
    end
    batch:layer(1,math.atan(g.player.dy,g.player.dx),0,0)
    draw("pointer",0,0,.34)
    batch:layer()
    batch:layer()
end
return M
