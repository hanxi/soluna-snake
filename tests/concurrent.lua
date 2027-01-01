-- A burst of fresh guests exercises BSON writes while several entity queues
-- wait for the same Mongo connections. Use an isolated database.
local account=require "client.account"
local online=require "client.online"
local codec=require "server.codec"
local url,capacity=assert(arg[1]),assert(tonumber(arg[2]))
local users={}
-- This integration test runs on Linux. Processing a full room can take
-- longer than the polling sleep, so drive all clients with elapsed time.
local function monotonic()
    local f <close> = assert(io.open("/proc/uptime"))
    return assert(f:read("n"))
end
local last=monotonic()
local function wait(ready)
    local deadline=os.time()+15
    repeat
        local now=monotonic()
        local dt=now-last
        last=now
        local done=true
        for _,u in ipairs(users) do
            u.a.update(dt)
            assert(not u.a.error,u.a.error)
            assert(not u.error,u.error)
            if u.g then
                u.g.update(dt)
                assert(not u.g.error,u.g.error)
            end
            if not ready(u) then done=false end
        end
        if done then return end
        assert(os.time()<deadline,"concurrent guests timed out")
        os.execute("sleep .008")
    until false
end
for i=1,capacity+1 do
    local u={a=account(url,codec,nil,nil,function() end)}
    u.a.onreply=function(r) u.error=r.error end
    users[i]=u
end
wait(function(u) return u.a.ready end)
local ids={}
for _,u in ipairs(users) do
    local p=u.a.profile
    assert(p.coins==100 and not ids[p.id])
    ids[p.id]=true
    assert(u.a.request("recharge",108))
end
wait(function(u) return not u.a.pending end)
for _,u in ipairs(users) do
    assert(u.a.profile.coins==10100 and u.a.request("recharge",108))
end
wait(function(u) return not u.a.pending end)
for _,u in ipairs(users) do
    assert(u.a.profile.coins==20100 and u.a.request("buy",4))
end
wait(function(u) return not u.a.pending end)
for i,u in ipairs(users) do
    local a=u.a
    assert(a.profile.coins==100 and a.owned(4))
    u.g=online(url,codec,nil,a.profile.name,{guest=a.guest,mode="battle",account=a})
    if i%2==0 then u.g.viewport(400,830) else u.g.viewport(650,400) end
end
wait(function(u) return u.g.tick end)
local rooms={}
for _,u in ipairs(users) do
    local g=u.g
    rooms[g.room]=(rooms[g.room] or 0)+1
    u.first=g.tick
    g.viewport(1220,400)
    g.send{resync=g.tick}
end
local counts={}
for _,n in pairs(rooms) do counts[#counts+1]=n end
table.sort(counts)
assert(#counts==2 and counts[1]==1 and counts[2]==capacity)
wait(function(u) return u.g.tick>=u.first+60 end)
for _,u in ipairs(users) do
    local g=u.g
    assert(g.count==rooms[g.room] and #g.ranks==g.count)
    assert(not g.resync and g.state~="connecting")
    assert(g.rtt and g.baseRTT>0 and g.jitter>=0)
    assert(g.clockOffset,"missing server clock")
    assert(g.stats.sampled,"missing room timestamp")
    assert(g.snapshotAge,("invalid snapshot age %.3f RTT %.3f"):format(g.presentationTime+g.clockOffset-g.stats.sampled/100,g.rtt))
    g.close()
end
print(("concurrent login, balances, purchases, AOI and %d + 1 room split passed"):format(capacity))
