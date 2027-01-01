local World=require "shared.world"
local rules=require "shared.rules"
math.randomseed(123)
local w=World.new(0)
local s=w:spawn()
s.body=rules.snake(3980,1000,0,60).body
s.length=#s.body
s.dx,s.dy=1,0
-- A small fruit at the centre of the tightest possible turn. There is
-- reachable food ahead across the seam. Fill the rest outside this area.
w:feed(3978,1044,1)
w:feed(130,1000,2)
while #w.food<1300 do w:feed(1800,2600,1) end
for i=1,45 do w:step() end
print("seam crossing score",s.score)
assert(s.score>=10,"bot orbited unreachable food instead of crossing the seam")

-- With no alternative food, straighten out before making another approach.
for _,length in ipairs{4,20,60,270} do
    local bot=rules.snake(0,0,0,length)
    local radius=2/math.sin((.075+.075/(1+#bot.body/180))/2)
    local fruit={x=-2,y=radius,tier=1}
    local ate=false
    for tick=1,120 do
        if tick%6==1 then bot.target=rules.forage(bot,{fruit}) end
        rules.turn(bot,false)
        local h=bot.body[1]
        h.x,h.y=h.x+4*bot.dx,h.y+4*bot.dy
        if (h.x-fruit.x)^2+(h.y-fruit.y)^2<(25+13*.7)^2 then ate=true break end
    end
    assert(ate,"bot failed to approach fruit at length "..length)
end
print("foraging at different turn radii passed")

local game=dofile("game.lua")
game.reset()
local bot=rules.snake(300,250,0,60)
game.snakes={game.player,bot}
game.food={{x=298,y=294,tier=1},{x=450,y=250,tier=2}}
for i=1,200 do game.food[#game.food+1]={x=-500,y=0,tier=1} end
game.toggle()
local length=bot.length
for i=1,45 do game.update(1/60) end
assert(bot.length>length and bot.body[1].x>440)
print("offline bot reached forward fruit")

-- A distant head can have a long tail across the bot's path. On this
-- trail the first obstacle in the four-sample scan is (88, 40).
game.reset()
game.player=rules.snake(360,40,0,12)
bot=rules.snake(0,0,0,4)
game.snakes={game.player,bot}
game.food={{x=140,y=0,tier=2}}
game.toggle()
game.update(1/60)
assert(math.abs(bot.target-math.atan(-40,-88))<1e-6)
print("offline bot still avoids the first reachable trail section")
