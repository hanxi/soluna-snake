-- Script a WebSocket burst without changing the server's simulation clock.
local inbox,sent={},{}
local connections=0
package.loaded.net={websocket=function(opts)
    connections=connections+1
    local open=false
    return {
        update=function(c)
            if not open then open=true opts.on_open(c) end
            for _,msg in ipairs(inbox) do opts.on_message(c,msg,"binary") end
            inbox={}
        end,
        send_binary=function(_,msg) sent[#sent+1]=msg return true end,
        close=function() end,
    }
end}
local function packet(tick,base)
    local function snake(id,x,length)
        local points={}
        for i=(base and tick-base or length)-1,0,-1 do
            points[#points+1]=string.pack(">I2I2",(x+4*(tick-i))%4000*16,100*16)
        end
        return {id=id,angle=0,score=0,fresh=not base,length2=length*2,points=table.concat(points)}
    end
    return {state={tick=tick,life=1,ack=0,base=base,score=0,snakes={
        snake(1,3960,34),snake(2,3996,34),snake(3,860,400),
    }}}
end
local function send(msg)
    inbox[#inbox+1]=msg
end
local function identity(_,_,v) return v end
local start=require "client.online"
local function join(mode)
    local g=start("test",{pencode=identity,pdecode=identity},nil,"Test",{mode=mode})
    g.viewport(400,700)
    send{welcome={player=1,width=4000,height=4000}}
    local first=packet(0)
    first.state.food={{id=1,x=20*16,y=100*16,tier=2},{id=2,x=900*16,y=100*16,tier=1}}
    send(first)
    g.update(0)
    return g
end

local g=join()
assert(#g.food==1 and g.food[1].x==4020 and g.food[1].tier==2)
g.viewport(1200,400)
g.update(0)
assert(#g.food==2)
g.viewport(400,700)
local change=packet(6,0)
change.state.eaten={1}
change.state.food={{id=3,x=30*16,y=120*16,tier=4}}
send(change)
g.update(0)
assert(#g.food==1 and g.food[1].x==4030)
-- The head is offscreen but the middle of this snake crosses the viewport.
local long=g.snakes[2].pointCount==400 and g.snakes[2] or g.snakes[3]
assert(long.id==3 and long.pointCount==400 and #long.body<300 and long.body[2].index>50)
for _,p in ipairs(long.body) do
    assert(p.x==4860-4*(p.index-1))
end
print("viewport, seam, food updates and partial trail passed")

-- A new life joining during a backlog starts at its head, not a point
-- halfway down the body. It has no history before the first observation.
g=join()
for tick=6,24,6 do send(packet(tick,tick-6)) end
local spawn=packet(30,24)
spawn.state.removed={2}
local newcomer=packet(30).state.snakes[2]
newcomer.id=4
spawn.state.snakes[2]=newcomer
send(spawn)
g.update(0)
local joined=g.snakes[2].pointCount==34 and g.snakes[2] or g.snakes[3]
assert(joined.id==4 and joined.pointCount==34 and joined.body[1].x==4116)
local remaining=g.snakes[2]==joined and g.snakes[3] or g.snakes[2]
assert(remaining.id==3)
print("late join starts at the new head passed")

-- Variable 50-150 ms arrival intervals at several display refresh rates.
for _,hz in ipairs{30,60,120,144} do
    g=join()
    local function head()
        local s=g.snakes[2].pointCount==34 and g.snakes[2] or g.snakes[3]
        return s.body[1].x
    end
    local tick,previous,peak,stalls=6,head(),0,0
    for frame=1,hz*4 do
        local time=frame/hz
        if time+1e-9>=tick/60+(tick%12==0 and .05 or 0) then
            send(packet(tick,tick-6))
            tick=tick+6
        end
        g.update(1/hz)
        local step=head()-previous
        if time>.2 then
            if step<.01 then stalls=stalls+1 end
            peak=math.max(peak,step)
        end
        previous=head()
    end
    print(("%d Hz remote peak %.2f px, %d stalls"):format(hz,peak,stalls))
    assert(stalls==0 and peak<=240/hz*1.2+.01)
    assert(#g.trails[3].body==436)
end

g=join()
sent={}
for _=1,12 do g.steer(0,-1) g.update(.051) end
assert(#sent==1 and #g.pending==1)
for i=1,32 do g.steer(1,i) g.update(.051) end
assert(#g.pending==10 and #sent==10)
g.steer(-1,0)
local ack=packet(6,0)
ack.state.ack=10
send(ack)
g.update(0)
assert(#g.pending==1 and sent[11].input.angle==32768)
-- A mismatched base starts a single resync. Only a full state can resume it.
send(packet(18,12))
send(packet(12,6))
g.update(0)
assert(g.tick==6 and #sent==12 and sent[12].resync==6)
send(packet(18))
g.update(0)
assert(g.tick==18 and not g.resync)
-- A suspended tab must align to the last, not the first, queued snapshot.
for tick=24,138,6 do send(packet(tick,tick-6)) end
g.update(2)
assert(g.tick==138 and g.player.body[1].x==(3960+138*4)%4000 and g.age==0)
local before=connections
g.update(5.1)
assert(g.state=="connecting" and connections==before)
g.steer(0,1)
send{welcome={player=1,width=4000,height=4000}}
send(packet(450))
g.update(.26)
assert(connections==before+1 and g.state=="run")
assert(sent[#sent].input.seq==1 and sent[#sent].input.angle==16384)
print("input coalescing, resync, burst and reconnect passed")

-- A room with a committed settlement replays welcome + result on resume,
-- without an intervening world snapshot. The results must still be usable.
local account={profile={coins=90}}
g=start("test",{pencode=identity,pdecode=identity},nil,"Test",{mode="battle",account=account})
send{welcome={player=1,width=8000,height=8000,units=8,role=1,resume="one"}}
send{state={tick=60,life=7,ack=0,score=20,dead=true,role=1,rank=1}}
g.update(0)
g.finish()
assert(sent[#sent].finish==7)
g.update(5.1)
assert(g.state=="connecting")
send{welcome={player=1,width=8000,height=8000,units=8,role=1,resume="two"}}
send{result={summary={score=20,reward=35},profile={coins=125}}}
g.update(.26)
assert(g.closed and g.dead and g.state=="over" and g.result.reward==35)
assert(account.profile.coins==125 and not g.waiting)
assert(sent[#sent-1].join.resume=="one" and sent[#sent].leave)
print("lost settlement reply, replay and seat release passed")

-- With an expired seat, never silently start another match from the death panel.
g=start("test",{pencode=identity,pdecode=identity},nil,"Test",{mode="battle"})
send{welcome={player=1,width=8000,height=8000,units=8,role=1,resume="expired"}}
send{state={tick=60,life=7,ack=0,score=20,dead=true,role=1,rank=1}}
g.update(0)
g.update(5.1)
send{error="RESUME_EXPIRED"}
g.update(.26)
assert(g.error=="RESUME_EXPIRED" and sent[#sent].join.resume=="expired")
print("expired dead seat returns to lobby passed")

-- A delayed pickup across the seam must produce just one visible change.
g=join()
for frame=1,30 do
    g.update(1/60)
    assert(#g.food==1 and not g.food[1].hidden and g.score==0)
end
local eaten=packet(30,0)
eaten.state.eaten={1}
eaten.state.score=10
send(eaten)
assert(g.update(0)=="bite")
assert(#g.food==0 and not g.items[1] and g.score==10)
print("delayed pickup removed once with score confirmation")

-- Local overlap alone cannot decide a close miss or a contested pickup.
g=join()
for tick=6,30,6 do
    send(packet(tick,tick-6))
    g.update(.1)
    assert(#g.food==1 and not g.food[1].hidden and g.score==0)
end
local contested=packet(36,30)
contested.state.eaten={1}
send(contested)
assert(g.update(0)==nil and #g.food==0 and g.score==0)
print("unconfirmed contact and rival pickup passed")

-- A speed change halfway through a snapshot must not move the displayed
-- opponent backwards or skip half a packet. Each tick contributes 1 or 2 points.
g=join()
local moved=0
for tick=6,120,6 do
    local msg=packet(tick,tick-6)
    local s=msg.state.snakes[2]
    s.boost=tick%12==6
    local points={}
    for i=1,9 do
        moved=moved+1
        points[i]=string.pack(">I2I2",(3996+4*moved)%4000*16,100*16)
    end
    s.points=table.concat(points)
    send(msg)
    for frame=1,6 do
        g.update(1/60)
        local x=g.trails[2].view.body[1].x
        assert(math.abs(x-(3996+4*(moved-9)+6*frame))<.01,x)
    end
end
print("mixed boost snapshots across seam passed")

-- A short outage can leave prediction far off course even before timeout.
g=join()
g.steer(-1,0)
for i=1,54 do g.update(1/60) end
send(packet(54))
g.update(0)
assert(math.abs(g.camera.x-g.trails[1].body[1].x)<1)
print("large prediction error corrected on recovery")

-- Releasing Shift or losing focus during reconnect cancels acceleration.
g=join()
g.speed(true)
g.update(.05)
g.update(5.1)
assert(g.state=="connecting" and g.boost)
g.speed(false)
send{welcome={player=1,width=4000,height=4000}}
send(packet(330))
g.update(.26)
assert(g.state=="run" and not g.boost and sent[#sent].input.boost==false)
print("boost release during reconnect passed")

-- Two queued packets cover six normal ticks and six boosted ticks.
-- Consuming the backlog should start at the original head.
g=join()
send(packet(6,0))
local fast=packet(12,6)
local other=fast.state.snakes[2]
other.boost=true
other.points=packet(18,6).state.snakes[2].points
send(fast)
g.update(0)
assert(g.trails[2].view.body[1].x==3996)
g.update(.05)
assert(math.abs(g.trails[2].view.body[1].x-(3996+3*1.1*4))<.01)
print("queued normal and boosted movement passed")

-- The gateway ignores a second resync request within one second.
g=join()
send(packet(12,6))
g.update(0)
assert(sent[#sent].resync==0)
send(packet(12))
g.update(.05)
send(packet(24,18))
g.update(.05)
local requests=#sent
g.update(1.1)
assert(#sent==requests+1 and sent[#sent].resync==12)
send(packet(90))
g.update(0)
assert(g.tick==90 and not g.resync)
print("rate-limited resync retries without reconnecting")

-- A freeze can start and end in a backlog, clearing boost on the server.
g=join()
g.speed(true)
g.update(.05)
local stopped=packet(6,0)
stopped.state.ack=1
stopped.state.snakes[1].boost=false
send(stopped)
g.update(.05)
assert(not g.boost)
g.speed(true)
g.update(.06)
assert(sent[#sent].input.seq==2 and sent[#sent].input.boost)
print("acknowledged speed correction passed")

-- The minimap uses the same playback position as the world view.
g=join()
send(packet(6,0))
g.update(0)
local globe=require "client.globe"
local expected=globe.project(g.trails[2].view.body[1].x,100,g.camera,g.width)
local marked
globe.draw({layer=function() end},function(icon,x,_,scale)
    if icon=="enemy" and scale==.26 then marked=x end
end,g,800,800)
assert(marked and math.abs(marked-expected)<.001)
print("minimap and displayed head agree across seam")

-- A settlement receipt can be older than a purchase on the lobby socket.
local wallet={profile={id=1,revision=8,coins=200}}
g=start("test",{pencode=identity,pdecode=identity},nil,"Test",{account=wallet})
send{result={summary={reward=20},profile={id=1,revision=7,coins=100}}}
g.update(0)
assert(g.result.reward==20 and wallet.profile.coins==200)
print("late settlement preserves newer balance")

-- A revival receipt does not yet mean the new life is visible.
g=join()
send{state={tick=6,life=1,score=0,ack=0,dead=true}}
g.update(0)
g.toggle()
local n=#sent
send{profile={coins=90}}
g.update(.01)
g.finish()
assert(#sent==n and g.waiting)
local alive=packet(12)
alive.state.life=2
send(alive)
g.update(0)
assert(not g.waiting and not g.dead and g.player.id==2)
print("revival waits for new life")

-- Takeoff pins the camera and repeat taps cannot trigger a blind airstrike.
g=join()
g.role,g.stats.uses=11,1
g.update(.08)
g.cast()
assert(sent[#sent].cast.orbit==false)
local flying=packet(6,0)
flying.state.orbit,flying.state.uses="",1
send(flying)
g.update(.1)
assert(g.camera.x==g.trails[1].body[1].x and not g.player.previousTail)
g.cast()
assert(sent[#sent].cast.orbit==true)
print("flight phase and camera passed")

-- A requested full snapshot also restores the predicted head immediately.
g=join()
send(packet(18,12))
g.update(0)
send(packet(36))
g.update(0)
assert(g.camera.x==g.trails[1].body[1].x)
print("full recovery restores local position")

-- WebSocket delivery can bunch several snapshots into one display frame.
-- Measure camera speed and the motion of a parallel opponent separately.
local rules=require "shared.rules"
local jitter={0,7,1,0,5,0}
local function measure(interval,calibrated)
    print(("snapshot rate %d Hz, calibrated=%s"):format(60//interval,calibrated or false))
    for _,hz in ipairs{30,60,120,144} do
        g=join()
        if calibrated then g.clockOffset,g.calibratedAt=100,0 end
        local tick,prev,other=interval,3960,3996
        local wobble,peak,stalls=0,0,0
        for frame=1,hz*10 do
            while tick+jitter[(tick//interval-1)%#jitter+1]<=frame*60/hz+1e-8 do
                local msg=packet(tick,tick-interval)
                if calibrated then msg.state.sampled=10000+tick*100/60 end
                for _,input in ipairs(g.pending) do
                    if input.sent+.05<=tick/60 then msg.state.ack=input.seq end
                end
                send(msg)
                tick=tick+interval
            end
            if frame>hz*5 then g.steer(1,.001*math.sin(frame)) end
            g.update(1/hz)
            local p=g.player.body
            local x=p[2].x+(p[1].x-p[2].x)*g.accumulator*60
            local y=g.trails[2].view.body[1].x
            if frame>hz*2 then
                wobble=math.max(wobble,math.abs((x-prev)*hz/240-1))
                peak=math.max(peak,(y-other)*hz/240)
                if y-other<.01 then stalls=stalls+1 end
            end
            prev,other=x,y
        end
        print(("%d Hz camera speed deviation %.2f%%, remote peak %.2fx, stalls %d"):format(hz,wobble*100,peak,stalls))
        assert(wobble<.02 and peak<1.11 and stalls==0)
    end

    -- Replay a sustained turn through a speed change with delayed input ACKs.
    for _,boost in ipairs{false,true} do
        g=join()
        local transit=interval==3 and 3 or 0
        g.baseRTT=transit/30
        if calibrated then g.clockOffset,g.calibratedAt=100,0 end
        local s=rules.snake(3960,100,0,4)
        local prev=g.camera
        local queue,seq={},0
        local worst,drift,jerk,lastStep=0,0,0,nil
        g.speed(boost)
        for frame=1,600 do
            local a=frame*.035
            g.steer(math.cos(a),math.sin(a))
            for _,input in ipairs(g.pending) do
                if input.sent*60<=frame-3+.01 then
                    s.target=input.angle*math.pi/32768
                    seq=input.seq
                end
            end
            rules.turn(s,true)
            local stride=boost and 2 or 1
            for i=1,stride do
                local h=s.body[1]
                table.insert(s.body,1,{x=h.x+s.dx*4,y=h.y+s.dy*4})
                table.remove(s.body)
            end
            if frame%interval==0 then
                local msg=packet(frame,frame-interval)
                if calibrated then msg.state.sampled=10000+frame*100/60 end
                local me=msg.state.snakes[1]
                local points={}
                for i=interval*stride,1,-1 do
                    local p=s.body[i]
                    points[#points+1]=string.pack(">I2I2",math.floor(p.x*16)%64000,math.floor(p.y*16)%64000)
                end
                me.points,me.boost=table.concat(points),boost
                me.angle=math.atan(s.dy,s.dx)*32768/math.pi
                msg.state.ack=seq
                msg.state.target=s.target and s.target*32768/math.pi
                queue[#queue+1]={frame=frame+transit+jitter[(frame//interval-1)%#jitter+1],msg=msg}
            end
            while queue[1] and queue[1].frame<=frame do send(table.remove(queue,1).msg) end
            g.update(1/60)
            local h=g.camera
            if frame>120 then
                local step=math.sqrt((h.x-prev.x)^2+(h.y-prev.y)^2)
                if lastStep then jerk=math.max(jerk,math.abs(step-lastStep)/(4*stride)) end
                lastStep=step
                worst=math.max(worst,math.abs(step/(4*stride)-1))
                drift=math.max(drift,math.sqrt((h.x-s.body[1].x)^2+(h.y-s.body[1].y)^2))
            end
            prev=h
        end
        print(("turn boost=%s speed deviation %.2f%%, drift %.2f px, speed jump %.2f%%"):format(boost,worst*100,drift,jerk*100))
        assert(worst<.10 and jerk<.02 and drift<(boost and 22 or 11))
    end

    -- Once per second, hold a packet and all subsequent packets behind it.
    -- Measure after adaptation, then restore regular delivery and drain the buffer.
    for _,gap in ipairs{6,9,12,15} do
        g=join()
        local prev,tick,slow,fast=3996,interval,math.huge,0
        for frame=1,1500 do
            while tick+(tick<=900 and tick%60==0 and gap or 0)<=frame do
                send(packet(tick,tick-interval))
                tick=tick+interval
            end
            g.update(1/60)
            local x=g.trails[2].view.body[1].x
            if frame>180 and frame<=900 then
                fast=math.max(fast,x-prev)
                slow=math.min(slow,x-prev)
            end
            prev=x
        end
        print(("extra delay %d ms, remote %.2f–%.2f px/frame"):format(math.floor(gap*1000/60),slow,fast))
        assert(slow>=3.59 and fast<=4.41)
        assert(g.remoteReserve==0 and g.remoteDelay<=9 and g.tick==1500)
    end
end
measure(6)
measure(3)
measure(3,true)

-- A ping must be matched by nonce. Filter transient latency spikes.
g=join("battle")
local nonce=sent[#sent].ping
assert(nonce)
send{pong=nonce+1}
g.update(.025)
assert(not g.rtt)
send{pong=nonce}
g.update(.075)
assert(math.abs(g.rtt-.1)<1e-8 and g.jitter==0)
for tick=6,126,6 do
    send(packet(tick,tick-6))
    g.update(.1)
end
send{pong=sent[#sent].ping}
g.update(.15)
assert(g.rtt>.1 and g.rtt<.2 and g.jitter>0 and g.baseRTT<.11)
print("RTT, jitter and probe matching passed")

-- Roll back to an acknowledged turn, then replay a different input each
-- tick. Verify every point including boosted movement across the seam.
local prediction=require "client.prediction"
g=join()
local anchor=g.trails[2]
local original=anchor.body[1]
g.inputSeq=1
for i=1,42 do
    g.target=i<40 and -.3 or .6
    g.boost=i>=40
    if i>=40 then g.inputSeq=2 end
    prediction.step(g)
end
assert(#g.inputs==36)
g.tick,g.stats.ack,g.stats.target=36,1,0
prediction.replay(g,anchor)
local expected={dx=1,dy=0,body={table.unpack(anchor.body)}}
for i=1,6 do
    expected.target=i<=3 and 0 or .6
    rules.turn(expected,true)
    for _=1,i<=3 and 1 or 2 do
        local h=expected.body[1]
        table.insert(expected.body,1,{x=(h.x+4*expected.dx)%4000,y=(h.y+4*expected.dy)%4000})
        table.remove(expected.body)
    end
end
assert(g.logic.tick==42 and g.logic.body~=anchor.body and anchor.body[1]==original)
for i,p in ipairs(expected.body) do
    assert(p.x==g.logic.body[i].x and p.y==g.logic.body[i].y)
end
assert(g.camera.x==3960 and g.player.body[1]~=g.logic.body[1])
print("authoritative rollback, ring wrap, turn and boost replay passed")

-- The server clock starts 100 seconds ahead. A 100 ms round trip includes
-- 20 ms of server work. Snapshot 3 was sampled 50 ms before receipt.
g=join("battle")
send{pong=sent[#sent].ping,received=10004,replied=10006}
local timed=packet(3,0)
timed.state.sampled=10005
send(timed)
g.update(.1)
assert(math.abs(g.rtt-.08)<1e-8 and math.abs(g.clockOffset-100)<1e-8)
assert(math.abs(g.snapshotAge-.05)<1e-8 and g.logic.tick==6)
-- A burst of late snapshots must not add another half RTT to the replay.
for tick=6,9,3 do
    local msg=packet(tick,tick-3)
    msg.state.sampled=10000+tick*100/60
    send(msg)
end
g.update(.1)
assert(g.logic.tick==12 and g.metrics.packets==4)
for tick=12,126,3 do
    local msg=packet(tick,tick-3)
    msg.state.sampled=10000+tick*100/60
    send(msg)
    g.update(.05)
end
assert(g.metrics.maxFrame and g.metrics.maxGap and g.metrics.maxError)
assert(math.abs(g.metrics.rate-20)<.1 and math.abs(g.metrics.fps-20)<.1)
send{pong=sent[#sent].ping,received=10225,replied=10225}
g.update(.3)
assert(g.clockOffset==100 and g.jitter>0)
g.update(1.2)
assert(not g.clockOffset and not g.snapshotAge and not g.clockPhase)
print("server offset, processing delay, packet bursts, outlier and suspend passed")

-- Startup contention can delay only the return path of the first probe.
g=join("battle")
send{pong=sent[#sent].ping,received=10001,replied=10001}
g.update(.12)
local fast=packet(6,0)
fast.state.sampled=10012
send(fast)
g.update(.01)
assert(g.snapshotAge==0 and math.abs(g.clockOffset-99.99)<.00001)
local invalid=packet(12,6)
invalid.state.sampled=11000
send(invalid)
g.update(.1)
assert(not g.snapshotAge and not g.clockPhase)
print("asymmetric first probe and unrelated clock fallback passed")

-- 800 ms round trip plus one 50 ms snapshot. A new direction and a
-- boost release must still go out while earlier inputs await confirmation.
g=join("battle")
local lastSent=#sent
local count,maxGap,previous=0,0,0
for i=1,80 do
    local msg=packet(i*3,(i-1)*3)
    msg.state.ack=math.max(0,i-17)
    send(msg)
    g.steer(1,i*.01)
    if i==1 or i==14 then g.speed(i==1) end
    g.update(.051)
    for j=lastSent+1,#sent do
        local input=sent[j].input
        if input then
            count=count+1
            maxGap=math.max(maxGap,i-previous)
            previous=i
        end
    end
    lastSent=#sent
    if i==14 then assert(sent[lastSent].input and not sent[lastSent].input.boost,"delayed boost release") end
end
assert(count==80 and maxGap==1)
print("800 ms RTT steering and boost release passed")
