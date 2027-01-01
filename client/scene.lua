-- Present the latest snapshots without rebuilding the entire world every frame.
local scene={}
local function delta(d,size) return (d+size/2)%size-size/2 end

-- A point represents a simulation step. Retain a short tail of history so
-- delayed playback can follow turns even when multiple packets arrive together.
local history=36
-- Convert playback time to distance using the samples actually received.
-- A single snapshot can contain both normal and boosted movement.
local function playbackOffset(s,ticks)
    if s.frozen>0 then return 0 end
    if ticks<=0 then return ticks*(s.boost and 2 or 1) end
    local offset=0
    for _,span in ipairs(s.spans) do
        offset=offset+span.points*math.min(1,ticks/span.ticks)
        ticks=ticks-span.ticks
        if ticks<=0 or offset>=history then break end
    end
    return math.min(history,offset)
end

function scene.append(g,s,localPlayer,ticks)
    local old=g.trails[s.id]
    local trail=old or {body={},view={body={},id=s.id},id=s.id}
    local body=trail.body
    local added=#s.points//4
    if not localPlayer then
        if not old or s.jump~=old.jump or (s.frozen or 0)>0 then
            trail.spans={}
        elseif ticks>0 then
            local spans=trail.spans
            -- A full trail includes body points from before the interval.
            local moved=s.fresh and math.min(added,ticks*(s.boost and 2 or 1)) or added
            table.insert(spans,1,{ticks=ticks,points=moved})
            local elapsed=0
            for i,span in ipairs(spans) do
                elapsed=elapsed+span.ticks
                if elapsed>=history then
                    for j=#spans,i+1,-1 do spans[j]=nil end
                    break
                end
            end
        end
    end
    if s.fresh then
        body={}
        trail.body,trail.length=body,added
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
    trail.maxLength=s.length2 and s.length2//2 or trail.length
    trail.role,trail.boost,trail.jump=s.role,s.boost,s.jump
    trail.frozen,trail.shield,trail.passive,trail.immune=s.frozen or 0,s.shield or 0,s.passive or 0,s.immune or 0
    return trail
end

function scene.snapshot(g,state,stale)
    if not state.base or stale then
        g.remoteDelay,g.remoteStarted,g.remoteReserve=0,false,0
    else
        -- A run of late snapshots needs more playback history. Release
        -- the extra margin gradually once deliveries become regular.
        if g.remoteStarted and g.age>.16 and g.remoteDelay<=-2 then
            g.remoteReserve=math.min(7,math.max(g.remoteReserve,g.age*60-8))
        end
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
            p.x,p.y,p.tier=camera.x+x,camera.y+y,item.tier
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
    -- Only snapshots remove fruit. A predicted overlap can precede the
    -- score update by several packets or miss on the server.
    food(g,g.camera)
    -- Advance along the server's trail, not a straight line between packets.
    -- Keep a small jitter buffer and catch up gradually after a burst.
    if g.remoteStarted then
        -- Ease through short underruns and bursts. Only a backlog longer
        -- than 250 ms needs more aggressive catch-up.
        g.remoteReserve=math.max(0,g.remoteReserve-dt)
        local delay=g.remoteDelay-g.remoteReserve
        local speed=1+math.min(.10,math.max(0,delay-9)/30)
            +math.min(.9,math.max(0,delay-15)/18)
        if delay<0 then speed=.9 end
        g.remoteDelay=math.max(-3,g.remoteDelay-dt*60*speed)
    else
        g.remoteDelay=-math.min(3,math.max(0,g.age-.1)*60)
    end
    local snakes,n=g.snakes,1
    local x,y=g.camera.x%g.width,g.camera.y%g.height
    snakes[1]=g.player
    for id,s in pairs(g.trails) do
        if id~=g.life then
            local delay=playbackOffset(s,g.remoteDelay)
            local offset=math.floor(delay)
            s.displayOffset=offset
            n=n+1
            snakes[n]=remote(g,s,x,y,offset,delay-offset)
        end
    end
    for i=n+1,#snakes do snakes[i]=nil end
end

return scene
