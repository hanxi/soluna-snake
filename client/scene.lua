-- Present the latest snapshots without rebuilding the entire world every frame.
local scene={}
local function delta(d,size) return (d+size/2)%size-size/2 end

-- A point represents a simulation step. Retain a short tail of history so
-- delayed playback can follow turns even when multiple packets arrive together.
local history=36
function scene.append(g,s,localPlayer)
    local old=g.trails[s.id]
    local trail=old or {body={},view={body={},id=s.id},id=s.id}
    local body=trail.body
    local added=#s.points//4
    -- A newly spawned snake has no earlier head positions to play back.
    trail.available=old and math.min(history,old.available+added) or 0
    if s.fresh then
        body={}
        trail.body,trail.length=body,added
        if old and s.jump~=old.jump then trail.available=0 end
    else
        assert(old,"missing trail")
        trail.length=math.min(trail.length+added,s.length2//2)
        local keep=math.min(#body,trail.length-added+(localPlayer and 0 or history))
        table.move(body,1,keep,added+1)
        for i=keep+added+1,#body do body[i]=nil end
    end
    for i=1,added do
        local x,y=string.unpack(">I2I2",s.points,(added-i)*4+1)
        body[i]={x=x/g.units,y=y/g.units}
    end
    -- The displacement between two samples never changes. Resolve seams
    -- once at packet time instead of twice per point on every display frame.
    if not localPlayer then
        for i=1,math.min(added,#body-1) do
            local p,q=body[i],body[i+1]
            p.dx,p.dy=delta(q.x-p.x,g.width),delta(q.y-p.y,g.height)
        end
    end
    local a=s.angle*math.pi/32768
    trail.dx,trail.dy,trail.score=math.cos(a),math.sin(a),s.score
    trail.role,trail.boost,trail.jump=s.role,s.boost,s.jump
    trail.frozen,trail.shield,trail.passive,trail.immune=s.frozen or 0,s.shield or 0,s.passive or 0,s.immune or 0
    return trail
end

function scene.snapshot(g,state)
    if not state.base or g.age>1 then
        g.remoteDelay,g.remoteStarted=0,false
    else
        g.remoteDelay=math.min(history,g.remoteDelay+state.tick-state.base)
        g.remoteStarted=true
    end
    if not state.base or state.food and #state.food>0 or state.eaten and #state.eaten>0 then
        g.foodCenter=nil
    end
end

-- Reproject static food only after the camera has crossed the guard band,
-- or after an edit. The original map coordinates stay in g.items.
local function food(g,camera)
    local center=g.foodCenter
    local guard=80
    if center and math.abs(center.x-camera.x)<guard and math.abs(center.y-camera.y)<guard then return end
    local list,n=g.food,0
    for _,item in pairs(g.items) do
        local x=delta(item.x-camera.x,g.width)
        local y=delta(item.y-camera.y,g.height)
        if math.abs(x)<g.halfWidth+guard+64 and math.abs(y)<g.halfHeight+guard+64 then
            n=n+1
            local p=list[n] or {}
            p.x,p.y,p.tier,p.item=camera.x+x,camera.y+y,item.tier,item
            list[n]=p
        end
    end
    for i=n+1,#list do list[i]=nil end
    g.foodCenter=camera
end

local function remote(g,s,centerX,centerY,offset,t)
    local camera,w,h=g.camera,g.width,g.height
    local view,body=s.view,s.body
    view.name=g.names and g.names[s.id]
    view.dx,view.dy=s.dx,s.dy
    view.role,view.boost,view.frozen=s.role,s.boost,s.frozen
    view.shield,view.passive,view.immune=s.shield,s.passive,s.immune
    local length=math.min(s.length,#body-math.max(0,offset))
    view.pointCount=math.max(1,length)
    local list,n=view.body,0
    local i=1
    while i<=view.pointCount do
        local index=i+offset
        local a=body[index] or body[1]
        local x,y=a.x-centerX,a.y-centerY
        if x>=w/2 then x=x-w elseif x< -w/2 then x=x+w end
        if y>=h/2 then y=y-h elseif y< -h/2 then y=y+h end
        -- The head is needed for labels even when just off screen. Each
        -- quantized step spans at most 4.1 px, so whole invisible runs can skip.
        local outside=math.max(math.abs(x)-g.halfWidth,math.abs(y)-g.halfHeight)-80
        if i==1 or outside<=0 then
            if index<1 then
                local lead=(1-index-t)*4
                x,y=x+lead*s.dx,y+lead*s.dy
            elseif a.dx then
                x,y=x+a.dx*t,y+a.dy*t
                if i==1 then view.dx,view.dy=-a.dx/4,-a.dy/4 end
            end
            n=n+1
            local p=list[n] or {}
            p.x,p.y,p.index=camera.x+x,camera.y+y,i
            list[n]=p
        end
        i=i+(outside>8.2 and math.floor(outside/4.1) or 1)
    end
    for j=n+1,#list do list[j]=nil end
    return view
end

function scene.render(g,dt)
    food(g,g.camera)
    -- The local head runs ahead of snapshots. Hide a predicted bite briefly,
    -- keeping the authoritative item until the server confirms its removal.
    local player=g.player
    for _,f in ipairs(g.food) do
        local item=f.item
        local dx,dy=f.x-g.camera.x,f.y-g.camera.y
        local touching=player.id and not g.dead and (player.frozen or 0)==0
            and dx*dx+dy*dy<g.foodTypes[f.tier].reach2
        if touching and not item.touching then
            item.hideUntil=g.presentationTime+.3
        end
        item.touching=touching
        f.hidden=not g.dead and (item.hideUntil or 0)>g.presentationTime
    end
    -- Advance along the server's trail, not a straight line between packets.
    -- Keep a small jitter buffer and catch up gradually after a burst.
    if g.remoteStarted then
        local speed=1+math.min(1,math.max(0,g.remoteDelay-9)/10)
        g.remoteDelay=math.max(-3,g.remoteDelay-dt*60*speed)
    else
        g.remoteDelay=-math.min(3,math.max(0,g.age-.1)*60)
    end
    local snakes,n=g.snakes,1
    local x,y=g.camera.x%g.width,g.camera.y%g.height
    snakes[1]=g.player
    for id,s in pairs(g.trails) do
        if id~=g.life then
            local delay=s.frozen>0 and 0 or math.min(s.available,g.remoteDelay*(s.boost and 2 or 1))
            local offset=math.floor(delay)
            n=n+1
            snakes[n]=remote(g,s,x,y,offset,delay-offset)
        end
    end
    for i=n+1,#snakes do snakes[i]=nil end
end

return scene
