local nickname=require "shared.nickname"
local rank=require "server.ranking"
assert(nickname.valid("青柠ABC123"))
assert(nickname.valid(("蛇"):rep(12)))
for _,s in ipairs{"",("蛇"):rep(13),"bad name","[i1]","🐍","bad\n","\xff","\0"} do
    assert(not nickname.valid(s))
end
assert(not nickname.valid(nil))
local world={players={
    [2]={snake={score=10},scored=6,life=10},
    [3]={snake={score=10},scored=4,life=20},
    [4]={score=25,scored=3,life=30},
}}
local clients={
    [2]={name="青柠",online=true},
    [3]={name="青柠",online=false},
    [4]={name="Tom",online=true},
}
local players,order=rank(world,clients)
assert(table.concat(order,",")=="4,3,2")
for _,p in ipairs(players) do
    assert(p.name==clients[p.id].name)
    assert(p.online==(p.id~=3))
    assert(p.final==(p.id==4 and 25 or nil))
end
world.players[2].scored=4
world.players[4]={snake={score=0},life=31,scored=9}
players,order=rank(world,clients)
assert(table.concat(order,",")=="2,3,4")
print("nickname validation, ranking ties, death and respawn passed")
