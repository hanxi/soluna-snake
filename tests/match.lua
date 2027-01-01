-- Real clients, isolated test server with MIN_SNAKES=0. Steer two humans at
-- each other using the shortest wrapped path. The truck wins the collision.
local account=require "client.account"
local online=require "client.online"
local codec=require "server.codec"
local url=assert(arg[1])
local clients={}
local function wait(check)
    local stop=os.time()+12
    repeat
        for _,c in ipairs(clients) do
            c.update(.01)
            assert(not c.error,c.error)
        end
        assert(os.time()<stop,"timeout")
        os.execute("sleep .008")
    until check()
end
local function user()
    local a=account(url,codec,nil,nil,function() end)
    table.insert(clients,a)
    wait(function() return a.ready end)
    assert(a.profile.coins==100)
    return a
end
local function request(a,action,value)
    assert(a.request(action,value))
    wait(function() return not a.pending end)
end
local function start(a,wire)
    local g=online(url,wire or codec,nil,a.profile.name,{guest=a.guest,mode="battle",account=a})
    g.viewport(1000,400)
    table.insert(clients,g)
    wait(function() return g.state=="run" end)
    return g
end
local a,b=user(),user()
for _=1,2 do request(b,"recharge",108) end
request(b,"buy",2)
request(b,"equip",2)
assert(b.profile.coins==100 and b.profile.equipped==2)
-- Interrupt the real WebSocket after the server has committed each operation
-- but before the client can apply its reply. Only the first reply is lost.
local drop={profile=true,result=true}
local wire={}
function wire.pencode(_,...) return codec:pencode(...) end
function wire.pdecode(_,...)
    local msg=codec:pdecode(...)
    local key=next(msg)
    if drop[key] then
        drop[key]=nil
        error("simulated lost reply")
    end
    return msg
end
local victim,truck=start(a,wire),start(b)
assert(victim.room==truck.room)
local function approach()
    if victim.dead then return true end
    local x,y=victim.trails[victim.life].body[1],truck.trails[truck.life].body[1]
    local function delta(v) return (v+4000)%8000-4000 end
    local dx,dy=delta(y.x-x.x),delta(y.y-x.y)
    victim.steer(dx,dy)
    truck.steer(-dx,-dy)
end
wait(approach)
local old=victim.life
assert(victim.stats.cause=="crash")
wait(function() return truck.stats.kills==1 end)
victim.toggle()
victim.send{respawn=old}
wait(function() return not victim.dead and victim.life~=old and a.profile.coins==90 end)
assert(not drop.profile and victim.stats.revives==1 and victim.player.shield>0)
request(a,"profile")
assert(a.profile.coins==90)
wait(approach)
local s=victim.stats
assert(s.revives==1)
wait(function() return truck.stats.kills==2 end)
victim.finish()
victim.send{finish=victim.life}
wait(function() return victim.result end)
assert(not drop.result and victim.closed and victim.state=="over")
assert(victim.result.reward==5+({30,20,10})[s.rank])
request(a,"profile")
assert(a.profile.games==1 and a.profile.coins==90+victim.result.reward)
assert(a.profile.battle==s.peak and a.profile.classic==0)
request(a,"leaders","battle")
assert(a.board=="battle" and #a.leaders>0)
truck.close()
print("two guests, live collision, duplicate and lost revival/settlement replies, profile and leaderboard passed")
