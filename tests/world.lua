local World=require "shared.world"
local rules=require "shared.rules"
math.randomseed(42)
local w=World.new(0)
local function spawn(id,x,y)
    local s=w:spawn(id)
    s.body=rules.snake(x,y,0,4).body
    s.dx,s.dy=1,0
    return s
end
local a=spawn(1,3998,100)
local b=spawn(2,1000,1000)
w:step()
assert(a.body[1].x==2)
local msg,base=w:snapshot()
assert(not msg.base and #msg.snakes==2)
for i=1,6 do w:step() end
local diff=w:snapshot(base)
assert(diff.base==1 and #diff.snakes[1].points==24)
local second=World.new()
assert(second.minimum==11 and World.new(nil,2).minimum==2)
local berries=0
for roll=1,100 do
    if rules.foodTier(roll)==4 then berries=berries+1 end
end
assert(berries==10)
assert(second.time==0 and not next(second.players))
a.body=rules.snake(3997,100,0,4).body
b.body=rules.snake(5,100,0,4).body
w:step()
assert(not w.players[1].snake and not w.players[2].snake)
local c=w:spawn(1)
assert(c.id~=a.id and w.players[1].life==c.id)
w:remove(1)
assert(not w.players[1] and #w.snakes==0)
print("world snapshots, wrap, collision and respawn passed")

-- The food grid must wrap on both axes, keep the original order for ties,
-- and remove expired food even when there are no heads in its cell.
w=World.new(0)
w.time=1
local left=spawn(10,3970,3976)
local right=spawn(11,30,3976)
for _,s in ipairs{left,right} do
    s.body=rules.snake(s.body[1].x,3976,math.pi/2,4).body
    s.dx,s.dy=0,1
end
w:feed(0,0,4)
w:feed(4,0,4)
w:feed(2000,2000,1,2)
w:step()
assert(left.score==40 and right.score==40 and #w.food==0)
print("wrapped food cells, tie break, nearest head and expiry passed")
