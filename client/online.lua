local net=require "net"
local routes=require "client.routes"
local updateProfile=require "client.profile"
local rules=require "shared.rules"
local scene=require "client.scene"
local tau=2*math.pi
local sync=require "client.sync"
local prediction=require "client.prediction"
local predictionWindow=prediction.window
local function delta(d,size) return (d+size/2)%size-size/2 end

-- Keep the displayed trail continuous across packets and map seams.
local function reconcile(g,me)
    local player=g.player
    local flying=g.stats.orbit~=nil
    if g.realign or player.id~=me.id or g.age>=predictionWindow or me.jump~=player.jump
            or flying~=player.flying or (me.frozen>0)~=((player.frozen or 0)>0) then
        local head=me.body[1]
        prediction.reset(g,me)
        player={id=me.id,dx=me.dx,dy=me.dy,body={}}
        local prev=head
        for i,p in ipairs(me.body) do
            prev={x=prev.x+delta(p.x-prev.x,g.width),y=prev.y+delta(p.y-prev.y,g.height)}
            player.body[i]=prev
        end
        g.player,g.accumulator,g.realign=player,0,nil
    elseif not flying and me.frozen==0 then
        g.replay=me
    end
    player.length,player.flying=me.maxLength,flying
    player.role,player.boost,player.jump=me.role,me.boost,me.jump
    player.shield,player.passive,player.immune,player.frozen=me.shield,me.passive,me.immune,me.frozen
    if player.frozen>0 then
        g.accumulator,g.boost=0,false
    end
    if not g.target then player.dx,player.dy=me.dx,me.dy end
end

local function advance(g,dt)
    local p=g.player
    if g.dead or not p.id then return end
    if p.frozen>0 or (g.stats and g.stats.orbit) then g.camera=p.body[1] return end
    -- Coast through late packets, but stop predicting during a disconnect.
    g.accumulator=g.accumulator+math.min(dt,math.max(0,predictionWindow-g.age))
    while g.accumulator+1e-9>=1/60 do
        g.accumulator=math.max(0,g.accumulator-1/60)
        p.target=g.target
        rules.turn(p,true)
        p.stride=g.boost and 2 or 1
        prediction.step(g)
        local x,y=prediction.error(g,p)
        x,y=x-4*p.dx*p.stride,y-4*p.dy*p.stride
        local distance=math.sqrt(x*x+y*y)
        g.metrics.error=math.max(g.metrics.error,distance)
        -- Ignore subpixel quantization. For large errors close the gap
        -- faster, but never let a correction reverse forward movement.
        local cap=distance>64 and 1.8 or 1
        local k=distance<.1 and 0 or 1/math.max(6,distance/(cap*p.stride))
        -- Ease in correction changes without delaying steering.
        p.adjustX=(p.adjustX or 0)*.85+x*k*.15
        p.adjustY=(p.adjustY or 0)*.85+y*k*.15
        local body=p.body
        p.previousTail,p.penultimate=body[#body],body[#body-1]
        local h=body[1]
        table.move(body,1,math.min(#body,p.length-p.stride),p.stride+1)
        for i=p.stride,1,-1 do
            h={x=h.x+4*p.dx+p.adjustX/p.stride,y=h.y+4*p.dy+p.adjustY/p.stride}
            body[i]=h
        end
    end
    if g.replay then
        prediction.replay(g,g.replay)
        g.replay=nil
    end
    g.camera=p.body[1]
end

local function requestSnapshot(g)
    -- Leave a margin over the gateway's one-second rate limit.
    g.resync=g.presentationTime+1.1
    g.send{resync=g.tick or 0}
end

local function apply(g,state)
    if state.base and (g.resync or state.base~=g.tick) then
        if not g.resync then requestSnapshot(g) end
        return
    end
    if not state.base then
        if g.resync then g.realign=true end
        g.trails,g.items,g.resync={},{},nil
    end
    local trails,items=g.trails,g.items
    for _,id in ipairs(state.removed or {}) do trails[id]=nil end
    for _,id in ipairs(state.eaten or {}) do items[id]=nil end
    for _,f in ipairs(state.food or {}) do items[f.id]={x=f.x/g.units,y=f.y/g.units,tier=f.tier} end
    local ticks=state.base and state.tick-state.base or 0
    for _,s in ipairs(state.snakes or {}) do
        trails[s.id]=scene.append(g,s,s.id==state.life,ticks)
    end
    g.shots=state.shots or {}
    for _,b in ipairs(g.shots) do
        b.x,b.y=b.x/g.units,b.y/g.units
        b.angle=(b.angle or 0)*math.pi/32768
    end
    if state.players then
        g.players,g.names,g.count={},{},0
        for _,p in ipairs(state.players) do
            g.players[p.id]=p
            if p.online then g.count=g.count+1 end
            if not p.final and p.id~=g.id then g.names[p.life]=p.name end
        end
    end
    if state.ranks then g.ranks=state.ranks end
    if g.life~=state.life then
        g.pending,g.target,g.sentAngle,g.player.id={},nil,nil,nil
        g.boost,g.sentBoost,g.aim,g.waiting=false,false,false,nil
        g.explosionAt=nil
    end
    scene.snapshot(g,state,g.age>=predictionWindow)
    g.life,g.tick=state.life,state.tick
    if g.stats.life==state.life and g.stats.orbit and state.uses==0 and not state.dead then
        g.explosionAt=g.presentationTime or 0
        g.event="burst"
    end
    g.stats=state
    g.state=state.dead and "over" or "run"
    if state.dead then
        g.boost,g.aim=false,false
        g.logic,g.inputs,g.replay=nil,nil,nil
    end
    if state.dead and not g.dead then g.event="burst"
    elseif state.score>g.score and state.base then g.event="bite" end
    g.dead,g.score,g.best=state.dead,state.score,math.max(g.best,state.score)
    while g.pending[1] and g.pending[1].seq<=state.ack do table.remove(g.pending,1) end
    return true
end

local function render(g,dt)
    if not g.tick then return end
    advance(g,dt)
    g.age=g.age+dt
    scene.render(g,dt)
end

return function(endpoint,codec,ca,name,opts)
    opts=opts or {}
    local g={score=0,best=0,state="connecting",time=0,age=0,accumulator=0,foodTypes=rules.foodTypes,
        mode=opts.mode,food={},snakes={},shots={},stats={},units=16,halfWidth=400,halfHeight=400,player=rules.snake(0,0,0,4),camera={x=0,y=0},pending={}}
    local conn,token,seq,clock,retry,last,attempts,dirty,nextInput,received
    local route=opts.account and opts.account.route or endpoint
    local viewDirty,nextView=false,0
    clock,retry,attempts,nextInput=0,0,0,0
    local function lost(reason)
        if g.closed or g.result then return end
        if conn then conn:close() conn=nil end
        route=routes.other(route) or route
        g.state,g.realign="connecting",true
        attempts=attempts+1
        if attempts>5 then g.error=reason or "timeout" end
        retry=clock+math.min(2,.125*2^attempts)
    end
    function g.send(msg)
        if conn and not conn:send_binary(codec:pencode("Client",msg)) then lost("send") end
    end
    local function connect()
        last,seq,g.pending,g.sentAngle=clock,0,{},nil
        sync.reset(g)
        g.ping=clock+(opts.mode and 0 or 15)
        local ok,socket,err=pcall(net.websocket,{
            url=route,ca_pem=ca,max_message=1024*1024,
            on_open=function()
                g.send{join={version=2,resume=token,name=name,mode=opts.mode,role=opts.role,guest=opts.guest,
                    halfWidth=math.ceil(g.halfWidth),halfHeight=math.ceil(g.halfHeight)}}
            end,
            on_message=function(_,data,kind)
                if kind~="binary" then return lost("unexpected text") end
                local msg=codec:pdecode("Server",data)
                if msg.welcome then
                    last=clock
                    local w=msg.welcome
                    g.id,g.capacity=w.player,w.capacity
                    g.routeLabel=routes.label(route)
                    if opts.account then opts.account.route=route end
                    g.units,g.role=w.units or 16,w.role
                    g.width,g.height,token,g.room=w.width,w.height,w.resume,w.room
                    dirty=g.target~=nil
                elseif msg.pong then
                    sync.pong(g,msg,clock)
                    -- A coarse timer can report zero RTT. Retry calibration promptly.
                    if not g.probe and not g.baseRTT then g.ping=clock+.25 end
                elseif msg.state then
                    if apply(g,msg.state) then
                        sync.snapshot(g,msg.state,clock)
                        received,last,attempts=true,clock,0
                    end
                elseif msg.result then
                    updateProfile(opts.account,msg.result.profile)
                    -- A resumed settlement has no state packet before the receipt.
                    g.state,g.dead="over",true
                    g.result,g.waiting=msg.result.summary,nil
                    g.close()
                elseif msg.profile then
                    -- The debit can arrive before the new life snapshot.
                    updateProfile(opts.account,msg.profile)
                elseif msg.notice then
                    g.notice,g.waiting=msg.notice,nil
                elseif msg.error then
                    if msg.error=="RESUME_EXPIRED" and not (opts.mode and g.dead) then token=nil g.life=nil
                    else g.error=msg.error end
                    lost(msg.error)
                end
            end,
            on_close=function(_,_,reason) lost(reason) end,
        })
        if not ok then return lost("connect") end
        conn=socket
        if not conn then lost(err) end
    end
    function g.update(dt)
        if g.closed then return end
        local elapsed=dt
        clock=clock+dt
        if g.calibratedAt and (dt>1 or clock-g.calibratedAt>10) then
            g.clockOffset,g.calibratedAt,g.clockPhase,g.snapshotAge=nil,nil,nil,nil
            g.baseRTT,g.probe,g.clockTicks=nil,nil,nil
            g.ping=clock
        end
        g.presentationTime=clock
        if g.waiting and g.waiting<clock then g.waiting=nil end
        -- Keep timeout accounting on real time after a suspended browser tab.
        -- Never simulate the entire time spent away on top of a fresh packet.
        if dt>.1 then
            local step=dt>1 and 0 or .1
            g.age=g.age+dt-step
            dt=step
        end
        received=false
        if not conn and clock>=retry then connect() end
        if conn then
            local ok,err=pcall(conn.update,conn,dt)
            if not ok then lost(err) end
        end
        -- Apply all deltas in order, but replay inputs only once against the
        -- newest head. A backlog must not reset the camera to its oldest packet.
        if received then
            local me=g.trails[g.life]
            if me and not g.dead then
                reconcile(g,me)
                -- Never overwrite a newer local press with an older snapshot.
                if not dirty and not g.pending[1] and me.boost~=nil then
                    g.boost,g.sentBoost=me.boost,me.boost
                end
            end
            g.age=0
        end
        if conn and clock-last>5 then lost("timeout") end
        if conn and g.state~="connecting" and g.resync and clock>=g.resync then requestSnapshot(g) end
        -- Resizing a desktop window can emit hundreds of events per second.
        if viewDirty and conn and g.state~="connecting" and clock>=nextView then
            g.send{viewport={halfWidth=math.ceil(g.halfWidth),halfHeight=math.ceil(g.halfHeight)}}
            viewDirty,nextView=false,clock+.25
        end
        -- At 20 Hz a ten-input window blocks steering above 500 ms RTT.
        -- Allow 1.6 seconds in flight while snapshots are arriving. During
        -- a stall coalesce into the latest direction instead of building debt.
        local window=g.age<predictionWindow and 32 or 10
        if g.state=="run" and dirty and g.target and clock>=nextInput and #g.pending<window then
            local angle=math.floor(g.target*65536/tau+.5)%65536
            if angle~=g.sentAngle or (g.boost or false)~=(g.sentBoost or false) then
                seq=seq+1
                g.pending[#g.pending+1]={seq=seq,angle=angle,sent=clock,boost=g.boost}
                g.send{input={seq=seq,angle=angle,boost=g.boost}}
                g.sentBoost=g.boost
                g.sentAngle,nextInput=angle,clock+.05
            end
            dirty=false
        end
        if conn and g.state~="connecting" and clock>=g.ping then
            g.probe,g.probeTime=math.floor(clock*1000),clock
            g.send{ping=g.probe}
            g.ping=clock+2
        end
        g.inputSeq=dirty and seq+1 or seq
        render(g,dt)
        sync.frame(g,elapsed)
        local event=g.event
        g.event=nil
        return event
    end
    function g.steer(x,y)
        if (g.state=="run" or g.state=="connecting" and g.player.id and not g.dead)
                and (x~=0 or y~=0) then
            g.target,dirty=math.atan(y,x),true
        end
    end
    function g.speed(on)
        if g.state=="connecting" and not on then g.boost=false return end
        if g.state~="run" or g.player.frozen>0 then return end
        g.boost=on
        g.target=g.target or math.atan(g.player.dy,g.player.dx)
        dirty=true
    end
    function g.cast(x,y)
        if g.state~="run" or not g.life then return end
        if g.player.frozen>0 then g.notice="FROZEN" return end
        if (g.stats.uses or 0)==0 then g.notice="EMPTY" return end
        if (g.stats.cooldown or 0)>0 then g.notice="COOLDOWN" return end
        if g.role==3 then
            if not x then g.aim=not g.aim return end
            g.aim=false
            x=math.floor(g.camera.x+x+.5)%g.width
            y=math.floor(g.camera.y+y+.5)%g.height
        end
        local cast={life=g.life,x=x,y=y}
        if g.role==11 then cast.orbit=g.stats.orbit~=nil end
        g.send{cast=cast}
    end
    function g.toggle()
        if g.state=="over" and not g.closed and not g.waiting then
            g.waiting=clock+3
            g.send{respawn=g.life}
        end
    end
    function g.finish()
        if g.state=="over" and not g.closed and not g.waiting then
            g.waiting=clock+3
            g.send{finish=g.life}
        end
    end
    function g.close()
        if g.closed then return end
        g.closed=true
        if conn and g.state~="connecting" then g.send{leave=true} end
        if conn then conn:close() conn=nil end
    end
    function g.viewport(cx,cy)
        g.halfWidth,g.halfHeight,g.foodCenter=cx,cy,nil
        viewDirty=opts.mode and conn~=nil
    end
    return g
end
