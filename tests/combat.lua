local World=require "shared.world"
local combat=require "shared.combat"
local rules=require "shared.rules"
local function place(s,x,y,a)
    local t=rules.snake(x,y,a or 0,4)
    s.body,s.dx,s.dy,s.target=t.body,t.dx,t.dy,nil
end
local function setup(role,enemy,mode)
    local w=World.new(0,16,mode or "battle")
    w.foodTarget=0
    local a,b=w:spawn(11,role),w:spawn(22,enemy or 1)
    place(a,7920,500)
    place(b,90,500,math.pi)
    local function cast(x,y) return w:cast(11,{life=a.id,x=x,y=y}) end
    return w,a,b,cast
end
local function step(w,n) for _=1,n do w:step() end end
local w,a,b,cast=setup(4)
assert(not cast() and a.skill.uses==4 and cast()=="COOLDOWN")
assert(w:cast(11,{life=0})=="LIFE")
step(w,8)
assert(not w.players[22].snake and w.players[22].cause=="fire" and w.players[11].kills==1)
assert(w:canRevive(22,b.id))
local life=b.id
b=w:spawn(22,nil,true)
assert(b.shield==w.time+180 and b.protected and not w:canRevive(22,life))
assert(w.players[22].revives==1)
w,a,b,cast=setup(6)
assert(not cast())
step(w,8)
assert(b.frozen and b.thaw-w.time==600 and b.immune-b.thaw==180 and a.skill.uses==9)
local stopped=b.body[1]
place(a,4100,3600)
step(w,599)
assert(b.body[1]==stopped and b.frozen)
w:step()
assert(not b.frozen and b.body[1]~=stopped)
place(a,b.body[1].x-100,b.body[1].y)
assert(not cast())
step(w,6)
assert(not b.frozen)
w,a,b,cast=setup(5)
place(b,220,500)
b.thaw=200
assert(not cast())
step(w,30)
assert(w.shots[1].x==220 and w.shots[1].y==500)
place(a,4000,4000)
step(w,59)
assert(w.players[22].snake)
w:step()
assert(w.players[22].cause=="bomb" and #w.blasts==1)
w,a,b,cast=setup(3)
assert(b.role==1)
assert(cast(90,500)=="TARGET" and cast(0,3000)=="TARGET" and cast(-1,40)=="TARGET")
assert(a.skill.uses==10)
local _,baseline=w:snapshot(nil,w.players[11])
assert(not cast(80,720) and a.body[1].x==80 and a.body[1].y==720)
assert(a.body[34].x==7948 and a.skill.uses==9)
local snap=w:snapshot(baseline,w.players[11])
assert(snap.snakes[1].fresh and snap.snakes[1].jump==1)
w,a,b,cast=setup(2)
assert(a.armored and not b.armored and cast()=="EMPTY")
step(w,20)
assert(w.players[11].snake and not w.players[22].snake)
assert(a.armored and w.players[11].kills==1)
combat.status(a,180*60)
assert(not a.armored)
w,a,b,cast=setup(4,7)
assert(not a.ghost and b.ghost and b.passable)
assert(#w:snapshot(nil,w.players[11]).snakes==1 and #w:snapshot(nil,w.players[22]).snakes==2)
assert(not cast())
step(w,11)
assert(w.players[22].snake==b)
combat.status(b,300*60)
assert(not b.ghost and not b.passable)
w,a,b,cast=setup(4,1,"classic")
assert(not b.skill and cast()=="EMPTY" and not w:canRevive(11,a.id))
-- New modes preserve the original 4 px steps and .15 rad human turn cap.
a.target=math.pi/2
w:step()
assert(math.abs(math.atan(a.dy,a.dx)-.15)<1e-6 and a.moved==1)
a.boost=true
local _,prev=w:snapshot(nil,w.players[11])
w:step()
assert(#w:snapshot(prev,w.players[11]).snakes[1].points==8 and a.moved==3)
w,a,b,cast=setup(4)
assert(not cast())
for revive=1,3 do
    combat.kill(w,a,b,"crash")
    w:step()
    assert(w:canRevive(11,a.id))
    a=w:spawn(11,nil,true)
    assert(a.skill.uses==4 and w.players[11].revives==revive)
end
combat.kill(w,a,b,"crash")
w:step()
assert(not w:canRevive(11,a.id))
for _,role in ipairs(require("shared.catalog").roles) do assert(role.price==(role.id==10 and 1000000 or role.id==11 and 100000 or 20000)) end
w,a,b,cast=setup(8)
place(b,3000,3000)
assert(not cast() and cast()=="EMPTY" and #w.shots==1)
for generation=1,7 do
    step(w,6)
    assert(#w.shots==2^generation)
end
step(w,29)
assert(#w.shots==128)
step(w,1)
assert(#w.shots==0)
combat.kill(w,a,b,"crash")
w:step()
assert(w:spawn(11,nil,true).skill.uses==0)
w,a,b,cast=setup(8,2)
place(b,7980,500,math.pi)
assert(not cast())
step(w,3)
assert(w.players[22].cause=="pea" and w.players[11].kills==1 and #w.shots==0)

local catalog=require "shared.catalog"
for role,cfg in ipairs(catalog.roles) do
    local world,s=setup(role,nil,"trial")
    local function eat(count,tier)
        local h=s.body[1]
        for i=1,count do world:feed(h.x,h.y,tier) end
        world:step()
    end
    eat(1,3)
    assert(s.skill.level==0)
    if role==9 or role==10 or role==11 then
        eat(5,4)
        assert(s.skill.level==0 and s.skill.uses==cfg.uses)
        goto continue
    end
    eat(4,4)
    assert(s.skill.level==4 and s.skill.uses==(cfg.uses or 0))
    local length=s.length
    eat(1,4)
    assert(s.skill.level==0 and s.score==220)
    if cfg.duration then
        assert(s.skill.ends==cfg.duration*120)
        s.skill.ends=0
    elseif cfg.uses then
        assert(s.skill.uses==cfg.uses+1)
        s.skill.uses=0
    else
        assert(s.length==length+44+11)
    end
    eat(6,4)
    assert(s.skill.level==1)
    if cfg.duration then assert(s.skill.ends==world.time+cfg.duration*60) end
    if cfg.uses then assert(s.skill.uses==1) end
    ::continue::
end

w,a,b,cast=setup(9,4)
for i=1,501 do w:feed(i,500,3) end
w:feed(12,600,2)
assert(not cast() and cast()=="COOLDOWN" and a.skill.uses==4)
assert(#w.food==2 and w.food[1].x==501 and w.food[2].tier==2)
assert(a.mole and a.skill.ends==1200 and #w.shots==0)
assert(not w:cast(22,{life=b.id}))
step(w,10)
assert(not a.cause and not a.frozen)
place(a,500,500)
place(b,600,500)
w:step()
assert(b.cause=="mole" and w.players[11].kills==1 and not a.cause)
for i=1,4 do
    w.time=a.skill.ends-1
    assert(cast()=="COOLDOWN")
    w:step()
    assert(not a.mole and not cast())
end
assert(#w.food==1 and a.skill.uses==0)
w.time=a.skill.ends-1
b=w:spawn(33,1)
place(a,500,500)
place(b,600,500)
w:step()
assert(not a.mole and a.cause=="crash")
for _,enemy in ipairs{4,5,6,8,9} do
    w,a,b,cast=setup(enemy,10)
    for i=1,20 do assert(not w:cast(22,{life=b.id})) end
    assert(b.invincible and b.skill.uses==-1)
    w.time=1000000
    if enemy==5 then place(b,220,500) end
    assert(not cast())
    if enemy==5 then
        for i=1,90 do place(b,220,500) w:step() end
    else
        step(w,25)
    end
    assert(b.invincible and not b.cause and not b.frozen)
end

-- Only the first head touches the other snake's body.
w,a,b,cast=setup(10,10)
place(a,500,500)
place(b,600,500)
assert(not cast())
w:step()
assert(not a.cause and not b.cause)
assert(not w:cast(22,{life=b.id}))
w:step()
assert(a.cause=="duel" and b.cause=="duel")
assert(w.players[11].kills==1 and w.players[22].kills==1)
assert(not w:spawn(11,nil,true).invincible)
w,a,b,cast=setup(11,4)
place(b,4000,4000)
local invisible=w:spawn(33,7)
local survivor=w:spawn(44,10)
assert(not w:cast(44,{life=survivor.id}))
assert(not cast() and a.flying and a.passable)
assert(not w:cast(11,{life=a.id,orbit=false}) and a.flying and a.skill.uses==1)
local flight=w:snapshot(nil,w.players[11])
assert(#flight.orbit==8 and a.skill.uses==1)
assert(not w:snapshot(nil,w.players[22]).orbit)
assert(not cast() and not a.flying and cast()=="EMPTY")
assert(w:cast(22,{life=b.id})=="LIFE")
w:step()
assert(b.cause=="airstrike" and invisible.cause=="airstrike")
assert(not survivor.cause and not a.cause and w.players[11].kills==2)
assert(not w:snapshot(nil,w.players[11]).orbit)
combat.kill(w,a,survivor,"crash")
w:step()
assert(w:spawn(11,nil,true).skill.uses==0)
print("Combat skills, timers, protection, charges and revival limits passed")
