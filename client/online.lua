local net=require "net"
local rules=require "shared.rules"
local scene=require "client.scene"
local tau=2*math.pi
local function delta(d,size) return (d+size/2)%size-size/2 end

-- An input can span several world ticks. Replay its duration, not one
-- turn per packet. Bound extrapolation when acknowledgements stop.
local function estimate(g,me,clock)
    local h=me.body[1]
    local x,y=h.x,h.y
    local first=g.pending[1]
    if not first then return x,y end
    local s={dx=me.dx,dy=me.dy}
    local steps=math.min(36,math.floor((clock-first.sent)*60+.5))
    local index=1
    for i=steps,1,-1 do
        local time=clock-i/60
        while g.pending[index+1] and g.pending[index+1].sent<=time do
            index=index+1
        end
        s.target=g.pending[index].angle*tau/65536
        rules.turn(s,true)
        x,y=x+4*s.dx,y+4*s.dy
    end
    return x,y
end

-- Keep the displayed trail continuous across packets and map seams.
local function reconcile(g,me,clock)
    local player=g.player
    local x,y=0,0
    if player.id~=me.id or g.age>1 then
        local head=me.body[1]
        player={id=me.id,dx=me.dx,dy=me.dy,body={}}
        local prev=head
        for i,p in ipairs(me.body) do
            prev={x=prev.x+delta(p.x-prev.x,g.width),y=prev.y+delta(p.y-prev.y,g.height)}
            player.body[i]=prev
        end
        g.player,g.accumulator=player,0
    else
        local px,py=estimate(g,me,clock)
        x=delta(px-player.body[1].x,g.width)
        y=delta(py-player.body[1].y,g.height)
    end
    player.errorX,player.errorY=x,y
    player.length=#me.body
    if not g.target then player.dx,player.dy=me.dx,me.dy end
end

local function advance(g,dt)
    local p=g.player
    if g.dead or not p.id then return end
    -- Coast through late packets, but stop predicting during a disconnect.
    g.accumulator=g.accumulator+math.min(dt,math.max(0,.6-g.age))
    while g.accumulator>=1/60 do
        g.accumulator=g.accumulator-1/60
        p.target=g.target
        rules.turn(p,true)
        local x,y=p.errorX,p.errorY
        local k=1/math.max(8,math.sqrt(x*x+y*y))
        p.errorX,p.errorY=x*(1-k),y*(1-k)
        local body=p.body
        local h=body[1]
        p.previousTail=body[#body]
        table.insert(body,1,{x=h.x+4*p.dx+x*k,y=h.y+4*p.dy+y*k})
        if #body>p.length then table.remove(body) end
    end
    g.camera=p.body[1]
end

local function apply(g,state)
    if state.base and (g.resync or state.base~=g.tick) then
        if not g.resync then g.send{resync=g.tick or 0} g.resync=true end
        return
    end
    if not state.base then g.trails,g.items,g.resync={},{},nil end
    local trails,items=g.trails,g.items
    for _,id in ipairs(state.removed or {}) do trails[id]=nil end
    for _,id in ipairs(state.eaten or {}) do items[id]=nil end
    for _,f in ipairs(state.food or {}) do items[f.id]={x=f.x/16,y=f.y/16,tier=f.tier} end
    for _,s in ipairs(state.snakes or {}) do
        trails[s.id]=scene.append(g,s,s.id==state.life)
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
    end
    scene.snapshot(g,state)
    g.life,g.tick=state.life,state.tick
    g.state=state.dead and "over" or "run"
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

return function(endpoint,codec,ca,name)
    local g={score=0,best=0,state="connecting",time=0,age=0,accumulator=0,foodTypes=rules.foodTypes,
        food={},snakes={},halfWidth=math.huge,halfHeight=math.huge,player=rules.snake(0,0,0,4),camera={x=0,y=0},pending={}}
    local conn,token,seq,clock,retry,last,attempts,dirty,nextInput,received
    clock,retry,attempts,nextInput=0,0,0,0
    local function lost(reason)
        if conn then conn:close() conn=nil end
        g.state="connecting"
        attempts=attempts+1
        if attempts>5 then g.error=reason or "timeout" end
        retry=clock+math.min(2,.125*2^attempts)
    end
    function g.send(msg)
        if conn and not conn:send_binary(codec:pencode("Client",msg)) then lost("send") end
    end
    local function connect()
        last,seq,g.pending,g.sentAngle=clock,0,{},nil
        local err
        conn,err=net.websocket{
            url=endpoint,ca_pem=ca,max_message=1024*1024,
            on_open=function() g.send{join={version=2,resume=token,name=name}} end,
            on_message=function(_,data,kind)
                if kind~="binary" then return lost("unexpected text") end
                local msg=codec:pdecode("Server",data)
                if msg.welcome then
                    last=clock
                    local w=msg.welcome
                    g.id,g.capacity=w.player,w.capacity
                    g.width,g.height,token,g.room=w.width,w.height,w.resume,w.room
                    dirty=g.target~=nil
                elseif msg.state then
                    if apply(g,msg.state) then
                        received,last,attempts=true,clock,0
                    end
                elseif msg.error then
                    if msg.error=="RESUME_EXPIRED" then token=nil g.life=nil
                    else g.error=msg.error end
                    lost(msg.error)
                end
            end,
            on_close=function(_,_,reason) lost(reason) end,
        }
        if not conn then lost(err) end
    end
    function g.update(dt)
        clock=clock+dt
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
            if me then reconcile(g,me,clock) end
            g.age=0
        end
        if conn and clock-last>5 then lost("timeout") end
        -- Keep only the latest unsent direction if acknowledgements stall.
        if g.state=="run" and dirty and g.target and clock>=nextInput and #g.pending<10 then
            local angle=math.floor(g.target*65536/tau+.5)%65536
            if angle~=g.sentAngle then
                seq=seq+1
                g.pending[#g.pending+1]={seq=seq,angle=angle,sent=clock}
                g.send{input={seq=seq,angle=angle}}
                g.sentAngle,nextInput=angle,clock+.05
            end
            dirty=false
        end
        if conn and g.state~="connecting" and clock>=(g.ping or 15) then
            g.send{ping=math.floor(clock*1000)}
            g.ping=clock+15
        end
        render(g,dt)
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
    function g.toggle()
        if g.state=="over" then g.send{respawn=g.life} end
    end
    function g.close()
        if conn and g.state~="connecting" then g.send{leave=true} end
        if conn then conn:close() end
    end
    function g.viewport(cx,cy)
        g.halfWidth,g.halfHeight,g.foodCenter=cx,cy,nil
    end
    return g
end
