-- Drive the real client with delayed, uneven snapshots and 120 Hz rendering.
local rules=require "shared.rules"
local queue={}
package.loaded.net={websocket=function(opts)
    return {
        update=function(c)
            if queue[1] then opts.on_message(c,table.remove(queue,1),"binary") end
        end,
        send_binary=function() return true end,
    }
end}
local g=require("client.online")("test",{pdecode=function(_,_,v) return v end,pencode=function(_,_,v) return v end})
local function snapshot(s,tick,id)
    local points={}
    for i=#s.body,1,-1 do
        local p=s.body[i]
        points[#points+1]=string.pack(">I2I2",math.floor(p.x*16)%64000,math.floor(p.y*16)%64000)
    end
    return {state={tick=tick,life=id,score=0,ack=tick>=12 and 1 or 0,snakes={{
        id=id,fresh=true,points=table.concat(points),angle=math.atan(s.dy,s.dx)*65536/(2*math.pi)
    }}}}
end
local function position()
    local a,b=g.player.body[1],g.player.body[2]
    if not g.player.previousTail then return a.x,a.y end
    local t=g.accumulator*60
    return b.x+(a.x-b.x)*t,b.y+(a.y-b.y)*t
end
queue[1]={welcome={width=4000,height=4000}}
g.update(0)
local s=rules.snake(3980,200,0,4)
queue[1]=snapshot(s,0,1)
g.update(0)
local x,y=position()
local peak,stalls,turn=0,0,0
local arrivals={}
for frame=1,120 do
    if frame==15 then g.steer(0,1) end
    if frame==23 then s.target=math.pi/2 end
    if frame%2==0 then
        rules.turn(s,true)
        local h=s.body[1]
        table.insert(s.body,1,{x=h.x+4*s.dx,y=h.y+4*s.dy})
        table.remove(s.body)
        if frame%12==0 then
            arrivals[frame+(frame%24==0 and 1 or 6)]=snapshot(s,frame//2,1)
        end
    end
    if arrivals[frame] then queue[1]=arrivals[frame] end
    local dx,dy=g.player.dx,g.player.dy
    g.update(1/120)
    local a,b=position()
    local d=math.sqrt((a-x)^2+(b-y)^2)
    peak=math.max(peak,d)
    if d<.01 and frame>2 then stalls=stalls+1 end
    turn=math.max(turn,math.abs(math.atan(g.player.dy*dx-g.player.dx*dy,g.player.dx*dx+g.player.dy*dy)))
    x,y=a,b
end
print(("peak %.2f px, stalls %d, max turn %.3f rad"):format(peak,stalls,turn))
assert(peak<3 and stalls==0 and turn<.16)
assert(math.abs(x-s.body[1].x)<12 and math.abs(y-s.body[1].y)<20)
queue[1]=snapshot(rules.snake(500,300,0,4),66,2)
g.update(0)
assert(position()==500 and not g.target)

-- At 60 Hz, changing direction must not wait for a network update.
g.steer(0,-1)
g.update(1/60)
assert(g.player.dy<0)
for _=1,70 do g.update(1/60) end
local stoppedX,stoppedY=position()
g.update(.1)
local afterX,afterY=position()
assert(stoppedX==afterX and stoppedY==afterY)
queue[1]=snapshot(rules.snake(650,300,0,4),102,2)
g.update(0)
assert(position()==650)
queue[1]={state={tick=108,life=2,score=0,ack=0,dead=true}}
g.update(1/60)
assert(g.dead and position()==650)
queue[1]=snapshot(rules.snake(180,200,0,4),114,3)
g.update(0)
assert(position()==180 and not g.target and not g.dead)
print("steering, map seam, prediction timeout and respawn passed")

-- A 600 ms backlog while turning must not snap the camera to the old path.
local stale=rules.snake(180,200,0,4)
local prevX,prevY=position()
for frame=1,36 do
    g.steer(.01*math.sin(frame),1)
    if frame%6==0 then
        stale.body[1].x=180+4*frame
        queue[1]=snapshot(stale,114+frame,3)
    end
    g.update(1/60)
    local u,v=position()
    assert((u-prevX)^2+(v-prevY)^2<=25.001)
    prevX,prevY=u,v
end
assert(#g.pending>=8 and prevY>300)
print("delayed acknowledgements passed")

-- A short outage should still allow local turns after 400 ms.
for _=1,27 do g.update(1/60) end
local before=g.player.body[1]
g.steer(1,0)
g.update(1/60)
assert(g.player.body[1]~=before and g.player.dx>0)

-- Remote motion crosses the seam, coasts for 50 ms, then holds.
local function remote(tick,x,base)
    local msg=snapshot(rules.snake(100,200,0,4),tick,4)
    msg.state.base=base
    msg.state.snakes[2]=snapshot(rules.snake(x,200,0,4),tick,5).state.snakes[1]
    return msg
end
queue[1]=remote(156,3996)
g.update(0)
local function remoteX() return g.snakes[2].body[1].x end
assert(remoteX()==-4)
g.update(.1)
g.update(.025)
assert(math.abs(remoteX()-2)<.001)
g.update(.1)
assert(math.abs(remoteX()-8)<.001)
queue[1]=remote(162,20,156)
g.update(0)
assert(math.abs(remoteX()-8)<.001)
queue[1]=remote(168,44,162)
g.update(.05)
-- Back-to-back packets should not compress 150 ms of motion into 100 ms.
assert(math.abs(remoteX()-20)<.001)
g.update(.05)
assert(remoteX()==32)
g.update(.05)
assert(remoteX()==44)
print("short outage and remote jitter passed")
