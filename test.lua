math.randomseed(42)
local g=dofile("game.lua")
local dt=1/60
assert(g.state=="ready" and #g.snakes==11)
g.steer(3,4)
g.update(dt)
local h=g.player.body[1]
assert(h.x>0 and h.y>0 and h.y<1)
assert(math.abs(h.x^2+h.y^2-16)<1e-6)
for i=1,6 do g.update(dt) end
assert(math.abs(g.player.dx-.6)<1e-6 and math.abs(g.player.dy-.8)<1e-6)
h=g.player.body[1]
g.toggle()
g.update(1)
assert(g.player.body[1]==h)
g.toggle()

-- Isolate the player for reversal, long travel and growth.
g.reset()
g.snakes={g.player}
g.steer(-1,0)
for i=1,600 do
    local dx,dy=g.player.dx,g.player.dy
    g.update(dt)
    assert(dx*g.player.dx+dy*g.player.dy>=math.cos(.151))
end
assert(g.state=="run" and g.player.body[1].x< -2300)
-- A tight loop crosses the existing trail without a self collision.
for i=1,50 do
    g.steer(-g.player.dy,g.player.dx)
    g.update(dt)
end
assert(g.state=="run")
g.reset()
g.snakes={g.player}
g.food={{x=34,y=0,tier=2}}
g.time=1
g.toggle()
assert(g.update(dt)=="bite" and g.score==10)
g.food={}
for i=1,5 do g.update(dt) end
assert(#g.player.body==39)
local best=g.best
g.reset()
assert(g.best==best)

local function collision()
    g.reset()
    g.time=1
    g.food={}
    g.toggle()
    local bot=g.snakes[2]
    g.snakes={g.player,bot}
    bot.dx,bot.dy=1,0
    for i,p in ipairs(bot.body) do p.x,p.y=80-4*(i-1),0 end
    return bot
end
collision()
assert(g.update(dt)=="burst" and g.state=="over")
assert(#g.food==4 and g.food[1].expires)
g.update(1.2)
assert(g.state=="ready" and #g.snakes==11)
local bot=collision()
for i,p in ipairs(bot.body) do p.x,p.y=-60,4*(i-1) end
local drops=math.ceil(#bot.body/11)
g.update(dt)
assert(g.state=="run" and g.snakes[2]~=bot and #g.food==drops)
bot=collision()
bot.body[1].x=0
g.update(dt)
assert(g.death and #g.food==4+math.ceil(#bot.body/11))

local counts={0,0,0,0}
local function checkSpawn(s)
    local segments=1+(#s.body-1)/11
    assert(segments%1==0 and segments>=4 and segments<=60)
    local group=segments<=8 and 1 or segments<=18 and 2 or segments<=35 and 3 or 4

    local h=g.player.body[1]
    for _,p in ipairs(s.body) do
        assert(math.abs(p.x-h.x)>g.halfWidth+60 or math.abs(p.y-h.y)>g.halfHeight+60)
    end
    return group
end
g.reset()
for i=1,500 do
    if i%2==0 then g.viewport(400,850) else g.viewport(850,400) end
    assert(#g.snakes==11)
    for j=2,#g.snakes do
        local group=checkSpawn(g.snakes[j])
        counts[group]=counts[group]+1
    end
end
for i,p in ipairs({.35,.40,.20,.05}) do
    assert(math.abs(counts[i]/5000-p)<.04)
end

-- Replace a distant snake without rerolling the others.
local keep=g.snakes[3]
local old=g.snakes[2]
for _,p in ipairs(old.body) do p.x=p.x+10000 end
g.toggle()
g.update(dt)
assert(#g.snakes==11 and g.snakes[2]~=old and g.snakes[3]==keep)
checkSpawn(g.snakes[2])
g.viewport(400,850)
assert(g.snakes[3]==keep)
print("Spawn counts",table.unpack(counts,1,4))
-- A larger AI turns more slowly, grows on food and drops its full trail.
g.reset()
g.time=1
g.toggle()
local small,large=g.snakes[2],g.snakes[2]
for i=3,9 do
    local s=g.snakes[i]
    if #s.body<#small.body then small=s end
    if #s.body>#large.body then large=s end
end
local function aim(s)
    local a=math.atan(s.dy,s.dx)
    s.target=a+1
    return a
end
local function change(s,a)
    return (math.atan(s.dy,s.dx)-a)%(2*math.pi)
end
local a,b=aim(small),aim(large)
local length=large.length
g.food={{x=large.body[1].x,y=large.body[1].y,tier=2}}
g.update(dt)
assert(change(small,a)>change(large,b))
assert(large.length==length+11)
g.update(dt)
assert(#large.body==length+1)
local slot
for i,s in ipairs(g.snakes) do if s==large then slot=i end end
for i,p in ipairs(large.body) do p.x,p.y=-60,4*(i-1) end
g.update(dt)
assert(g.state=="run" and #g.snakes==11 and g.snakes[slot]~=large)
assert(#g.food==math.ceil(#large.body/11))
checkSpawn(g.snakes[slot])
for _,f in ipairs(g.food) do
    assert(f.expires and (f.tier==2 or f.tier==3))
end

local totals={0,0,0,0}
local total=0
for i=1,100 do
    g.reset()
    for _,f in ipairs(g.food) do
        totals[f.tier]=totals[f.tier]+1
        total=total+1
        assert(f.x^2+f.y^2<=g.radius^2)
    end
end
for i,expected in ipairs({.50,.28,.12,.10}) do
    assert(math.abs(totals[i]/total-expected)<.02)
end
print("Food counts",table.unpack(totals))

for tier,points in ipairs({5,10,20,40}) do
    g.reset()
    g.snakes={g.player}
    g.time=1
    local radius=19+13*g.foodTypes[tier].scale
    g.food={{x=radius+5,y=0,tier=tier}}
    g.toggle()
    assert(g.update(dt)==nil and g.score==0)
    assert(g.update(dt)=="bite" and g.score==points)
    assert(g.player.length==34+11*points/10)
    if tier==1 then
        g.food={{x=12,y=0,tier=1}}
        g.update(dt)
        assert(g.player.length==45)
    end
end

-- Two nearby targets: the slightly farther large fruit should win.
g.reset()
local seeker=g.snakes[2]
g.snakes={g.player,seeker}
for i,p in ipairs(seeker.body) do p.x,p.y=300+4*(i-1),0 end
seeker.dx,seeker.dy=-1,0
g.food={{x=300,y=-100,tier=2},{x=300,y=105,tier=3}}
for i=1,200 do g.food[#g.food+1]={x=-500,y=0,tier=1} end
g.toggle()
g.update(dt)
assert(math.abs(seeker.target-math.pi/2)<1e-6)
print("game tests passed")
