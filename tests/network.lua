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
local function join()
    local g=start("test",{pencode=identity,pdecode=identity},nil,"Test")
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

-- Cross the seam while a pickup confirmation is in flight.
g=join()
assert(not g.food[1].hidden)
g.update(.12)
assert(g.food[1].hidden and g.items[1] and g.score==0)
for tick=6,18,6 do
    send(packet(tick,tick-6))
    g.update(.1)
end
assert(not g.food[1].hidden and g.score==0)
local eaten=packet(24,18)
eaten.state.eaten={1}
eaten.state.score=10
send(eaten)
g.update(0)
assert(#g.food==0 and not g.items[1] and g.score==10)
print("predicted bite, rollback and server confirmation passed")

g=join()
g.update(.1)
assert(g.food[1].hidden)
g.update(.35)
assert(g.tick==0 and not g.food[1].hidden and g.score==0)
print("unconfirmed bites expire even when snapshots stall")
